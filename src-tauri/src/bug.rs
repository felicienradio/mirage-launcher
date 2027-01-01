// SPDX-License-Identifier: GPL-3.0-or-later
//! « Signaler un bug » : les mots du joueur et les derniers journaux, dans un zip envoyé au panel de Mirage.
//! Seulement quand le joueur appuie sur Envoyer. Son nom Windows et le dossier du jeu sont masqués.

use std::fs;
use std::io::{Read, Seek, SeekFrom};
use std::path::{Path, PathBuf};
use std::time::Duration;

/// Les lettres et chiffres d'un identifiant du panel (`VI-XXXX-XXXX`).
const LETTERS: &[u8; 32] = b"ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

/// L'identifiant de cette installation pour le panel, tiré de celui, au hasard, de ses journaux.
pub fn vi_id(install: &str) -> String {
    let bytes = hex::decode(install).unwrap_or_default();
    let c: String = (0..8).map(|i| LETTERS[(bytes.get(i).copied().unwrap_or(0) % 32) as usize] as char).collect();
    format!("VI-{}-{}", &c[..4], &c[4..])
}

/// Remplace sans regarder les majuscules (les chemins de Windows n'en tiennent pas compte).
fn mask(text: &str, what: &str, by: &str) -> String {
    if what.len() < 3 {
        return text.to_owned();
    }
    let (low, what) = (text.to_ascii_lowercase(), what.to_ascii_lowercase());
    let (mut out, mut at) = (String::with_capacity(text.len()), 0);
    while let Some(i) = low[at..].find(&what) {
        out.push_str(&text[at..at + i]);
        out.push_str(by);
        at += i + what.len();
    }
    out.push_str(&text[at..]);
    out
}

/// Ce qui est masqué : le dossier du jeu, le dossier personnel, le nom de la session Windows, le jeton du compte.
struct Hidden(Vec<(String, &'static str)>);

impl Hidden {
    fn new(cfg: &crate::Config) -> Self {
        let home = dirs::home_dir().map(|h| h.display().to_string()).unwrap_or_default();
        let user = crate::plateforme::user_name();
        let mut list = Vec::new();
        if !cfg.account_token.is_empty() {
            list.push((cfg.account_token.clone(), "<jeton>"));
        }
        if !cfg.game_dir.is_empty() {
            list.push((cfg.game_dir.clone(), "<jeu>"));
            // Le moteur écrit déjà <user> à la place du nom, dans ses propres journaux.
            if user.len() > 2 {
                list.push((mask(&cfg.game_dir, &format!("\\{user}"), "\\<user>"), "<jeu>"));
            }
        }
        list.push((home, "~"));
        list.push((user, "<user>"));
        let slashed: Vec<_> = list.iter().filter(|(w, _)| w.contains('\\')).map(|(w, b)| (w.replace('\\', "/"), *b)).collect();
        list.splice(0..0, slashed);
        Self(list)
    }
    fn clean(&self, text: &str) -> String {
        self.0.iter().fold(text.to_owned(), |t, (what, by)| mask(&t, what, by))
    }
}

/// Le début et la fin d'un journal, sans dépasser `head + tail` octets.
fn ends(path: &Path, head: u64, tail: u64) -> Option<String> {
    let mut file = fs::File::open(path).ok()?;
    let len = file.metadata().ok()?.len();
    let mut read = |from: u64, n: u64| -> Option<String> {
        file.seek(SeekFrom::Start(from)).ok()?;
        let mut b = Vec::new();
        file.by_ref().take(n).read_to_end(&mut b).ok()?;
        Some(String::from_utf8_lossy(&b).into_owned())
    };
    if len <= head + tail {
        return read(0, len);
    }
    Some(format!("{}\n\n[... coupé ...]\n\n{}", read(0, head)?, read(len - tail, tail)?))
}

/// Le dernier journal de partie du moteur dont le nom finit par `end`.
fn newest(dir: &Path, end: &str) -> Option<PathBuf> {
    fs::read_dir(dir)
        .ok()?
        .flatten()
        .filter(|e| {
            let n = e.file_name().to_string_lossy().into_owned();
            n.contains("-play-") && n.ends_with(end) && (end != ".log" || !n.ends_with("-native.log"))
        })
        .max_by_key(|e| e.metadata().and_then(|m| m.modified()).ok())
        .map(|e| e.path())
}

fn crc(data: &[u8]) -> u32 {
    let mut c = !0u32;
    for b in data {
        c ^= u32::from(*b);
        for _ in 0..8 {
            c = if c & 1 == 1 { 0xEDB8_8320 ^ (c >> 1) } else { c >> 1 };
        }
    }
    !c
}

/// Un zip sans compression : quelques textes, c'est tout ce qu'il faut ici.
fn zip(files: &[(&str, String)]) -> Vec<u8> {
    let (mut out, mut list) = (Vec::new(), Vec::new());
    for (name, text) in files {
        let (at, n, size) = (out.len() as u32, name.len() as u16, (text.len() as u32).to_le_bytes());
        // Version 2.0, noms en UTF-8, rangé tel quel, le 1er janvier 1980.
        let mut common = vec![20, 0, 0, 8, 0, 0, 0, 0, 0x21, 0];
        common.extend(crc(text.as_bytes()).to_le_bytes());
        common.extend(size);
        common.extend(size);
        common.extend(n.to_le_bytes());
        common.extend([0, 0]);
        out.extend(b"PK\x03\x04");
        out.extend(&common);
        out.extend(name.as_bytes());
        out.extend(text.as_bytes());
        list.extend(b"PK\x01\x02\x14\x00");
        list.extend(&common);
        list.extend([0; 10]);
        list.extend(at.to_le_bytes());
        list.extend(name.as_bytes());
    }
    let (at, count) = (out.len() as u32, (files.len() as u16).to_le_bytes());
    let size = list.len() as u32;
    out.extend(list);
    out.extend(b"PK\x05\x06\0\0\0\0");
    out.extend(count);
    out.extend(count);
    out.extend(size.to_le_bytes());
    out.extend(at.to_le_bytes());
    out.extend([0, 0]);
    out
}

fn pack(said: &str, kind: &str) -> Vec<u8> {
    let cfg = crate::load_config();
    let hidden = Hidden::new(&cfg);
    let native = crate::native_dir(&cfg);
    let logs = native.join("home").join("logs");
    let pc = crate::hardware::read();
    let summary = format!(
        "Message: {}\n\nMirage: {}\nMoteur: Mirage\nOù: {kind}\nProcesseur: {} fils\nRAM: {} Go\nCarte: {} ({} Go)\n\n--- Message entier ---\n{said}\n",
        said.split_whitespace().collect::<Vec<_>>().join(" "),
        env!("CARGO_PKG_VERSION"),
        pc.threads,
        pc.ram_gb,
        pc.card,
        pc.card_gb,
    );
    let mut files = vec![("summary.txt", hidden.clean(&summary))];
    let here = crate::config_path();
    let mut add = |name, path: Option<PathBuf>, head, tail| {
        if let Some(text) = path.and_then(|p| ends(&p, head, tail)) {
            files.push((name, hidden.clean(&text)));
        }
    };
    add("mirage.log", Some(here.with_file_name("mirage.log")), 0, 80 * 1024);
    add("lancement.log", Some(here.with_file_name("lancement.log")), 20 * 1024, 40 * 1024);
    add("lancement-erreurs.log", Some(here.with_file_name("lancement-erreurs.log")), 20 * 1024, 60 * 1024);
    add("multijoueur.log", Some(here.with_file_name("multijoueur.log")), 0, 60 * 1024);
    add("moteur.log", newest(&logs, ".log"), 20 * 1024, 60 * 1024);
    add("jeu.log", newest(&logs, "-native.log"), 150 * 1024, 950 * 1024);
    add("reglages.ini", Some(crate::settings_file(&cfg)), 40 * 1024, 0);
    zip(&files)
}

#[derive(serde::Deserialize)]
struct Got {
    n: u64,
}

/// Envoie le rapport ; rend son numéro.
pub fn send(said: &str, kind: &str) -> Result<u64, String> {
    let said = said.trim();
    if said.is_empty() {
        return Err("bug_empty".into());
    }
    let said: String = said.chars().filter(|c| *c == '\n' || !c.is_control()).take(2000).collect();
    let kind = if kind == "launcher" { "launcher" } else { "game" };
    let body = pack(&said, kind);
    let token = crate::load_config().account_token;
    let post = crate::engine::client()?
        .post(format!("{}/v1/report", crate::journal::PANEL))
        .header("content-type", "application/zip")
        .header("x-vi-id", vi_id(&crate::journal::install_id()))
        .header("x-vi-kind", kind);
    let post = if token.is_empty() { post } else { post.bearer_auth(token) };
    let resp = post.timeout(Duration::from_secs(90)).body(body).send().map_err(|_| "bug_net")?;
    if resp.status().as_u16() == 429 {
        return Err("bug_many".into());
    }
    let got: Got = resp.error_for_status().and_then(|r| r.json()).map_err(|_| "bug_net")?;
    crate::journal::log("info", &format!("bug: rapport {} envoyé", got.n));
    Ok(got.n)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_report_hides_the_player() {
        let cfg = crate::Config { game_dir: r"D:\Jeux de Marie\GTA6".into(), ..Default::default() };
        let text = Hidden::new(&cfg).clean(r"files: d:\jeux de marie\gta6\a.exe et D:/Jeux de Marie/GTA6/b");
        assert_eq!(text, r"files: <jeu>\a.exe et <jeu>/b");
    }

    #[test]
    fn an_id_the_panel_takes() {
        assert_eq!(vi_id("000102031f1e1d1cffffffffffffffff"), "VI-ABCD-9876");
        assert_eq!(crc(b"123456789"), 0xCBF4_3926);
    }
}
