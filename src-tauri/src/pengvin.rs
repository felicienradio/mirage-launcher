// SPDX-License-Identifier: GPL-3.0-or-later
//! Le moteur de Linux : PengVIn (GPL-3.0-or-later, radicle z2K8fticzSEZb5PF9YDFk2GHY3V3b, relevé au commit e296278).
//! Mirage garde ses réglages, ses touches et son interface : ici, il les traduit dans un fichier à lui que PengVIn
//! lit au lancement. Rien n'est pris ni changé dans un PengVIn que le joueur aurait installé à part.
//! Tout ce fichier est du calcul : il se vérifie aussi sous Windows.
#![cfg_attr(windows, allow(dead_code))]

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::process::Command;

pub type Values = BTreeMap<String, String>;

/// Les touches de PengVIn, telles quelles ; Mirage n'y change que celles que le joueur a choisies.
const BINDS: &str = include_str!("../donnees/touches-pengvin.txt");

/// Où vont les choses de ce moteur, sous le dossier `native` de Mirage.
pub struct Places {
    pub home: PathBuf,
}

impl Places {
    pub fn new(native: &Path) -> Self {
        Self { home: native.join("home") }
    }
    pub fn config(&self) -> PathBuf {
        self.home.join("mirage.toml")
    }
    pub fn binds(&self) -> PathBuf {
        self.home.join("mirage-touches.txt")
    }
    /// Les dossiers du bureau, pour que PengVIn n'écrive rien hors de Mirage.
    fn base(&self) -> [(&'static str, PathBuf); 4] {
        [("XDG_CONFIG_HOME", "config"), ("XDG_DATA_HOME", "donnees"), ("XDG_CACHE_HOME", "cache"), ("XDG_STATE_HOME", "etat")].map(|(k, d)| (k, self.home.join("bureau").join(d)))
    }
}

/// Un réglage de Mirage que PengVIn sait suivre : la clé de Mirage, celle de PengVIn, et chaque choix traduit.
type Row = (&'static str, &'static str, &'static [(&'static str, &'static str)]);
const ON: &[(&str, &str)] = &[("off", "false"), ("on", "true")];
const ROWS: &[Row] = &[
    ("display_mode", "display.fullscreen", &[("borderless", "true"), ("windowed", "false")]),
    ("aspect_ratio", "display.aspect_ratio", &[("16:9", "\"16:9\""), ("16:10", "\"16:10\""), ("21:9", "\"21:9\""), ("32:9", "\"32:9\""), ("4:3", "\"4:3\"")]),
    ("hdr", "display.hdr", ON),
    ("taa", "display.anti_aliasing", &[("0", "\"off\""), ("1", "\"taa\""), ("2", "\"taa2\"")]),
    ("upscaler", "display.upscaler", &[("off", "\"off\""), ("dlss", "\"dlss\""), ("fsr", "\"fsr4\""), ("xess", "\"xess\"")]),
    ("upscaler_mode", "display.upscaler_quality", &[
        ("native", "\"native\""), ("ultra quality", "\"ultra_quality\""), ("quality", "\"quality\""), ("balanced", "\"balanced\""), ("performance", "\"performance\""), ("ultra performance", "\"ultra_performance\""),
    ]),
    ("ray_tracing", "display.ray_tracing", &[("hardware", "\"on\""), ("off", "\"off\"")]),
    ("depth_of_field", "display.depth_of_field", ON),
    ("vignette", "display.vignette", ON),
    ("heat_haze", "display.heat_haze", ON),
    ("texture_detail", "display.texture_detail", &[("full", "\"full\""), ("1 level down", "\"half\""), ("2 levels down", "\"quarter\"")]),
    ("frame_generator", "display.frame_generation", &[("fsr", "\"fsr\""), ("dlss", "\"full\""), ("xess", "\"xefg\"")]),
    ("frame_warp", "display.frame_warp", ON),
    ("hud_placement", "display.hud_placement", &[("centered", "\"centered\""), ("screen edges", "\"edges\"")]),
    ("hud_scale", "display.hud_scale", &[("100%", "1.0"), ("125%", "1.25"), ("150%", "1.5")]),
    ("first_person", "title.first_person", ON),
    ("cutscene_bars", "display.cutscenes", &[("on", "\"original\""), ("off", "\"full_width\"")]),
    ("skip_intro", "title.skip_bink", &[("off", "\"off\""), ("on", "\"intro\""), ("all", "\"all\"")]),
    ("skip_start", "title.skip_press_play", ON),
];
/// Les nombres : la clé de Mirage et ses bornes chez PengVIn.
const RESOLUTIONS: &[&str] = &["3840x2160", "3840x1600", "3440x1440", "2560x1600", "2560x1440", "2560x1080", "1920x1200", "1920x1080", "1664x936", "1280x800", "1280x720", "5120x2160", "5120x1440", "3840x2400", "3840x1080", "1680x1050"];
const RATES: &[&str] = &["20", "30", "40", "60", "116", "120", "138", "144", "158", "165", "224", "240", "unlimited"];
const SHARP: &[&str] = &["off", "0.1", "0.2", "0.3", "0.4", "0.5", "0.6", "0.7", "0.8", "0.9", "1"];

/// Une touche de Mirage, les actions qu'elle commande chez PengVIn, et sa touche d'origine là-bas.
const KEYS: &[(&str, &[&str], &str)] = &[
    ("move_up", &["MOVE_FORWARD"], "W"),
    ("move_down", &["MOVE_BACK"], "S"),
    ("move_left", &["MOVE_LEFT"], "A"),
    ("move_right", &["MOVE_RIGHT"], "D"),
    ("look_behind", &["INPUT_LOOK_BEHIND"], "C"),
    ("sprint_on_foot", &["INPUT_SPRINT"], "Shift"),
    ("jump_on_foot", &["INPUT_JUMP"], "Space"),
    ("crouch_on_foot", &["INPUT_DUCK"], "Ctrl"),
    ("take_cover", &["INPUT_COVER", "INPUT_COVER_AIM"], "Q"),
    ("dive", &["INPUT_DIVE"], "Ctrl"),
    ("switch_shoulder", &["INPUT_SWITCH_SHOULDER"], "X"),
    ("holster", &["INPUT_TOGGLE_HOLSTER"], "Tab"),
    ("phone", &["INPUT_PHONE"], "B"),
    ("switch_character", &["INPUT_SWITCH_CHARACTER"], "T"),
    ("special_ability", &["INPUT_SPECIAL_ABILITY", "INPUT_SPECIAL_ABILITY_ACTION", "INPUT_SPECIAL_ABILITY_EXIT"], "CapsLock"),
    ("map_key", &["INPUT_MAP", "INPUT_MAP_MENU_CANCEL"], "M"),
    ("skip_cutscene", &["INPUT_SKIP_CUTSCENE", "INPUT_SKIP_SEQUENCE"], "Enter"),
    ("exit_vehicle", &["INPUT_VEH_EXIT"], "E"),
    ("horn", &["INPUT_VEH_HORN"], "G"),
    ("handbrake", &["INPUT_VEH_HANDBRAKE", "INPUT_VEH_HANDBRAKE_ALT"], "Space"),
    ("headlights", &["INPUT_VEH_HEADLIGHT"], "O"),
    ("vehicle_duck", &["INPUT_VEH_DUCK"], "Ctrl"),
    ("cinematic_camera", &["INPUT_CINEMATIC_CAM", "INPUT_CINEMATIC_CAM_HOLD"], "C"),
    ("indicator_left", &["INPUT_VEH_INDICATOR_LEFT"], "J"),
    ("indicator_right", &["INPUT_VEH_INDICATOR_RIGHT"], "K"),
    ("radio_wheel", &["INPUT_VEH_RADIO_WHEEL"], "X"),
    ("radio_next", &["INPUT_VEH_NEXT_RADIO"], "Period"),
    ("radio_previous", &["INPUT_VEH_PREV_RADIO"], "Comma"),
    ("flight_yaw_left", &["INPUT_VEH_PLANE_YAW_LEFT", "INPUT_VEH_FLY_YAW_LEFT"], "Z"),
    ("flight_yaw_right", &["INPUT_VEH_PLANE_YAW_RIGHT", "INPUT_VEH_FLY_YAW_RIGHT"], "C"),
];

/// Ce que l'interface montre sous Linux : les réglages suivis et leurs choix, et les touches suivies avec leur origine.
#[derive(serde::Serialize, Default)]
pub struct Known {
    pub options: BTreeMap<&'static str, Vec<&'static str>>,
    pub keys: BTreeMap<&'static str, &'static str>,
}

pub fn known() -> Known {
    let mut options: BTreeMap<_, Vec<_>> = ROWS.iter().map(|(key, _, choices)| (*key, choices.iter().map(|(c, _)| *c).collect())).collect();
    options.insert("resolution", RESOLUTIONS.to_vec());
    options.insert("frame_rate", RATES.to_vec());
    options.insert("upscaler_sharpening", SHARP.to_vec());
    options.insert("frame_generation", vec!["off", "2x", "3x", "4x", "5x", "6x"]);
    // (Vide : tous les choix de Mirage vont.)
    options.insert("gamma", Vec::new());
    options.insert("first_person_fov", Vec::new());
    options.insert("water_filter", Vec::new());
    options.insert("tearing", Vec::new());
    Known { options, keys: KEYS.iter().map(|(key, _, usual)| (*key, *usual)).collect() }
}

/// Le nom d'une touche de Mirage chez PengVIn ; rien s'il ne la connaît pas.
fn key_name(name: &str) -> Option<String> {
    let up = name.trim().to_ascii_uppercase();
    let fixed = match up.as_str() {
        "SPACE" => "Space", "SHIFT" => "Shift", "CTRL" => "Ctrl", "ALT" => "Alt", "TAB" => "Tab", "ENTER" => "Enter", "BACKSPACE" => "Backspace", "ESC" => "Esc",
        "UP" => "ArrowUp", "DOWN" => "ArrowDown", "LEFT" => "ArrowLeft", "RIGHT" => "ArrowRight", "CAPSLOCK" => "CapsLock", "INSERT" => "Insert", "DELETE" => "Delete",
        "HOME" => "Home", "END" => "End", "PAGEUP" => "PageUp", "PAGEDOWN" => "PageDown", "MOUSE1" => "LeftClick", "MOUSE2" => "RightClick", "MOUSE3" => "MiddleClick",
        "MOUSE4" => "Mouse4", "MOUSE5" => "Mouse5", "COMMA" => "Comma", "PERIOD" => "Period", "SEMICOLON" => "Semicolon", "SLASH" => "Slash", "BACKSLASH" => "Backslash",
        "QUOTE" => "Quote", "BACKQUOTE" => "Backquote", "MINUS" => "Minus", "EQUALS" => "Equals", "LEFTBRACKET" => "LeftBracket", "RIGHTBRACKET" => "RightBracket",
        _ => "",
    };
    if !fixed.is_empty() {
        return Some(fixed.into());
    }
    if up.len() == 1 && up.bytes().all(|b| b.is_ascii_alphanumeric()) || up.strip_prefix('F').and_then(|n| n.parse::<u8>().ok()).is_some_and(|n| (1..=12).contains(&n)) {
        return Some(up);
    }
    up.strip_prefix("NUM").filter(|n| n.len() == 1 && n.bytes().all(|b| b.is_ascii_digit())).map(|n| format!("Numpad{n}"))
}

/// La ligne `action = touches` avec `new` à la place de `old`, et tout ce qui l'entoure (`^`, `@`, conditions) gardé.
fn rebind(line: &str, old: &str, new: Option<&str>) -> String {
    let Some((action, keys)) = line.split_once('=') else { return line.to_owned() };
    let parts: Vec<String> = keys
        .split(',')
        .filter_map(|part| {
            let t = part.trim();
            let end = t.find(|c: char| !c.is_ascii_alphanumeric()).unwrap_or(t.len());
            if !t[..end].eq_ignore_ascii_case(old) {
                return Some(t.to_owned());
            }
            new.map(|n| format!("{n}{}", &t[end..]))
        })
        .collect();
    format!("{}= {}", action, parts.join(", "))
}

/// Le fichier des touches de PengVIn avec celles du joueur. Une touche qu'il n'a pas changée reste celle de PengVIn.
pub fn binds(keys: &Values) -> String {
    let mut lines: Vec<String> = BINDS.lines().map(str::to_owned).collect();
    for (key, actions, usual) in KEYS {
        // « off » : le joueur a enlevé la touche. (« none » vient aussi des touches jamais réglées : PengVIn garde alors la sienne.)
        let off = keys.get(*key).is_some_and(|v| v == "off");
        let new = keys.get(*key).and_then(|v| v.split(',').find_map(key_name));
        if !off && new.as_ref().is_none_or(|n| n.eq_ignore_ascii_case(usual)) {
            continue;
        }
        for line in &mut lines {
            if line.split_once('=').is_some_and(|(action, _)| actions.contains(&action.trim())) {
                *line = rebind(line, usual, new.as_deref().filter(|_| !off));
                // (Une action sans aucune touche est une erreur pour PengVIn : sa ligne passe en commentaire.)
                if line.trim_end().ends_with('=') {
                    line.insert_str(0, "# ");
                }
            }
        }
    }
    lines.join("\n") + "\n"
}

/// Une chaîne TOML.
fn text(s: &str) -> String {
    let mut out = String::from("\"");
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            c if c.is_control() => out.push_str(&format!("\\u{:04X}", c as u32)),
            c => out.push(c),
        }
    }
    out + "\""
}

pub struct Choices<'a> {
    pub settings: &'a Values,
    pub tune: &'a Values,
    pub overlay: &'a Values,
    pub keys: &'a Values,
    pub console: &'a str,
    pub input: &'a str,
    pub mods: &'a Path,
}

/// Le fichier de réglages donné à PengVIn, refait à chaque lancement. Un choix qu'il ne connaît pas n'y va pas.
pub fn config(places: &Places, c: &Choices) -> String {
    let mut out: BTreeMap<&str, BTreeMap<String, String>> = BTreeMap::new();
    let mut put = |key: &str, value: String| {
        let (section, name) = key.split_once('.').unwrap_or(("", key));
        let section = ["paths", "title", "discord", "display", "input"].into_iter().find(|s| *s == section).unwrap_or("title");
        out.entry(section).or_default().insert(name.to_owned(), value);
    };
    let path = |p: PathBuf| text(&p.display().to_string());
    // Les sauvegardes au même endroit et avec les mêmes noms que sous Windows : les parties de Mirage servent telles quelles.
    put("paths.saves", path(places.home.join("data")));
    put("paths.cache", path(places.home.join("cache-linux")));
    put("paths.logs", path(places.home.join("journaux")));
    put("paths.deps", path(places.home.join("pieces")));
    // Une seule interface : celle de Mirage.
    put("title.splash", "false".into());
    put("title.menu", "false".into());
    put("discord.status", "false".into());
    put("title.mods", text(&c.mods.display().to_string()));
    if ["series-x", "series-s"].contains(&c.console) {
        put("title.console", text(c.console));
    }
    let set = |key: &str| c.settings.get(key).map(String::as_str);
    for (key, theirs, choices) in ROWS {
        if let Some((_, value)) = set(key).and_then(|v| choices.iter().find(|(choice, _)| *choice == v)) {
            put(theirs, (*value).into());
        }
    }
    // La génération d'images : combien (`frame_generation`) et par qui (`frame_generator`), FSR si rien n'est dit.
    match set("frame_generation").and_then(|v| v.strip_suffix('x')?.parse::<u32>().ok()).filter(|n| (2..=6).contains(n)) {
        Some(n) => {
            if set("frame_generator").is_none_or(|g| !["fsr", "dlss", "xess"].contains(&g)) {
                put("display.frame_generation", "\"fsr\"".into());
            }
            put("display.frame_generation_frames", n.to_string());
        }
        None => put("display.frame_generation", "\"off\"".into()),
    }
    if let Some(v) = set("resolution").filter(|v| RESOLUTIONS.contains(v)) {
        put("display.output", text(v));
    }
    if let Some(v) = set("gamma").and_then(|v| v.parse::<u32>().ok()).filter(|n| *n <= 30) {
        put("display.gamma", v.to_string());
    }
    if let Some(v) = set("first_person_fov").and_then(|v| v.parse::<u32>().ok()).filter(|n| (60..=130).contains(n)) {
        put("display.fov_first_person_foot", v.to_string());
    }
    if let Some(v) = set("upscaler_sharpening").filter(|v| SHARP.contains(v)) {
        put("display.fsr_sharpness", format!("{:.2}", v.parse::<f32>().unwrap_or(0.0)));
    }
    match set("frame_rate") {
        Some("unlimited") => put("display.frame_interval", "0.0".into()),
        Some(v) => {
            if let Some(n) = v.parse::<f64>().ok().filter(|n| (10.0..=1000.0).contains(n)) {
                put("display.frame_interval", format!("{:.4}", 1000.0 / n));
            }
        }
        None => {}
    }
    let tune = |key: &str| c.tune.get(key).map(String::as_str);
    if let Some(v) = tune("water_filter") {
        put("display.water_filter", (v == "1").to_string());
    }
    // `tearing = 0` : pas de déchirure, donc la synchronisation.
    put("display.vsync", (tune("tearing") == Some("0")).to_string());
    // La simulation rapide vient de PengVIn : allumée par Mirage des deux côtés, sauf si le joueur la coupe.
    put("title.fast_simulation", (tune("fast_simulation") != Some("0")).to_string());

    let look = |key: &str| c.overlay.get(key).map(String::as_str).unwrap_or_default();
    put("display.perf_hud", text(match look("show") { "small" => "mini", "medium" => "full", _ => "off" }));
    if let Some(n) = look("size").parse::<f32>().ok().filter(|n| (50.0..=200.0).contains(n)) {
        put("display.perf_hud_scale", format!("{:.2}", n / 100.0));
    }
    if ["top-left", "top-right", "bottom-left", "bottom-right"].contains(&look("corner")) {
        put("display.perf_hud_corner", text(&look("corner").replace('-', "_")));
    }
    if let Some(n) = look("opacity").parse::<f32>().ok().filter(|n| (0.0..=100.0).contains(n)) {
        put("display.perf_hud_background", format!("{:.2}", n / 100.0));
    }

    put("input.keyboard_mouse", (c.input != "pad").to_string());
    if let Some(n) = c.keys.get("sensitivity").and_then(|v| v.parse::<f32>().ok()).filter(|n| (0.05..=10.0).contains(n)) {
        put("input.mouse_sensitivity", format!("{n:.2}"));
    }
    put("input.mouse_invert_y", (c.keys.get("invert_y").map(String::as_str) == Some("1")).to_string());
    put("input.key_binds", path(places.binds()));

    let mut file = String::from("# Fait par Mirage à chaque lancement : tes réglages se changent dans Mirage.\n");
    for (section, values) in out {
        file += &format!("\n[{section}]\n");
        for (key, value) in values {
            file += &format!("{key} = {value}\n");
        }
    }
    file
}

/// Écrit les deux fichiers de PengVIn.
pub fn write(places: &Places, c: &Choices) -> std::io::Result<()> {
    std::fs::create_dir_all(&places.home)?;
    for (_, dir) in places.base() {
        std::fs::create_dir_all(dir)?;
    }
    std::fs::write(places.binds(), binds(c.keys))?;
    std::fs::write(places.config(), config(places, c))
}

/// Le lancement : le jeu du joueur, avec les réglages de Mirage. `now` : sans attendre la compilation des shaders.
pub fn command(engine: &Path, places: &Places, game: &Path, now: bool) -> Command {
    let mut cmd = Command::new(engine);
    cmd.args(["run", "--json", "--config"]).arg(places.config()).arg("--game").arg(game);
    if now {
        cmd.args(["--precompile", "off"]);
    }
    for (key, dir) in places.base() {
        cmd.env(key, dir);
    }
    cmd
}

/// Un PengVIn que le joueur a déjà installé, si Mirage n'a pas le sien.
pub fn installed(data: &Path, home: &Path) -> Option<PathBuf> {
    [data.join("PengVIn/current/pengvin"), home.join(".local/bin/pengvin")].into_iter().find(|p| p.is_file())
}

// ---------------------------------------------------------------- ce que PengVIn raconte
/// Un mot ou un nombre d'une ligne ; vide s'il manque ou vaut `null`, ce que PengVIn écrit volontiers.
fn word<'a>(line: &'a serde_json::Value, key: &str) -> &'a str {
    line[key].as_str().unwrap_or_default()
}

fn count(line: &serde_json::Value, key: &str) -> u64 {
    line[key].as_u64().unwrap_or(0)
}

/// Où en est PengVIn, d'après ses lignes JSON.
#[derive(Debug, Clone, PartialEq, Default)]
pub struct Told {
    /// `programs` : il prépare ses pièces ; `pipelines` : il compile les shaders ; `playing` : le jeu s'ouvre.
    pub stage: &'static str,
    pub done: u64,
    pub total: u64,
    /// Pourquoi il a refusé ou s'est arrêté : une clé de message de Mirage, et ce que PengVIn en a dit.
    pub why: Option<(&'static str, String)>,
}

pub fn told(log: &str) -> Told {
    let mut t = Told::default();
    for line in log.lines().filter(|l| l.starts_with('{')) {
        let Ok(l) = serde_json::from_str::<serde_json::Value>(line) else { continue };
        match word(&l, "event") {
            "building" if t.stage != "playing" => (t.stage, t.done, t.total) = ("programs", count(&l, "done").min(count(&l, "total")), count(&l, "total")),
            "shaders" if t.stage != "playing" => (t.stage, t.done, t.total) = ("pipelines", count(&l, "done").min(count(&l, "total")), count(&l, "total")),
            "phase" if word(&l, "phase") == "shaders" && word(&l, "state") == "started" => (t.stage, t.done, t.total) = ("pipelines", 0, 0),
            "phase" if word(&l, "phase") == "title" && word(&l, "state") == "started" => (t.stage, t.done, t.total) = ("playing", 0, 0),
            "refused" => {
                t.why = Some((
                    match word(&l, "kind") {
                        "driver" => "linux_driver",
                        "game" => "linux_game",
                        "locked" => "linux_locked",
                        "requirement" => "linux_requirement",
                        "fetch" => "network",
                        "source" | "build" => "linux_build",
                        _ => "linux_engine",
                    },
                    word(&l, "message").to_owned(),
                ))
            }
            "ended" => match word(&l, "outcome") {
                "device_lost" => t.why = Some(("linux_card_lost", String::new())),
                "failed" | "killed" => t.why = Some(("linux_crash", format!("code {}", l["code"].as_i64().map_or("?".into(), |c| c.to_string())))),
                _ => {}
            },
            _ => {}
        }
    }
    t
}

#[cfg(test)]
mod tests {
    use super::*;

    fn map(l: &[(&str, &str)]) -> Values {
        l.iter().map(|(k, v)| (k.to_string(), v.to_string())).collect()
    }

    fn made(settings: &[(&str, &str)], tune: &[(&str, &str)], overlay: &[(&str, &str)], keys: &[(&str, &str)], input: &str) -> String {
        let (s, t, o, k) = (map(settings), map(tune), map(overlay), map(keys));
        config(&Places { home: "/m/home".into() }, &Choices { settings: &s, tune: &t, overlay: &o, keys: &k, console: "series-x", input, mods: Path::new("/m/mo\"ds") })
    }

    fn has(file: &str, section: &str, line: &str) -> bool {
        file.split("\n[").any(|part| part.starts_with(&format!("{section}]\n")) && part.lines().any(|l| l == line))
    }

    #[test]
    fn settings_of_mirage_become_pengvins() {
        let f = made(
            &[("resolution", "2560x1440"), ("display_mode", "borderless"), ("upscaler", "fsr"), ("upscaler_mode", "ultra quality"), ("frame_rate", "144"), ("texture_detail", "1 level down"), ("ray_tracing", "off"), ("hud_scale", "125%"), ("gamma", "31"), ("exposure", "+0.5")],
            &[("tearing", "0"), ("fast_simulation", "0")],
            &[("show", "small"), ("size", "75"), ("corner", "bottom-right"), ("opacity", "50")],
            &[("sensitivity", "1.5"), ("invert_y", "1")],
            "pad",
        );
        for line in ["output = \"2560x1440\"", "fullscreen = true", "upscaler = \"fsr4\"", "upscaler_quality = \"ultra_quality\"", "frame_interval = 6.9444", "texture_detail = \"half\"", "ray_tracing = \"off\"", "hud_scale = 1.25", "vsync = true", "frame_generation = \"off\"", "perf_hud = \"mini\"", "perf_hud_scale = 0.75", "perf_hud_corner = \"bottom_right\"", "perf_hud_background = 0.50"] {
            assert!(has(&f, "display", line), "{line}\n{f}");
        }
        assert!(has(&f, "title", "fast_simulation = false") && has(&f, "title", "console = \"series-x\"") && has(&f, "title", "mods = \"/m/mo\\\"ds\"") && has(&f, "title", "menu = false"));
        assert!(has(&f, "input", "keyboard_mouse = false") && has(&f, "input", "mouse_sensitivity = 1.50") && has(&f, "input", "mouse_invert_y = true"));
        assert!(has(&f, "paths", "saves = \"/m/home/data\""));
        // Hors des bornes ou inconnu : pas écrit, PengVIn refuserait tout le fichier.
        assert!(!f.contains("gamma") && !f.contains("exposure"));
    }

    #[test]
    fn frame_generation_needs_a_number_and_a_maker() {
        assert!(has(&made(&[("frame_generation", "3x")], &[], &[], &[], "auto"), "display", "frame_generation = \"fsr\""));
        let f = made(&[("frame_generation", "2x"), ("frame_generator", "xess")], &[], &[], &[], "auto");
        assert!(has(&f, "display", "frame_generation = \"xefg\"") && has(&f, "display", "frame_generation_frames = 2"));
        assert!(has(&made(&[("frame_generator", "dlss")], &[], &[], &[], "auto"), "display", "frame_generation = \"off\""));
    }

    fn line<'a>(file: &'a str, action: &str) -> &'a str {
        file.lines().find(|l| l.split_once('=').is_some_and(|(a, _)| a.trim() == action)).unwrap()
    }

    #[test]
    fn the_keys_of_the_player_replace_pengvins() {
        let f = binds(&map(&[("move_up", "Up"), ("phone", "P"), ("map_key", "N"), ("horn", "H"), ("take_cover", "none"), ("radio_next", "NUM6"), ("switch_character", "é"), ("flight_yaw_left", "Q")]));
        assert_eq!(line(&f, "MOVE_FORWARD"), "MOVE_FORWARD = ArrowUp");
        assert_eq!(line(&f, "INPUT_PHONE"), "INPUT_PHONE = P^");
        assert_eq!(line(&f, "INPUT_MAP"), "INPUT_MAP = N, F1");
        assert_eq!(line(&f, "INPUT_MAP_MENU_CANCEL"), "INPUT_MAP_MENU_CANCEL = Esc, Tab if RICO_LEGEND_OPEN, N");
        assert_eq!(line(&f, "INPUT_VEH_HORN"), "INPUT_VEH_HORN = H unless RICO_NITROUS, Shift if RICO_NITROUS");
        assert_eq!(line(&f, "INPUT_VEH_NEXT_RADIO"), "INPUT_VEH_NEXT_RADIO = X, Numpad6");
        assert_eq!(line(&f, "INPUT_COVER"), "INPUT_COVER = Q");
        assert_eq!(line(&f, "INPUT_SWITCH_CHARACTER"), "INPUT_SWITCH_CHARACTER = T");
        assert_eq!(line(&f, "INPUT_VEH_PLANE_YAW_LEFT"), "INPUT_VEH_PLANE_YAW_LEFT = Q@");
        // Rien de choisi : le fichier de PengVIn, mot pour mot.
        assert_eq!(binds(&Values::new()).trim_end(), BINDS.trim_end());
    }

    #[test]
    fn every_key_mirage_shows_exists_at_pengvin() {
        for (key, actions, usual) in KEYS {
            for action in *actions {
                let found = BINDS.lines().filter(|l| !l.starts_with('#')).any(|l| l.split_once('=').is_some_and(|(a, k)| a.trim() == *action && k.split(',').any(|k| k.trim().split(|c: char| !c.is_ascii_alphanumeric()).next() == Some(usual))));
                assert!(found, "{key}: {action} = {usual}");
            }
            assert!(key_name(usual).is_some(), "{usual}");
        }
    }

    #[test]
    fn what_pengvin_says_is_followed() {
        let log = "bruit\n{\"event\":\"building\",\"what\":\"radv\",\"done\":3,\"total\":10}\n";
        assert_eq!(told(log), Told { stage: "programs", done: 3, total: 10, why: None });
        let log = format!("{log}{{\"event\":\"phase\",\"phase\":\"shaders\",\"state\":\"started\",\"code\":null}}\n{{\"event\":\"shaders\",\"done\":50,\"total\":200,\"cached\":1}}\n");
        assert_eq!((told(&log).stage, told(&log).done, told(&log).total), ("pipelines", 50, 200));
        let open = format!("{log}{{\"event\":\"phase\",\"phase\":\"title\",\"state\":\"started\",\"code\":null}}\n{{\"event\":\"sha");
        assert_eq!(told(&open).stage, "playing");
        // (Des shaders compilés en jeu ne ramènent pas à la préparation.)
        assert_eq!(told(&format!("{log}{{\"event\":\"phase\",\"phase\":\"title\",\"state\":\"started\",\"code\":null}}\n{{\"event\":\"shaders\",\"done\":1,\"total\":2}}\n")).stage, "playing");
        let no = told("{\"event\":\"refused\",\"kind\":\"requirement\",\"code\":12,\"message\":\"meson\"}\n");
        assert_eq!(no.why, Some(("linux_requirement", "meson".into())));
        assert_eq!(told("{\"event\":\"ended\",\"code\":0,\"outcome\":\"exited\",\"record\":\"/x\"}\n").why, None);
        assert_eq!(told("{\"event\":\"ended\",\"code\":139,\"outcome\":\"failed\",\"record\":\"/x\"}\n").why.unwrap().0, "linux_crash");
    }

    /// Un faux moteur : il lit ce que Mirage lui donne et raconte une partie, comme le vrai.
    #[cfg(unix)]
    #[test]
    fn a_whole_launch_with_a_fake_engine() {
        use std::os::unix::fs::PermissionsExt;
        let dir = std::env::temp_dir().join(format!("mirage-faux-moteur-{}", std::process::id()));
        let at = Places { home: dir.join("un dossier/home") };
        std::fs::create_dir_all(&dir).unwrap();
        let engine = dir.join("faux pengvin");
        std::fs::write(&engine, "#!/bin/sh\n[ \"$1 $2 $3\" = 'run --json --config' ] && grep -q '^fast_simulation = true' \"$4\" && [ -d \"$XDG_DATA_HOME\" ] || exit 9\n\
            echo '{\"event\":\"building\",\"done\":1,\"total\":4}'\n[ \"$7\" = --precompile ] || echo '{\"event\":\"shaders\",\"done\":2,\"total\":8}'\n\
            echo '{\"event\":\"phase\",\"phase\":\"title\",\"state\":\"started\"}'\necho '{\"event\":\"ended\",\"code\":0,\"outcome\":\"exited\"}'\n").unwrap();
        std::fs::set_permissions(&engine, std::fs::Permissions::from_mode(0o755)).unwrap();
        let none = Values::new();
        write(&at, &Choices { settings: &none, tune: &none, overlay: &none, keys: &none, console: "", input: "auto", mods: &dir }).unwrap();
        for now in [false, true] {
            let out = command(&engine, &at, Path::new("/un jeu"), now).output().unwrap();
            let log = String::from_utf8(out.stdout).unwrap();
            assert!(out.status.success(), "{log}");
            assert_eq!(log.contains("shaders"), !now);
            let t = told(&log);
            assert_eq!((t.stage, t.why), ("playing", None));
        }
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn a_key_can_be_taken_away() {
        let file = binds(&map(&[("horn", "off"), ("headlights", "off"), ("jump_on_foot", "none")]));
        assert!(file.lines().filter(|l| !l.starts_with('#')).all(|l| !l.starts_with("INPUT_VEH_HEADLIGHT ") && !l.trim_end().ends_with('=')));
        // (Le klaxon garde sa deuxième touche, celle de la nitro.)
        assert!(file.lines().any(|l| l == "INPUT_VEH_HORN = Shift if RICO_NITROUS"));
        assert!(file.lines().any(|l| l.starts_with("INPUT_JUMP ") && l.contains("Space")));
    }

    #[test]
    fn the_command_keeps_everything_under_mirage() {
        let cmd = command(Path::new("/m/mirage-pengvin"), &Places { home: "/m/home".into() }, Path::new("/jeu"), true);
        let args: Vec<_> = cmd.get_args().map(|a| a.to_string_lossy().into_owned()).collect();
        assert_eq!(args, ["run", "--json", "--config", "/m/home/mirage.toml", "--game", "/jeu", "--precompile", "off"]);
        assert_eq!(cmd.get_envs().filter(|(k, v)| k.to_string_lossy().starts_with("XDG_") && v.is_some_and(|v| Path::new(v).starts_with("/m/home/bureau"))).count(), 4);
    }
}
