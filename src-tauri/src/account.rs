// SPDX-License-Identifier: GPL-3.0-or-later
//! Le compte du joueur : une connexion Discord faite dans son navigateur, que le panel de Mirage confirme.
//! Mirage ne voit jamais le mot de passe Discord ; il garde seulement le jeton de session que le panel lui donne.
use std::hash::{BuildHasher, Hasher};
use std::time::Duration;

use serde::Serialize;

const PANEL: &str = "https://vi.felicien.xyz";

#[derive(Serialize, Clone, Default)]
pub struct User {
    pub name: String,
    pub avatar: String,
}

/// Un code au hasard pour cette connexion, et la page à ouvrir dans le navigateur.
pub fn start() -> (String, String) {
    let mut code = String::new();
    for _ in 0..3 {
        // (Chaque `RandomState` est tiré du hasard du système.)
        let mut h = std::collections::hash_map::RandomState::new().build_hasher();
        h.write_u64(std::process::id() as u64);
        code.push_str(&format!("{:016x}", h.finish()));
    }
    let url = format!("{PANEL}/auth/discord?s={code}");
    (code, url)
}

pub enum Poll {
    Waiting,
    Done(String, User),
    Refused(String),
}

fn user_of(v: &serde_json::Value) -> User {
    let text = |k: &str| v[k].as_str().unwrap_or_default().chars().take(200).collect::<String>();
    User { name: text("name"), avatar: text("avatar") }
}

pub fn poll(code: &str) -> Result<Poll, String> {
    let c = crate::engine::client()?;
    let v: serde_json::Value = c.get(format!("{PANEL}/v1/auth/poll?s={code}")).timeout(Duration::from_secs(15)).send().and_then(|r| r.error_for_status()).map_err(|e| e.to_string())?.json().map_err(|e| e.to_string())?;
    if let Some(error) = v["error"].as_str() {
        return Ok(Poll::Refused(error.to_owned()));
    }
    match v["token"].as_str() {
        Some(token) if token.len() >= 20 && token.len() <= 100 && token.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-') => Ok(Poll::Done(token.to_owned(), user_of(&v["user"]))),
        _ => Ok(Poll::Waiting),
    }
}

/// Le joueur de ce jeton. `Ok(None)` : le panel ne le connaît plus (ou le compte est banni). `Err` : pas de réseau.
pub fn me(token: &str) -> Result<Option<User>, String> {
    let c = crate::engine::client()?;
    let r = c.get(format!("{PANEL}/v1/me")).bearer_auth(token).timeout(Duration::from_secs(15)).send().map_err(|e| e.to_string())?;
    if r.status().as_u16() == 401 {
        return Ok(None);
    }
    let v: serde_json::Value = r.error_for_status().map_err(|e| e.to_string())?.json().map_err(|e| e.to_string())?;
    if v["banned"].as_bool() == Some(true) {
        return Ok(None);
    }
    Ok(Some(user_of(&v["user"])))
}

/// Ce compte est-il sur la whitelist du serveur ? `Err` : le panel ne répond pas.
pub fn mp_allowed(token: &str) -> Result<bool, String> {
    let c = crate::engine::client()?;
    let r = c.get(format!("{PANEL}/v1/mp/access")).bearer_auth(token).timeout(Duration::from_secs(15)).send().map_err(|e| e.to_string())?;
    if r.status().as_u16() == 401 {
        return Ok(false);
    }
    let v: serde_json::Value = r.error_for_status().map_err(|e| e.to_string())?.json().map_err(|e| e.to_string())?;
    Ok(v["allowed"].as_bool() == Some(true))
}

/// Le laissez-passer de cette partie et le mot de passe du serveur. C'est le serveur qui le fait vérifier par le panel.
pub fn mp_pass(token: &str) -> Result<(String, String), String> {
    let c = crate::engine::client().map_err(|_| "mp_down")?;
    let r = c.post(format!("{PANEL}/v1/mp/pass")).bearer_auth(token).header("content-type", "application/json").body("{}").timeout(Duration::from_secs(15)).send().map_err(|_| "mp_down")?;
    if matches!(r.status().as_u16(), 401 | 403) {
        return Err("mp_refused".into());
    }
    let v: serde_json::Value = r.error_for_status().map_err(|_| "mp_down")?.json().map_err(|_| "mp_down")?;
    let (pass, password) = (v["pass"].as_str().unwrap_or_default(), v["password"].as_str().unwrap_or_default());
    if pass.len() != 64 || !pass.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b)) {
        return Err("mp_down".into());
    }
    Ok((pass.to_owned(), password.to_owned()))
}

pub fn logout(token: &str) {
    if let Ok(c) = crate::engine::client() {
        let _ = c.post(format!("{PANEL}/v1/logout")).bearer_auth(token).timeout(Duration::from_secs(10)).send();
    }
}
