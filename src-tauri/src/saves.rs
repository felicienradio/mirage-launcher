// SPDX-License-Identifier: GPL-3.0-or-later
//! Les parties : plusieurs jeux de sauvegardes, dont un seul est en place dans le jeu à la fois.
//! Native range les sauvegardes dans `home\data\7952987A\saves\<joueur>\<service>\<conteneur>~<empreinte>` ;
//! les conteneurs de l'histoire s'appellent `SARC` et quatre chiffres, `Player` est le profil.
//!
//! Rien n'est perdu en changeant de partie : celle en place est d'abord copiée en entier dans
//! `Mirage\parties\<id>\saves`, puis seulement remplacée. Jamais pendant que le jeu tourne.
//! Suit `launcher/src-tauri/src/saves.rs` du launcher de Suspect (GPL-3.0).

use serde::{Deserialize, Serialize};
use std::fs;
use std::path::{Path, PathBuf};

pub const TITLE: &str = "7952987A";

pub struct Places {
    /// Les sauvegardes que le jeu lit.
    pub live: PathBuf,
    /// Les parties gardées par Mirage.
    pub library: PathBuf,
}

#[derive(Serialize, Deserialize, Default, Clone)]
#[serde(default)]
pub struct Meta {
    pub name: String,
    pub created: u64,
    pub play_secs: u64,
    pub last_played: u64,
}

#[derive(Serialize)]
pub struct Party {
    pub id: String,
    pub name: String,
    active: bool,
    created: u64,
    /// Compté par Mirage, depuis qu'il lance le jeu.
    play_secs: u64,
    last_played: u64,
    /// Les emplacements de sauvegarde de l'histoire.
    slots: usize,
    bytes: u64,
}

fn plain_dir(path: &Path) -> bool {
    fs::symlink_metadata(path).is_ok_and(|m| m.is_dir() && !m.file_type().is_symlink())
}

fn subdirs(path: &Path) -> Vec<PathBuf> {
    let Ok(entries) = fs::read_dir(path) else { return Vec::new() };
    let mut out: Vec<PathBuf> = entries.flatten().map(|e| e.path()).filter(|p| plain_dir(p)).collect();
    out.sort();
    out
}

fn name_of(path: &Path) -> String {
    path.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default()
}

fn containers(saves: &Path) -> Vec<PathBuf> {
    subdirs(saves).iter().flat_map(|user| subdirs(user)).flat_map(|service| subdirs(&service)).collect()
}

fn slot(container: &str) -> bool {
    container.split_once('~').is_some_and(|(name, hash)| {
        name.strip_prefix("SARC").is_some_and(|d| d.len() == 4 && d.bytes().all(|b| b.is_ascii_digit())) && !hash.is_empty() && hash.bytes().all(|b| b.is_ascii_hexdigit())
    })
}

/// Le profil part avec l'histoire quand elle recommence à zéro ; les réglages du jeu restent.
fn story(container: &str) -> bool {
    slot(container) || container.starts_with("Player~")
}

fn size(dir: &Path) -> u64 {
    let Ok(entries) = fs::read_dir(dir) else { return 0 };
    entries.flatten().map(|e| match e.file_type() {
        Ok(t) if t.is_dir() => size(&e.path()),
        Ok(t) if t.is_file() => e.metadata().map_or(0, |m| m.len()),
        _ => 0,
    }).sum()
}

/// Copie un dossier en entier ; les liens ne sont pas suivis.
fn copy_whole(from: &Path, to: &Path) -> Result<(), String> {
    fs::create_dir_all(to).map_err(|e| format!("{}: {e}", to.display()))?;
    for entry in fs::read_dir(from).map_err(|e| format!("{}: {e}", from.display()))?.flatten() {
        let (path, target) = (entry.path(), to.join(entry.file_name()));
        match entry.file_type() {
            Ok(t) if t.is_dir() => copy_whole(&path, &target)?,
            Ok(t) if t.is_file() => {
                fs::copy(&path, &target).map_err(|e| format!("{}: {e}", path.display()))?;
            }
            _ => {}
        }
    }
    Ok(())
}

fn clear(dir: &Path) -> Result<(), String> {
    if dir.exists() {
        fs::remove_dir_all(dir).map_err(|e| format!("{}: {e}", dir.display()))?;
    }
    Ok(())
}

fn valid(id: &str) -> bool {
    id.len() > 1 && id.starts_with('p') && id[1..].bytes().all(|b| b.is_ascii_digit())
}

fn meta_path(p: &Places, id: &str) -> PathBuf {
    p.library.join(id).join("partie.json")
}

fn read_meta(p: &Places, id: &str) -> Meta {
    fs::read(meta_path(p, id)).ok().and_then(|b| serde_json::from_slice(&b).ok()).unwrap_or_default()
}

fn write_meta(p: &Places, id: &str, meta: &Meta) -> Result<(), String> {
    fs::create_dir_all(p.library.join(id)).map_err(|e| e.to_string())?;
    fs::write(meta_path(p, id), serde_json::to_vec_pretty(meta).map_err(|e| e.to_string())?).map_err(|e| e.to_string())
}

fn clean_name(name: &str) -> String {
    let name: String = name.trim().chars().filter(|c| !c.is_control()).take(40).collect();
    if name.is_empty() { "Partie".into() } else { name }
}

fn exists(p: &Places, id: &str) -> bool {
    valid(id) && meta_path(p, id).is_file()
}

/// Une partie neuve, sans sauvegarde. Rend son identifiant.
fn make(p: &Places, name: &str, now: u64) -> Result<String, String> {
    let mut n = now;
    while p.library.join(format!("p{n}")).exists() {
        n += 1;
    }
    let id = format!("p{n}");
    write_meta(p, &id, &Meta { name: clean_name(name), created: now, ..Meta::default() })?;
    Ok(id)
}

/// La partie en place : celle notée, sinon une première partie faite pour les sauvegardes déjà là.
pub fn active(p: &Places, noted: &str, now: u64) -> Result<String, String> {
    if exists(p, noted) {
        return Ok(noted.into());
    }
    make(p, "Partie principale", now)
}

/// Copie les sauvegardes en place dans la partie `id`. Sans sauvegarde en place, la copie d'avant reste.
pub fn snapshot(p: &Places, id: &str) -> Result<(), String> {
    if !valid(id) || containers(&p.live).is_empty() {
        return Ok(());
    }
    let dir = p.library.join(id);
    let (cur, next, old) = (dir.join("saves"), dir.join("saves.next"), dir.join("saves.old"));
    clear(&next)?;
    clear(&old)?;
    copy_whole(&p.live, &next)?;
    if cur.exists() {
        fs::rename(&cur, &old).map_err(|e| e.to_string())?;
    }
    if let Err(e) = fs::rename(&next, &cur) {
        let _ = fs::rename(&old, &cur);
        return Err(e.to_string());
    }
    let _ = fs::remove_dir_all(&old);
    Ok(())
}

pub fn list(p: &Places, active: &str) -> Vec<Party> {
    let mut out: Vec<Party> = subdirs(&p.library)
        .iter()
        .map(|d| name_of(d))
        .filter(|id| exists(p, id))
        .map(|id| {
            let meta = read_meta(p, &id);
            let is_active = id == active;
            // La partie en place se lit dans le jeu ; les autres dans leur copie.
            let dir = if is_active { p.live.clone() } else { p.library.join(&id).join("saves") };
            Party { name: meta.name, active: is_active, created: meta.created, play_secs: meta.play_secs, last_played: meta.last_played, slots: containers(&dir).iter().filter(|c| slot(&name_of(c))).count(), bytes: size(&dir), id }
        })
        .collect();
    out.sort_by_key(|party| (!party.active, std::cmp::Reverse(party.last_played.max(party.created))));
    out
}

/// Met la partie `id` en place dans le jeu ; celle d'avant est copiée d'abord.
pub fn activate(p: &Places, from: &str, id: &str) -> Result<(), String> {
    if !exists(p, id) {
        return Err("no_party".into());
    }
    if from == id {
        return Ok(());
    }
    snapshot(p, from)?;
    let copy = p.library.join(id).join("saves");
    if containers(&copy).is_empty() {
        // Une partie neuve : l'histoire recommence à zéro, les réglages du jeu restent.
        for c in containers(&p.live).iter().filter(|c| story(&name_of(c))) {
            fs::remove_dir_all(c).map_err(|e| format!("{}: {e}", c.display()))?;
        }
        return Ok(());
    }
    let (next, before) = (p.live.with_extension("next"), p.live.with_extension("before"));
    clear(&next)?;
    clear(&before)?;
    copy_whole(&copy, &next)?;
    let had = p.live.exists();
    if had {
        fs::rename(&p.live, &before).map_err(|e| e.to_string())?;
    }
    if let Err(e) = fs::rename(&next, &p.live) {
        if had {
            let _ = fs::rename(&before, &p.live);
        }
        let _ = fs::remove_dir_all(&next);
        return Err(e.to_string());
    }
    // Déjà copiée dans sa partie par `snapshot`.
    let _ = fs::remove_dir_all(&before);
    Ok(())
}

/// Une partie neuve, mise en place tout de suite. Rend son identifiant.
pub fn create(p: &Places, from: &str, name: &str, now: u64) -> Result<String, String> {
    let id = make(p, name, now)?;
    activate(p, from, &id)?;
    Ok(id)
}

pub fn rename(p: &Places, id: &str, name: &str) -> Result<(), String> {
    if !exists(p, id) {
        return Err("no_party".into());
    }
    write_meta(p, id, &Meta { name: clean_name(name), ..read_meta(p, id) })
}

/// Efface la partie `id` et ses sauvegardes gardées, pour de bon. Celle en place dans le jeu ne s'efface pas : il faut d'abord jouer avec une autre.
pub fn delete(p: &Places, active: &str, id: &str) -> Result<(), String> {
    if !exists(p, id) {
        return Err("no_party".into());
    }
    if id == active {
        return Err("party_active".into());
    }
    let dir = p.library.join(id);
    fs::remove_dir_all(&dir).map_err(|e| format!("{}: {e}", dir.display()))
}

/// Une copie de la partie `id`, sous un autre nom.
pub fn duplicate(p: &Places, active: &str, id: &str, now: u64) -> Result<String, String> {
    if !exists(p, id) {
        return Err("no_party".into());
    }
    if id == active {
        snapshot(p, id)?;
    }
    let meta = read_meta(p, id);
    let new = make(p, &format!("{} (copie)", meta.name), now)?;
    let from = p.library.join(id).join("saves");
    if plain_dir(&from) {
        copy_whole(&from, &p.library.join(&new).join("saves"))?;
    }
    write_meta(p, &new, &Meta { play_secs: meta.play_secs, last_played: meta.last_played, ..read_meta(p, &new) })?;
    Ok(new)
}

/// Après une session : le temps joué s'ajoute à la partie en place, qui est copiée.
pub fn after_session(p: &Places, id: &str, secs: u64, now: u64) {
    if !exists(p, id) {
        return;
    }
    let meta = read_meta(p, id);
    let _ = write_meta(p, id, &Meta { play_secs: meta.play_secs + secs, last_played: now, ..meta });
    let _ = snapshot(p, id);
}

