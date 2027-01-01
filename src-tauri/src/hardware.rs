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

/// Des octets en Go, au plus proche (le système en garde un peu pour lui).
fn gb(bytes: u64) -> u64 {
    (bytes + (1 << 29)) >> 30
}

pub fn read() -> Hardware {
    let (card, bytes) = crate::plateforme::card();
    Hardware { threads: std::thread::available_parallelism().map_or(1, |n| n.get()), ram_gb: gb(crate::plateforme::memory()), card, card_gb: gb(bytes) }
}
