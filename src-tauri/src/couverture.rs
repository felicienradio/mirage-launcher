// SPDX-License-Identifier: GPL-3.0-or-later
//! Au multijoueur, l'écran de chargement de Mirage couvre le jeu dès que sa fenêtre s'ouvre, jusqu'à ce que celui du
//! serveur soit là : on ne voit ni n'entend l'accueil du jeu. Le jeu lui-même n'est pas touché : une fenêtre par-dessus,
//! et le son de son programme coupé dans le mélangeur de Windows, puis toujours remis.

use std::ffi::c_void;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant, SystemTime};
use tauri::{AppHandle, Manager, WebviewUrl, WebviewWindowBuilder};
use windows::core::{Interface, BOOL, PWSTR};
use windows::Win32::Foundation::{CloseHandle, HWND, LPARAM, POINT, RECT};
use windows::Win32::Graphics::Gdi::ClientToScreen;
use windows::Win32::Media::Audio::{eMultimedia, eRender, IAudioSessionControl2, IAudioSessionManager2, IMMDeviceEnumerator, ISimpleAudioVolume, MMDeviceEnumerator};
use windows::Win32::System::Com::{CoCreateInstance, CoInitializeEx, CLSCTX_ALL, COINIT_MULTITHREADED};
use windows::Win32::System::Threading::{OpenProcess, QueryFullProcessImageNameW, PROCESS_NAME_WIN32, PROCESS_QUERY_LIMITED_INFORMATION};
use windows::Win32::UI::WindowsAndMessaging::*;

const LABEL: &str = "couverture";
/// Au plus, si le jeu reste bloqué avant le serveur : on le montre tel qu'il est.
const MOST: Duration = Duration::from_secs(180);

fn image_of(pid: u32) -> Option<String> {
    unsafe {
        let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid).ok()?;
        let mut name = [0u16; 1024];
        let mut len = name.len() as u32;
        let ok = QueryFullProcessImageNameW(process, PROCESS_NAME_WIN32, PWSTR(name.as_mut_ptr()), &mut len).is_ok();
        let _ = CloseHandle(process);
        ok.then(|| String::from_utf16_lossy(&name[..len as usize]).to_lowercase())
    }
}

struct Search {
    wanted: String,
    found: Option<(HWND, u32, i32)>,
}

extern "system" fn look(window: HWND, data: LPARAM) -> BOOL {
    // SAFETY: l'adresse donnée par `game_window`, vivante pendant tout l'appel.
    let search = unsafe { &mut *(data.0 as *mut Search) };
    unsafe {
        let mut r = RECT::default();
        if IsWindowVisible(window).as_bool() && GetClientRect(window, &mut r).is_ok() && r.right >= 320 && r.bottom >= 200 {
            let mut pid = 0;
            GetWindowThreadProcessId(window, Some(&mut pid));
            let size = r.right * r.bottom;
            if search.found.map_or(true, |(_, _, s)| size > s) && image_of(pid).as_deref() == Some(search.wanted.as_str()) {
                search.found = Some((window, pid, size));
            }
        }
    }
    true.into()
}

/// La fenêtre du jeu et son programme.
fn game_window(exe: &str) -> Option<(HWND, u32)> {
    let mut search = Search { wanted: exe.to_owned(), found: None };
    let _ = unsafe { EnumWindows(Some(look), LPARAM(&mut search as *mut Search as isize)) };
    search.found.map(|(w, pid, _)| (w, pid))
}

/// Coupe ou remet le son des programmes `exe` ; vrai si l'un d'eux en a.
fn mute(exe: &str, off: bool) -> bool {
    let go = || -> windows::core::Result<bool> {
        let mut any = false;
        unsafe {
            let devices: IMMDeviceEnumerator = CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)?;
            let sessions = devices.GetDefaultAudioEndpoint(eRender, eMultimedia)?.Activate::<IAudioSessionManager2>(CLSCTX_ALL, None)?.GetSessionEnumerator()?;
            for i in 0..sessions.GetCount()? {
                let Ok(control) = sessions.GetSession(i) else { continue };
                let Ok(pid) = control.cast::<IAudioSessionControl2>().and_then(|c| c.GetProcessId()) else { continue };
                if pid != 0 && image_of(pid).as_deref() == Some(exe) {
                    control.cast::<ISimpleAudioVolume>()?.SetMute(off, std::ptr::null())?;
                    any = true;
                }
            }
        }
        Ok(any)
    };
    go().unwrap_or(false)
}

/// Windows retient qu'un programme est muet : ce fichier dit qu'il reste un son à remettre, même si Mirage a été coupé net.
fn mark() -> PathBuf {
    crate::config_path().with_file_name("son-a-remettre")
}

/// À l'ouverture de Mirage : remet le son du jeu s'il était resté coupé.
pub fn repair() {
    let Ok(exe) = fs::read_to_string(mark()) else { return };
    std::thread::spawn(move || {
        let _ = unsafe { CoInitializeEx(None, COINIT_MULTITHREADED) };
        while mark().exists() && !crate::RUNNING.load(std::sync::atomic::Ordering::SeqCst) {
            if mute(&exe, false) {
                let _ = fs::remove_file(mark());
                return;
            }
            std::thread::sleep(Duration::from_secs(3));
        }
    });
}

/// Ce que VI:MP a écrit depuis `since` dans son journal le plus récent.
fn said(mods: &Path, since: SystemTime) -> String {
    let newest = fs::read_dir(mods)
        .into_iter()
        .flatten()
        .flatten()
        .filter(|e| {
            let n = e.file_name().to_string_lossy().to_lowercase();
            n.starts_with("vimp") && n.ends_with(".log") && !n.contains("anterior")
        })
        .filter_map(|e| Some((e.metadata().ok()?.modified().ok()?, e.path())))
        .filter(|(t, _)| *t >= since)
        .max();
    newest.and_then(|(_, p)| fs::read(p).ok()).map(|b| String::from_utf8_lossy(&b).into_owned()).unwrap_or_default()
}

/// Où en est l'arrivée : l'écran du serveur est là, puis il est parti.
fn step(log: &str) -> (bool, bool) {
    let shows = log.contains("] loadscreen: ") && log.contains(" shows, from");
    let there = if shows { log.contains(" started; its page stays") } else { log.contains("] welcome: we are player") };
    (there, if shows { log.contains("] loadscreen: closed") } else { there })
}

/// Prépare la couverture pour la partie qui se lance : `exe` le programme du jeu, `mods` là où VI:MP écrit son journal.
pub fn start(app: AppHandle, exe: PathBuf, mods: PathBuf, name: String, lang: String) {
    let since = SystemTime::now();
    std::thread::spawn(move || {
        let exe = exe.display().to_string().to_lowercase();
        let _ = unsafe { CoInitializeEx(None, COINIT_MULTITHREADED) };
        let photos: Vec<String> = crate::journal::home_images().iter().filter_map(|u| u.find("/files/slides/").map(|i| u[i..].to_owned())).collect();
        let script = format!("window.COUVERTURE={};", serde_json::json!({ "photos": photos, "nom": name, "langue": lang }));
        if let Some(old) = app.get_webview_window(LABEL) {
            let _ = old.destroy();
        }
        // Déjà à la taille de l'écran : la page n'a pas à se redessiner quand elle se montre.
        let (w, h) = app.primary_monitor().ok().flatten().map_or((1280.0, 720.0), |m| (m.size().width as f64 / m.scale_factor(), m.size().height as f64 / m.scale_factor()));
        let window = WebviewWindowBuilder::new(&app, LABEL, WebviewUrl::App("chargement/index.html".into()))
            .title("Mirage")
            .decorations(false)
            .shadow(false)
            .position(0.0, 0.0)
            .inner_size(w, h)
            .skip_taskbar(true)
            .focused(false)
            .visible(false)
            .initialization_script(&script)
            .build();
        let window = match window {
            Ok(w) => w,
            Err(e) => return crate::journal::log("error", &format!("couverture: {e}")),
        };
        let Ok(handle) = window.hwnd() else { return };
        let ours = HWND(handle.0 as *mut c_void);
        unsafe {
            let style = GetWindowLongPtrW(ours, GWL_EXSTYLE);
            SetWindowLongPtrW(ours, GWL_EXSTYLE, style | (WS_EX_NOACTIVATE.0 | WS_EX_TOOLWINDOW.0) as isize);
        }
        // La préparation du moteur peut durer : on attend la fenêtre du jeu tant que la partie est en cours.
        let mut began: Option<Instant> = None;
        let mut there: Option<Instant> = None;
        let (mut gone, mut shown, mut fronted, mut tick) = (false, false, false, 0u32);
        loop {
            std::thread::sleep(Duration::from_millis(40));
            tick += 1;
            let game = game_window(&exe);
            let Some((g, _)) = game else {
                if began.is_some() || !crate::RUNNING.load(std::sync::atomic::Ordering::SeqCst) {
                    break;
                }
                continue;
            };
            if began.is_none() {
                began = Some(Instant::now());
                let _ = fs::write(mark(), &exe);
                let _ = window.eval("debuter()");
                crate::journal::log("info", "couverture: posée");
            }
            let age = began.map_or(Duration::ZERO, |t| t.elapsed());
            if tick % 5 == 0 {
                mute(&exe, true);
                let (page, closed) = step(&said(&mods, since));
                if page && there.is_none() {
                    there = Some(Instant::now());
                }
                if closed {
                    break;
                }
            }
            if !gone && (there.is_some_and(|t| t.elapsed() > Duration::from_millis(1500)) || age > MOST) {
                gone = true;
                let _ = window.eval("partir()");
                std::thread::sleep(Duration::from_millis(350));
                let _ = window.hide();
                crate::journal::log("info", &format!("couverture: levée après {:.1} s", age.as_secs_f32()));
            }
            if age > MOST + Duration::from_secs(60) {
                break;
            }
            if gone {
                continue;
            }
            // Par-dessus le jeu seulement : quand le joueur passe à un autre programme, elle s'efface avec lui.
            unsafe {
                let front = GetForegroundWindow();
                let mut pid = 0;
                GetWindowThreadProcessId(front, Some(&mut pid));
                let game_in_front = front == g || image_of(pid).as_deref() == Some(exe.as_str());
                fronted |= game_in_front;
                // Le jeu s'affiche avant de prendre la main : on n'attend pas qu'il l'ait pour le couvrir.
                let opening = !fronted && age < Duration::from_secs(20);
                let wanted = !IsIconic(g).as_bool() && (opening || game_in_front || front.0.is_null() || pid == std::process::id());
                if wanted {
                    let (mut r, mut p) = (RECT::default(), POINT::default());
                    let _ = GetClientRect(g, &mut r);
                    let _ = ClientToScreen(g, &mut p);
                    let _ = SetWindowPos(ours, Some(HWND_TOPMOST), p.x, p.y, r.right, r.bottom, SWP_NOACTIVATE | SWP_SHOWWINDOW);
                } else if shown {
                    let _ = ShowWindow(ours, SW_HIDE);
                }
                shown = wanted;
            }
        }
        let _ = window.destroy();
        // Le son revient toujours : quelques essais, le temps que le jeu en ait un.
        for _ in 0..20 {
            if mute(&exe, false) {
                let _ = fs::remove_file(mark());
                break;
            }
            std::thread::sleep(Duration::from_millis(500));
        }
    });
}

#[cfg(test)]
mod tests {
    use super::step;

    #[test]
    fn the_cover_lifts_when_the_servers_page_is_there() {
        let shows = "[18:27:48.798] loadscreen: mirage-chargement (html/index.html, 9 files) shows, from the launcher's folder\n[1] welcome: we are player 3\n";
        assert_eq!(step(""), (false, false));
        assert_eq!(step(shows), (false, false));
        let started = format!("{shows}[18:27:51.517 s3471.882] loadscreen: mirage-chargement started; its page stays\n");
        assert_eq!(step(&started), (true, false));
        assert_eq!(step(&format!("{started}[18:28:03.480 s3] loadscreen: closed (its script closed it)")), (true, true));
        assert_eq!(step("[18:27:48.7] welcome: we are player 3"), (true, true));
    }
}
