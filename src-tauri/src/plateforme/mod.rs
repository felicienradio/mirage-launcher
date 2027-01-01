// SPDX-License-Identifier: GPL-3.0-or-later
//! Ce qui change entre Windows et Linux, et rien d'autre. Les deux fichiers donnent exactement les mêmes noms ;
//! le reste de Mirage ne sait pas sur quel système il tourne, sauf pour le moteur (`pengvin.rs` sous Linux).

#[cfg(windows)]
mod windows;
#[cfg(windows)]
pub use windows::*;

#[cfg(not(windows))]
mod linux;
#[cfg(not(windows))]
pub use linux::*;
