// SPDX-License-Identifier: GPL-3.0-or-later
//! Ce que Mirage regarde du PC pour choisir les réglages tout seul : processeur, mémoire, carte graphique. Rien n'est envoyé.
use serde::Serialize;

#[derive(Serialize)]
pub struct Hardware {
    pub threads: usize,
    pub ram_gb: u64,
    pub card: String,
    /// 0 : inconnue.
    pub card_gb: u64,
}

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
fn card() -> (String, u64) {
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

/// Des octets en Go, au plus proche (Windows en garde un peu pour lui).
fn gb(bytes: u64) -> u64 {
    (bytes + (1 << 29)) >> 30
}

pub fn read() -> Hardware {
    let mut memory = Memory { length: std::mem::size_of::<Memory>() as u32, load: 0, total: 0, others: [0; 6] };
    // SAFETY: la structure de Windows, avec sa taille.
    let known = unsafe { GlobalMemoryStatusEx(&mut memory) } != 0;
    let (card, bytes) = card();
    Hardware { threads: std::thread::available_parallelism().map_or(1, |n| n.get()), ram_gb: if known { gb(memory.total) } else { 0 }, card, card_gb: gb(bytes) }
}
