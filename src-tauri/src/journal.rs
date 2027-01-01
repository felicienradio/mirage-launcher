// SPDX-License-Identifier: GPL-3.0-or-later
//! Le journal de Mirage : ce que le launcher fait (ouverture, moteur, lancement du jeu, erreurs).
//! Écrit dans `%LOCALAPPDATA%\\Mirage\\mirage.log` et, sauf si le joueur le refuse dans Réglages, envoyé au
//! panel de Mirage pour trouver les pannes. Rien du joueur n'y est : pas de nom, pas de dossier (le dossier
//! personnel est remplacé par `~`), seulement un identifiant au hasard de l'installation.

use sha2::{Digest, Sha256};
use std::io::Write;
use std::sync::Mutex;
use std::time::Duration;

pub const PANEL: &str = "https://vi.felicien.xyz";
static LINES: Mutex<Vec<(String, String)>> = Mutex::new(Vec::new());

/// Sans le dossier personnel ni le nom de la session Windows.
fn scrub(text: &str) -> String {
    let mut out = text.to_string();
    if let Some(home) = dirs::home_dir() {
        let home = home.display().to_string();
        if !home.is_empty() {
            out = out.replace(&home, "~").replace(&home.replace('\\', "/"), "~");
        }
    }
    let user = crate::plateforme::user_name();
    if user.len() > 2 {
        out = out.replace(&user, "~");
    }
    out.chars().filter(|c| !c.is_control()).take(400).collect()
}

pub fn log(level: &str, msg: &str) {
    let msg = scrub(msg);
    let path = crate::config_path().with_file_name("mirage.log");
    // Le fichier ne grossit pas sans fin : au-delà de 1 Mo, il repart de zéro.
    if std::fs::metadata(&path).is_ok_and(|m| m.len() > 1024 * 1024) {
        let _ = std::fs::remove_file(&path);
    }
    if let Ok(mut file) = std::fs::OpenOptions::new().create(true).append(true).open(&path) {
        let _ = writeln!(file, "{} {level} {msg}", crate::engine::now());
    }
    LINES.lock().unwrap_or_else(|e| e.into_inner()).push((level.to_string(), msg));
}

pub fn install_id() -> String {
    let mut cfg = crate::load_config();
    if cfg.install_id.len() != 32 {
        let seed = format!("{:?}{}{:?}", std::time::SystemTime::now(), std::process::id(), std::thread::current().id());
        cfg.install_id = hex::encode(Sha256::digest(seed))[..32].to_string();
        let _ = crate::save_config(&cfg);
    }
    cfg.install_id
}

fn flush() {
    let lines: Vec<(String, String)> = std::mem::take(&mut *LINES.lock().unwrap_or_else(|e| e.into_inner()));
    if lines.is_empty() || crate::load_config().keep_logs_here {
        return;
    }
    let body = serde_json::json!({
        "install": install_id(),
        "version": env!("CARGO_PKG_VERSION"),
        "lines": lines.iter().map(|(level, msg)| serde_json::json!({ "level": level, "msg": msg })).collect::<Vec<_>>(),
    });
    let sent = crate::engine::client().and_then(|c| {
        let token = crate::load_config().account_token;
        let post = c.post(format!("{PANEL}/v1/launcher/log")).header("content-type", "application/json");
        // (Connecté : le journal porte le compte Discord, pour que le panel sache de qui il vient.)
        let post = if token.is_empty() { post } else { post.bearer_auth(token) };
        post.timeout(Duration::from_secs(20)).body(body.to_string()).send().and_then(|r| r.error_for_status()).map_err(|e| e.to_string())
    });
    // Pas de réseau : les lignes attendent le prochain envoi (les 300 dernières).
    if sent.is_err() {
        let mut held = LINES.lock().unwrap_or_else(|e| e.into_inner());
        let mut all = lines;
        all.append(&mut held);
        let skip = all.len().saturating_sub(300);
        *held = all.split_off(skip);
    }
}

/// Dit au panel que Mirage est ouvert ou en jeu, pour ses compteurs : l'identifiant au hasard, la version et la langue.
/// Rien si le joueur garde ses journaux chez lui. Sans nouvelle depuis deux minutes et demie, le panel ne le compte plus.
fn presence() {
    use std::sync::atomic::Ordering::SeqCst;
    let id = crate::bug::vi_id(&install_id());
    let cfg = crate::load_config();
    if cfg.keep_logs_here {
        return;
    }
    let state = if crate::RUNNING.load(SeqCst) && crate::IN_GAME.load(SeqCst) { "game" } else { "launcher" };
    let body = serde_json::json!({ "id": id, "state": state, "version": env!("CARGO_PKG_VERSION"), "lang": cfg.lang });
    let Ok(c) = crate::engine::client() else { return };
    let post = c.post(format!("{PANEL}/v1/presence")).header("content-type", "application/json");
    let post = if cfg.account_token.is_empty() { post } else { post.bearer_auth(cfg.account_token) };
    let _ = post.timeout(Duration::from_secs(20)).body(body.to_string()).send();
}

/// Note l'ouverture, puis envoie ce qui s'est écrit toutes les 15 secondes.
pub fn start() {
    log("info", &format!("ouverture: Mirage {} sur {}", env!("CARGO_PKG_VERSION"), std::env::consts::OS));
    std::thread::spawn(|| loop {
        std::thread::sleep(Duration::from_secs(15));
        flush();
    });
    std::thread::spawn(|| loop {
        presence();
        std::thread::sleep(Duration::from_secs(60));
    });
}

/// Les adresses des images d'accueil que sert le panel ; aucune sans réseau.
pub fn home_images() -> Vec<String> {
    let Ok(c) = crate::engine::client() else { return Vec::new() };
    let Ok(resp) = c.get(format!("{PANEL}/v1/home")).timeout(Duration::from_secs(15)).send().and_then(|r| r.error_for_status()) else { return Vec::new() };
    let Ok(home) = resp.json::<serde_json::Value>() else { return Vec::new() };
    home["slides"].as_array().map(|slides| slides.iter().filter_map(|s| s["url"].as_str()).filter(|u| u.starts_with("/files/slides/")).map(|u| format!("{PANEL}{u}")).collect()).unwrap_or_default()
}

/// Un serveur multijoueur annoncé par le panel.
#[derive(serde::Serialize, serde::Deserialize, Clone)]
pub struct Server {
    pub name: String,
    pub address: String,
    #[serde(default)]
    pub note: String,
    #[serde(default)]
    pub password: bool,
}

/// Les serveurs multijoueur du panel de Mirage ; aucun si le panel ne répond pas.
pub fn servers() -> Vec<Server> {
    let Ok(c) = crate::engine::client() else { return Vec::new() };
    // (Le panel ne donne l'adresse qu'aux comptes de la whitelist.)
    let Ok(resp) = c.get(format!("{PANEL}/v1/servers")).bearer_auth(crate::load_config().account_token).timeout(Duration::from_secs(15)).send().and_then(|r| r.error_for_status()) else { return Vec::new() };
    let Ok(list) = resp.json::<Vec<Server>>() else { return Vec::new() };
    list.into_iter().filter(|s| crate::mp::address_ok(&s.address) && !s.name.is_empty() && s.name.chars().count() <= 60 && s.note.chars().count() <= 200).take(50).collect()
}
