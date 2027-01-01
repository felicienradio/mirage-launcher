// SPDX-License-Identifier: GPL-3.0-or-later
//! Nettoyage : ce que d'anciens launchers et moteurs ont laissé sur ce PC (moteurs, jeu préparé, pipelines, shaders,
//! et les sauvegardes rangées avec eux). Mirage montre ce qu'il trouve et sa taille ; rien n'est supprimé sans que
//! le joueur l'ait coché puis confirmé. Les dossiers viennent d'une liste fixe : l'interface ne donne que leur nom.
use std::fs;
use std::path::{Path, PathBuf};

use serde::Serialize;

#[derive(Serialize)]
pub struct Found {
    pub id: &'static str,
    pub name: &'static str,
    pub path: String,
    pub bytes: u64,
    /// Des sauvegardes sont rangées dans ce dossier : elles partiraient avec lui.
    pub saves: bool,
}

/// (nom court, nom montré, dossier). `local` : %LOCALAPPDATA% ; `roaming` : %APPDATA%.
fn places() -> Vec<(&'static str, &'static str, PathBuf)> {
    let local = dirs::data_local_dir().unwrap_or_default();
    let roaming = dirs::config_dir().unwrap_or_default();
    if crate::plateforme::LINUX {
        let cache = dirs::cache_dir().unwrap_or_default();
        return vec![("pengvin", "PengVIn", local.join("PengVIn")), ("pengvin-cache", "PengVIn · cache", cache.join("PengVIn"))];
    }
    vec![
        ("vodka", "VODKA", local.join("VODKA")),
        ("vodka-data", "VODKA · jeu préparé et pipelines", local.join("app.skuza.vodka")),
        ("vodka-roaming", "VODKA · réglages", roaming.join("app.skuza.vodka")),
        ("larp", "LARP", local.join("larp")),
        ("victory", "VIctory", local.join("victory")),
        ("victory-data", "VIctory · moteurs et pipelines", local.join("VIctory")),
        ("pastis", "Pastis Launcher", local.join("PastisLauncher")),
        ("julia", "Julia's Launcher", local.join("JuliasLauncher")),
        ("suspect", "Suspect", local.join("Suspect")),
    ]
}

fn size(dir: &Path) -> u64 {
    let Ok(entries) = fs::read_dir(dir) else { return 0 };
    entries.flatten().map(|e| match e.file_type() {
        Ok(t) if t.is_symlink() => 0,
        Ok(t) if t.is_dir() => size(&e.path()),
        Ok(t) if t.is_file() => e.metadata().map_or(0, |m| m.len()),
        _ => 0,
    }).sum()
}

/// Un dossier `saves` quelque part dans les quatre premiers niveaux.
fn has_saves(dir: &Path, depth: u8) -> bool {
    let Ok(entries) = fs::read_dir(dir) else { return false };
    entries.flatten().any(|e| match e.file_type() {
        Ok(t) if t.is_dir() && !t.is_symlink() => e.file_name().to_string_lossy().eq_ignore_ascii_case("saves") && fs::read_dir(e.path()).is_ok_and(|mut d| d.next().is_some()) || (depth > 0 && has_saves(&e.path(), depth - 1)),
        _ => false,
    })
}

fn lower(p: &Path) -> String {
    let mut s = p.display().to_string().to_lowercase().replace('/', "\\");
    while s.ends_with('\\') {
        s.pop();
    }
    s
}

/// `a` est `b`, ou l'un est dans l'autre.
fn related(a: &Path, b: &Path) -> bool {
    let (a, b) = (lower(a), lower(b));
    !a.is_empty() && !b.is_empty() && (a == b || a.starts_with(&format!("{b}\\")) || b.starts_with(&format!("{a}\\")))
}

/// Ce qui peut partir : les dossiers de la liste qui existent, sauf ceux qui touchent à ce que Mirage utilise (`kept`).
fn allowed(kept: &[PathBuf]) -> Vec<(&'static str, &'static str, PathBuf)> {
    places().into_iter().filter(|(_, _, p)| p.is_dir() && !fs::symlink_metadata(p).is_ok_and(|m| m.file_type().is_symlink()) && !kept.iter().any(|k| related(p, k))).collect()
}

pub fn scan(kept: &[PathBuf]) -> Vec<Found> {
    allowed(kept).into_iter().map(|(id, name, p)| Found { id, name, path: p.display().to_string(), bytes: size(&p), saves: has_saves(&p, 4) }).collect()
}

/// Supprime pour de bon les dossiers nommés. Rend la place gagnée et ce qui n'a pas pu partir.
pub fn delete(ids: &[String], kept: &[PathBuf]) -> (u64, Vec<String>) {
    let (mut freed, mut failed) = (0, Vec::new());
    for (id, name, p) in allowed(kept) {
        if !ids.iter().any(|i| i == id) {
            continue;
        }
        let bytes = size(&p);
        match fs::remove_dir_all(&p) {
            Ok(()) => freed += bytes,
            Err(e) => {
                freed += bytes.saturating_sub(size(&p));
                failed.push(format!("{name}: {e}"));
            }
        }
    }
    (freed, failed)
}
