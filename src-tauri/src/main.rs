// SPDX-License-Identifier: GPL-3.0-or-later
//! Mirage Launcher : lance la copie du jeu du joueur avec Suspect Native (Windows) ou PengVIn (Linux, `pengvin.rs`).
//! Mirage ne contient, ne télécharge et ne partage aucun fichier du jeu.
//!
//! La façon de démarrer Suspect Native (arguments, variables, dossiers) suit le launcher de Suspect
//! (github.com/DKSus17/Suspect, GPL-3.0, `launcher/src-tauri/src/native.rs`).
#![cfg_attr(all(windows, not(debug_assertions)), windows_subsystem = "windows")]

mod adopt;
mod engine;
mod bug;
mod hardware;
mod journal;
mod account;
mod clean;
mod couverture;
mod mp;
mod update;
mod options;
mod pengvin;
mod plateforme;
mod real;
mod saves;

use discord_rich_presence::{activity, DiscordIpc, DiscordIpcClient};
use serde::{Deserialize, Serialize};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::Mutex;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};
use tauri::menu::{Menu, MenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Emitter, Manager};
use tauri_plugin_dialog::DialogExt;

/// Le programme du jeu dans la copie du joueur.
const GAME_EXE: &str = "game_scarlett_master.exe";
/// Le programme de Suspect Native, et le nom du programme du jeu qu'il fabrique dans `native\`.
const STARTER: &str = engine::STARTER;
/// Identifiant de l'application Discord de Mirage. Vide : pas de statut Discord.
const DISCORD_APP_ID: &str = "";

static RUNNING: AtomicBool = AtomicBool::new(false);
/// Le jeu est à l'écran (`RUNNING` compte aussi la préparation).
static IN_GAME: AtomicBool = AtomicBool::new(false);
/// Le multijoueur est ouvert, pour les comptes de la whitelist (`mp_access`) ; `false` le ferme à tous, avec (`MP_OPEN` dans ui/app.js).
const MP_OPEN: bool = true;
static ENGINE: Mutex<()> = Mutex::new(());

#[derive(Serialize, Deserialize, Clone, Default)]
struct Config {
    #[serde(default)]
    game_dir: String,
    /// Le dossier `native` de Suspect, celui qui contient `suspect-native.exe`.
    #[serde(default)]
    native_dir: String,
    #[serde(default)]
    lang: String,
    /// Le profil de console du jeu : `series-x`, `series-s` ; vide : celui du menu du jeu.
    #[serde(default)]
    console: String,
    /// Avec quoi on joue : `auto` (clavier, souris et manette, par défaut), `keys` (clavier et souris) ou `pad` (manette).
    #[serde(default)]
    input: String,
    /// Les overlays du moteur en jeu (`show`, `size`, `corner`, `color`, `opacity`) ; ce qui manque est le choix de Mirage.
    #[serde(default)]
    overlay: std::collections::BTreeMap<String, String>,
    /// Les essais de vitesse du moteur que le joueur a allumés (voir `TUNE`).
    #[serde(default)]
    tune: std::collections::BTreeMap<String, String>,
    #[serde(default)]
    last_session_secs: u64,
    /// Le compte Discord du joueur : le jeton de session donné par le panel, son nom et son image.
    #[serde(default)]
    account_token: String,
    #[serde(default)]
    account_name: String,
    #[serde(default)]
    account_avatar: String,
    /// La partie dont les sauvegardes sont en place dans le jeu.
    #[serde(default)]
    active_party: String,
    /// Un identifiant au hasard de cette installation, pour ses journaux. Ce n'est pas le joueur.
    #[serde(default)]
    install_id: String,
    /// Faux : les journaux restent sur ce PC.
    #[serde(default)]
    keep_logs_here: bool,
    /// Le nom du joueur en multijoueur.
    #[serde(default)]
    mp_name: String,
    /// Le rendu réaliste (KZIOX Real, donné par le joueur) est posé avant une partie solo.
    #[serde(default)]
    real: bool,
}

fn config_path() -> PathBuf {
    dirs::data_local_dir().unwrap_or_else(|| PathBuf::from(".")).join("Mirage").join("config.json")
}

fn load_config() -> Config {
    fs::read_to_string(config_path()).ok().and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
}

fn save_config(cfg: &Config) -> Result<(), String> {
    let path = config_path();
    if let Some(dir) = path.parent() {
        fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    }
    fs::write(path, serde_json::to_string_pretty(cfg).map_err(|e| e.to_string())?).map_err(|e| e.to_string())
}

fn suspect_dir() -> PathBuf {
    dirs::data_local_dir().unwrap_or_default().join("Suspect").join("native")
}

/// Le dossier de Native : celui choisi ; sinon celui d'une installation de Suspect sur ce PC, pour reprendre
/// ce qu'elle a déjà préparé (jeu préparé, pipelines, sauvegardes, réglages) ; sinon celui de Mirage.
fn native_dir(cfg: &Config) -> PathBuf {
    if !cfg.native_dir.is_empty() {
        return PathBuf::from(&cfg.native_dir);
    }
    let suspect = suspect_dir();
    if suspect.join(STARTER).is_file() || suspect.join("home").is_dir() {
        return suspect;
    }
    config_path().with_file_name("native")
}

/// Le dossier de Suspect, s'il y en a un et que le joueur n'a pas choisi le sien, passe chez Mirage (`adopt.rs`).
fn adopt_suspect() {
    let cfg = load_config();
    let (from, to) = (suspect_dir(), config_path().with_file_name("native"));
    if !cfg.native_dir.is_empty() || !from.is_dir() {
        return;
    }
    if engine_busy(&from) || engine_busy(&to) {
        journal::log("info", "reprise de Suspect: le jeu tourne, ce sera pour la prochaine ouverture");
        return;
    }
    match adopt::adopt(&from, &to) {
        Ok(true) => journal::log("info", "reprise de Suspect: dossier déplacé chez Mirage"),
        Ok(false) => {}
        Err(e) if e == "both" => journal::log("warn", "reprise de Suspect: Mirage a déjà son propre dossier, rien n'est déplacé"),
        Err(e) => journal::log("error", &format!("reprise de Suspect: déplacement impossible ({e}), le dossier de Suspect sert sur place")),
    }
}

fn places(cfg: &Config) -> saves::Places {
    saves::Places { live: native_dir(cfg).join("home").join("data").join(saves::TITLE).join("saves"), library: config_path().with_file_name("parties") }
}

fn game_ok(cfg: &Config) -> bool {
    let dir = Path::new(&cfg.game_dir);
    dir.is_absolute() && dir.join(GAME_EXE).is_file()
}

#[derive(Serialize)]
struct Status {
    version: &'static str,
    game_dir: String,
    game_ok: bool,
    native_dir: String,
    engine_ok: bool,
    lang: String,
    last_session_secs: u64,
    running: bool,
    discord: bool,
    send_logs: bool,
    /// Sous Linux : les réglages et les touches que son moteur connaît. L'interface cache les autres.
    linux: Option<pengvin::Known>,
    /// Ce qui manque au PC pour jouer (une clé de message), dit avant de lancer.
    missing: Option<&'static str>,
}

/// Ce que Mirage utilise et que le nettoyage ne touche jamais : son dossier, celui du moteur, celui du jeu.
fn clean_kept() -> Vec<PathBuf> {
    let cfg = load_config();
    let mut kept = vec![config_path().parent().map(Path::to_path_buf).unwrap_or_default(), native_dir(&cfg)];
    if !cfg.game_dir.is_empty() {
        kept.push(PathBuf::from(&cfg.game_dir));
    }
    // (Le PengVIn du joueur, quand Mirage joue avec faute d'avoir le sien.)
    if let Some(engine) = linux_engine(&native_dir(&cfg)).filter(|_| plateforme::LINUX) {
        kept.push(engine);
    }
    kept
}

#[tauri::command(async)]
fn clean_scan() -> Vec<clean::Found> {
    clean::scan(&clean_kept())
}

#[derive(Serialize)]
struct Cleaned {
    freed: u64,
    failed: Vec<String>,
}

/// Supprime pour de bon les anciens dossiers cochés et confirmés par le joueur.
#[tauri::command(async)]
fn clean_delete(ids: Vec<String>) -> Result<Cleaned, String> {
    if RUNNING.load(Ordering::SeqCst) {
        return Err("busy".into());
    }
    let (freed, failed) = clean::delete(&ids, &clean_kept());
    journal::log("info", &format!("nettoyage: {} dossier(s) demandé(s), {} Mo libérés, {} échec(s)", ids.len(), freed / 1_048_576, failed.len()));
    Ok(Cleaned { freed, failed })
}

/// La connexion Discord est en panne du côté du panel : le joueur peut jouer sans compte jusqu'à la fermeture de Mirage.
static LOGIN_DOWN: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

/// Le multijoueur demande un compte ; le solo non.
fn may_play() -> bool {
    !load_config().account_token.is_empty() || LOGIN_DOWN.load(Ordering::SeqCst)
}

#[derive(Serialize)]
struct Account {
    signed: bool,
    name: String,
    avatar: String,
}

fn account_of(cfg: &Config) -> Account {
    Account { signed: !cfg.account_token.is_empty(), name: cfg.account_name.clone(), avatar: cfg.account_avatar.clone() }
}

/// Le compte connecté. Le panel est demandé : s'il ne connaît plus la session, elle est oubliée ; sans réseau, elle reste.
#[tauri::command(async)]
fn account_get() -> Account {
    let mut cfg = load_config();
    if cfg.account_token.is_empty() {
        return account_of(&cfg);
    }
    match account::me(&cfg.account_token) {
        Ok(Some(user)) => {
            if user.name != cfg.account_name || user.avatar != cfg.account_avatar {
                (cfg.account_name, cfg.account_avatar) = (user.name, user.avatar);
                let _ = save_config(&cfg);
            }
        }
        Ok(None) => {
            journal::log("info", "compte: session refusée par le panel, oubliée");
            (cfg.account_token, cfg.account_name, cfg.account_avatar) = Default::default();
            let _ = save_config(&cfg);
        }
        Err(_) => {}
    }
    account_of(&cfg)
}

/// Ouvre la connexion Discord dans le navigateur et attend que le panel la confirme (cinq minutes au plus).
#[tauri::command(async)]
fn account_login() -> Result<Account, String> {
    let (code, url) = account::start();
    plateforme::open_url(&url).map_err(|e| format!("login_browser: {e}"))?;
    journal::log("info", "compte: connexion Discord ouverte dans le navigateur");
    for _ in 0..150 {
        std::thread::sleep(Duration::from_secs(2));
        match account::poll(&code) {
            Ok(account::Poll::Waiting) | Err(_) => {}
            Ok(account::Poll::Refused(why)) => {
                journal::log("warn", &format!("compte: connexion refusée ({why})"));
                if why == "discord" {
                    // (Le panel n'a pas pu parler à Discord : ce n'est pas la faute du joueur, il n'est pas bloqué.)
                    LOGIN_DOWN.store(true, Ordering::SeqCst);
                    return Err("login_down".into());
                }
                return Err(if why == "banni" { "login_banned".into() } else { "login_refused".into() });
            }
            Ok(account::Poll::Done(token, user)) => {
                let mut cfg = load_config();
                (cfg.account_token, cfg.account_name, cfg.account_avatar) = (token, user.name, user.avatar);
                save_config(&cfg)?;
                journal::log("info", "compte: connecté");
                return Ok(account_of(&cfg));
            }
        }
    }
    Err("login_timeout".into())
}

#[tauri::command(async)]
fn account_logout() -> Result<(), String> {
    let mut cfg = load_config();
    if !cfg.account_token.is_empty() {
        account::logout(&cfg.account_token);
    }
    (cfg.account_token, cfg.account_name, cfg.account_avatar) = Default::default();
    journal::log("info", "compte: déconnecté");
    save_config(&cfg)
}

#[tauri::command]
fn status() -> Status {
    let cfg = load_config();
    let native = native_dir(&cfg);
    Status {
        version: env!("CARGO_PKG_VERSION"),
        game_ok: game_ok(&cfg),
        game_dir: cfg.game_dir.clone(),
        engine_ok: bundled_engine().is_some() || (plateforme::LINUX && linux_engine(&native).is_some()),
        native_dir: native.display().to_string(),
        lang: cfg.lang.clone(),
        last_session_secs: cfg.last_session_secs,
        running: RUNNING.load(Ordering::SeqCst),
        discord: !DISCORD_APP_ID.is_empty(),
        send_logs: !cfg.keep_logs_here,
        linux: plateforme::LINUX.then(pengvin::known),
        missing: plateforme::missing(),
    }
}

#[tauri::command]
fn set_lang(lang: String) -> Result<(), String> {
    let mut cfg = load_config();
    cfg.lang = if ["en", "de", "es", "it", "pl", "pt-BR", "ru", "tr", "cs", "zh-CN", "zh-TW"].contains(&lang.as_str()) { lang } else { "fr".into() };
    save_config(&cfg)
}

fn settings_file(cfg: &Config) -> PathBuf {
    places(cfg).live.with_file_name("settings.ini")
}

/// Les réglages du moteur que le fichier du joueur fixe ; une option absente est celle du moteur.
#[tauri::command]
fn options_get() -> std::collections::BTreeMap<String, String> {
    options::read(&settings_file(&load_config()))
}

/// Change un réglage du moteur, jeu fermé (le moteur écrit lui-même ce fichier pendant qu'il tourne).
#[tauri::command]
fn options_set(key: String, value: String) -> Result<(), String> {
    if RUNNING.load(Ordering::SeqCst) {
        return Err("running".into());
    }
    journal::log("info", &format!("réglage: {key} = {value}"));
    options::set(&settings_file(&load_config()), &key, &value)
}

/// Plusieurs réglages d'un coup (un préréglage) : tous écrits, ou aucun.
#[tauri::command]
fn options_set_all(values: std::collections::BTreeMap<String, String>) -> Result<(), String> {
    if RUNNING.load(Ordering::SeqCst) {
        return Err("running".into());
    }
    let values: Vec<_> = values.into_iter().collect();
    journal::log("info", &format!("préréglage: {}", values.iter().map(|(k, v)| format!("{k} = {v}")).collect::<Vec<_>>().join(", ")));
    options::set_all(&settings_file(&load_config()), &values, "picture")
}

#[derive(Serialize)]
struct LaunchChoices {
    console: String,
    input: String,
}

fn input_of(cfg: &Config) -> &str {
    match cfg.input.as_str() {
        "pad" => "pad",
        "keys" => "keys",
        // Jamais choisi : les deux, sinon une manette branchée ne répond pas (signalé sur la 1.0.2).
        _ => "auto",
    }
}

#[tauri::command]
fn launch_get() -> LaunchChoices {
    let cfg = load_config();
    LaunchChoices { input: input_of(&cfg).to_string(), console: cfg.console }
}

#[tauri::command]
fn launch_set(key: String, value: String) -> Result<(), String> {
    let mut cfg = load_config();
    match (key.as_str(), value.as_str()) {
        ("console", "" | "series-x" | "series-s") => cfg.console = value,
        ("input", "keys" | "pad" | "auto") => cfg.input = value,
        _ => return Err("bad_value".into()),
    }
    save_config(&cfg)
}

/// Les overlays en jeu : le nom du choix, la variable du moteur, ses valeurs, et celle de Mirage si rien n'est choisi.
const OVERLAY: [(&str, &str, &[&str], &str); 5] = [
    ("show", "SUSPECT_NATIVE_PERF_OVERLAY", &["off", "small", "medium"], "small"),
    ("size", "SUSPECT_NATIVE_PANEL_SCALE", &["50", "60", "75", "90", "100", "125", "150"], "75"),
    ("corner", "SUSPECT_NATIVE_PANEL_CORNER", &["top-left", "top-right", "bottom-left", "bottom-right"], "top-left"),
    ("color", "SUSPECT_NATIVE_PANEL_COLOR", &["violet", "midnight", "plum", "black", "graphite", "navy", "petrol", "forest", "wine", "brown"], "violet"),
    ("opacity", "SUSPECT_NATIVE_PANEL_OPACITY", &["0", "25", "50", "75", "100"], "50"),
];

fn overlay_of(cfg: &Config) -> std::collections::BTreeMap<String, String> {
    OVERLAY.iter().map(|(key, _, values, usual)| (key.to_string(), cfg.overlay.get(*key).filter(|v| values.contains(&v.as_str())).cloned().unwrap_or_else(|| usual.to_string()))).collect()
}

/// Les essais de vitesse du moteur : le nom du choix, la variable du moteur, ses valeurs. Rien de choisi : la variable n'est pas posée.
/// La simulation rapide est allumée dans le moteur : le seul choix est de la couper.
const TUNE: &[(&str, &str, &[&str])] = &[
    ("fast_simulation", "SUSPECT_NATIVE_FAST_SIMULATION", &["0"]),
    ("record_side", "SUSPECT_NATIVE_RECORD_SIDE", &["1"]),
    // Les lignes du menu du moteur que `settings.ini` n'a pas (ui/options.js, `tune`).
    ("aniso", "SUSPECT_NATIVE_ANISO", &["8", "4", "2", "0"]),
    ("tearing", "SUSPECT_NATIVE_NO_TEARING", &["0"]),
    ("card_budget", "SUSPECT_NATIVE_CARD_BUDGET_MB", &["4096", "6144", "8192", "10240", "12288", "16384", "20480"]),
    ("rrb", "SUSPECT_NATIVE_RRB", &["1"]),
    ("stream_budget", "SUSPECT_NATIVE_STREAM_BUDGET_MB", &["2000", "2200", "2500", "3000", "4000", "5000", "6000"]),
    ("ram_trim", "SUSPECT_NATIVE_RAM_TRIM", &["soft", "whole", "off"]),
    ("pipeline_release", "SUSPECT_NATIVE_PIPELINE_RELEASE", &["0"]),
    ("audio_heap_lock", "SUSPECT_NATIVE_AUDIO_HEAP_LOCK", &["1"]),
    ("water_filter", "SUSPECT_NATIVE_WATER_FILTER", &["1"]),
    ("fog_filter", "SUSPECT_NATIVE_FOG_FILTER", &["1"]),
    ("adapter", "SUSPECT_NATIVE_ADAPTER", &["#1", "#2", "#3", "#4"]),
];

fn tune_env(cmd: &mut Command, cfg: &Config) {
    for (key, variable, values) in TUNE {
        if let Some(v) = cfg.tune.get(*key).filter(|v| values.contains(&v.as_str())) {
            // (Celle-ci dit l'inverse de la ligne du menu.)
            cmd.env(variable, if *key == "tearing" { "1" } else { v.as_str() });
            journal::log("info", &format!("essai moteur: {variable}={v}"));
        }
    }
}

/// Le PC du joueur, pour le choix automatique des réglages.
#[tauri::command(async)]
fn bug_send(said: String, kind: String) -> Result<u64, String> {
    std::thread::spawn(move || bug::send(&said, &kind)).join().unwrap_or_else(|_| Err("bug_net".into()))
}

#[tauri::command]
fn hardware() -> hardware::Hardware {
    hardware::read()
}

#[tauri::command]
fn tune_get() -> std::collections::BTreeMap<String, String> {
    load_config().tune
}

#[tauri::command]
fn tune_set(key: String, value: String) -> Result<(), String> {
    let mut cfg = load_config();
    if value == "default" && TUNE.iter().any(|(k, _, _)| *k == key) {
        cfg.tune.remove(&key);
    } else if TUNE.iter().any(|(k, _, values)| *k == key && values.contains(&value.as_str())) {
        cfg.tune.insert(key, value);
    } else {
        return Err("bad_value".into());
    }
    save_config(&cfg)
}

#[tauri::command]
fn overlay_get() -> std::collections::BTreeMap<String, String> {
    overlay_of(&load_config())
}

#[tauri::command]
fn overlay_set(key: String, value: String) -> Result<(), String> {
    if !OVERLAY.iter().any(|(k, _, values, _)| *k == key && values.contains(&value.as_str())) {
        return Err("bad_value".into());
    }
    let mut cfg = load_config();
    cfg.overlay.insert(key, value);
    save_config(&cfg)
}

/// Le fichier des touches du moteur, donné tel quel au lancement (`SUSPECT_NATIVE_CONTROLS_INI`).
fn controls_file(cfg: &Config) -> PathBuf {
    native_dir(cfg).join("home").join("controls.ini")
}

#[tauri::command]
fn keys_get() -> std::collections::BTreeMap<String, String> {
    options::read(&controls_file(&load_config()))
}

/// Écrit les touches, jeu fermé.
#[tauri::command]
fn keys_set(values: std::collections::BTreeMap<String, String>) -> Result<(), String> {
    if RUNNING.load(Ordering::SeqCst) {
        return Err("running".into());
    }
    journal::log("info", &format!("touches: {} lignes écrites", values.len()));
    let values: Vec<(String, String)> = values.into_iter().collect();
    options::set_all(&controls_file(&load_config()), &values, "")
}

/// Le moteur Mirage, livré avec le launcher : Suspect Native avec les changements de Mirage (`moteur/mirage.py`), ou
/// PengVIn avec les siens sous Linux (`moteur/pengvin.py`).
const MIRAGE_STARTER: &str = plateforme::ENGINE_FILE;

fn bundled_engine() -> Option<PathBuf> {
    let file = std::env::current_exe().ok()?.parent()?.join("moteur").join(MIRAGE_STARTER);
    file.is_file().then_some(file)
}

fn sha256_of(path: &Path) -> Option<String> {
    use sha2::{Digest, Sha256};
    let mut file = fs::File::open(path).ok()?;
    let mut hash = Sha256::new();
    std::io::copy(&mut file, &mut hash).ok()?;
    Some(hex::encode(hash.finalize()))
}

#[tauri::command]
fn set_send_logs(on: bool) -> Result<(), String> {
    let mut cfg = load_config();
    cfg.keep_logs_here = !on;
    save_config(&cfg)
}

/// Les images d'accueil du panel de Mirage, pour illustrer les parties.
#[tauri::command(async)]
fn home_images() -> Vec<String> {
    std::thread::spawn(journal::home_images).join().unwrap_or_default()
}

/// Fait choisir le dossier du jeu.
#[tauri::command]
async fn pick_folder(app: AppHandle) -> Result<bool, String> {
    let Some(picked) = app.dialog().file().blocking_pick_folder() else { return Ok(false) };
    let picked = picked.into_path().map_err(|e| e.to_string())?;
    let mut cfg = load_config();
    // Le dossier choisi, ou un dossier juste dedans, doit contenir le programme du jeu.
    let found = if picked.join(GAME_EXE).is_file() {
        Some(picked.clone())
    } else {
        fs::read_dir(&picked).ok().and_then(|entries| entries.flatten().map(|e| e.path()).find(|p| p.join(GAME_EXE).is_file()))
    };
    cfg.game_dir = found.ok_or("no_game")?.display().to_string();
    save_config(&cfg)?;
    Ok(true)
}

fn show_window(app: &AppHandle) {
    if let Some(w) = app.get_webview_window("main") {
        let _ = w.show();
        let _ = w.unminimize();
        // Windows ne laisse pas toujours une fenêtre passer devant : un instant au-dessus de tout, puis normale.
        let _ = w.set_always_on_top(true);
        let _ = w.set_focus();
        let _ = w.set_always_on_top(false);
    }
}

/// Range la fenêtre pendant le jeu : près de l'horloge sous Windows ; réduite sous Linux, où cette place n'existe pas partout.
fn put_away(w: &tauri::WebviewWindow) {
    let _ = if plateforme::LINUX { w.minimize() } else { w.hide() };
}

#[tauri::command]
fn window_action(app: AppHandle, action: String) {
    let Some(w) = app.get_webview_window("main") else { return };
    match action.as_str() {
        "minimize" => {
            let _ = w.minimize();
        }
        // Pendant le jeu, fermer la fenêtre la range dans la zone de notification.
        "close" if RUNNING.load(Ordering::SeqCst) => put_away(&w),
        "close" => app.exit(0),
        _ => {}
    }
}

/// Les programmes du jeu en cours : ceux qui tournent depuis `native\native\suspect-native.exe`,
/// sans les aides de Native (préparation avant le jeu, compilation après).
fn game_running(program: &Path) -> bool {
    let wanted = program.display().to_string().to_lowercase();
    processes().iter().any(|(path, cmd)| *path == wanted && !cmd.contains("native-later") && !cmd.contains("native-prepare"))
}

/// Un programme de Native tourne depuis ce dossier (le jeu, ou une aide qui compile après le jeu).
fn engine_busy(dir: &Path) -> bool {
    let root = dir.display().to_string().to_lowercase();
    processes().iter().any(|(path, _)| path.starts_with(&root))
}

/// Les programmes du moteur en cours : leur chemin en minuscules et leur ligne de commande.
fn processes() -> Vec<(String, String)> {
    if plateforme::LINUX {
        // (« pengvin » : celui que le joueur a installé lui-même, si Mirage n'a pas le sien.)
        return [plateforme::ENGINE_FILE, "pengvin"].into_iter().flat_map(plateforme::processes).collect();
    }
    plateforme::processes(STARTER)
}

/// Les numéros des programmes lancés depuis ce fichier (Linux).
fn processes_ids(path: &str) -> Vec<String> {
    let Ok(entries) = fs::read_dir("/proc") else { return Vec::new() };
    entries
        .flatten()
        .filter(|e| fs::read_link(e.path().join("exe")).is_ok_and(|p| p.to_string_lossy().to_lowercase() == path))
        .map(|e| e.file_name().to_string_lossy().into_owned())
        .collect()
}

/// Le programme qui tourne tant que le jeu est ouvert : celui que Native prépare, ou PengVIn lui-même.
fn game_program(root: &Path) -> PathBuf {
    if !plateforme::LINUX {
        return root.join("native").join(STARTER);
    }
    linux_engine(root).map(|p| fs::canonicalize(&p).unwrap_or(p)).unwrap_or_else(|| root.join(plateforme::ENGINE_FILE))
}

/// Le moteur de Linux : celui de Mirage, ou à défaut le PengVIn déjà installé sur ce PC.
fn linux_engine(root: &Path) -> Option<PathBuf> {
    let ours = root.join(plateforme::ENGINE_FILE);
    if bundled_engine().is_some() || ours.is_file() {
        return Some(ours);
    }
    pengvin::installed(&dirs::data_dir()?, &dirs::home_dir()?)
}

#[derive(Serialize, Clone, Default)]
struct EngineEvent {
    /// `ready` ou `failed`.
    phase: &'static str,
}

/// Met le moteur Mirage dans son dossier, où il retrouve le jeu déjà préparé, et rend son chemin.
fn ensure_engine(app: &AppHandle) -> Result<PathBuf, String> {
    let _one = ENGINE.lock().unwrap_or_else(|e| e.into_inner());
    let done = place_engine(&native_dir(&load_config()));
    if let Err(error) = &done {
        journal::log("error", &format!("moteur Mirage: {error}"));
    }
    let _ = app.emit("engine", EngineEvent { phase: if done.is_ok() { "ready" } else { "failed" } });
    done
}

fn place_engine(root: &Path) -> Result<PathBuf, String> {
    let to = root.join(MIRAGE_STARTER);
    let Some(from) = bundled_engine() else {
        return linux_engine(root).filter(|_| plateforme::LINUX).ok_or_else(|| "absent du launcher".into());
    };
    let wanted = sha256_of(&from).ok_or("illisible")?;
    if sha256_of(&to).as_ref() != Some(&wanted) {
        fs::create_dir_all(root).map_err(|e| e.to_string())?;
        let part = root.join(format!("{MIRAGE_STARTER}.part"));
        if let Err(e) = fs::copy(&from, &part).and_then(|_| plateforme::make_runnable(&part)).and_then(|_| fs::rename(&part, &to)) {
            let _ = fs::remove_file(&part);
            return Err(format!("copie impossible ({e})"));
        }
        journal::log("info", "moteur Mirage: mis en place");
    }
    Ok(to)
}

/// Prépare le moteur en arrière-plan ; l'interface suit par l'événement `engine`.
#[tauri::command]
fn engine_update(app: AppHandle) {
    std::thread::spawn(move || {
        let _ = ensure_engine(&app);
    });
}

#[derive(Serialize)]
struct SavesView {
    parties: Vec<saves::Party>,
    running: bool,
}

/// La partie en place, faite au besoin et notée.
fn active_party(cfg: &mut Config, p: &saves::Places) -> Result<String, String> {
    let id = saves::active(p, &cfg.active_party, engine::now())?;
    if id != cfg.active_party {
        cfg.active_party = id.clone();
        save_config(cfg)?;
    }
    Ok(id)
}

#[tauri::command]
fn saves_list() -> Result<SavesView, String> {
    let mut cfg = load_config();
    let p = places(&cfg);
    let active = active_party(&mut cfg, &p)?;
    Ok(SavesView { parties: saves::list(&p, &active), running: RUNNING.load(Ordering::SeqCst) })
}

/// Un changement des parties, jeu fermé : `use`, `new`, `rename` ou `duplicate`.
#[tauri::command]
fn saves_change(what: String, id: String, name: String) -> Result<(), String> {
    let mut cfg = load_config();
    let p = places(&cfg);
    if RUNNING.load(Ordering::SeqCst) || game_running(&game_program(&native_dir(&cfg))) {
        return Err("running".into());
    }
    let active = active_party(&mut cfg, &p)?;
    let now = engine::now();
    let next = match what.as_str() {
        "use" => saves::activate(&p, &active, &id).map(|()| id)?,
        "new" => saves::create(&p, &active, &name, now)?,
        "rename" => return saves::rename(&p, &id, &name),
        "duplicate" => return saves::duplicate(&p, &active, &id, now).map(drop),
        "delete" => {
            journal::log("info", "sauvegardes: delete");
            return saves::delete(&p, &active, &id);
        }
        _ => return Err("unknown".into()),
    };
    journal::log("info", &format!("sauvegardes: {what}"));
    cfg.active_party = next;
    save_config(&cfg)
}

/// Les sauvegardes d'ailleurs montrées au joueur : l'interface n'en rend que le numéro, jamais un chemin.
static ELSEWHERE: Mutex<Vec<saves::Source>> = Mutex::new(Vec::new());

#[derive(Serialize)]
struct SaveFound {
    name: String,
    path: String,
    slots: usize,
    last: u64,
}

fn show_found(found: Vec<saves::Source>) -> Vec<SaveFound> {
    let shown = found.iter().map(|s| SaveFound { name: s.name.clone(), path: s.dir.display().to_string(), slots: s.slots, last: s.last }).collect();
    *ELSEWHERE.lock().unwrap_or_else(|e| e.into_inner()) = found;
    shown
}

/// Les dossiers de Mirage : leurs sauvegardes sont déjà dans la liste des parties.
fn saves_kept() -> Vec<PathBuf> {
    vec![config_path().parent().map(Path::to_path_buf).unwrap_or_default(), native_dir(&load_config())].into_iter().filter(|p| !p.as_os_str().is_empty()).collect()
}

/// Cherche les sauvegardes des autres launchers à leur place habituelle.
#[tauri::command(async)]
fn saves_find() -> Vec<SaveFound> {
    let roots: Vec<PathBuf> = [dirs::config_dir(), dirs::data_local_dir()].into_iter().flatten().collect();
    let found = saves::elsewhere(&roots, &saves_kept());
    journal::log("info", &format!("sauvegardes d'ailleurs: {} trouvée(s)", found.len()));
    show_found(found)
}

/// Fait choisir un dossier et y cherche des sauvegardes. Rien si le joueur annule.
#[tauri::command]
async fn saves_pick(app: AppHandle) -> Result<Option<Vec<SaveFound>>, String> {
    let Some(picked) = app.dialog().file().blocking_pick_folder() else { return Ok(None) };
    let picked = picked.into_path().map_err(|e| e.to_string())?;
    Ok(Some(show_found(saves::chosen(&picked, &saves_kept())?)))
}

/// Copie la sauvegarde numéro `n` dans une partie neuve. Celle en place ne change pas.
#[tauri::command(async)]
fn saves_import(n: usize) -> Result<String, String> {
    let from = ELSEWHERE.lock().unwrap_or_else(|e| e.into_inner()).get(n).cloned().ok_or("no_save")?;
    let mut cfg = load_config();
    let p = places(&cfg);
    // (La partie en place doit déjà avoir la sienne : sinon l'importée serait prise pour elle.)
    active_party(&mut cfg, &p)?;
    let done = saves::import(&p, &from, engine::now());
    journal::log(if done.is_ok() { "info" } else { "error" }, &format!("sauvegarde importée de {}: {}", from.name, done.as_ref().map_or_else(|e| e.as_str(), |_| "oui")));
    done
}

fn discord_start() -> Option<DiscordIpcClient> {
    if DISCORD_APP_ID.is_empty() {
        return None;
    }
    let mut client = DiscordIpcClient::new(DISCORD_APP_ID).ok()?;
    client.connect().ok()?;
    let since = SystemTime::now().duration_since(UNIX_EPOCH).ok()?.as_secs() as i64;
    let playing = activity::Activity::new().details("Joue à GTA VI").state("depuis Mirage").timestamps(activity::Timestamps::new().start(since));
    client.set_activity(playing).ok()?;
    Some(client)
}

#[derive(Serialize, Clone, PartialEq, Default)]
struct Launch {
    /// `programs` : Native prépare le jeu ; `pipelines` : il compile ; `playing` : le jeu est ouvert.
    stage: &'static str,
    part: u64,
    parts: u64,
    percent: f64,
    /// Ce qui est fait et ce qu'il y a à faire dans l'étape (des pipelines, pendant la compilation).
    done: u64,
    total: u64,
}

/// Où en est Native, d'après sa dernière ligne `step <partie> <parties> <étape> <fait> <total>`.
fn step_of(log: &str) -> Option<Launch> {
    let line = log.lines().rev().find(|l| l.trim().starts_with("step "))?;
    let words: Vec<&str> = line.trim().strip_prefix("step ")?.split(' ').collect();
    let number = |at: usize| words.get(at)?.parse::<u64>().ok();
    let (part, parts, done, total) = (number(0)?, number(1)?, number(3)?, number(4)?);
    let stage = match *words.get(2)? {
        "native.step.programs" => "programs",
        "preload.step.build" => "pipelines",
        _ => return None,
    };
    Some(Launch { stage, part, parts, percent: if total > 0 { done.min(total) as f64 * 100.0 / total as f64 } else { 0.0 }, done: done.min(total), total })
}

#[derive(Serialize, Clone)]
struct Ended {
    secs: u64,
    /// Faux si le jeu ne s'est jamais ouvert.
    played: bool,
    /// Pourquoi, quand le moteur l'a dit : une clé de message, et ses mots à lui.
    why: Option<&'static str>,
    said: String,
}

/// Un dossier de mods à côté du moteur : « mods » pour le solo, « mods-en-ligne » pour le multijoueur.
fn mods_dir(root: &Path, name: &str) -> PathBuf {
    root.parent().map(|p| p.join(name)).unwrap_or_else(|| root.join(name))
}

/// Le multijoueur posait VI:MP dans les mods du solo, où il se chargeait ensuite : ses fichiers vont dans le dossier du
/// multijoueur. Rien n'est supprimé, et les mods du joueur restent ; ViceHook aussi, s'il sert à un autre mod.
fn online_mods_out(solo: &Path, online: &Path) {
    let names = |dir: &Path| -> Vec<String> { fs::read_dir(dir).into_iter().flatten().flatten().filter(|e| e.path().is_file()).map(|e| e.file_name().to_string_lossy().into_owned()).collect() };
    let of_vimp = |name: &str| {
        let name = name.to_ascii_lowercase();
        ["vimp.", "vimp-", "vimp_"].iter().any(|p| name.starts_with(p))
    };
    let there = names(solo);
    if !there.iter().any(|name| of_vimp(name)) {
        return;
    }
    let others = there.iter().any(|name| {
        let low = name.to_ascii_lowercase();
        !of_vimp(name) && low != "vicehook.dll" && (low.ends_with(".asi") || low.ends_with(".dll"))
    });
    if let Err(e) = fs::create_dir_all(online) {
        return journal::log("error", &format!("mods: dossier du multijoueur: {e}"));
    }
    for name in &there {
        let hook = ["vicehook.dll", "vicehook.log", "viceconsole.log"].contains(&name.to_ascii_lowercase().as_str());
        if of_vimp(name) || (hook && !others) {
            match fs::rename(solo.join(name), online.join(name)) {
                Ok(()) => journal::log("info", &format!("mods: {name} rangé avec le multijoueur")),
                Err(e) => journal::log("error", &format!("mods: {name} reste dans le solo: {e}")),
            }
        }
    }
}

/// Note la partie solo qui vient de finir.
fn session_done(secs: u64) {
    let mut cfg = load_config();
    cfg.last_session_secs = secs;
    let _ = save_config(&cfg);
    let p = places(&cfg);
    if let Ok(id) = active_party(&mut cfg, &p) {
        saves::after_session(&p, &id, secs, engine::now());
    }
}

/// Les derniers octets d'un journal, sans tout relire à chaque seconde. Commence à une ligne entière.
fn tail(path: &Path, most: u64) -> String {
    use std::io::{Read, Seek, SeekFrom};
    let read = || -> std::io::Result<Vec<u8>> {
        let mut file = fs::File::open(path)?;
        let skip = file.metadata()?.len().saturating_sub(most);
        file.seek(SeekFrom::Start(skip))?;
        let mut bytes = Vec::new();
        file.read_to_end(&mut bytes)?;
        if skip > 0 {
            bytes.drain(..bytes.iter().position(|b| *b == b'\n').map_or(bytes.len(), |n| n + 1));
        }
        Ok(bytes)
    };
    String::from_utf8_lossy(&read().unwrap_or_default()).into_owned()
}

/// « Jouer maintenant » sous Linux : la compilation est arrêtée proprement, puis le jeu ouvert sans l'attendre.
static NOW: AtomicBool = AtomicBool::new(false);

/// Lance le jeu avec PengVIn. Mirage lui donne ses réglages, suit ce qu'il raconte et montre lui-même la préparation.
fn play_linux(app: AppHandle, cfg: &Config, root: &Path, engine: PathBuf) -> Result<(), String> {
    let at = pengvin::Places::new(root);
    let mods = mods_dir(root, "mods");
    let failed = |e: std::io::Error| format!("start_failed: {e}");
    fs::create_dir_all(&mods).map_err(failed)?;
    let (settings, keys, overlay) = (options::read(&settings_file(cfg)), options::read(&controls_file(cfg)), overlay_of(cfg));
    let choices = pengvin::Choices { settings: &settings, tune: &cfg.tune, overlay: &overlay, keys: &keys, console: &cfg.console, input: input_of(cfg), mods: &mods };
    pengvin::write(&at, &choices).map_err(failed)?;
    let (said, errors) = (config_path().with_file_name("lancement.log"), config_path().with_file_name("lancement-erreurs.log"));
    let game = PathBuf::from(&cfg.game_dir);
    let start = {
        let (said, root) = (said.clone(), root.to_path_buf());
        move |now: bool| -> std::io::Result<std::process::Child> {
            // Ce que PengVIn raconte (une ligne JSON par étape) et ses messages vont dans deux fichiers.
            let mut cmd = pengvin::command(&engine, &at, &game, now);
            cmd.env("VISE_GAME_DIR", &game);
            cmd.current_dir(&root).stdin(Stdio::null()).stdout(fs::File::create(&said)?).stderr(fs::File::create(&errors)?);
            plateforme::hide(&mut cmd).spawn()
        }
    };
    NOW.store(false, Ordering::SeqCst);
    let mut child = start(false).map_err(failed)?;
    journal::log("info", &format!("jeu: lancement avec PengVIn, console {:?}, commandes {}", cfg.console, input_of(cfg)));
    std::thread::spawn(move || {
        let mut discord = discord_start();
        let (mut began, mut shown, mut open): (Option<Instant>, Launch, u32) = (None, Launch::default(), 0);
        let mut told = pengvin::Told::default();
        loop {
            std::thread::sleep(Duration::from_secs(1));
            let over = !matches!(child.try_wait(), Ok(None));
            if began.is_none() || over {
                told = pengvin::told(&tail(&said, 256 * 1024));
            }
            if over {
                // (Arrêté par « Jouer maintenant » : le revoilà, sans la compilation.)
                if NOW.swap(false, Ordering::SeqCst) && began.is_none() && told.stage != "playing" {
                    match start(true) {
                        Ok(again) => {
                            child = again;
                            continue;
                        }
                        Err(e) => journal::log("error", &format!("jeu: relance impossible: {e}")),
                    }
                }
                break;
            }
            if began.is_none() && told.stage == "playing" {
                // Le jeu s'ouvre : trois secondes pour que sa fenêtre arrive, puis Mirage se réduit.
                open += 1;
                if open >= 3 {
                    IN_GAME.store(true, Ordering::SeqCst);
                    let _ = app.emit("launch", Launch { stage: "playing", ..Launch::default() });
                    if let Some(w) = app.get_webview_window("main") {
                        put_away(&w);
                    }
                    journal::log("info", "jeu: ouvert");
                    began = Some(Instant::now());
                }
            } else if began.is_none() && !told.stage.is_empty() {
                let percent = if told.total > 0 { told.done as f64 * 100.0 / told.total as f64 } else { 0.0 };
                let step = Launch { stage: told.stage, part: 1, parts: 1, percent, done: told.done, total: told.total };
                if step != shown {
                    shown = step.clone();
                    let _ = app.emit("launch", step);
                }
            }
        }
        if let Some(client) = discord.as_mut() {
            let _ = client.close();
        }
        let secs = began.map_or(0, |t| t.elapsed().as_secs());
        let (why, words) = told.why.map_or((None, String::new()), |(why, words)| (Some(why), words));
        if why.is_some() || began.is_none() {
            journal::log("error", &format!("jeu: ouvert {}, {} {words}", began.is_some(), why.unwrap_or("sans explication")));
        } else {
            journal::log("info", &format!("jeu: fermé après {secs} s"));
        }
        if began.is_some() {
            session_done(secs);
        }
        RUNNING.store(false, Ordering::SeqCst);
        show_window(&app);
        let _ = app.emit("game-ended", Ended { secs, played: began.is_some(), why, said: words.chars().take(300).collect() });
    });
    Ok(())
}

// ---------------------------------------------------------------- rendu réaliste (KZIOX Real, `real.rs`)
static REAL_BUSY: Mutex<()> = Mutex::new(());

fn real_places() -> real::Places {
    real::Places::new(config_path().parent().unwrap_or(Path::new(".")))
}

fn real_target(root: &Path) -> real::Target {
    if plateforme::LINUX { real::Target::Pengvin(mods_dir(root, "mods")) } else { real::Target::Runner(root.join("native")) }
}

/// Avant une partie, seul ou en ligne : Real est posé s'il est allumé, retiré sinon.
fn real_ready(app: &AppHandle, cfg: &Config, root: &Path) -> Result<(), String> {
    let _one = REAL_BUSY.lock().unwrap_or_else(|e| e.into_inner());
    let p = real_places();
    let mods = mods_dir(root, "mods");
    if !cfg.real {
        if real::withdraw(&p)? && plateforme::LINUX {
            real::pengvin_vise(&mods, false)?;
        }
        return Ok(());
    }
    let say = |stage: &'static str, app: AppHandle| move |got: u64, all: u64| {
        let _ = app.emit("launch", Launch { stage, part: 1, parts: 1, percent: got as f64 * 100.0 / all.max(1) as f64, ..Launch::default() });
    };
    if plateforme::LINUX {
        real::pengvin_vise(&mods, true)?;
    } else {
        real::fetch_vise(&p, &say("real", app.clone()))?;
    }
    let files = real::apply(&p, &real_target(root), &say("real", app.clone()))?;
    journal::log("info", &format!("rendu réaliste: {files} fichiers en place"));
    Ok(())
}

#[derive(Serialize)]
struct RealView {
    on: bool,
    info: Option<real::Info>,
    vise: Option<String>,
}

#[tauri::command(async)]
fn real_get() -> RealView {
    let p = real_places();
    RealView { on: load_config().real, info: real::info(&p), vise: real::vise(&p) }
}

/// Fait choisir le fichier de Real (`file`) ou son dossier déjà ouvert (`folder`), puis le range. Rien si le joueur annule.
#[tauri::command]
async fn real_pick(app: AppHandle, folder: bool) -> Result<bool, String> {
    if RUNNING.load(Ordering::SeqCst) {
        return Err("running".into());
    }
    let dialog = app.dialog().file();
    let picked = if folder { dialog.blocking_pick_folder() } else { dialog.add_filter("KZIOX Real", &["zip"]).blocking_pick_file() };
    let Some(picked) = picked else { return Ok(false) };
    let from = picked.into_path().map_err(|e| e.to_string())?;
    real_take(app, from).await
}

/// Le tour d'attente en cours ; un autre numéro l'arrête.
static REAL_WAIT: AtomicU64 = AtomicU64::new(0);

/// Le chemin court : ouvre la page de Kziox, attend que le joueur y ait téléchargé Real, puis le range tout seul.
/// Un fichier déjà téléchargé est pris sans rien ouvrir. Faux si le joueur arrête d'attendre.
#[tauri::command]
async fn real_auto(app: AppHandle) -> Result<bool, String> {
    if RUNNING.load(Ordering::SeqCst) {
        return Err("running".into());
    }
    let turn = REAL_WAIT.fetch_add(1, Ordering::SeqCst) + 1;
    let found = tauri::async_runtime::spawn_blocking(move || {
        let dir = dirs::download_dir().ok_or_else(|| "real_wait".to_string())?;
        if real::downloaded(&dir).is_none() {
            plateforme::open_url(real::PAGE).map_err(|e| format!("login_browser: {e}"))?;
        }
        let mut last = None;
        // Une heure : 808 Mo sur une petite connexion.
        for _ in 0..1800 {
            if REAL_WAIT.load(Ordering::SeqCst) != turn {
                return Ok(None);
            }
            let now = real::downloaded(&dir);
            // La même taille deux fois de suite, et lisible : le navigateur a fini.
            if let Some((path, _)) = now.as_ref().filter(|_| now == last) {
                if fs::File::open(path).is_ok() {
                    return Ok(Some(path.clone()));
                }
            }
            last = now;
            std::thread::sleep(Duration::from_secs(2));
        }
        Err::<_, String>("real_wait".into())
    })
    .await
    .map_err(|e| e.to_string())??;
    let Some(from) = found else { return Ok(false) };
    if RUNNING.load(Ordering::SeqCst) {
        return Err("running".into());
    }
    let _ = app.emit("real", 0);
    real_take(app, from).await
}

/// Arrête d'attendre le téléchargement.
#[tauri::command]
fn real_stop() {
    REAL_WAIT.fetch_add(1, Ordering::SeqCst);
}

async fn real_take(app: AppHandle, from: PathBuf) -> Result<bool, String> {
    let done = tauri::async_runtime::spawn_blocking(move || {
        let _one = REAL_BUSY.lock().unwrap_or_else(|e| e.into_inner());
        let last = std::cell::Cell::new(0);
        real::import(&real_places(), &from, &|got, all| {
            let percent = got * 100 / all.max(1);
            if percent != last.replace(percent) {
                let _ = app.emit("real", percent);
            }
        })
    })
    .await
    .map_err(|e| e.to_string())?;
    match &done {
        Ok(i) => journal::log("info", &format!("rendu réaliste: rangé, {} fichiers, {} Mo, {} laissés, reconnu {}, {}", i.files, i.bytes >> 20, i.left_out, i.known, i.sha256)),
        Err(e) => journal::log("error", &format!("rendu réaliste: {e}")),
    }
    let mut cfg = load_config();
    done?;
    cfg.real = true;
    save_config(&cfg)?;
    Ok(true)
}

/// Allume ou éteint Real ; il est posé ou retiré au prochain lancement.
#[tauri::command]
fn real_set(on: bool) -> Result<(), String> {
    if on && real::info(&real_places()).is_none() {
        return Err("real_missing".into());
    }
    let mut cfg = load_config();
    cfg.real = on;
    save_config(&cfg)
}

/// Enlève Real de Mirage, jeu fermé.
#[tauri::command(async)]
fn real_forget() -> Result<(), String> {
    let mut cfg = load_config();
    let root = native_dir(&cfg);
    if RUNNING.load(Ordering::SeqCst) || game_running(&game_program(&root)) {
        return Err("running".into());
    }
    let _one = REAL_BUSY.lock().unwrap_or_else(|e| e.into_inner());
    real::forget(&real_places())?;
    if plateforme::LINUX {
        real::pengvin_vise(&mods_dir(&root, "mods"), false)?;
    }
    journal::log("info", "rendu réaliste: enlevé");
    cfg.real = false;
    save_config(&cfg)
}

/// Lance le jeu du joueur avec Suspect Native, range Mirage dans la zone de notification et le rouvre à la fin.
#[tauri::command(async)]
fn play(app: AppHandle) -> Result<(), String> {
    let cfg = load_config();
    if !game_ok(&cfg) {
        return Err("no_game".into());
    }
    if let Some(why) = plateforme::missing() {
        return Err(why.into());
    }
    let root = native_dir(&cfg);
    if RUNNING.load(Ordering::SeqCst) {
        return Err("running".into());
    }
    let starter = ensure_engine(&app).map_err(|e| format!("no_engine: {e}"))?;
    if RUNNING.swap(true, Ordering::SeqCst) {
        return Err("running".into());
    }
    IN_GAME.store(false, Ordering::SeqCst);
    if let Err(e) = real_ready(&app, &cfg, &root) {
        RUNNING.store(false, Ordering::SeqCst);
        journal::log("error", &format!("rendu réaliste: {e}"));
        return Err(e);
    }
    if plateforme::LINUX {
        return play_linux(app, &cfg, &root, starter).inspect_err(|_| RUNNING.store(false, Ordering::SeqCst));
    }
    journal::log("info", "jeu: moteur Mirage");
    let home = root.join("home");
    let mods = mods_dir(&root, "mods");
    online_mods_out(&mods, &mods_dir(&root, "mods-en-ligne"));
    // Ce que Native dit va dans un fichier, pas dans des tuyaux : le jeu ne doit pas en hériter.
    let said = config_path().with_file_name("lancement.log");
    let out = fs::File::create(&said).map_err(|e| format!("start_failed: {e}"));
    let out = match out {
        Ok(file) => file,
        Err(e) => {
            RUNNING.store(false, Ordering::SeqCst);
            return Err(e);
        }
    };
    let err = out.try_clone().ok();
    let mut cmd = Command::new(&starter);
    // Rien n'est pris des variables du PC : seulement ce que Mirage donne.
    for (key, _) in std::env::vars_os() {
        let name = key.to_string_lossy().to_ascii_uppercase();
        if ["SUSPECT_NATIVE_", "HUSTLER_", "POLKA_"].iter().any(|p| name.starts_with(p)) {
            cmd.env_remove(&key);
        }
    }
    cmd.arg("run")
        .arg(Path::new(&cfg.game_dir).join(GAME_EXE))
        .current_dir(&root)
        .env("SUSPECT_NATIVE_HOME", &home)
        .env("SUSPECT_NATIVE_GAME_DIR", &cfg.game_dir)
        .env("SUSPECT_NATIVE_CACHE_DIR", home.join("cache-next"))
        .env("SUSPECT_NATIVE_UPDATE_CHECK", "0")
        // Mirage montre lui-même la préparation.
        .env("SUSPECT_NATIVE_PRELOAD_WINDOW", "0")
        // Le menu pause du jeu reste celui du jeu : pas d'entrée « Menu Suspect ».
        .env("SUSPECT_NATIVE_PAUSE_ENTRIES", "0")
        .env("SUSPECT_NATIVE_MODS_DIR", &mods)
        .stdin(Stdio::null())
        .stdout(Stdio::from(out))
        .stderr(err.map_or_else(Stdio::null, Stdio::from));
    plateforme::hide(&mut cmd);
    if cfg.real {
        // VISE cherche le jeu à côté du moteur ; ici, c'est Mirage qui sait où il est.
        cmd.env("VISE_GAME_DIR", &cfg.game_dir);
    }
    if !cfg.console.is_empty() {
        cmd.arg("--console").arg(&cfg.console);
    }
    // Comme le launcher de Suspect : clavier et manette sont dits tous les deux, ou pas du tout.
    match input_of(&cfg) {
        "keys" => {
            cmd.env("SUSPECT_NATIVE_MNK", "1").env("SUSPECT_NATIVE_NO_PADS", "1");
        }
        "pad" => {
            cmd.env("SUSPECT_NATIVE_MNK", "0").env("SUSPECT_NATIVE_NO_PADS", "0");
        }
        _ => {}
    }
    // Les touches sont celles de l'onglet Touches (commandes propres au moteur, pas TrueKeys).
    cmd.env("SUSPECT_NATIVE_PC_CONTROLS", "suspect").env("SUSPECT_NATIVE_CONTROLS_INI", controls_file(&cfg));
    let overlay = overlay_of(&cfg);
    for (key, name, _, _) in OVERLAY {
        cmd.env(name, &overlay[key]);
    }
    tune_env(&mut cmd, &cfg);
    journal::log("info", &format!("jeu: console {:?}, commandes {}", cfg.console, input_of(&cfg)));
    let mut child = match cmd.spawn() {
        Ok(child) => child,
        Err(e) => {
            RUNNING.store(false, Ordering::SeqCst);
            journal::log("error", &format!("jeu: Native n'a pas démarré: {e}"));
            return Err(format!("start_failed: {e}"));
        }
    };
    journal::log("info", "jeu: lancement");
    let program = game_program(&root);
    std::thread::spawn(move || {
        let mut discord = discord_start();
        let mut began: Option<Instant> = None;
        let mut quiet = 0;
        // Native prépare le jeu, l'ouvre, puis s'arrête : la partie dure tant que le programme du jeu tourne.
        let mut shown = Launch::default();
        let (mut seen, mut still) = (Launch::default(), 0u32);
        let mut tick = 0u32;
        loop {
            std::thread::sleep(Duration::from_secs(1));
            tick += 1;
            // Pendant la préparation, la fenêtre reste et suit les étapes de Native.
            if began.is_none() {
                if let Some(step) = fs::read(&said).ok().and_then(|b| step_of(&String::from_utf8_lossy(&b))) {
                    if step != shown {
                        shown = step.clone();
                        let _ = app.emit("launch", step);
                    }
                }
            }
            if tick % 3 != 0 {
                continue;
            }
            let starting = matches!(child.try_wait(), Ok(None));
            let game = game_running(&program);
            // Tant que Native avance encore dans sa préparation (programmes, pipelines), Mirage reste ouvert et la montre :
            // il ne se range que quand les étapes ne bougent plus depuis six secondes, donc quand le jeu est à l'écran.
            still = if shown == seen { still + 1 } else { 0 };
            seen = shown.clone();
            if game && began.is_none() && still >= 2 {
                // Le jeu est ouvert : Mirage se range dans la zone de notification.
                IN_GAME.store(true, Ordering::SeqCst);
                let _ = app.emit("launch", Launch { stage: "playing", ..Launch::default() });
                if let Some(w) = app.get_webview_window("main") {
                    put_away(&w);
                }
                journal::log("info", "jeu: ouvert");
                began = Some(Instant::now());
            }
            quiet = if starting || game { 0 } else { quiet + 1 };
            if quiet >= 2 {
                break;
            }
        }
        if let Some(client) = discord.as_mut() {
            let _ = client.close();
        }
        let secs = began.map_or(0, |t| t.elapsed().as_secs());
        match began {
            Some(_) => journal::log("info", &format!("jeu: fermé après {secs} s")),
            None => journal::log("error", "jeu: ne s'est jamais ouvert"),
        }
        if began.is_some() {
            session_done(secs);
        }
        RUNNING.store(false, Ordering::SeqCst);
        show_window(&app);
        let _ = app.emit("game-ended", Ended { secs, played: began.is_some(), why: None, said: String::new() });
    });
    Ok(())
}

// ---------------------------------------------------------------- mise à jour de Mirage
static UPDATING: AtomicBool = AtomicBool::new(false);

#[derive(Serialize, Clone)]
struct SelfUpdate {
    /// `check`, `none`, `get`, `wait` (le jeu tourne), `install` ou `failed`.
    phase: &'static str,
    version: String,
    percent: f64,
}

/// Cherche une version plus récente de Mirage ; s'il y en a une, la télécharge, la contrôle, lance son
/// installateur sans fenêtre et ferme Mirage, que l'installateur rouvre. Le moteur Mirage est dedans.
#[tauri::command]
fn self_update(app: AppHandle) {
    if UPDATING.swap(true, Ordering::SeqCst) {
        return;
    }
    std::thread::spawn(move || {
        let say = |phase: &'static str, version: &str, percent: f64| {
            let _ = app.emit("selfupdate", SelfUpdate { phase, version: version.to_owned(), percent });
        };
        say("check", "", 0.0);
        let done = (|| -> Result<Option<String>, String> {
            // (Une AppImage posée là où Mirage ne peut pas écrire, ou un Mirage compilé à la main : rien à remplacer.)
            if !plateforme::can_update() {
                return Ok(None);
            }
            let Some(found) = update::check()? else { return Ok(None) };
            journal::log("info", &format!("mise à jour: Mirage {} trouvé", found.version));
            say("get", &found.version, 0.0);
            let file = update::fetch(&found, &config_path().with_file_name("maj"), &|got, all| say("get", &found.version, got as f64 * 100.0 / all.max(1) as f64))?;
            // Jamais pendant une partie : on attend que le jeu soit fermé.
            while RUNNING.load(Ordering::SeqCst) {
                say("wait", &found.version, 100.0);
                std::thread::sleep(Duration::from_secs(5));
            }
            say("install", &found.version, 100.0);
            plateforme::apply_update(&file)?;
            Ok(Some(found.version))
        })();
        match done {
            Ok(Some(version)) => {
                journal::log("info", &format!("mise à jour: installation de Mirage {version}"));
                std::thread::sleep(Duration::from_millis(1500));
                app.exit(0);
            }
            Ok(None) => say("none", "", 0.0),
            Err(e) => {
                journal::log("error", &format!("mise à jour: {e}"));
                say("failed", "", 0.0);
            }
        }
        UPDATING.store(false, Ordering::SeqCst);
    });
}

// ---------------------------------------------------------------- multijoueur (VI:MP)
const MP_PARTY: &str = "Multijoueur";
/// Les couleurs de Mirage pour l'interface de VI:MP (docs/RESOURCES.md de VI:MP, « A theme »).
const MP_THEME: &str = r##"{"colors": {"night0": "#05030A", "night2": "#140B26", "flamingo": "#C9A8FF", "sunset": "#8B5CFF", "aqua": "#C9A8FF", "sun": "#E0D4F8", "sand": "#FAF8FF", "mist": "#CFC6E4", "mist2": "#A79CC0", "ok": "#C9A8FF"}}"##;

fn mp_dir() -> PathBuf {
    config_path().with_file_name("vimp")
}

#[derive(Serialize)]
struct MpView {
    name: String,
    version: String,
}

#[tauri::command]
fn mp_get() -> MpView {
    let cfg = load_config();
    MpView { name: cfg.mp_name, version: mp::installed(&mp_dir()).unwrap_or_default() }
}

/// Le compte du joueur peut-il entrer sur le serveur ? Rien si le panel ne répond pas.
#[tauri::command(async)]
fn mp_access() -> Option<bool> {
    let token = load_config().account_token;
    if token.is_empty() {
        return None;
    }
    account::mp_allowed(&token).ok()
}

/// Les serveurs que le panel de Mirage annonce : un nom et une adresse chacun.
#[tauri::command(async)]
fn mp_servers() -> Vec<journal::Server> {
    std::thread::spawn(journal::servers).join().unwrap_or_default()
}

/// « Jouer maintenant » pendant la compilation des pipelines : le moteur garde ce qui est fait et ouvre le jeu.
#[tauri::command]
fn play_now() -> Result<(), String> {
    let cfg = load_config();
    if plateforme::LINUX {
        // Le Ctrl+C du terminal : PengVIn garde les shaders déjà faits et s'arrête ; `play_linux` le relance.
        NOW.store(true, Ordering::SeqCst);
        let mine = game_program(&native_dir(&cfg)).display().to_string().to_lowercase();
        let found = processes_ids(&mine);
        if found.is_empty() {
            NOW.store(false, Ordering::SeqCst);
            return Err("start_failed".into());
        }
        return Command::new("kill").arg("-INT").args(found).status().map(drop).map_err(|e| e.to_string());
    }
    fs::write(native_dir(&cfg).join("native").join("preload.play"), "").map_err(|e| e.to_string())
}

/// Après le multijoueur, la partie du solo revient en place.
fn mp_back(p: &saves::Places, party: &str, before: &str) {
    if party != before && saves::activate(p, party, before).is_ok() {
        let mut cfg = load_config();
        cfg.active_party = before.to_owned();
        let _ = save_config(&cfg);
    }
}

/// Un réglage de VI:MP, dans le fichier de réglages que Mirage lui garde (pas celui d'un VI:MP installé à part).
fn vimp_config(program: &Path, key: &str, value: &str) -> Result<(), String> {
    let done = plateforme::hide(&mut Command::new(program))
        .args(["config", key, value])
        .env("VIMP_CONFIG", mp_dir().join("config.ini"))
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map_err(|e| format!("start_failed: {e}"))?;
    if done.success() { Ok(()) } else { Err(format!("vimp_config: {key}")) }
}

/// Rejoint un serveur : VI:MP lance le jeu avec le moteur de Mirage. Les sauvegardes du solo sont mises de côté
/// le temps de la partie : le multijoueur joue dans sa propre partie, « Multijoueur ».
#[tauri::command(async)]
fn mp_join(app: AppHandle, address: String, name: String) -> Result<(), String> {
    if !MP_OPEN {
        return Err("mp_closed".into());
    }
    // Le serveur est privé : sans compte, pas de laissez-passer.
    let token = load_config().account_token;
    if token.is_empty() {
        return Err("login".into());
    }
    // Le client de VI:MP est fait pour Windows et pour un moteur Windows : PengVIn ne peut pas encore l'ouvrir (notes, PASSAGE-linux).
    if plateforme::LINUX {
        return Err("mp_linux".into());
    }
    // Le nom en jeu est celui du compte Discord ; sans compte (Discord en panne), celui que l'interface donne.
    let account_name = load_config().account_name;
    let (address, name) = (address.trim().to_owned(), if account_name.is_empty() { mp::name_from(&name) } else { mp::name_from(&account_name) });
    if !mp::address_ok(&address) {
        return Err("mp_address".into());
    }
    if !mp::name_ok(&name) {
        return Err("mp_name".into());
    }
    let mut cfg = load_config();
    if !game_ok(&cfg) {
        return Err("no_game".into());
    }
    let root = native_dir(&cfg);
    if RUNNING.load(Ordering::SeqCst) || game_running(&game_program(&root)) {
        return Err("running".into());
    }
    // Avant tout le reste : un compte retiré de la liste n'attend pas le lancement du jeu pour le savoir.
    let (pass, password) = account::mp_pass(&token)?;
    cfg.mp_name = name.clone();
    save_config(&cfg)?;
    let starter = ensure_engine(&app).map_err(|e| format!("no_engine: {e}"))?;
    if RUNNING.swap(true, Ordering::SeqCst) {
        return Err("running".into());
    }
    IN_GAME.store(false, Ordering::SeqCst);
    let free = |e: String| {
        RUNNING.store(false, Ordering::SeqCst);
        e
    };
    // Real, comme en solo : posé s'il est allumé, retiré sinon. VI:MP lance le même moteur, au même endroit.
    real_ready(&app, &cfg, &root).map_err(free)?;
    // VI:MP : téléchargé s'il manque, mis à jour s'il a changé.
    let _ = app.emit("launch", Launch { stage: "vimp", ..Launch::default() });
    let version = {
        let app = app.clone();
        mp::ensure(&mp_dir(), &move |got, all| {
            let _ = app.emit("launch", Launch { stage: "vimp", part: 1, parts: 1, percent: got as f64 * 100.0 / all.max(1) as f64, ..Launch::default() });
        })
        .map_err(free)?
    };
    journal::log("info", &format!("multijoueur: VI:MP {version}"));
    let program = mp::program(&mp_dir());
    let mods = mods_dir(&root, "mods-en-ligne");
    fs::create_dir_all(&mods).map_err(|e| free(e.to_string()))?;
    let game = Path::new(&cfg.game_dir).join(GAME_EXE);
    let mut command = format!("\"{}\" run {{game}}", starter.display());
    if !cfg.console.is_empty() {
        command += &format!(" --console {}", cfg.console);
    }
    for (key, value) in [
        ("runtime", "custom".to_owned()),
        ("runtime_command", command),
        ("runtime_mods", mods.display().to_string()),
        ("larp", root.display().to_string()),
        ("game", game.display().to_string()),
        ("name", name.clone()),
        ("auto_update", "off".to_owned()),
        // La liste de serveurs que VI:MP montre en jeu (F2) est celle de Mirage, pas la sienne.
        ("masterlist", "https://vi.felicien.xyz/v1/masterlist".to_owned()),
        // L'interface de VI:MP en jeu dans la langue de Mirage.
        ("language", if cfg.lang.is_empty() { "fr".to_owned() } else { cfg.lang.clone() }),
    ] {
        vimp_config(&program, key, &value).map_err(free)?;
    }
    // L'interface de VI:MP en jeu prend les couleurs de Mirage (son système de thèmes : des couleurs, rien d'autre).
    let theme = mp_dir().join("personal").join("mirage");
    fs::create_dir_all(&theme).map_err(|e| free(e.to_string()))?;
    let wrote = fs::write(theme.join("theme.json"), MP_THEME).and_then(|()| fs::write(theme.join("vimp-resource.json"), r#"{"name": "mirage", "kind": "theme", "title": "Mirage", "version": "1.0.0"}"#));
    if let Err(e) = wrote {
        journal::log("error", &format!("multijoueur: thème non posé: {e}"));
    }
    // La partie du multijoueur prend la place de celle du solo, qui est gardée et remise après.
    let p = places(&cfg);
    let before = active_party(&mut cfg, &p).map_err(free)?;
    let now = engine::now();
    let party = match saves::list(&p, &before).into_iter().find(|party| party.name == MP_PARTY) {
        Some(party) if party.id == before => Ok(before.clone()),
        Some(party) => saves::activate(&p, &before, &party.id).map(|()| party.id),
        None => saves::create(&p, &before, MP_PARTY, now),
    }
    .map_err(free)?;
    cfg.active_party = party.clone();
    save_config(&cfg).map_err(free)?;
    let home = root.join("home");
    let said = config_path().with_file_name("multijoueur.log");
    let out = fs::File::create(&said).map_err(|e| free(format!("start_failed: {e}")))?;
    let err = out.try_clone().ok();
    let mut cmd = Command::new(&program);
    for (key, _) in std::env::vars_os() {
        let upper = key.to_string_lossy().to_ascii_uppercase();
        if ["SUSPECT_NATIVE_", "HUSTLER_", "POLKA_", "VIMP_"].iter().any(|p| upper.starts_with(p)) {
            cmd.env_remove(&key);
        }
    }
    // Ce que le moteur dit de sa préparation va dans un fichier que Mirage lit, comme en solo.
    let steps = config_path().with_file_name("multijoueur-moteur.log");
    let _ = fs::remove_file(&steps);
    let _ = fs::remove_file(root.join("native").join("preload.play"));
    cmd.arg("play").arg(&address).arg("--name").arg(&name).arg("--wait").arg("--log").arg(&steps);
    if !password.is_empty() {
        cmd.arg("--password").arg(&password);
    }
    // Le jeu le montre au serveur en entrant (docs/DISCORD.md de VI:MP) ; il ne vaut que pour cette adresse.
    cmd.arg("--vimp").arg(format!("discord_pass={address}|{pass}"));
    cmd.current_dir(&root)
        .env("VIMP_CONFIG", mp_dir().join("config.ini"))
        .env("SUSPECT_NATIVE_HOME", &home)
        .env("SUSPECT_NATIVE_GAME_DIR", &cfg.game_dir)
        .env("SUSPECT_NATIVE_CACHE_DIR", home.join("cache-next"))
        .env("SUSPECT_NATIVE_UPDATE_CHECK", "0")
        // Mirage montre lui-même la préparation.
        // Les pages « appuie pour continuer » attendent un clic : au multijoueur, on entre tout de suite.
        .env("SUSPECT_NATIVE_SKIP_START", "1")
        .env("SUSPECT_NATIVE_SKIP_INTRO", "1")
        .env("SUSPECT_NATIVE_PRELOAD_WINDOW", "0")
        // Le menu pause du jeu reste celui du jeu : pas d'entrée « Menu Suspect ».
        .env("SUSPECT_NATIVE_PAUSE_ENTRIES", "0")
        .env("SUSPECT_NATIVE_MODS_DIR", &mods)
        .env("SUSPECT_NATIVE_PC_CONTROLS", "suspect")
        .env("SUSPECT_NATIVE_CONTROLS_INI", controls_file(&cfg))
        .stdin(Stdio::null())
        .stdout(Stdio::from(out))
        .stderr(err.map_or_else(Stdio::null, Stdio::from));
    plateforme::hide(&mut cmd);
    if cfg.real {
        cmd.env("VISE_GAME_DIR", &cfg.game_dir);
    }
    match input_of(&cfg) {
        "keys" => {
            cmd.env("SUSPECT_NATIVE_MNK", "1").env("SUSPECT_NATIVE_NO_PADS", "1");
        }
        "pad" => {
            cmd.env("SUSPECT_NATIVE_MNK", "0").env("SUSPECT_NATIVE_NO_PADS", "0");
        }
        _ => {}
    }
    let overlay = overlay_of(&cfg);
    for (key, variable, _, _) in OVERLAY {
        cmd.env(variable, &overlay[key]);
    }
    tune_env(&mut cmd, &cfg);
    // Jamais essayée à plusieurs : coupée en ligne.
    cmd.env("SUSPECT_NATIVE_FAST_SIMULATION", "0");
    let mut child = match cmd.spawn() {
        Ok(child) => child,
        Err(e) => {
            mp_back(&p, &party, &before);
            journal::log("error", &format!("multijoueur: VI:MP n'a pas démarré: {e}"));
            return Err(free(format!("start_failed: {e}")));
        }
    };
    journal::log("info", &format!("multijoueur: lancement vers {address}"));
    let playing = game_program(&root);
    couverture::start(app.clone(), playing.clone(), mods.clone(), name.clone(), cfg.lang.clone());
    std::thread::spawn(move || {
        let mut began: Option<Instant> = None;
        let mut quiet = 0;
        let mut shown = Launch::default();
        let (mut seen, mut still) = (Launch::default(), 0u32);
        let mut tick = 0u32;
        loop {
            std::thread::sleep(Duration::from_secs(1));
            tick += 1;
            if began.is_none() {
                if let Some(step) = fs::read(&steps).ok().and_then(|b| step_of(&String::from_utf8_lossy(&b))) {
                    if step != shown {
                        shown = step.clone();
                        let _ = app.emit("launch", step);
                    }
                }
            }
            if tick % 3 != 0 {
                continue;
            }
            let starting = matches!(child.try_wait(), Ok(None));
            let game = game_running(&playing);
            // Tant que Native avance encore dans sa préparation (programmes, pipelines), Mirage reste ouvert et la montre :
            // il ne se range que quand les étapes ne bougent plus depuis six secondes, donc quand le jeu est à l'écran.
            still = if shown == seen { still + 1 } else { 0 };
            seen = shown.clone();
            if game && began.is_none() && still >= 2 {
                IN_GAME.store(true, Ordering::SeqCst);
                let _ = app.emit("launch", Launch { stage: "playing", ..Launch::default() });
                if let Some(w) = app.get_webview_window("main") {
                    put_away(&w);
                }
                journal::log("info", "multijoueur: jeu ouvert");
                began = Some(Instant::now());
            }
            quiet = if starting || game { 0 } else { quiet + 1 };
            if quiet >= 2 {
                break;
            }
        }
        let secs = began.map_or(0, |t| t.elapsed().as_secs());
        match began {
            Some(_) => journal::log("info", &format!("multijoueur: jeu fermé après {secs} s")),
            None => {
                // Ce que VI:MP a dit, pour comprendre : ses dernières lignes vont au journal.
                let last: Vec<String> = fs::read_to_string(&said).unwrap_or_default().lines().rev().take(6).map(|l| l.chars().take(200).collect()).collect();
                journal::log("error", &format!("multijoueur: le jeu ne s'est jamais ouvert | {}", last.into_iter().rev().collect::<Vec<_>>().join(" | ")));
            }
        }
        if began.is_some() {
            saves::after_session(&p, &party, secs, engine::now());
        }
        mp_back(&p, &party, &before);
        RUNNING.store(false, Ordering::SeqCst);
        show_window(&app);
        let _ = app.emit("game-ended", Ended { secs, played: began.is_some(), why: None, said: String::new() });
    });
    Ok(())
}



fn main() {
    if !std::env::args().any(|a| a == "--essai-couverture") && plateforme::ask_admin() {
        return;
    }
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .setup(|app| {
            // Essai de la couverture seule, sur un jeu lancé autrement : --essai-couverture <programme> <mods>.
            let args: Vec<String> = std::env::args().collect();
            if let Some(i) = args.iter().position(|a| a == "--essai-couverture").filter(|i| args.len() > i + 2) {
                if let Some(w) = app.get_webview_window("main") {
                    let _ = w.hide();
                }
                RUNNING.store(true, Ordering::SeqCst);
                couverture::start(app.handle().clone(), args[i + 1].clone().into(), args[i + 2].clone().into(), "essai".into(), args.get(i + 3).cloned().unwrap_or_else(|| "fr".into()));
                return Ok(());
            }
            journal::start();
            adopt_suspect();
            couverture::repair();

            Ok(())
        })
        .invoke_handler(tauri::generate_handler![real_get, real_pick, real_auto, real_stop, real_set, real_forget, options_set_all, clean_scan, clean_delete, account_get, account_login, account_logout, self_update, play_now, mp_get, mp_servers, mp_access, mp_join, status, set_lang, pick_folder, window_action, play, engine_update, saves_list, saves_change, saves_find, saves_pick, saves_import, set_send_logs, home_images, options_get, options_set, launch_get, launch_set, keys_get, keys_set, overlay_get, overlay_set, tune_get, tune_set, hardware, bug_send])
        .run(tauri::generate_context!())
        .expect("Mirage n'a pas pu démarrer");
}

#[cfg(test)]
mod mods_tests {
    use super::*;

    #[test]
    fn vimp_leaves_the_solo_and_other_mods_stay() {
        let base = std::env::temp_dir().join(format!("mirage-mods-{}", std::process::id()));
        for (other, hook_stays) in [(false, false), (true, true)] {
            let _ = fs::remove_dir_all(&base);
            let (solo, online) = (base.join("mods"), base.join("mods-en-ligne"));
            fs::create_dir_all(&solo).unwrap();
            for name in ["vimp.asi", "vimp.ini", "vimp_stream.dll", "vimp-joueur.log", "ViceHook.dll"] {
                fs::write(solo.join(name), name).unwrap();
            }
            if other {
                fs::write(solo.join("trainer.asi"), "t").unwrap();
            }
            online_mods_out(&solo, &online);
            assert!(!solo.join("vimp.asi").exists() && !solo.join("vimp_stream.dll").exists());
            assert!(online.join("vimp.asi").exists() && online.join("vimp.ini").exists());
            assert_eq!((solo.join("ViceHook.dll").exists(), solo.join("trainer.asi").exists()), (hook_stays, other));
        }
        // Sans VI:MP, rien ne bouge.
        let (solo, online) = (base.join("a"), base.join("b"));
        fs::create_dir_all(&solo).unwrap();
        fs::write(solo.join("ViceHook.dll"), "v").unwrap();
        online_mods_out(&solo, &online);
        assert!(solo.join("ViceHook.dll").exists() && !online.exists());
        let _ = fs::remove_dir_all(&base);
    }
}
