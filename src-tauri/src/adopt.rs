// SPDX-License-Identifier: GPL-3.0-or-later
//! Reprendre chez Mirage ce que Suspect a déjà fait sur ce PC : son dossier `native` (moteur, jeu préparé, pipelines,
//! sauvegardes, réglages) est déplacé tel quel dans celui de Mirage. Un déplacement, pas une copie : rien n'est
//! doublé sur le disque, et le launcher de Suspect devra tout refaire s'il est rouvert.

use std::fs;
use std::path::Path;

/// Déplace `from` (le dossier de Suspect) en `to` (celui de Mirage). `Ok(true)` : déplacé ; `Ok(false)` : rien à
/// reprendre. Si Mirage a déjà des choses à lui (un jeu préparé ou des sauvegardes), rien n'est touché : `Err("both")`.
pub fn adopt(from: &Path, to: &Path) -> Result<bool, String> {
    if !(from.join("native").is_dir() || from.join("home").is_dir()) {
        return Ok(false);
    }
    if to.join("home").exists() || to.join("native").exists() {
        return Err("both".into());
    }
    let aside = to.with_file_name("native.avant");
    let had = to.exists();
    if had {
        // (Seulement un moteur téléchargé : mis de côté le temps du déplacement.)
        let _ = fs::remove_dir_all(&aside);
        fs::rename(to, &aside).map_err(|e| format!("{}: {e}", to.display()))?;
    } else if let Some(parent) = to.parent() {
        fs::create_dir_all(parent).map_err(|e| format!("{}: {e}", parent.display()))?;
    }
    match fs::rename(from, to) {
        Ok(()) => {
            if had {
                let _ = fs::remove_dir_all(&aside);
            }
            Ok(true)
        }
        Err(e) => {
            if had {
                let _ = fs::rename(&aside, to);
            }
            Err(format!("{}: {e}", from.display()))
        }
    }
}
