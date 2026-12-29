// SPDX-License-Identifier: GPL-3.0-or-later
//! Les noms du moteur, l'heure, et le client réseau de Mirage.
//! Un seul moteur lance le jeu : celui de Mirage, livré avec le launcher (`moteur/mirage.py`).

use std::time::{Duration, SystemTime, UNIX_EPOCH};

/// Le programme du jeu que le moteur prépare, dans `native/` ; c'est aussi le nom du moteur de Suspect.
pub const STARTER: &str = "suspect-native.exe";

pub fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs())
}

pub fn client() -> Result<reqwest::blocking::Client, String> {
    reqwest::blocking::Client::builder()
        .user_agent(concat!("MirageLauncher/", env!("CARGO_PKG_VERSION")))
        .connect_timeout(Duration::from_secs(15))
        .timeout(Duration::from_secs(1800))
        .build()
        .map_err(|e| e.to_string())
}
