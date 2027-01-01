// SPDX-License-Identifier: GPL-3.0-or-later
//! La mise à jour de Mirage lui-même : la dernière version publiée sur son dépôt GitHub. L'installateur est
//! téléchargé, contrôlé (taille et empreinte SHA-256 données par GitHub), puis lancé sans fenêtre ; il remplace
//! le launcher et le moteur Mirage qu'il contient, et rouvre Mirage.

use crate::plateforme;
use serde::Deserialize;
use sha2::{Digest, Sha256};
use std::fs;
use std::io::{Read, Write};
use std::path::{Path, PathBuf};

const LATEST: &str = "https://api.github.com/repos/felicienradio/mirage-launcher/releases/latest";
const FROM: &str = "https://github.com/felicienradio/mirage-launcher/releases/download/";
const MOST: u64 = 300 * 1024 * 1024;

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

pub struct Found {
    pub version: String,
    url: String,
    size: u64,
    sha256: String,
}

/// `0.9.1` ou `v0.9.1` en nombres ; rien d'autre n'est une version.
pub fn key(version: &str) -> Option<[u64; 3]> {
    let mut parts = version.strip_prefix('v').unwrap_or(version).split('.');
    let key = [parts.next()?.parse().ok()?, parts.next()?.parse().ok()?, parts.next()?.parse().ok()?];
    parts.next().is_none().then_some(key)
}

/// Ce qu'une version publiée propose à un Mirage `current` : son installateur, si elle est plus récente.
fn pick(release: Release, current: &str) -> Result<Option<Found>, String> {
    let (Some(new), Some(have)) = (key(&release.tag_name), key(current)) else { return Ok(None) };
    if new <= have {
        return Ok(None);
    }
    let version = release.tag_name.trim_start_matches('v').to_owned();
    let name = plateforme::update_name(&version);
    let Some(asset) = release.assets.into_iter().find(|a| a.name == name) else {
        // Une version sortie sans son AppImage : pas de mise à jour sous Linux, et pas une panne.
        return if plateforme::LINUX { Ok(None) } else { Err("update_no_file".into()) };
    };
    let sha256 = asset.digest.as_deref().and_then(|d| d.strip_prefix("sha256:")).filter(|h| h.len() == 64 && h.bytes().all(|b| b.is_ascii_hexdigit())).ok_or("update_no_hash")?.to_lowercase();
    if asset.browser_download_url != format!("{FROM}{}/{name}", release.tag_name) || asset.size == 0 || asset.size > MOST {
        return Err("update_no_file".into());
    }
    Ok(Some(Found { version, url: asset.browser_download_url, size: asset.size, sha256 }))
}

/// La version plus récente que celle-ci, s'il y en a une de publiée.
pub fn check() -> Result<Option<Found>, String> {
    let c = crate::engine::client()?;
    let release = c
        .get(LATEST)
        .timeout(std::time::Duration::from_secs(20))
        .send()
        .and_then(|r| r.error_for_status())
        .and_then(|r| r.json::<Release>())
        .map_err(|e| format!("network: {e}"))?;
    pick(release, env!("CARGO_PKG_VERSION"))
}

/// Télécharge l'installateur dans `dir` ; il n'y reste que s'il est entier et conforme.
pub fn fetch(found: &Found, dir: &Path, progress: &dyn Fn(u64, u64)) -> Result<PathBuf, String> {
    let c = crate::engine::client()?;
    let _ = fs::remove_dir_all(dir);
    fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    let part = dir.join("installateur.part");
    let done = (|| -> Result<(), String> {
        let mut resp = c.get(&found.url).send().and_then(|r| r.error_for_status()).map_err(|e| format!("network: {e}"))?;
        let mut file = fs::File::create(&part).map_err(|e| e.to_string())?;
        let mut hasher = Sha256::new();
        let (mut got, mut buf, mut first) = (0u64, vec![0u8; 256 * 1024], true);
        loop {
            let n = resp.read(&mut buf).map_err(|e| format!("network: {e}"))?;
            if n == 0 {
                break;
            }
            if first && !buf[..n].starts_with(plateforme::UPDATE_MAGIC) {
                return Err("bad_download".into());
            }
            first = false;
            got += n as u64;
            if got > found.size {
                return Err("bad_download".into());
            }
            hasher.update(&buf[..n]);
            file.write_all(&buf[..n]).map_err(|e| e.to_string())?;
            progress(got, found.size);
        }
        file.sync_all().map_err(|e| e.to_string())?;
        if got != found.size || hex::encode(hasher.finalize()) != found.sha256 {
            return Err("bad_download".into());
        }
        Ok(())
    })();
    if let Err(e) = done {
        let _ = fs::remove_file(&part);
        return Err(e);
    }
    let file = dir.join(plateforme::update_name(&found.version));
    fs::rename(&part, &file).map_err(|e| e.to_string())?;
    Ok(file)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn release(tag: &str, name: &str, digest: Option<&str>, url: &str) -> Release {
        Release { tag_name: tag.into(), assets: vec![Asset { name: name.into(), size: 10, browser_download_url: url.into(), digest: digest.map(Into::into) }] }
    }

    #[test]
    fn only_a_newer_checked_installer_from_our_releases_is_taken() {
        let hash = format!("sha256:{}", "ab".repeat(32));
        let url = format!("{FROM}v0.9.1/{}", plateforme::update_name("0.9.1"));
        let good = || release("v0.9.1", &plateforme::update_name("0.9.1"), Some(&hash), &url);
        assert_eq!(pick(good(), "0.9.0").unwrap().unwrap().version, "0.9.1");
        assert!(pick(good(), "0.9.1").unwrap().is_none());
        assert!(pick(good(), "0.10.0").unwrap().is_none());
        assert!(pick(release("v0.10.0", &plateforme::update_name("0.10.0"), Some(&hash), &format!("{FROM}v0.10.0/{}", plateforme::update_name("0.10.0"))), "0.9.9").unwrap().is_some());
        // Une version d'essai n'est pas une version.
        assert!(pick(release("v0.9.1-essai14", &plateforme::update_name("0.9.1"), Some(&hash), &url), "0.9.0").unwrap().is_none());
        // Sans empreinte, sans le bon fichier ou d'ailleurs : refusé.
        assert!(pick(release("v0.9.1", &plateforme::update_name("0.9.1"), None, &url), "0.9.0").is_err());
        let other = pick(release("v0.9.1", "autre.exe", Some(&hash), &url), "0.9.0");
        assert!(if plateforme::LINUX { matches!(other, Ok(None)) } else { other.is_err() });
        assert!(pick(release("v0.9.1", &plateforme::update_name("0.9.1"), Some(&hash), &format!("https://example.com/{}", plateforme::update_name("0.9.1"))), "0.9.0").is_err());
    }
}
