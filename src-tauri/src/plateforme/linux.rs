// SPDX-License-Identifier: GPL-3.0-or-later
//! Linux : les mêmes gestes, avec ce que le système donne (`/proc`, `/sys`, `xdg-open`), sans outil à installer.
//! Mirage y est une AppImage : elle vit dans un dossier monté le temps de son ouverture (`$APPDIR`), et le moteur, lui,
//! doit durer plus longtemps ; il est donc copié à côté du jeu préparé, comme sous Windows.

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

pub const LINUX: bool = true;
pub const ENGINE_FILE: &str = "mirage-pengvin";
pub const UPDATE_MAGIC: &[u8] = b"\x7fELF";

pub fn update_name(version: &str) -> String {
    format!("Mirage-Launcher-{version}-x86_64.AppImage")
}

/// Pas de fenêtre de console sous Linux ; mais un programme lancé par Mirage ne doit pas chercher ses bibliothèques
/// dans l'AppImage, faites pour Mirage seulement.
pub fn hide(cmd: &mut Command) -> &mut Command {
    for (key, value) in without_appimage(std::env::vars().collect(), &std::env::var("APPDIR").unwrap_or_default()) {
        match value {
            Some(v) => cmd.env(key, v),
            None => cmd.env_remove(key),
        };
    }
    cmd
}

/// Ce qu'il faut changer dans les variables : les siennes partent, et ses dossiers sortent des listes de chemins.
fn without_appimage(vars: Vec<(String, String)>, appdir: &str) -> Vec<(String, Option<String>)> {
    if appdir.len() < 2 {
        return Vec::new();
    }
    let inside = |p: &str| Path::new(p).starts_with(appdir);
    vars.into_iter()
        .filter_map(|(key, value)| {
            if ["APPDIR", "APPIMAGE", "ARGV0", "OWD", "APPIMAGE_EXTRACT_AND_RUN"].contains(&key.as_str()) {
                return Some((key, None));
            }
            if !value.split(':').any(inside) {
                return None;
            }
            let kept: Vec<&str> = value.split(':').filter(|p| !p.is_empty() && !inside(p)).collect();
            Some((key, (!kept.is_empty()).then(|| kept.join(":"))))
        })
        .collect()
}

pub fn open_url(url: &str) -> std::io::Result<()> {
    let mut child = hide(Command::new("xdg-open").arg(url).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null())).spawn()?;
    std::thread::spawn(move || child.wait());
    Ok(())
}

/// Les programmes `name` en cours : leur chemin en minuscules et leur ligne de commande.
pub fn processes(name: &str) -> Vec<(String, String)> {
    let Ok(entries) = fs::read_dir("/proc") else { return Vec::new() };
    entries
        .flatten()
        .filter(|e| e.file_name().to_string_lossy().bytes().all(|b| b.is_ascii_digit()))
        .filter_map(|e| {
            // (« (deleted) » : le fichier a été remplacé pendant que le programme tournait.)
            let exe = fs::read_link(e.path().join("exe")).ok()?.to_string_lossy().trim_end_matches(" (deleted)").to_owned();
            if Path::new(&exe).file_name()?.to_string_lossy() != name {
                return None;
            }
            let line = fs::read(e.path().join("cmdline")).unwrap_or_default();
            Some((exe.to_lowercase(), String::from_utf8_lossy(&line).replace('\0', " ").trim().to_owned()))
        })
        .collect()
}

/// Mirage n'a besoin d'aucun droit de plus sous Linux.
pub fn ask_admin() -> bool {
    false
}

pub fn user_name() -> String {
    std::env::var("USER").or_else(|_| std::env::var("LOGNAME")).unwrap_or_default()
}

/// Un tar qui ouvre les `.zip` : celui de libarchive.
pub fn tar() -> PathBuf {
    "bsdtar".into()
}

/// Le fichier AppImage que le joueur a ouvert ; rien si Mirage tourne autrement (compilé à la main, paquet).
fn appimage() -> Option<PathBuf> {
    let file = PathBuf::from(std::env::var_os("APPIMAGE")?);
    (file.is_absolute() && file.is_file()).then_some(file)
}

/// Seule une AppImage que le joueur peut écrire se met à jour toute seule.
pub fn can_update() -> bool {
    appimage().and_then(|f| f.parent().map(Path::to_path_buf)).is_some_and(|dir| {
        let probe = dir.join(format!(".mirage-essai-{}", std::process::id()));
        let ok = fs::write(&probe, b"").is_ok();
        let _ = fs::remove_file(&probe);
        ok
    })
}

/// Met la nouvelle AppImage à la place de l'ancienne, d'un coup, puis l'ouvre. L'ancienne reste à côté (`.avant`).
pub fn apply_update(file: &Path) -> Result<(), String> {
    let to = appimage().ok_or("update_no_file")?;
    swap(file, &to)?;
    // (Elle attend que celle-ci soit fermée : sa fenêtre s'ouvre après.)
    let again = "sleep 3; exec \"$0\"";
    hide(Command::new("sh").args(["-c", again]).arg(&to).stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null())).spawn().map(drop).map_err(|e| format!("start_failed: {e}"))
}

fn swap(new: &Path, to: &Path) -> Result<(), String> {
    let beside = |end: &str| {
        let mut name = to.file_name().unwrap_or_default().to_os_string();
        name.push(end);
        to.with_file_name(name)
    };
    let (part, old) = (beside(".nouveau"), beside(".avant"));
    let done = (|| {
        fs::copy(new, &part)?;
        make_runnable(&part)?;
        fs::File::open(&part)?.sync_all()?;
        let _ = fs::remove_file(&old);
        fs::hard_link(to, &old).or_else(|_| fs::copy(to, &old).map(drop))?;
        fs::rename(&part, to)
    })();
    done.map_err(|e: std::io::Error| {
        let _ = fs::remove_file(&part);
        format!("update_write: {e}")
    })
}

pub fn make_runnable(file: &Path) -> std::io::Result<()> {
    fs::set_permissions(file, fs::Permissions::from_mode(0o755))
}

// ---------------------------------------------------------------- le PC
pub fn memory() -> u64 {
    let text = fs::read_to_string("/proc/meminfo").unwrap_or_default();
    text.lines().find_map(|l| l.strip_prefix("MemTotal:")?.split_whitespace().next()?.parse::<u64>().ok()).unwrap_or(0) * 1024
}

struct Card {
    vendor: u32,
    device: u32,
    bytes: u64,
}

fn cards(drm: &Path) -> Vec<Card> {
    let Ok(entries) = fs::read_dir(drm) else { return Vec::new() };
    entries
        .flatten()
        .filter(|e| e.file_name().to_string_lossy().strip_prefix("card").is_some_and(|n| !n.is_empty() && n.bytes().all(|b| b.is_ascii_digit())))
        .filter_map(|e| {
            let device = e.path().join("device");
            let text = |name: &str| fs::read_to_string(device.join(name)).ok().map(|t| t.trim().to_owned());
            let hex = |name: &str| u32::from_str_radix(text(name)?.trim_start_matches("0x"), 16).ok();
            Some(Card { vendor: hex("vendor")?, device: hex("device")?, bytes: text("mem_info_vram_total").and_then(|t| t.parse().ok()).unwrap_or(0) })
        })
        .collect()
}

const AMD: u32 = 0x1002;

fn maker(vendor: u32) -> &'static str {
    match vendor {
        AMD => "AMD",
        0x10de => "NVIDIA",
        0x8086 => "Intel",
        _ => "?",
    }
}

/// Le nom d'une carte dans la liste publique `pci.ids` que les distributions installent.
fn named(ids: &str, vendor: u32, device: u32) -> Option<String> {
    let mut lines = ids.lines().skip_while(|l| !l.starts_with(&format!("{vendor:04x}  "))).skip(1);
    let wanted = format!("\t{device:04x}  ");
    lines.by_ref().take_while(|l| l.starts_with('\t') || l.starts_with('#')).find_map(|l| l.strip_prefix(&wanted)).map(|n| {
        // « Navi 31 [Radeon RX 7900 XT/7900 XTX] » : le nom que le joueur connaît est entre crochets.
        let name = n.split_once('[').and_then(|(_, r)| r.split_once(']')).map_or(n, |(inside, _)| inside);
        name.trim().to_owned()
    })
}

/// La carte qui a le plus de mémoire à elle : son nom et ses octets.
pub fn card() -> (String, u64) {
    let Some(card) = cards(Path::new("/sys/class/drm")).into_iter().max_by_key(|c| (c.bytes, c.vendor == AMD)) else { return Default::default() };
    let ids = ["/usr/share/hwdata/pci.ids", "/usr/share/misc/pci.ids", "/usr/share/pci.ids"].iter().find_map(|p| fs::read(p).ok()).unwrap_or_default();
    let name = named(&String::from_utf8_lossy(&ids), card.vendor, card.device).unwrap_or_else(|| format!("{:04x}", card.device));
    (format!("{} {name}", maker(card.vendor)), card.bytes)
}

/// Ce qui manque au PC pour le moteur de Linux, dit avant de lancer : il lui faut une carte AMD et l'AVX2.
/// Le pilote de NVIDIA peut figer le PC avec ce moteur : Mirage ne l'essaie pas.
pub fn missing() -> Option<&'static str> {
    if !std::arch::is_x86_feature_detected!("avx2") {
        return Some("linux_cpu");
    }
    let cards = cards(Path::new("/sys/class/drm"));
    (!cards.iter().any(|c| c.vendor == AMD)).then_some("linux_card")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn programs_started_by_mirage_forget_the_appimage() {
        let vars = [("APPDIR", "/tmp/.mount_M"), ("LD_LIBRARY_PATH", "/tmp/.mount_M/usr/lib:/opt/x"), ("GTK_PATH", "/tmp/.mount_M/gtk"), ("HOME", "/home/a"), ("PATH", "/tmp/.mount_Mieux:/usr/bin")];
        let changed = without_appimage(vars.iter().map(|(k, v)| (k.to_string(), v.to_string())).collect(), "/tmp/.mount_M");
        assert_eq!(changed, vec![("APPDIR".into(), None), ("LD_LIBRARY_PATH".into(), Some("/opt/x".into())), ("GTK_PATH".into(), None)]);
        assert!(without_appimage(vec![("PATH".into(), "/usr/bin".into())], "").is_empty());
    }

    #[test]
    fn a_running_program_is_found_by_its_file() {
        let me = std::env::current_exe().unwrap();
        let name = me.file_name().unwrap().to_string_lossy().into_owned();
        assert!(processes(&name).iter().any(|(path, _)| *path == me.display().to_string().to_lowercase()));
        assert!(processes("mirage-rien-du-tout").is_empty());
    }

    #[test]
    fn an_update_replaces_the_file_and_keeps_the_old_one() {
        let dir = std::env::temp_dir().join(format!("mirage-maj-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let (new, to) = (dir.join("new"), dir.join("Mirage.AppImage"));
        fs::write(&new, "2").unwrap();
        fs::write(&to, "1").unwrap();
        swap(&new, &to).unwrap();
        assert_eq!((fs::read_to_string(&to).unwrap(), fs::read_to_string(dir.join("Mirage.AppImage.avant")).unwrap()), ("2".into(), "1".into()));
        assert_eq!(fs::metadata(&to).unwrap().permissions().mode() & 0o777, 0o755);
        // Un fichier absent : l'ancien reste.
        assert!(swap(&dir.join("rien"), &to).is_err());
        assert_eq!(fs::read_to_string(&to).unwrap(), "2");
        assert!(!dir.join("Mirage.AppImage.nouveau").exists());
        fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn the_card_is_read_and_named() {
        let dir = std::env::temp_dir().join(format!("mirage-drm-{}", std::process::id()));
        for (card, vendor, device, vram) in [("card0", "0x8086", "0x1234", None), ("card1", "0x1002", "0x744c", Some("25753026560")), ("card1-DP-1", "0x1", "0x1", None)] {
            let d = dir.join(card).join("device");
            fs::create_dir_all(&d).unwrap();
            fs::write(d.join("vendor"), format!("{vendor}\n")).unwrap();
            fs::write(d.join("device"), format!("{device}\n")).unwrap();
            if let Some(v) = vram {
                fs::write(d.join("mem_info_vram_total"), format!("{v}\n")).unwrap();
            }
        }
        let found = cards(&dir);
        assert_eq!(found.len(), 2);
        assert!(found.iter().any(|c| c.vendor == AMD && c.device == 0x744c && c.bytes == 25_753_026_560));
        fs::remove_dir_all(&dir).unwrap();
        let ids = "# x\n1001  Autre\n\t744c  Non\n1002  Advanced Micro Devices, Inc. [AMD/ATI]\n\t7448  Navi 31 [Radeon Pro W7900]\n\t744c  Navi 31 [Radeon RX 7900 XT/7900 XTX]\n\t\t1002 0e3b  RX 7900 GRE\n1003  Fin\n\t9999  Non\n";
        assert_eq!(named(ids, 0x1002, 0x744c).as_deref(), Some("Radeon RX 7900 XT/7900 XTX"));
        assert_eq!(named(ids, 0x1002, 0x9999), None);
    }
}
