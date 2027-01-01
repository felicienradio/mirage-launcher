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
    let mut out: Vec<PathBuf> = entries.flatten().filter(|e| e.file_type().is_ok_and(|t| t.is_dir() && !t.is_symlink())).map(|e| e.path()).collect();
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


// ---------------------------------------------------------------- venir d'un autre launcher
// Les autres launchers rangent les sauvegardes comme Mirage (`…\7952987A\saves\<joueur>\<service>\<conteneur>`).
// Suit l'import du launcher de Suspect (GPL-3.0). Rien n'est changé dans le dossier d'origine : il est lu et copié.

/// Le joueur et le service du moteur, quand Mirage n'a encore aucune sauvegarde.
const USER: &str = "0009000000000001";
const SERVICE: &str = "00000000-0000-0000-0000-00007952987a";
/// Une sauvegarde fait quelques Mo : au-delà, ce n'en est pas une.
const MOST_BYTES: u64 = 1 << 30;
const MOST_FILES: usize = 20_000;
const MOST_DIRS: usize = 40_000;

/// Un dossier de conteneurs trouvé chez un autre launcher.
#[derive(Clone)]
pub struct Source {
    pub name: String,
    pub dir: PathBuf,
    pub slots: usize,
    /// La date de son fichier le plus récent.
    pub last: u64,
}

const LAUNCHERS: [(&str, &str); 14] = [
    ("tequila", "Tequila"), ("vodka", "VODKA"), ("larp", "LARP"), ("lmb", "LARP"), ("victory", "VIctory"), ("suspect", "Suspect"), ("pastis", "Pastis"),
    ("julia", "Julia's Launcher"), ("coroq", "Coroq"), ("kelvaroq", "Kelvaroq"), ("darner", "Darner"), ("virage", "Virage"), ("whiskey", "Whiskey"), ("pengvin", "PengVIn"),
];

fn launcher(name: &str) -> Option<&'static str> {
    let name = name.to_lowercase();
    LAUNCHERS.iter().find(|(word, _)| name.contains(word)).map(|(_, shown)| *shown)
}

/// Un conteneur que le jeu écrit : une sauvegarde, le profil ou les réglages.
fn known(container: &str) -> bool {
    slot(container) || container.split_once('~').is_some_and(|(kind, hash)| (kind == "Player" || kind == "SettingsProfileSettings") && !hash.is_empty() && hash.bytes().all(|b| b.is_ascii_hexdigit()))
}

/// Des milliers de dossiers sans sauvegarde : les parcourir prendrait trop de temps.
fn dull(name: &str) -> bool {
    let name = name.to_lowercase();
    ["cache", "webview", "ebwebview", "logs", "shader", "pipelines", "crash", "node_modules"].iter().any(|w| name.starts_with(w))
}

/// Le dossier des données, quand le joueur l'a mis ailleurs (Tequila et VODKA : `dataDir` de `launcher-config.json`).
fn moved(home: &Path) -> Option<PathBuf> {
    let file: serde_json::Value = serde_json::from_slice(&fs::read(home.join("launcher-config.json")).ok()?).ok()?;
    let dir = file.get("dataDir").or_else(|| file.get("paths")?.get("dataDir"))?.as_str()?.trim();
    (!dir.is_empty()).then(|| home.join(dir)).filter(|d| plain_dir(d))
}

/// Les dossiers qui contiennent directement des sauvegardes de l'histoire.
fn groups(dir: &Path, depth: usize, left: &mut usize, out: &mut Vec<PathBuf>) {
    if *left == 0 {
        return;
    }
    *left -= 1;
    let inside = subdirs(dir);
    if inside.iter().any(|d| slot(&name_of(d))) {
        out.push(dir.to_path_buf());
        return;
    }
    if depth > 0 {
        // (Dans le dossier du jeu, seules les sauvegardes comptent.)
        let title = name_of(dir).eq_ignore_ascii_case(TITLE);
        inside.iter().filter(|d| if title { name_of(d).eq_ignore_ascii_case("saves") } else { !known(&name_of(d)) && !dull(&name_of(d)) }).for_each(|d| groups(d, depth - 1, left, out));
    }
}

/// Celles qu'un moteur lit, et pas une copie de secours d'un launcher.
fn in_place(dir: &Path) -> bool {
    let parts: Vec<String> = dir.components().map(|c| c.as_os_str().to_string_lossy().to_lowercase()).collect();
    parts.windows(2).any(|w| w[0].eq_ignore_ascii_case(TITLE) && w[1] == "saves")
}

fn newest(dir: &Path) -> u64 {
    let Ok(entries) = fs::read_dir(dir) else { return 0 };
    entries.flatten().map(|e| match e.file_type() {
        Ok(t) if t.is_dir() => newest(&e.path()),
        Ok(t) if t.is_file() => e.metadata().and_then(|m| m.modified()).ok().and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok()).map_or(0, |d| d.as_secs()),
        _ => 0,
    }).max().unwrap_or(0)
}

fn source(dir: PathBuf, name: String) -> Source {
    Source { name, slots: subdirs(&dir).iter().filter(|c| slot(&name_of(c))).count(), last: newest(&dir), dir }
}

fn inside(dir: &Path, kept: &[PathBuf]) -> bool {
    let real = |p: &Path| p.canonicalize().unwrap_or_else(|_| p.to_path_buf());
    let dir = real(dir);
    kept.iter().any(|k| dir.starts_with(real(k)))
}

/// Les sauvegardes des autres launchers, dans les dossiers `roots` (%APPDATA%, %LOCALAPPDATA%). `kept` : ce qui est à Mirage.
pub fn elsewhere(roots: &[PathBuf], kept: &[PathBuf]) -> Vec<Source> {
    let mut out: Vec<Source> = Vec::new();
    for (home, name) in roots.iter().flat_map(|r| subdirs(r)).filter_map(|d| launcher(&name_of(&d)).map(|n| (d, n))) {
        let (mut found, mut left) = (Vec::new(), MOST_DIRS);
        groups(&home, 9, &mut left, &mut found);
        if let Some(data) = moved(&home) {
            groups(&data, 5, &mut left, &mut found);
        }
        out.extend(found.into_iter().filter(|d| in_place(d) && !inside(d, kept)).map(|d| source(d, name.into())));
    }
    out.sort_by_key(|s| std::cmp::Reverse(s.last));
    let mut seen = std::collections::HashSet::new();
    out.retain(|s| seen.insert(s.dir.canonicalize().unwrap_or_else(|_| s.dir.clone())));
    out
}

/// Les sauvegardes d'un dossier choisi par le joueur : celles en place d'abord, sinon des copies, les plus récentes.
pub fn chosen(dir: &Path, kept: &[PathBuf]) -> Result<Vec<Source>, String> {
    // (Le joueur peut avoir choisi une sauvegarde elle-même : c'est le dossier au-dessus qui compte.)
    let dir = if known(&name_of(dir)) { dir.parent().unwrap_or(dir) } else { dir };
    if inside(dir, kept) {
        return Err("save_ours".into());
    }
    let (mut found, mut left) = (Vec::new(), MOST_DIRS);
    groups(dir, 12, &mut left, &mut found);
    found.retain(|d| !inside(d, kept));
    if found.iter().any(|d| in_place(d)) {
        found.retain(|d| in_place(d));
    }
    if found.is_empty() {
        return Err("no_save".into());
    }
    let mut out: Vec<Source> = found
        .into_iter()
        .map(|d| {
            // Le nom du launcher s'il se lit dans le chemin, du plus près au plus loin ; sinon celui du dossier choisi.
            let name = d.ancestors().find_map(|a| launcher(&name_of(a))).map(String::from).unwrap_or_else(|| name_of(dir));
            source(d, name)
        })
        .collect();
    out.sort_by_key(|s| std::cmp::Reverse(s.last));
    out.truncate(12);
    Ok(out)
}

fn fits(dir: &Path, files: &mut usize, bytes: &mut u64) -> Result<(), String> {
    for e in fs::read_dir(dir).map_err(|e| format!("{}: {e}", dir.display()))? {
        let e = e.map_err(|e| e.to_string())?;
        let kind = e.file_type().map_err(|e| e.to_string())?;
        if kind.is_symlink() {
            return Err("save_odd".into());
        } else if kind.is_dir() {
            fits(&e.path(), files, bytes)?;
        } else {
            *files += 1;
            *bytes += e.metadata().map_err(|e| e.to_string())?.len();
        }
        if *files > MOST_FILES || *bytes > MOST_BYTES {
            return Err("save_odd".into());
        }
    }
    Ok(())
}

/// Copie `from` dans une partie neuve, qui n'est pas mise en place : le joueur choisit ensuite de jouer avec. L'histoire
/// et le profil viennent de là ; les réglages du jeu restent ceux de Mirage quand il en a.
pub fn import(p: &Places, from: &Source, now: u64) -> Result<String, String> {
    let theirs: Vec<PathBuf> = subdirs(&from.dir).into_iter().filter(|c| known(&name_of(c))).collect();
    if !theirs.iter().any(|c| slot(&name_of(c))) {
        return Err("no_save".into());
    }
    let (mut files, mut bytes) = (0, 0);
    theirs.iter().try_for_each(|c| fits(c, &mut files, &mut bytes))?;
    let ours = containers(&p.live);
    let service = ours.first().and_then(|c| c.parent()).and_then(|s| Some(Path::new(&name_of(s.parent()?)).join(name_of(s)))).unwrap_or_else(|| Path::new(USER).join(SERVICE));
    let settings: Vec<&PathBuf> = ours.iter().filter(|c| !story(&name_of(c))).collect();
    let kind = |c: &Path| name_of(c).split('~').next().unwrap_or_default().to_string();
    let keep = theirs.iter().filter(|c| story(&name_of(c)) || !settings.iter().any(|s| kind(s) == kind(c)));

    let id = make(p, &from.name, now)?;
    let dir = p.library.join(&id);
    let place = dir.join("saves").join(service);
    let done = keep.chain(settings.iter().copied()).try_for_each(|c| copy_whole(c, &place.join(name_of(c))));
    if let Err(e) = done.and_then(|()| write_meta(p, &id, &Meta { last_played: from.last, ..read_meta(p, &id) })) {
        let _ = fs::remove_dir_all(&dir);
        return Err(e);
    }
    Ok(id)
}

#[cfg(test)]
mod tests {
    use super::*;

    const SLOT: &str = "SARC0015~f3ad35e1a05a7da0";
    const PLAYER: &str = "Player~333dc56ddffd8ea0";
    const SETTINGS: &str = "SettingsProfileSettings~0b4e25fca06268d0";

    fn put(service: &Path, container: &str, what: &str) {
        let v = service.join(container).join("v3");
        fs::create_dir_all(&v).unwrap();
        fs::write(v.join("0"), what).unwrap();
    }
    fn scratch(name: &str) -> (PathBuf, Places) {
        let root = std::env::temp_dir().join(format!("mirage-import-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&root);
        let p = Places { live: root.join("Local/Mirage/native/home/data").join(TITLE).join("saves"), library: root.join("Local/Mirage/parties") };
        fs::create_dir_all(&p.library).unwrap();
        (root, p)
    }
    fn service(data: &Path) -> PathBuf {
        data.join(TITLE).join("saves").join(USER).join(SERVICE)
    }

    #[test]
    fn a_save_comes_from_another_launcher_and_nothing_else_moves() {
        let (root, p) = scratch("vient");
        let (vodka, ours) = (service(&root.join("Roaming/app.skuza.vodka/data")), p.live.join(USER).join(SERVICE));
        for (c, what) in [(SLOT, "ailleurs"), (PLAYER, "profil"), (SETTINGS, "leurs réglages")] {
            put(&vodka, c, what);
        }
        // Des données mises ailleurs par le joueur, et les mêmes trouvées deux fois : une seule ligne.
        let tequila = root.join("Roaming/app.tequila.launcher");
        put(&service(&root.join("ailleurs")), SLOT, "loin");
        fs::create_dir_all(&tequila).unwrap();
        fs::write(tequila.join("launcher-config.json"), r#"{"dataDir":"../../ailleurs"}"#).unwrap();
        fs::write(root.join("Roaming/app.skuza.vodka/launcher-config.json"), r#"{"dataDir":"data"}"#).unwrap();
        put(&service(&vodka.join("cache/data")), SLOT, "cache");
        // Une copie de secours de Suspect et un dossier sans rapport : pas proposés.
        put(&root.join("Local/Suspect/launcher/saves/auto-1/saves/a/b"), SLOT, "vieux");
        put(&service(&root.join("Local/Autre/data")), SLOT, "autre");
        put(&ours, SLOT, "chez moi");
        put(&ours, SETTINGS, "mes réglages");
        let kept = [root.join("Local/Mirage")];
        let mut found = elsewhere(&[root.join("Roaming"), root.join("Local")], &kept);
        found.sort_by_key(|s| std::cmp::Reverse(s.name.clone()));
        assert_eq!(found.iter().map(|s| (s.name.as_str(), s.slots)).collect::<Vec<_>>(), [("VODKA", 1), ("Tequila", 1)]);

        let first = active(&p, "", 100).unwrap();
        let id = import(&p, &found[0], 200).unwrap();
        let read = |service: &Path, c: &str| fs::read_to_string(service.join(c).join("v3/0")).ok();
        assert_eq!(read(&ours, SLOT).as_deref(), Some("chez moi"), "rien n'est mis en place sans le joueur");
        activate(&p, &first, &id).unwrap();
        assert_eq!([SLOT, PLAYER, SETTINGS].map(|c| read(&ours, c).unwrap()), ["ailleurs", "profil", "mes réglages"]);
        assert_eq!(read(&vodka, SLOT).as_deref(), Some("ailleurs"), "l'original reste");
        activate(&p, &id, &first).unwrap();
        assert_eq!(read(&ours, SLOT).as_deref(), Some("chez moi"), "la partie d'avant revient");
        fs::remove_dir_all(&root).unwrap();
    }

    #[test]
    fn a_chosen_folder_at_any_level() {
        let (root, p) = scratch("choisi");
        let there = service(&root.join("jeux/Tequila/data"));
        put(&there, SLOT, "x");
        put(&there, SETTINGS, "à eux");
        put(&root.join("jeux/Tequila/copies/1"), SLOT, "copie");
        let kept = [root.join("Local/Mirage")];
        for dir in [root.join("jeux"), root.join("jeux/Tequila"), root.join("jeux/Tequila/data").join(TITLE), there.clone(), there.join(SLOT)] {
            let found = chosen(&dir, &kept).unwrap();
            assert_eq!(found.iter().map(|s| (s.name.as_str(), s.dir.clone())).collect::<Vec<_>>(), [("Tequila", there.clone())], "{}", dir.display());
        }
        fs::create_dir_all(root.join("vide")).unwrap();
        assert_eq!(chosen(&root.join("vide"), &kept).err().as_deref(), Some("no_save"));
        assert_eq!(chosen(&p.library, &kept).err().as_deref(), Some("save_ours"));
        // Mirage neuf, sans aucune sauvegarde : tout vient, réglages compris.
        let first = active(&p, "", 100).unwrap();
        let id = import(&p, &chosen(&there, &kept).unwrap()[0], 200).unwrap();
        activate(&p, &first, &id).unwrap();
        assert!([SLOT, SETTINGS].iter().all(|c| p.live.join(USER).join(SERVICE).join(c).join("v3/0").is_file()));
        fs::remove_dir_all(&root).unwrap();
    }
}
