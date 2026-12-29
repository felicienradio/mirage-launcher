// SPDX-License-Identifier: GPL-3.0-or-later
//! Le multijoueur : le client de VI:MP (github.com/VI-MP/VI-MP, GPL-3.0), pris sur sa page de versions, vérifié
//! puis posé dans le dossier de Mirage. Mirage ne le modifie pas : il lui demande de lancer le jeu avec son
//! moteur vers un serveur (`vimp play`), comme VI:MP le prévoit pour un autre launcher.

use serde::Deserialize;
use sha2::{Digest, Sha256};
use std::fs;
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::process::Command;

const LATEST: &str = "https://api.github.com/repos/VI-MP/VI-MP/releases/latest";
const FROM: &str = "https://github.com/VI-MP/VI-MP/releases/download/";
const MOST: u64 = 200 * 1024 * 1024;

#[derive(Deserialize)]
struct Asset {
    name: String,
    size: u64,
    browser_download_url: String,
    digest: Option<String>,
}

#[derive(Deserialize)]
struct Release {
    tag_name: String,
    assets: Vec<Asset>,
}

/// Le programme de VI:MP dans le dossier `dir` de Mirage.
pub fn program(dir: &Path) -> PathBuf {
    dir.join("app").join("vimp.exe")
}

/// La version de VI:MP en place, s'il y en a une.
pub fn installed(dir: &Path) -> Option<String> {
    let version = fs::read_to_string(dir.join("version.txt")).ok()?;
    program(dir).is_file().then(|| version.trim().to_owned())
}

/// Une adresse de serveur : un nom ou une IP, et un port si on veut.
pub fn address_ok(address: &str) -> bool {
    let (host, port) = address.rsplit_once(':').unwrap_or((address, "7788"));
    !host.is_empty()
        && host.len() <= 80
        && host.chars().all(|c| c.is_ascii_alphanumeric() || c == '.' || c == '-')
        && port.parse::<u16>().is_ok_and(|p| p > 0)
}

/// Un nom de joueur que la ligne de commande et le serveur prennent tels quels.
pub fn name_ok(name: &str) -> bool {
    let n = name.chars().count();
    (2..=24).contains(&n) && name.chars().all(|c| c.is_alphanumeric() || " _-.".contains(c)) && name.trim() == name
}

/// Le nom Discord du joueur, rendu acceptable comme nom en jeu : les signes refusés partent, 24 caractères au plus.
pub fn name_from(account: &str) -> String {
    let kept: String = account.chars().filter(|c| c.is_alphanumeric() || " _-.".contains(*c)).take(24).collect();
    let kept = kept.trim().to_owned();
    if name_ok(&kept) { kept } else { "Joueur".into() }
}

/// Met dans `dir` la dernière version de VI:MP, si elle n'y est pas déjà. Sans réseau, celle en place sert.
pub fn ensure(dir: &Path, progress: &dyn Fn(u64, u64)) -> Result<String, String> {
    use std::os::windows::process::CommandExt;
    let c = crate::engine::client()?;
    let found = c
        .get(LATEST)
        .timeout(std::time::Duration::from_secs(20))
        .send()
        .and_then(|r| r.error_for_status())
        .and_then(|r| r.json::<Release>())
        .map_err(|e| format!("network: {e}"));
    let release = match found {
        Ok(release) => release,
        Err(e) => return installed(dir).ok_or(e),
    };
    if installed(dir).as_deref() == Some(release.tag_name.as_str()) {
        return Ok(release.tag_name);
    }
    let asset = release.assets.into_iter().find(|a| a.name.starts_with("VI-MP-v") && a.name.ends_with("-windows-x64.zip")).ok_or("vimp_no_file")?;
    let wanted = asset.digest.as_deref().and_then(|d| d.strip_prefix("sha256:")).filter(|h| h.len() == 64 && h.bytes().all(|b| b.is_ascii_hexdigit())).ok_or("vimp_no_hash")?.to_lowercase();
    if !asset.browser_download_url.starts_with(FROM) || asset.size == 0 || asset.size > MOST {
        return Err("vimp_no_file".into());
    }
    fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    let part = dir.join("vimp.zip.part");
    let fresh = dir.join("nouveau");
    let done = (|| -> Result<(), String> {
        let mut resp = c.get(&asset.browser_download_url).send().and_then(|r| r.error_for_status()).map_err(|e| format!("network: {e}"))?;
        let mut file = fs::File::create(&part).map_err(|e| e.to_string())?;
        let mut hasher = Sha256::new();
        let (mut got, mut buf, mut first) = (0u64, vec![0u8; 256 * 1024], true);
        loop {
            let n = resp.read(&mut buf).map_err(|e| format!("network: {e}"))?;
            if n == 0 {
                break;
            }
            if first && !buf[..n].starts_with(b"PK") {
                return Err("bad_download".into());
            }
            first = false;
            got += n as u64;
            if got > asset.size {
                return Err("bad_download".into());
            }
            hasher.update(&buf[..n]);
            file.write_all(&buf[..n]).map_err(|e| e.to_string())?;
            progress(got, asset.size);
        }
        file.sync_all().map_err(|e| e.to_string())?;
        if got != asset.size || hex::encode(hasher.finalize()) != wanted {
            return Err("bad_download".into());
        }
        drop(file);
        // (L'archive vérifiée est ouverte par le tar de Windows.)
        let _ = fs::remove_dir_all(&fresh);
        fs::create_dir_all(&fresh).map_err(|e| e.to_string())?;
        let tar = PathBuf::from(std::env::var_os("SystemRoot").unwrap_or_else(|| "C:\\Windows".into())).join("System32").join("tar.exe");
        let opened = Command::new(tar).arg("-xf").arg(&part).arg("-C").arg(&fresh).creation_flags(0x0800_0000).status().map_err(|e| format!("vimp_unpack: {e}"))?;
        if !opened.success() {
            return Err("vimp_unpack".into());
        }
        // vimp.exe est dans le seul dossier de l'archive.
        let inside = fs::read_dir(&fresh).map_err(|e| e.to_string())?.filter_map(Result::ok).map(|e| e.path()).find(|p| p.join("vimp.exe").is_file()).ok_or("vimp_unpack")?;
        let app = dir.join("app");
        if app.exists() {
            fs::remove_dir_all(&app).map_err(|e| format!("in_use: {e}"))?;
        }
        fs::rename(inside, &app).map_err(|e| e.to_string())
    })();
    let _ = fs::remove_file(&part);
    let _ = fs::remove_dir_all(&fresh);
    done?;
    fs::write(dir.join("version.txt"), &release.tag_name).map_err(|e| e.to_string())?;
    Ok(release.tag_name)
}
