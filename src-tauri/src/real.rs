// SPDX-License-Identifier: GPL-3.0-or-later
//! Le rendu réaliste : KZIOX Real, pris dans le fichier que le joueur a téléchargé lui-même chez son auteur.
//! Mirage ne contient, ne télécharge et ne redonne aucun fichier de Real. VISE (MIT, github.com/letilav0/VISE), dont
//! Real a besoin, est pris sur sa page de versions, à une version fixe et vérifiée par son empreinte.
//!
//! Trois temps, chacun réversible :
//! 1. `import` : le fichier du joueur est lu, vérifié et rangé dans `Mirage\real\fichiers`. Rien ne s'exécute.
//! 2. `apply` : avant une partie, seul ou en ligne, les fichiers sont posés à côté du moteur. Ce qui était là est mis de côté.
//! 3. `withdraw` : tout ce qui a été posé part, et ce qui était là revient. Fait dès que Real est coupé.
//! Le dossier du jeu n'est jamais ouvert en écriture.

use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::collections::BTreeMap;
use std::fs;
use std::io::{Read, Write};
use std::path::{Component, Path, PathBuf};

/// Les seuls dossiers de Real que VISE lit. Le reste (`.cmd`, lisez-moi, images) n'est pas pris.
const FOLDERS: [&str; 4] = ["scripts", "mods", "plugins", "packages"];
/// Jamais rangés ni lancés : Mirage fait lui-même ce que ces aides feraient.
const REFUSED: [&str; 10] = ["cmd", "bat", "ps1", "exe", "com", "scr", "vbs", "msi", "lnk", "reg"];
const MOST_FILES: usize = 60_000;
const MOST_BYTES: u64 = 12 << 30;
/// Au-dessus : un lien plutôt qu'une copie, pour ne pas prendre deux fois la place.
const LINK_FROM: u64 = 1 << 20;

pub const VISE_VERSION: &str = "1.2.2";
const VISE_URL: &str = "https://github.com/letilav0/VISE/releases/download/v1.2.2/VISE-Runner-Bundle-1.2.2-windows-x64.zip";
const VISE_BYTES: u64 = 19_569_618;
const VISE_SHA256: &str = "06f92c6684e45f3eb51930889db33a2e8033fbecb0dd18bd5c2ab4086c249cdd";
/// Ce que VISE livre et que Mirage ne pose pas : son menu, ses touches, ses exemples. L'interface reste celle de Mirage.
const VISE_LEFT_OUT: [&str; 5] = ["plugins/hello.", "plugins/vise-menu", "plugins/vise-mnk", "plugins/vise-console", "scripts/"];
/// Ce que VISE demande pour s'attacher.
const VISE_NEEDED: [&str; 3] = ["xinput1_4.dll", "vise_core.dll", "plugins/vise-luau.asi"];
/// Les fichiers que le joueur ou VISE change en jeu : sa version est gardée d'une partie à l'autre.
const SOFT: [&str; 3] = ["ini", "json", "cfg"];

#[derive(Serialize, Deserialize, Clone, Default, Debug, PartialEq)]
#[serde(default)]
pub struct Info {
    /// Ce que le joueur a donné : le nom du fichier, sans son dossier, et son empreinte.
    pub name: String,
    pub sha256: String,
    pub files: usize,
    pub bytes: u64,
    /// Les aides (`.cmd`, programmes) laissées de côté.
    pub left_out: usize,
    /// Le contenu parle bien de Real ; sinon Mirage prévient.
    pub known: bool,
}

/// Un fichier rangé : son chemin, sa taille, son empreinte.
type Files = BTreeMap<String, (u64, String)>;

#[derive(Serialize, Deserialize, Default)]
struct Shelf {
    info: Info,
    files: Files,
}

/// Où les fichiers se posent. Sous Windows, tout va à côté du moteur ; sous Linux, le VISE de PengVIn a ses propres dossiers.
#[derive(Clone)]
pub enum Target {
    Runner(PathBuf),
    Pengvin(PathBuf),
}

impl Target {
    fn root(&self) -> &Path {
        match self {
            Self::Runner(p) | Self::Pengvin(p) => p,
        }
    }
    /// La place d'un fichier, sous la racine ; rien si ce système ne sait pas s'en servir.
    fn place(&self, file: &str) -> Option<String> {
        match self {
            Self::Runner(_) => Some(file.to_owned()),
            Self::Pengvin(_) => {
                let (folder, rest) = file.split_once('/')?;
                match folder {
                    "mods" => Some(format!("vise/mods/{rest}")),
                    "scripts" => Some(format!(".pengvin/data/vise/user-scripts/{rest}")),
                    // (Un programme Windows dans un paquet : PengVIn ne le chargerait pas.)
                    "packages" if !windows_program(rest) => Some(format!(".pengvin/data/vise/packages/{rest}")),
                    _ => None,
                }
            }
        }
    }
}

fn windows_program(file: &str) -> bool {
    ["asi", "dll"].contains(&extension(file).as_str())
}

fn extension(file: &str) -> String {
    Path::new(file).extension().map(|e| e.to_string_lossy().to_ascii_lowercase()).unwrap_or_default()
}

pub struct Places {
    dir: PathBuf,
}

impl Places {
    pub fn new(mirage: &Path) -> Self {
        Self { dir: mirage.join("real") }
    }
    fn real(&self) -> PathBuf {
        self.dir.join("fichiers")
    }
    fn vise(&self) -> PathBuf {
        self.dir.join("vise")
    }
    /// Ce que le joueur a changé en jeu dans les petits fichiers de réglages.
    fn kept(&self) -> PathBuf {
        self.dir.join("tes-reglages")
    }
    fn before(&self) -> PathBuf {
        self.dir.join("avant")
    }
    fn journal(&self) -> PathBuf {
        self.dir.join("pose.json")
    }
}

fn shelf(dir: &Path) -> Option<Shelf> {
    serde_json::from_slice(&fs::read(dir.join("liste.json")).ok()?).ok()
}

/// Real est rangé chez Mirage : ce que c'est.
pub fn info(p: &Places) -> Option<Info> {
    shelf(&p.real()).map(|s| s.info)
}

/// La version de VISE en place chez Mirage.
pub fn vise(p: &Places) -> Option<String> {
    shelf(&p.vise()).map(|s| s.info.name)
}

fn io(e: std::io::Error) -> String {
    match e.kind() {
        std::io::ErrorKind::StorageFull => "real_full".into(),
        _ => format!("real_write: {e}"),
    }
}

/// Un chemin d'archive en chemin sûr : relatif, sans `..`, sans lecteur ni nom réservé par Windows. En `/`.
fn safe(name: &str) -> Option<String> {
    let name = name.replace('\\', "/");
    let parts: Vec<&str> = name.split('/').filter(|p| !p.is_empty() && *p != ".").collect();
    let fine = |p: &&str| {
        let stem = p.split('.').next().unwrap_or_default().to_ascii_uppercase();
        let reserved = ["CON", "PRN", "AUX", "NUL"].contains(&stem.as_str()) || (stem.len() == 4 && (stem.starts_with("COM") || stem.starts_with("LPT")) && stem.as_bytes()[3].is_ascii_digit());
        *p != ".." && !reserved && !p.ends_with(['.', ' ']) && !p.chars().any(|c| c.is_control() || ":*?\"<>|".contains(c))
    };
    (!name.starts_with('/') && !parts.is_empty() && parts.iter().all(fine) && name.len() < 400).then(|| parts.join("/"))
}

/// Le dossier de l'archive où sont `scripts`, `mods`… : elle peut tout avoir mis dans un ou deux dossiers à elle.
fn base_of(names: &[String]) -> Option<String> {
    let mut found: Option<(usize, String)> = None;
    for name in names {
        let parts: Vec<&str> = name.split('/').collect();
        // (Le dernier mot est un fichier, pas un dossier.)
        for at in 0..parts.len().saturating_sub(1).min(4) {
            if FOLDERS.contains(&parts[at].to_ascii_lowercase().as_str()) {
                if found.as_ref().is_none_or(|(depth, _)| at < *depth) {
                    found = Some((at, parts[..at].iter().map(|p| format!("{p}/")).collect()));
                }
                break;
            }
        }
    }
    found.map(|(_, base)| base)
}

/// Le nom d'un fichier de Real une fois rangé ; rien s'il n'est pas à prendre. Le premier dossier est en minuscules.
fn wanted(name: &str, base: &str) -> Option<String> {
    let (folder, rest) = name.strip_prefix(base)?.split_once('/')?;
    let folder = folder.to_ascii_lowercase();
    (FOLDERS.contains(&folder.as_str()) && !REFUSED.contains(&extension(rest).as_str())).then(|| format!("{folder}/{rest}"))
}

/// Copie `from` dans `to` en comptant et en prenant l'empreinte.
fn pour(from: &mut dyn Read, to: &Path, most: u64) -> Result<(u64, String), String> {
    if let Some(dir) = to.parent() {
        fs::create_dir_all(dir).map_err(io)?;
    }
    let (mut file, mut hash, mut got, mut buf) = (fs::File::create(to).map_err(io)?, Sha256::new(), 0u64, vec![0u8; 256 * 1024]);
    loop {
        // (Une archive abîmée se voit ici : `zip` vérifie la somme de chaque fichier à la fin de sa lecture.)
        let n = from.read(&mut buf).map_err(|_| "real_bad")?;
        if n == 0 {
            return Ok((got, hex::encode(hash.finalize())));
        }
        got += n as u64;
        if got > most {
            return Err("real_too_big".into());
        }
        hash.update(&buf[..n]);
        file.write_all(&buf[..n]).map_err(io)?;
    }
}

fn sha256_file(path: &Path) -> Result<String, String> {
    let (mut file, mut hash) = (fs::File::open(path).map_err(|_| "real_open")?, Sha256::new());
    std::io::copy(&mut file, &mut hash).map_err(|_| "real_open")?;
    Ok(hex::encode(hash.finalize()))
}

/// Range dans `to` ce que `choose` garde d'une archive, en entier ou pas du tout.
fn unpack(archive: &Path, to: &Path, mut info: Info, choose: &dyn Fn(&[String]) -> Result<Box<dyn Fn(&str) -> Option<String>>, String>, say: &dyn Fn(u64, u64)) -> Result<Info, String> {
    let mut zip = zip::ZipArchive::new(fs::File::open(archive).map_err(|_| "real_open")?).map_err(|_| "real_not_zip")?;
    if zip.len() > MOST_FILES {
        return Err("real_too_big".into());
    }
    let mut names = Vec::new();
    for i in 0..zip.len() {
        let f = zip.by_index_raw(i).map_err(|_| "real_bad")?;
        if !f.is_dir() {
            // Un seul chemin douteux et tout est refusé : une archive honnête n'en a pas.
            if f.is_symlink() {
                return Err("real_unsafe".into());
            }
            names.push(safe(f.name()).ok_or("real_unsafe")?);
        }
    }
    let pick = choose(&names)?;
    let list: Vec<(usize, String, u64)> = (0..zip.len())
        .filter_map(|i| {
            let f = zip.by_index_raw(i).ok()?;
            let name = if f.is_dir() { return None } else { safe(f.name())? };
            Some((i, pick(&name)?, f.size()))
        })
        .collect();
    let total: u64 = list.iter().map(|l| l.2).sum();
    if total > MOST_BYTES {
        return Err("real_too_big".into());
    }
    fresh(to, |new| {
        let (mut files, mut bytes) = (Files::new(), 0);
        for (i, name, size) in list {
            // (Chiffré ou compressé d'une façon que Mirage ne lit pas : le joueur peut l'ouvrir lui-même et donner le dossier.)
            let mut f = zip.by_index(i).map_err(|_| "real_method")?;
            let done = pour(&mut f, &new.join(&name), size)?;
            bytes += done.0;
            add(&mut files, name, done)?;
            say(bytes, total);
        }
        (info.files, info.bytes, info.left_out) = (files.len(), bytes, names.iter().filter(|n| REFUSED.contains(&extension(n).as_str())).count());
        Ok(Shelf { info, files })
    })
}

/// Deux noms qui ne changent que par les majuscules seraient un seul fichier sous Windows.
fn add(files: &mut Files, name: String, what: (u64, String)) -> Result<(), String> {
    match files.insert(name, what) {
        None => Ok(()),
        Some(_) => Err("real_bad".into()),
    }
}

/// Remplit un dossier neuf, puis le met à la place de `to` d'un coup : un essai raté ne laisse rien.
fn fresh(to: &Path, fill: impl FnOnce(&Path) -> Result<Shelf, String>) -> Result<Info, String> {
    let (new, old) = (to.with_extension("nouveau"), to.with_extension("ancien"));
    for dir in [&new, &old] {
        if dir.exists() {
            fs::remove_dir_all(dir).map_err(io)?;
        }
    }
    fs::create_dir_all(&new).map_err(io)?;
    let done = fill(&new).and_then(|shelf| {
        if shelf.files.is_empty() {
            return Err("real_empty".into());
        }
        let mut seen = std::collections::HashSet::new();
        if !shelf.files.keys().all(|n| seen.insert(n.to_lowercase())) {
            return Err("real_bad".into());
        }
        fs::write(new.join("liste.json"), serde_json::to_vec(&shelf).map_err(|e| e.to_string())?).map_err(io)?;
        let had = to.exists();
        if had {
            fs::rename(to, &old).map_err(io)?;
        }
        if let Err(e) = fs::rename(&new, to) {
            if had {
                let _ = fs::rename(&old, to);
            }
            return Err(io(e));
        }
        Ok(shelf.info)
    });
    let _ = fs::remove_dir_all(&new);
    if done.is_ok() {
        let _ = fs::remove_dir_all(&old);
    }
    done
}

fn is_real(names: &[String]) -> bool {
    names.iter().any(|n| n.to_lowercase().contains("kziox"))
}

/// La page où Kziox publie Real. Le joueur télécharge là, dans son navigateur ; Mirage ne fait qu'ouvrir la page.
pub const PAGE: &str = "https://libertycity.net/files/gta-6/252065-kziox-real-3-3-2.html";
/// En dessous, ce n'est pas Real (808 Mo) : un aperçu, un autre petit mod.
const LEAST_BYTES: u64 = 50 << 20;

/// Le `.zip` de Real le plus récent du dossier des téléchargements, et sa taille. Un téléchargement en cours porte un autre nom.
pub fn downloaded(dir: &Path) -> Option<(PathBuf, u64)> {
    fs::read_dir(dir)
        .ok()?
        .flatten()
        .filter_map(|e| {
            let name = e.file_name().to_string_lossy().to_lowercase();
            let meta = e.metadata().ok()?;
            let ours = name.contains("kziox") && name.contains("real") && name.ends_with(".zip") && meta.is_file() && meta.len() >= LEAST_BYTES;
            ours.then(|| Some((meta.modified().ok()?, e.path(), meta.len())))?
        })
        .max()
        .map(|(_, path, bytes)| (path, bytes))
}

/// Range le fichier de Real donné par le joueur : le `.zip` de l'auteur, ou son dossier déjà ouvert.
pub fn import(p: &Places, from: &Path, say: &dyn Fn(u64, u64)) -> Result<Info, String> {
    let mut info = Info { name: from.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default(), ..Info::default() };
    if from.is_dir() {
        return import_dir(p, from, info, say);
    }
    info.sha256 = sha256_file(from)?;
    let given = info.name.clone();
    let known = std::cell::Cell::new(false);
    let mut done = unpack(from, &p.real(), info, &|names| {
        let base = base_of(names).ok_or("real_not_real")?;
        known.set(is_real(names) || is_real(std::slice::from_ref(&given)));
        Ok(Box::new(move |name| wanted(name, &base)))
    }, say)?;
    done.known = known.get();
    note(&p.real(), &done)?;
    Ok(done)
}

fn note(dir: &Path, info: &Info) -> Result<(), String> {
    let mut s = shelf(dir).ok_or("real_bad")?;
    s.info = info.clone();
    fs::write(dir.join("liste.json"), serde_json::to_vec(&s).map_err(|e| e.to_string())?).map_err(io)
}

fn walk(dir: &Path, base: &str, depth: u8, out: &mut Vec<(String, PathBuf, u64)>) -> Result<(), String> {
    if depth == 0 || out.len() > MOST_FILES {
        return Err("real_too_big".into());
    }
    for e in fs::read_dir(dir).map_err(|_| "real_open")?.flatten() {
        let (kind, name) = (e.file_type().map_err(|_| "real_open")?, format!("{base}{}", e.file_name().to_string_lossy()));
        if kind.is_symlink() {
            continue;
        } else if kind.is_dir() {
            walk(&e.path(), &format!("{name}/"), depth - 1, out)?;
        } else if kind.is_file() {
            out.push((name, e.path(), e.metadata().map_or(0, |m| m.len())));
        }
    }
    Ok(())
}

fn import_dir(p: &Places, from: &Path, mut info: Info, say: &dyn Fn(u64, u64)) -> Result<Info, String> {
    let inside = |a: &Path, b: &Path| fs::canonicalize(a).is_ok_and(|a| fs::canonicalize(b).is_ok_and(|b| a.starts_with(b)));
    if inside(from, &p.dir) || inside(&p.dir, from) {
        return Err("real_ours".into());
    }
    let mut found = Vec::new();
    walk(from, "", 24, &mut found)?;
    let names: Vec<String> = found.iter().map(|f| f.0.clone()).collect();
    let base = base_of(&names).ok_or("real_not_real")?;
    let list: Vec<_> = found.iter().filter_map(|(name, path, size)| Some((wanted(&safe(name)?, &base)?, path, *size))).collect();
    let total: u64 = list.iter().map(|l| l.2).sum();
    if total > MOST_BYTES {
        return Err("real_too_big".into());
    }
    info.known = is_real(&names) || is_real(std::slice::from_ref(&info.name));
    info.left_out = names.iter().filter(|n| REFUSED.contains(&extension(n).as_str())).count();
    fresh(&p.real(), |new| {
        let mut files = Files::new();
        for (name, path, _) in list {
            let done = pour(&mut fs::File::open(path).map_err(|_| "real_open")?, &new.join(&name), MOST_BYTES)?;
            info.bytes += done.0;
            add(&mut files, name, done)?;
            say(info.bytes, total);
        }
        info.files = files.len();
        Ok(Shelf { info, files })
    })
}

/// Range VISE depuis son archive officielle, sauf son menu, ses touches et ses exemples. Ses aides de script restent.
fn unpack_vise(p: &Places, archive: &Path) -> Result<(), String> {
    unpack(archive, &p.vise(), Info { name: VISE_VERSION.into(), known: true, ..Info::default() }, &|names| {
        // Tout est dans un seul dossier.
        let base = names.iter().find_map(|n| n.strip_suffix("vise_core.dll")).ok_or("vise_bad")?.to_owned();
        if !VISE_NEEDED.iter().all(|need| names.contains(&format!("{base}{need}"))) {
            return Err("vise_bad".into());
        }
        Ok(Box::new(move |name| {
            let name = name.strip_prefix(&base)?;
            let low = name.to_ascii_lowercase();
            let out = VISE_LEFT_OUT.iter().any(|x| low.starts_with(x)) && !low.starts_with("scripts/lib/");
            let useful = !low.contains('/') && ["dll", "ini"].contains(&extension(&low).as_str()) || low == "vise-bundle.json" || ["plugins/", "profiles/", "scripts/lib/"].iter().any(|d| low.starts_with(d));
            (!out && useful && !REFUSED.contains(&extension(&low).as_str())).then(|| name.to_owned())
        }))
    }, &|_, _| {})
    .map(drop)
}

/// Prend VISE sur sa page officielle, s'il n'est pas déjà là. Taille et empreinte sont celles relevées par Mirage.
pub fn fetch_vise(p: &Places, say: &dyn Fn(u64, u64)) -> Result<(), String> {
    if vise(p).as_deref() == Some(VISE_VERSION) {
        return Ok(());
    }
    fs::create_dir_all(&p.dir).map_err(io)?;
    let part = p.dir.join("vise.zip.part");
    let done = (|| {
        let mut resp = crate::engine::client()?.get(VISE_URL).send().and_then(|r| r.error_for_status()).map_err(|e| format!("network: {e}"))?;
        let (mut file, mut hash, mut got, mut buf) = (fs::File::create(&part).map_err(io)?, Sha256::new(), 0u64, vec![0u8; 256 * 1024]);
        loop {
            let n = resp.read(&mut buf).map_err(|e| format!("network: {e}"))?;
            if n == 0 {
                break;
            }
            got += n as u64;
            if got > VISE_BYTES {
                return Err("bad_download".to_owned());
            }
            hash.update(&buf[..n]);
            file.write_all(&buf[..n]).map_err(io)?;
            say(got, VISE_BYTES);
        }
        drop(file);
        if got != VISE_BYTES || hex::encode(hash.finalize()) != VISE_SHA256 {
            return Err("bad_download".into());
        }
        unpack_vise(p, &part)
    })();
    let _ = fs::remove_file(&part);
    done
}

// ---------------------------------------------------------------- poser et retirer
#[derive(Serialize, Deserialize, Clone)]
struct Put {
    /// Sa place sous la racine.
    at: String,
    /// La taille posée.
    bytes: u64,
    sha256: String,
    /// Quelque chose était là et attend dans `avant`.
    before: bool,
}

#[derive(Serialize, Deserialize, Default)]
struct Journal {
    root: PathBuf,
    /// Ce qui a été posé : changé, tout est retiré puis reposé.
    stamp: String,
    puts: Vec<Put>,
}

fn journal(p: &Places) -> Option<Journal> {
    serde_json::from_slice(&fs::read(p.journal()).ok()?).ok()
}

fn write_journal(p: &Places, j: &Journal) -> Result<(), String> {
    let part = p.dir.join("pose.json.part");
    fs::write(&part, serde_json::to_vec(j).map_err(|e| e.to_string())?).and_then(|_| fs::rename(&part, p.journal())).map_err(io)
}

fn soft(file: &str) -> bool {
    SOFT.contains(&extension(file).as_str())
}

fn size(path: &Path) -> Option<u64> {
    fs::symlink_metadata(path).ok().filter(|m| m.is_file()).map(|m| m.len())
}

/// Ce qui va être posé, dans l'ordre : VISE d'abord (sous Windows), Real par-dessus.
fn plan(p: &Places, target: &Target) -> Result<Vec<(String, PathBuf, u64, String)>, String> {
    let mut all: BTreeMap<String, (String, PathBuf, u64, String)> = BTreeMap::new();
    let mut from = Vec::new();
    if let Target::Runner(_) = target {
        from.push(p.vise());
    }
    from.push(p.real());
    for dir in from {
        let list = shelf(&dir).ok_or(if dir == p.vise() { "vise_missing" } else { "real_missing" })?;
        for (name, (bytes, sha256)) in list.files {
            // Relu du disque : la liste ne doit pas pouvoir écrire ailleurs.
            let Some(at) = safe(&name).filter(|n| *n == name).and_then(|n| target.place(&n)) else { continue };
            // (Real remplace un fichier de VISE qui porte le même nom, même écrit avec d'autres majuscules ; pas son cœur.)
            if dir != p.vise() && VISE_NEEDED.iter().any(|n| n.eq_ignore_ascii_case(&at)) && matches!(target, Target::Runner(_)) {
                continue;
            }
            all.insert(at.to_lowercase(), (at, dir.join(&name), bytes, sha256));
        }
    }
    if all.is_empty() { Err("real_empty".into()) } else { Ok(all.into_values().collect()) }
}

/// Un dossier du chemin est un lien vers ailleurs : rien ne doit y être écrit.
fn leads_away(root: &Path, at: &str) -> bool {
    let mut path = root.to_path_buf();
    Path::new(at).parent().into_iter().flat_map(Path::components).any(|c| {
        if let Component::Normal(c) = c {
            path.push(c);
        }
        fs::symlink_metadata(&path).is_ok_and(|m| m.file_type().is_symlink())
    })
}

/// Pose Real à côté du moteur, jeu fermé. Déjà en place et entier : rien n'est refait.
pub fn apply(p: &Places, target: &Target, say: &dyn Fn(u64, u64)) -> Result<usize, String> {
    let plan = plan(p, target)?;
    let mut hash = Sha256::new();
    for (at, _, _, sha) in &plan {
        hash.update(format!("{at}\n{sha}\n"));
    }
    let stamp = hex::encode(hash.finalize());
    if let Some(j) = journal(p) {
        let whole = |put: &Put| match size(&j.root.join(&put.at)) {
            Some(n) => n == put.bytes || soft(&put.at),
            None => false,
        };
        if j.stamp == stamp && j.root == target.root() && j.puts.len() == plan.len() && j.puts.iter().all(whole) {
            return Ok(plan.len());
        }
        withdraw(p)?;
    }
    let root = target.root();
    fs::create_dir_all(root).map_err(io)?;
    let total = plan.iter().map(|f| f.2).sum();
    let mut j = Journal { root: root.to_path_buf(), stamp, puts: Vec::new() };
    let done = (|| {
        if plan.iter().any(|(at, ..)| leads_away(root, at)) {
            return Err("real_unsafe".to_owned());
        }
        // Le journal est écrit avant de toucher à quoi que ce soit : une coupure au milieu se répare au lancement suivant.
        for (at, _, bytes, sha256) in &plan {
            j.puts.push(Put { at: at.clone(), bytes: *bytes, sha256: sha256.clone(), before: fs::symlink_metadata(root.join(at)).is_ok() });
        }
        write_journal(p, &j)?;
        for put in j.puts.iter().filter(|put| put.before) {
            aside(&root.join(&put.at), &p.before().join(&put.at))?;
        }
        let mut got = 0;
        for (at, from, bytes, _) in &plan {
            if size(from) != Some(*bytes) {
                return Err("real_damaged".into());
            }
            let to = root.join(at);
            fs::create_dir_all(to.parent().unwrap_or(root)).map_err(io)?;
            let mine = p.kept().join(at);
            if soft(at) && mine.is_file() {
                fs::copy(&mine, &to).map_err(io)?;
            } else if *bytes < LINK_FROM || soft(at) || fs::hard_link(from, &to).is_err() {
                fs::copy(from, &to).map_err(io)?;
            }
            got += bytes;
            say(got, total);
        }
        Ok(plan.len())
    })();
    if done.is_err() {
        let _ = withdraw(p);
    }
    done
}

fn aside(from: &Path, to: &Path) -> Result<(), String> {
    fs::create_dir_all(to.parent().unwrap_or(to)).map_err(io)?;
    // Une ancienne mise de côté jamais rendue n'est pas écrasée : elle vaut plus que ce qui a été posé depuis.
    if fs::symlink_metadata(to).is_ok() {
        return Ok(());
    }
    fs::rename(from, to).or_else(|_| fs::copy(from, to).and_then(|_| fs::remove_file(from))).map_err(io)
}

/// Retire tout ce que Mirage a posé et remet ce qui était là. Rien de posé : rien à faire.
pub fn withdraw(p: &Places) -> Result<bool, String> {
    let Some(j) = journal(p) else {
        // Un journal illisible n'est pas « rien de posé » : le jeu ne doit pas partir avec Real en place sans qu'on le sache.
        return if p.journal().exists() { Err("real_journal".into()) } else { Ok(false) };
    };
    let mut failed = None;
    for put in &j.puts {
        let Some(at) = safe(&put.at) else { continue };
        let (here, was, mine) = (j.root.join(&at), p.before().join(&at), p.kept().join(&at));
        let back = fs::symlink_metadata(&was).is_ok();
        // Pas encore mis de côté (coupure avant de commencer) : c'est le fichier du joueur, il reste.
        if put.before && !back {
            continue;
        }
        if size(&here).is_some() {
            if soft(&at) && sha256_file(&here).is_ok_and(|s| s != put.sha256) {
                let _ = fs::create_dir_all(mine.parent().unwrap_or(&mine));
                let _ = fs::copy(&here, &mine);
            }
            if let Err(e) = fs::remove_file(&here) {
                failed = Some(format!("real_in_use: {e}"));
                continue;
            }
        }
        if back {
            let _ = fs::create_dir_all(here.parent().unwrap_or(&j.root));
            if let Err(e) = fs::rename(&was, &here).or_else(|_| fs::copy(&was, &here).and_then(|_| fs::remove_file(&was))) {
                failed = Some(io(e));
            }
        }
    }
    // Les dossiers vides que la pose avait faits.
    let mut dirs: Vec<PathBuf> = j.puts.iter().flat_map(|put| Path::new(&put.at).ancestors().skip(1).map(Path::to_path_buf).collect::<Vec<_>>()).filter(|d| !d.as_os_str().is_empty()).collect();
    dirs.sort_by_key(|d| std::cmp::Reverse(d.components().count()));
    dirs.dedup();
    for d in dirs {
        let _ = fs::remove_dir(j.root.join(d));
    }
    if let Some(e) = failed {
        // Le journal reste : un prochain essai finira.
        return Err(e);
    }
    let _ = fs::remove_dir_all(p.before());
    fs::remove_file(p.journal()).map_err(io)?;
    Ok(true)
}

/// Enlève Real de ce PC : ce qui est posé, puis ce que Mirage avait rangé. Le fichier du joueur n'est pas touché.
pub fn forget(p: &Places) -> Result<(), String> {
    withdraw(p)?;
    if p.dir.exists() { fs::remove_dir_all(&p.dir).map_err(io) } else { Ok(()) }
}

/// Sous Linux, le VISE de PengVIn est un mod à part (`vise/libvise.so`) : posé, il faut encore le dire allumé.
pub fn pengvin_vise(mods: &Path, on: bool) -> Result<(), String> {
    if on && !mods.join("vise").join("libvise.so").is_file() {
        return Err("real_linux_vise".into());
    }
    let file = mods.join(".pengvin").join("state.toml");
    let text = fs::read_to_string(&file).unwrap_or_default();
    let new = with_vise(&text, on);
    if new == text {
        return Ok(());
    }
    fs::create_dir_all(file.parent().unwrap_or(mods)).and_then(|_| fs::write(&file, new)).map_err(io)
}

fn with_vise(text: &str, on: bool) -> String {
    let mut lines: Vec<String> = text.lines().map(str::to_owned).collect();
    let line = format!("vise = {on}");
    let start = lines.iter().position(|l| l.trim() == "[enabled]");
    match start {
        Some(s) => {
            let end = lines[s + 1..].iter().position(|l| l.trim_start().starts_with('[')).map_or(lines.len(), |n| s + 1 + n);
            match (s + 1..end).find(|&i| lines[i].split_once('=').is_some_and(|(k, _)| k.trim().trim_matches('"') == "vise")) {
                Some(i) => lines[i] = line,
                None if on => lines.insert(s + 1, line),
                None => {}
            }
        }
        None if on => lines.extend(["[enabled]".to_owned(), line]),
        None => {}
    }
    if lines.is_empty() { String::new() } else { lines.join("\n") + "\n" }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU32, Ordering};
    use zip::write::SimpleFileOptions;

    static N: AtomicU32 = AtomicU32::new(0);
    struct Dir(PathBuf);
    impl Dir {
        fn new() -> Self {
            let d = std::env::temp_dir().join(format!("mirage-real-{}-{}", std::process::id(), N.fetch_add(1, Ordering::SeqCst)));
            let _ = fs::remove_dir_all(&d);
            fs::create_dir_all(&d).unwrap();
            Self(d)
        }
    }
    impl Drop for Dir {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.0);
        }
    }

    fn pack(to: &Path, files: &[(&str, &[u8])]) {
        let mut z = zip::ZipWriter::new(fs::File::create(to).unwrap());
        for (name, bytes) in files {
            z.start_file(*name, SimpleFileOptions::default().compression_method(zip::CompressionMethod::Deflated)).unwrap();
            z.write_all(bytes).unwrap();
        }
        z.finish().unwrap();
    }
    fn put(root: &Path, name: &str, text: &str) {
        let f = root.join(name);
        fs::create_dir_all(f.parent().unwrap()).unwrap();
        fs::write(f, text).unwrap();
    }
    fn get(root: &Path, name: &str) -> String {
        fs::read_to_string(root.join(name)).unwrap_or_else(|_| "(absent)".into())
    }
    fn tree(root: &Path) -> Vec<String> {
        let mut out = Vec::new();
        walk(root, "", 20, &mut out).unwrap();
        let mut out: Vec<_> = out.into_iter().map(|f| f.0).collect();
        out.sort();
        out
    }
    fn quiet(_: u64, _: u64) {}

    fn faux_real(dir: &Path) -> PathBuf {
        let zip = dir.join("KZIOX-Real-essai.zip");
        let big = vec![7u8; (LINK_FROM + 10) as usize];
        pack(&zip, &[
            ("KZIOX Real/README.txt", b"lis-moi"), ("KZIOX Real/Link textures.cmd", b"echo"), ("KZIOX Real/scripts/kziox_real.luau", b"real"), ("KZIOX Real/scripts/lib/kz.luau", b"lib"),
            ("KZIOX Real/Mods/textures/route.dgtex", &big), ("KZIOX Real/plugins/kziox.asi", b"asi"), ("KZIOX Real/plugins/kziox.ini", b"force=1"), ("KZIOX Real/plugins/outil.exe", b"MZ"), ("KZIOX Real/vise_core.dll", b"pas le bon"),
        ]);
        zip
    }
    fn faux_vise(p: &Places, dir: &Path) {
        let zip = dir.join("vise.zip");
        pack(&zip, &[
            ("V/xinput1_4.dll", b"proxy"), ("V/vise_core.dll", b"coeur"), ("V/vise-bundle.json", b"{}"), ("V/vise.ini", b"[vise]"), ("V/Install-VISE.cmd", b"x"), ("V/README.md", b"x"), ("V/plugins/vise-luau.asi", b"luau"), ("V/plugins/vise-vfs.asi", b"vfs"),
            ("V/plugins/vise-menu.asi", b"menu"), ("V/plugins/hello.asi", b"hello"), ("V/plugins/vise-mnk.asi", b"mnk"), ("V/profiles/1.0.2.1.json", b"{}"), ("V/scripts/exemple.luau", b"x"), ("V/scripts/lib/kz.luau", b"de vise"), ("V/scripts/lib/aide.luau", b"aide"),
        ]);
        unpack_vise(p, &zip).unwrap();
    }

    #[test]
    fn real_is_shelved_without_its_programs() {
        let d = Dir::new();
        let p = Places::new(&d.0.join("Mirage"));
        let zip = faux_real(&d.0);
        let i = import(&p, &zip, &quiet).unwrap();
        assert_eq!((i.files, i.left_out, i.known, i.sha256.len()), (5, 2, true, 64));
        assert_eq!(info(&p).unwrap(), i);
        assert_eq!(tree(&p.real()), ["liste.json", "mods/textures/route.dgtex", "plugins/kziox.asi", "plugins/kziox.ini", "scripts/kziox_real.luau", "scripts/lib/kz.luau"]);
        // Le même, déjà ouvert par le joueur.
        let open = d.0.join("ouvert");
        for f in ["scripts/a.luau", "mods/b.dgtex", "Link textures.cmd"] {
            put(&open, &format!("Real/{f}"), "x");
        }
        let i = import(&p, &open, &quiet).unwrap();
        assert_eq!((i.files, i.left_out, i.known), (2, 1, false));
        assert_eq!(import(&p, &p.real(), &quiet).unwrap_err(), "real_ours");
    }

    #[test]
    fn only_a_finished_download_of_real_is_seen() {
        let d = Dir::new();
        let big = |name: &str| fs::File::create(d.0.join(name)).unwrap().set_len(LEAST_BYTES).unwrap();
        big("autre-mod.zip");
        big("kziox-real-3-3-2.zip.crdownload");
        fs::write(d.0.join("kziox-real-petit.zip"), b"x").unwrap();
        assert!(downloaded(&d.0).is_none());
        big("KZIOX-Real-3.3.2.zip");
        assert_eq!(downloaded(&d.0).unwrap().0, d.0.join("KZIOX-Real-3.3.2.zip"));
        assert!(downloaded(&d.0.join("absent")).is_none());
    }

    #[test]
    fn a_bad_archive_changes_nothing() {
        let d = Dir::new();
        let p = Places::new(&d.0.join("Mirage"));
        import(&p, &faux_real(&d.0), &quiet).unwrap();
        let before = (info(&p), tree(&p.real()));
        let bad = d.0.join("mauvais.zip");
        for name in ["../scripts/x.luau", "/scripts/x.luau", "C:/scripts/x.luau", "scripts/..\\..\\x.luau", "scripts/NUL.luau"] {
            pack(&bad, &[("scripts/bon.luau", b"x"), (name, b"x")]);
            assert_eq!(import(&p, &bad, &quiet).unwrap_err(), "real_unsafe", "{name}");
        }
        pack(&bad, &[("photo/a.png", b"x")]);
        assert_eq!(import(&p, &bad, &quiet).unwrap_err(), "real_not_real");
        fs::write(&bad, "pas une archive").unwrap();
        assert_eq!(import(&p, &bad, &quiet).unwrap_err(), "real_not_zip");
        // Un octet abîmé au milieu.
        let mut bytes = fs::read(faux_real(&d.0)).unwrap();
        let name = b"kziox_real.luau";
        // (Juste après le nom dans l'archive : le contenu du fichier.)
        let at = bytes.windows(name.len()).position(|w| w == name).unwrap() + name.len();
        bytes[at] ^= 0x55;
        fs::write(&bad, bytes).unwrap();
        assert!(import(&p, &bad, &quiet).is_err());
        assert_eq!((info(&p), tree(&p.real())), before);
        assert!(!p.real().with_extension("nouveau").exists());
    }

    #[test]
    fn everything_put_can_be_taken_back() {
        let d = Dir::new();
        let (p, runner) = (Places::new(&d.0.join("Mirage")), d.0.join("moteur"));
        put(&runner, "suspect-native.exe", "moteur");
        put(&runner, "scripts/kziox_real.luau", "à moi");
        put(&runner, "vise.ini", "à moi aussi");
        let (before, t) = (tree(&runner), Target::Runner(runner.clone()));
        import(&p, &faux_real(&d.0), &quiet).unwrap();
        assert_eq!(apply(&p, &t, &quiet).unwrap_err(), "vise_missing");
        faux_vise(&p, &d.0);
        apply(&p, &t, &quiet).unwrap();
        assert_eq!((get(&runner, "scripts/kziox_real.luau"), get(&runner, "vise_core.dll"), get(&runner, "scripts/lib/kz.luau"), get(&runner, "scripts/lib/aide.luau")), ("real".into(), "coeur".into(), "lib".into(), "aide".into()));
        for gone in ["plugins/vise-menu.asi", "plugins/hello.asi", "plugins/vise-mnk.asi", "plugins/outil.exe", "Install-VISE.cmd", "scripts/exemple.luau", "Link textures.cmd"] {
            assert!(!runner.join(gone).exists(), "{gone}");
        }
        // Une deuxième fois : rien n'est refait. Un fichier disparu : tout est reposé.
        apply(&p, &t, &quiet).unwrap();
        fs::remove_file(runner.join("plugins/kziox.asi")).unwrap();
        put(&runner, "plugins/kziox.ini", "force=2");
        apply(&p, &t, &quiet).unwrap();
        assert_eq!((get(&runner, "plugins/kziox.asi"), get(&runner, "plugins/kziox.ini")), ("asi".into(), "force=2".into()));
        assert!(withdraw(&p).unwrap());
        assert_eq!(tree(&runner), before);
        assert_eq!((get(&runner, "scripts/kziox_real.luau"), get(&runner, "vise.ini")), ("à moi".into(), "à moi aussi".into()));
        assert!(!runner.join("mods").exists() && !withdraw(&p).unwrap());
        // La grande texture rangée est toujours entière.
        assert_eq!(size(&p.real().join("mods/textures/route.dgtex")), Some(LINK_FROM + 10));
        apply(&p, &t, &quiet).unwrap();
        forget(&p).unwrap();
        assert_eq!(tree(&runner), before);
        assert!(info(&p).is_none());
    }

    #[test]
    fn a_cut_in_the_middle_is_repaired() {
        let d = Dir::new();
        let (p, runner) = (Places::new(&d.0.join("Mirage")), d.0.join("moteur"));
        put(&runner, "vise.ini", "à moi");
        put(&runner, "plugins/kziox.ini", "à moi");
        import(&p, &faux_real(&d.0), &quiet).unwrap();
        faux_vise(&p, &d.0);
        let t = Target::Runner(runner.clone());
        apply(&p, &t, &quiet).unwrap();
        // Comme si le PC s'était éteint : un fichier pas encore mis de côté, un autre pas encore posé.
        fs::remove_file(runner.join("vise.ini")).unwrap();
        fs::rename(p.before().join("vise.ini"), runner.join("vise.ini")).unwrap();
        fs::remove_file(runner.join("vise_core.dll")).unwrap();
        withdraw(&p).unwrap();
        assert_eq!((tree(&runner), get(&runner, "vise.ini"), get(&runner, "plugins/kziox.ini")), (vec!["plugins/kziox.ini".into(), "vise.ini".into()], "à moi".into(), "à moi".into()));
        // Un fichier rangé abîmé : rien ne reste posé.
        fs::write(p.real().join("scripts/kziox_real.luau"), "plus long").unwrap();
        assert_eq!(apply(&p, &t, &quiet).unwrap_err(), "real_damaged");
        assert_eq!(tree(&runner), ["plugins/kziox.ini", "vise.ini"]);
        // Un journal illisible : on ne fait pas comme si Real était parti.
        fs::write(p.journal(), "abîmé").unwrap();
        assert_eq!(withdraw(&p).unwrap_err(), "real_journal");
    }

    #[test]
    fn linux_has_its_own_folders() {
        let d = Dir::new();
        let (p, mods) = (Places::new(&d.0.join("Mirage")), d.0.join("mods"));
        import(&p, &faux_real(&d.0), &quiet).unwrap();
        assert_eq!(pengvin_vise(&mods, true).unwrap_err(), "real_linux_vise");
        put(&mods, "vise/libvise.so", "so");
        apply(&p, &Target::Pengvin(mods.clone()), &quiet).unwrap();
        pengvin_vise(&mods, true).unwrap();
        assert_eq!(tree(&mods), [".pengvin/data/vise/user-scripts/kziox_real.luau", ".pengvin/data/vise/user-scripts/lib/kz.luau", ".pengvin/state.toml", "vise/libvise.so", "vise/mods/textures/route.dgtex"]);
        withdraw(&p).unwrap();
        pengvin_vise(&mods, false).unwrap();
        assert_eq!((tree(&mods), get(&mods, ".pengvin/state.toml")), (vec![".pengvin/state.toml".into(), "vise/libvise.so".into()], "[enabled]\nvise = false\n".into()));
        assert_eq!(with_vise("[enabled]\nautre = true\n[x]\nvise = 3\n", true), "[enabled]\nvise = true\nautre = true\n[x]\nvise = 3\n");
        assert_eq!(with_vise("", false), "");
    }

    #[cfg(unix)]
    #[test]
    fn a_link_to_elsewhere_is_never_followed() {
        let d = Dir::new();
        let (p, runner, other) = (Places::new(&d.0.join("Mirage")), d.0.join("moteur"), d.0.join("ailleurs"));
        fs::create_dir_all(&other).unwrap();
        fs::create_dir_all(&runner).unwrap();
        std::os::unix::fs::symlink(&other, runner.join("mods")).unwrap();
        import(&p, &faux_real(&d.0), &quiet).unwrap();
        faux_vise(&p, &d.0);
        assert_eq!(apply(&p, &Target::Runner(runner.clone()), &quiet).unwrap_err(), "real_unsafe");
        assert!(tree(&other).is_empty() && !p.journal().exists());
    }
}
