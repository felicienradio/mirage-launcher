// SPDX-License-Identifier: GPL-3.0-or-later
//! Windows : ce que Mirage faisait déjà, au même endroit.

use std::os::windows::ffi::OsStrExt;
use std::os::windows::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

pub const LINUX: bool = false;
/// Le moteur Mirage livré avec le launcher, dans `moteur`.
pub const ENGINE_FILE: &str = "mirage-native.exe";
/// Les premiers octets de l'installateur d'une mise à jour.
pub const UPDATE_MAGIC: &[u8] = b"MZ";
const CREATE_NO_WINDOW: u32 = 0x0800_0000;

pub fn update_name(version: &str) -> String {
    format!("Mirage-Launcher-Setup-{version}.exe")
}

/// Le programme n'ouvre pas de fenêtre de console.
pub fn hide(cmd: &mut Command) -> &mut Command {
    cmd.creation_flags(CREATE_NO_WINDOW)
}

pub fn open_url(url: &str) -> std::io::Result<()> {
    hide(Command::new("rundll32").args(["url.dll,FileProtocolHandler", url])).spawn().map(drop)
}

/// Les programmes `name` en cours : leur chemin en minuscules et leur ligne de commande.
pub fn processes(name: &str) -> Vec<(String, String)> {
    let script = format!("Get-CimInstance Win32_Process -Filter \"Name='{name}'\" | ForEach-Object {{ $_.ExecutablePath + '|' + $_.CommandLine }}");
    let Ok(out) = hide(Command::new("powershell").args(["-NoProfile", "-NonInteractive", "-Command", &script]).stdin(Stdio::null()).stderr(Stdio::null())).output() else {
        return Vec::new();
    };
    String::from_utf8_lossy(&out.stdout)
        .lines()
        .map(|line| {
            let (path, cmd) = line.split_once('|').unwrap_or((line, ""));
            (path.trim().to_lowercase(), cmd.to_string())
        })
        .filter(|(path, _)| !path.is_empty())
        .collect()
}

#[link(name = "shell32")]
extern "system" {
    fn IsUserAnAdmin() -> i32;
    fn ShellExecuteW(window: *mut std::ffi::c_void, verb: *const u16, file: *const u16, args: *const u16, dir: *const u16, show: i32) -> isize;
}

/// Mirage demande les droits administrateur à son ouverture (le moteur en a besoin pour régler le pilote de la carte).
/// Vrai : Windows a dit oui et une copie de Mirage avec ces droits s'ouvre, celle-ci s'arrête. Sur un non, Mirage continue sans.
pub fn ask_admin() -> bool {
    if cfg!(debug_assertions) || std::env::args().any(|a| a == "--sans-admin") || unsafe { IsUserAnAdmin() } != 0 {
        return false;
    }
    let Ok(exe) = std::env::current_exe() else { return false };
    let wide = |s: &std::ffi::OsStr| s.encode_wide().chain(Some(0)).collect::<Vec<u16>>();
    let (verb, file, args) = (wide("runas".as_ref()), wide(exe.as_os_str()), wide("--sans-admin".as_ref()));
    unsafe { ShellExecuteW(std::ptr::null_mut(), verb.as_ptr(), file.as_ptr(), args.as_ptr(), std::ptr::null(), 1) > 32 }
}

/// Le nom de la session, à cacher dans les journaux.
pub fn user_name() -> String {
    std::env::var("USERNAME").unwrap_or_default()
}

/// Le tar de Windows, qui ouvre aussi les `.zip`.
pub fn tar() -> PathBuf {
    PathBuf::from(std::env::var_os("SystemRoot").unwrap_or_else(|| "C:\\Windows".into())).join("System32").join("tar.exe")
}

/// Pose la mise à jour téléchargée : l'installateur, sans fenêtre, attend que Mirage soit fermé puis le rouvre.
pub fn apply_update(file: &Path) -> Result<(), String> {
    Command::new(file).arg("/S").stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).spawn().map(drop).map_err(|e| format!("start_failed: {e}"))
}

pub fn can_update() -> bool {
    true
}

/// Rien à faire sous Windows : un `.exe` se lance.
pub fn make_runnable(_: &Path) -> std::io::Result<()> {
    Ok(())
}

// ---------------------------------------------------------------- le PC
#[repr(C)]
struct Memory {
    length: u32,
    load: u32,
    total: u64,
    others: [u64; 6],
}

extern "system" {
    fn GlobalMemoryStatusEx(memory: *mut Memory) -> i32;
}

#[link(name = "advapi32")]
extern "system" {
    fn RegGetValueW(root: isize, key: *const u16, value: *const u16, flags: u32, kind: *mut u32, data: *mut u8, size: *mut u32) -> i32;
}

const MACHINE: isize = 0x8000_0002u32 as i32 as isize;
const TEXT: u32 = 0x2;
const NUMBER: u32 = 0x40;

/// Une valeur du registre, si elle est de cette sorte et tient dans `into`.
fn value(key: &str, name: &str, kind: u32, into: &mut [u8]) -> Option<usize> {
    let wide = |s: &str| s.encode_utf16().chain(Some(0)).collect::<Vec<u16>>();
    let (key, name, mut size) = (wide(key), wide(name), into.len() as u32);
    // SAFETY: des textes finis par zéro et un tampon de `size` octets, qui vivent tout l'appel.
    let r = unsafe { RegGetValueW(MACHINE, key.as_ptr(), name.as_ptr(), kind, std::ptr::null_mut(), into.as_mut_ptr(), &mut size) };
    (r == 0).then_some(size as usize)
}

/// La carte qui a le plus de mémoire à elle : son nom et ses octets.
pub fn card() -> (String, u64) {
    (0..16)
        .filter_map(|i| {
            let key = format!(r"SYSTEM\CurrentControlSet\Control\Class\{{4d36e968-e325-11ce-bfc1-08002be10318}}\{i:04}");
            let mut bytes = [0u8; 8];
            value(&key, "HardwareInformation.qwMemorySize", NUMBER, &mut bytes)?;
            let mut text = [0u8; 256];
            let n = value(&key, "DriverDesc", TEXT, &mut text)?;
            let words: Vec<u16> = text[..n].chunks_exact(2).map(|c| u16::from_le_bytes([c[0], c[1]])).take_while(|&c| c != 0).collect();
            Some((String::from_utf16_lossy(&words), u64::from_le_bytes(bytes)))
        })
        .max_by_key(|(_, bytes)| *bytes)
        .unwrap_or_default()
}

/// La mémoire du PC, en octets ; 0 : inconnue.
pub fn memory() -> u64 {
    let mut memory = Memory { length: std::mem::size_of::<Memory>() as u32, load: 0, total: 0, others: [0; 6] };
    // SAFETY: la structure de Windows, avec sa taille.
    if unsafe { GlobalMemoryStatusEx(&mut memory) } != 0 { memory.total } else { 0 }
}

/// Le moteur de Windows dit lui-même ce qu'il lui manque.
pub fn missing() -> Option<&'static str> {
    None
}
