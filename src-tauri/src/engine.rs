// SPDX-License-Identifier: GPL-3.0-or-later
//! Le moteur Suspect Native : Mirage le télécharge depuis les versions publiées par Suspect
//! (github.com/DKSus17/Suspect) et le garde à jour. La liste des versions est signée par Suspect ;
//! Mirage vérifie cette signature, puis la taille et l'empreinte SHA-256 du programme reçu.
//! Ce que Native a déjà préparé à côté (jeu préparé, pipelines, sauvegardes, réglages) reste en place.
//!
//! Suit `launcher/src-tauri/src/update.rs` et `native.rs` du launcher de Suspect (GPL-3.0).

use ed25519_dalek::{Signature, VerifyingKey};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::fs;
use std::io::{Read, Write};
use std::path::Path;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

const BASE: &str = "https://github.com/DKSus17/Suspect/releases/latest/download/";
const RELEASES: &str = "https://github.com/DKSus17/Suspect/releases/download/";
/// Les clés publiques de Suspect pour ses mises à jour (`launcher/src-tauri/update-keys.txt`).
const KEYS: &[&str] = &["70f10669608fa983a493504bb2ab3bca3e06eabfff1b73509132df6d29eeb1c1"];
pub const STARTER: &str = "suspect-native.exe";
/// La note que le launcher de Suspect écrit à côté du programme ; Mirage écrit la même.
const NOTE: &str = "suspect-native.json";
const LARGEST: u64 = 600 * 1024 * 1024;

#[derive(Deserialize, Clone)]
pub struct Release {
    pub tag: String,
    pub url: String,
    pub size: u64,
    pub sha256: String,
}

#[derive(Deserialize)]
struct Manifest {
    #[serde(default)]
    serial: u64,
    #[serde(default)]
    expires: u64,
    native: Option<Release>,
}

#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(default)]
pub struct Note {
    pub version: String,
    pub exe_sha256: String,
    pub installed: u64,
}

pub fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs())
}

/// La version notée à côté du programme, s'il est là.
pub fn installed(dir: &Path) -> Option<Note> {
    dir.join(STARTER).is_file().then(|| fs::read(dir.join(NOTE)).ok().and_then(|b| serde_json::from_slice(&b).ok()).unwrap_or_default())
}

fn key(version: &str) -> Vec<u64> {
    version.trim_start_matches('v').split('.').map(|part| part.parse().unwrap_or(0)).collect()
}

fn hex64(s: &str) -> bool {
    s.len() == 64 && s.bytes().all(|b| b.is_ascii_hexdigit())
}

/// La liste signée, lue : la version de Native qu'elle annonce et son numéro de série.
fn verify(bytes: &[u8], signature: &str, last_serial: u64) -> Result<(Release, u64), String> {
    let sig = hex::decode(signature.trim()).ok().and_then(|b| Signature::from_slice(&b).ok()).ok_or("bad_signature")?;
    let signed = KEYS.iter().any(|k| {
        hex::decode(k).ok().and_then(|b| <[u8; 32]>::try_from(b).ok()).and_then(|b| VerifyingKey::from_bytes(&b).ok()).is_some_and(|k| k.verify_strict(bytes, &sig).is_ok())
    });
    if !signed {
        return Err("bad_signature".into());
    }
    let m: Manifest = serde_json::from_slice(bytes).map_err(|_| "bad_manifest")?;
    if m.expires != 0 && m.expires <= now() {
        return Err("manifest_expired".into());
    }
    // Une liste plus ancienne que la dernière vue est refusée.
    if m.serial < last_serial {
        return Err("manifest_old".into());
    }
    let r = m.native.ok_or("no_native")?;
    if !r.url.starts_with(RELEASES) || !hex64(&r.sha256) || r.size == 0 || r.size > LARGEST {
        return Err("bad_manifest".into());
    }
    Ok((r, m.serial))
}

pub fn client() -> Result<reqwest::blocking::Client, String> {
    reqwest::blocking::Client::builder()
        .user_agent(concat!("MirageLauncher/", env!("CARGO_PKG_VERSION")))
        .connect_timeout(Duration::from_secs(15))
        .timeout(Duration::from_secs(1800))
        .build()
        .map_err(|e| e.to_string())
}

fn small(c: &reqwest::blocking::Client, url: &str) -> Result<Vec<u8>, String> {
    let resp = c.get(url).send().and_then(|r| r.error_for_status()).map_err(|e| format!("network: {e}"))?;
    let mut out = Vec::new();
    resp.take(1024 * 1024).read_to_end(&mut out).map_err(|e| format!("network: {e}"))?;
    Ok(out)
}

fn write_note(dir: &Path, note: &Note) -> Result<(), String> {
    let part = dir.join(format!("{NOTE}.part"));
    fs::write(&part, serde_json::to_vec(note).map_err(|e| e.to_string())?).map_err(|e| e.to_string())?;
    fs::rename(&part, dir.join(NOTE)).map_err(|e| e.to_string())
}

/// Met dans `dir` la dernière version de Native publiée par Suspect, si elle n'y est pas déjà.
/// Rend la note du programme en place et le numéro de série de la liste lue.
pub fn ensure(dir: &Path, last_serial: u64, progress: &dyn Fn(u64, u64)) -> Result<(Note, u64), String> {
    let c = client()?;
    let bytes = small(&c, &format!("{BASE}stable.json"))?;
    let sig = small(&c, &format!("{BASE}stable.json.sig"))?;
    let (release, serial) = verify(&bytes, &String::from_utf8_lossy(&sig), last_serial)?;
    let wanted = release.sha256.to_lowercase();
    let starter = dir.join(STARTER);
    if let Some(note) = installed(dir) {
        let have = hex::encode(Sha256::digest(fs::read(&starter).map_err(|e| e.to_string())?));
        if have == wanted {
            let note = Note { version: release.tag.clone(), exe_sha256: have, installed: if note.installed == 0 { now() } else { note.installed } };
            let _ = write_note(dir, &note);
            return Ok((note, serial));
        }
        // Un programme plus récent que celui de la liste (posé par Suspect lui-même) reste en place.
        if !note.version.is_empty() && key(&note.version) > key(&release.tag) {
            return Ok((note, serial));
        }
    }
    fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    let part = dir.join(format!("{STARTER}.part"));
    let done = (|| -> Result<(), String> {
        let mut resp = c.get(&release.url).send().and_then(|r| r.error_for_status()).map_err(|e| format!("network: {e}"))?;
        let mut file = fs::File::create(&part).map_err(|e| e.to_string())?;
        let mut hasher = Sha256::new();
        let (mut got, mut buf, mut first) = (0u64, vec![0u8; 256 * 1024], true);
        loop {
            let n = resp.read(&mut buf).map_err(|e| format!("network: {e}"))?;
            if n == 0 {
                break;
            }
            if first && !buf[..n].starts_with(b"MZ") {
                return Err("not_a_program".into());
            }
            first = false;
            got += n as u64;
            if got > release.size {
                return Err("bad_download".into());
            }
            hasher.update(&buf[..n]);
            file.write_all(&buf[..n]).map_err(|e| e.to_string())?;
            progress(got, release.size);
        }
        file.sync_all().map_err(|e| e.to_string())?;
        if got != release.size || hex::encode(hasher.finalize()) != wanted {
            return Err("bad_download".into());
        }
        Ok(())
    })();
    if let Err(e) = done {
        let _ = fs::remove_file(&part);
        return Err(e);
    }
    // Entier ou pas du tout : le programme vérifié prend la place de l'ancien.
    fs::rename(&part, &starter).map_err(|e| {
        let _ = fs::remove_file(&part);
        format!("in_use: {e}")
    })?;
    let note = Note { version: release.tag, exe_sha256: wanted, installed: now() };
    write_note(dir, &note)?;
    Ok((note, serial))
}
