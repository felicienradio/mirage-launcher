// SPDX-License-Identifier: GPL-3.0-or-later
//! Les réglages de Suspect Native : `settings.ini`, à côté des sauvegardes. Le fichier est au joueur : une clé
//! n'est jamais que remplacée sur sa ligne ; une clé absente va à la fin de sa section, une section absente à la
//! fin du fichier. Le reste (commentaires, lignes d'autres programmes) n'est pas touché.
//! Suit `native/crates/suspect-pc/src/settings/file.rs` de Suspect Native (GPL-3.0).

use std::collections::BTreeMap;
use std::path::Path;

/// `clé = valeur` d'une ligne ; rien pour un commentaire, une section ou une ligne vide.
fn entry(line: &str) -> Option<(&str, &str)> {
    let t = line.trim();
    if t.is_empty() || t.starts_with([';', '#', '[']) {
        return None;
    }
    let (key, value) = t.split_once('=')?;
    let key = key.trim();
    (!key.is_empty() && key.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'_')).then_some((key, value.trim()))
}

/// Ce que le fichier dit : la dernière valeur de chaque clé.
pub fn read(path: &Path) -> BTreeMap<String, String> {
    let text = std::fs::read_to_string(path).unwrap_or_default();
    text.trim_start_matches('\u{feff}').lines().filter_map(entry).map(|(k, v)| (k.to_string(), v.to_string())).collect()
}

/// Le texte du fichier avec `key = value`, comme l'écrit le moteur.
pub fn with(text: &str, key: &str, value: &str, section: &str) -> String {
    let bom = text.starts_with('\u{feff}');
    let body = text.strip_prefix('\u{feff}').unwrap_or(text);
    let newline = if body.contains("\r\n") { "\r\n" } else { "\n" };
    let mut lines: Vec<String> = body.lines().map(str::to_owned).collect();
    let line = format!("{key} = {value}");
    if let Some(i) = lines.iter().rposition(|l| entry(l).is_some_and(|(k, _)| k == key)) {
        lines[i] = line;
    } else {
        let header = format!("[{section}]");
        // (Sans section : le fichier des touches n'en a pas.)
        match lines.iter().position(|l| !section.is_empty() && l.trim() == header) {
            None if section.is_empty() => lines.push(line),
            Some(start) => {
                let end = lines[start + 1..].iter().position(|l| l.trim().starts_with('[')).map_or(lines.len(), |n| start + 1 + n);
                let after = (start + 1..end).rev().find(|&i| entry(&lines[i]).is_some()).unwrap_or(start);
                lines.insert(after + 1, line);
            }
            None => {
                if !lines.is_empty() {
                    lines.push(String::new());
                }
                lines.push(header);
                lines.push(line);
            }
        }
    }
    format!("{}{}{newline}", if bom { "\u{feff}" } else { "" }, lines.join(newline))
}

/// Écrit une valeur, en entier ou pas du tout. `default` rend la main au moteur pour cette option.
pub fn set(path: &Path, key: &str, value: &str) -> Result<(), String> {
    set_all(path, &[(key.to_string(), value.to_string())], "picture")
}

/// Écrit plusieurs valeurs d'un coup, toutes ou aucune.
pub fn set_all(path: &Path, values: &[(String, String)], section: &str) -> Result<(), String> {
    let fine = |s: &str, extra: &str, most: usize| !s.is_empty() && s.len() <= most && s.chars().all(|c| c.is_ascii_alphanumeric() || extra.contains(c));
    if values.is_empty() || values.len() > 200 || values.iter().any(|(key, value)| !fine(key, "_", 40) || !fine(value, " .,%°/-_+:", 80)) {
        return Err("bad_value".into());
    }
    let before = std::fs::read_to_string(path).unwrap_or_default();
    if before.contains('\0') {
        return Err("bad_file".into());
    }
    if let Some(dir) = path.parent() {
        std::fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    }
    let part = path.with_extension("ini.mirage.new");
    let text = values.iter().fold(before.clone(), |text, (key, value)| with(&text, key, value, section));
    std::fs::write(&part, text).map_err(|e| e.to_string())?;
    std::fs::rename(&part, path).map_err(|e| {
        let _ = std::fs::remove_file(&part);
        e.to_string()
    })
}

#[cfg(test)]
mod tests {
    #[test]
    fn a_preset_replaces_its_keys_and_keeps_the_rest() {
        let file = std::env::temp_dir().join(format!("mirage-reglages-{}.ini", std::process::id()));
        std::fs::write(&file, "; à moi\r\n[picture]\r\nray_tracing = hardware\r\nframe_rate = 120\r\n[hud]\r\nx = 1\r\n").unwrap();
        let values = [("ray_tracing", "off"), ("exposure", "+0.25")].map(|(k, v)| (k.to_string(), v.to_string()));
        super::set_all(&file, &values, "picture").unwrap();
        let text = std::fs::read_to_string(&file).unwrap();
        assert!(super::set_all(&file, &[("ray_tracing".into(), "off\nx = 2".into())], "picture").is_err());
        std::fs::remove_file(&file).unwrap();
        assert_eq!(text, "; à moi\r\n[picture]\r\nray_tracing = off\r\nframe_rate = 120\r\nexposure = +0.25\r\n[hud]\r\nx = 1\r\n");
    }
}
