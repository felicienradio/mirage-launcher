#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Les changements de Mirage sur le code de Suspect Native (GPL-3.0), remis à chaque nouvelle version de Suspect.

    python3 mirage.py <dossier du code de Suspect Native>

Chaque changement cherche le texte exact qu'il remplace : si Suspect a changé cet endroit, le script s'arrête et le
dit, au lieu de modifier autre chose.
"""
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
panels = root / "native/crates/suspect-pc/src/panels"


def change(path, pairs):
    text = path.read_text(encoding="utf-8")
    for old, new in pairs:
        if text.count(old) != 1:
            sys.exit(f"{path}: {text.count(old)} fois, pas une : {old[:70]!r}")
        text = text.replace(old, new)
    path.write_text(encoding="utf-8", data=text)
    print("changé :", path.relative_to(root))


def colour(name, old, new):
    return (f"pub(super) const {name}: Rgb = {old};", f"pub(super) const {name}: Rgb = {new};")


# Les couleurs de tous les panneaux en jeu : le violet nuit de Mirage au lieu du bleu glace.
change(panels / "theme.rs", [
    colour("GLASS", "(0x09, 0x17, 0x27)", "(0x12, 0x0B, 0x22)"),
    colour("GLASS_TOP", "(0x0E, 0x22, 0x3B)", "(0x1E, 0x13, 0x38)"),
    colour("GLASS_LOW", "(0x05, 0x0C, 0x16)", "(0x0B, 0x07, 0x16)"),
    colour("SEPARATOR", "(0x2A, 0x3C, 0x55)", "(0x3A, 0x2E, 0x55)"),
    colour("CONTROL_RIM", "(0x6F, 0x8B, 0xA8)", "(0x8F, 0x7F, 0xB0)"),
    colour("TEXT_MAIN", "(0xF8, 0xFA, 0xFF)", "(0xFA, 0xF8, 0xFF)"),
    colour("TEXT_SECOND", "(0xC3, 0xD1, 0xE4)", "(0xCF, 0xC6, 0xE4)"),
    colour("TEXT_THIRD", "(0x93, 0xA3, 0xBB)", "(0xA7, 0x9C, 0xC0)"),
    colour("ACCENT", "(0x9A, 0xE2, 0xFF)", "(0xC9, 0xA8, 0xFF)"),
    colour("ACCENT_DEEP", "(0x5F, 0xA9, 0xD6)", "(0x8B, 0x5C, 0xFF)"),
    colour("SELECTION", "(0x13, 0x2F, 0x52)", "(0x2E, 0x1B, 0x55)"),
    colour("PRIMARY_BOTTOM", "(0xCC, 0xDD, 0xF3)", "(0xE0, 0xD4, 0xF8)"),
    colour("TRACK", "(0x3A, 0x4D, 0x68)", "(0x4A, 0x3D, 0x68)"),
    colour("KNOB_RING", "(0x13, 0x2F, 0x52)", "(0x2E, 0x1B, 0x55)"),
])

# Le petit overlay : « Mirage » sans le S de Suspect.
change(panels / "overlay/small.rs", [
    ('const ENGINE: &str = "Native";', 'const ENGINE: &str = "Mirage";'),
    ("""        let sign = pen.sign(SIGN * k);
        let mut x = PAD[0] * k;
        drawn.push(([x.round() as i32, ((high as f32 - SIGN * k) / 2.0).round() as i32], sign, theme::TEXT_MAIN, NAME));
        x += dfont::signature_width(SIGN * k) + 7.0 * k;
""", """        let mut x = PAD[0] * k;
"""),
])

# Le menu en jeu du moteur ne s'ouvre plus (F1, F10, la touche choisie, la manette) : ses réglages sont dans le launcher.
# Son entrée dans le menu pause du jeu est coupée par le launcher (SUSPECT_NATIVE_PAUSE_ENTRIES=0).
change(panels / "mod.rs", [
    ("    matches!(vk, 0x70 | 0x79) || vk != 0 && vk == MENU_KEY.load(Relaxed)\n", "    let _ = (vk, MENU_KEY.load(Relaxed));\n    false\n"),
    ("wanted_of_pad(&pads) | if by_pad { f1::TOGGLE } else { 0 };", "wanted_of_pad(&pads) | if by_pad && open() { f1::TOGGLE } else { 0 };"),
])

# Le nom : Mirage partout où le joueur le lit (grand overlay, menu F1, fenêtre du jeu), et plus de signe « S » dans le grand overlay.
change(panels / "overlay/stats.rs", [
    ('const TITLE: &str = "SUSPECT NATIVE";', 'const TITLE: &str = "MIRAGE";'),
    ("    let signed = c.signature([x0 as f32, (m.head as f32 - sign) / 2.0], sign);", "    let signed = -(s(8, layout_scale(pct)) as f32) + 0.0 * sign;"),
])
change(panels / "page.rs", [('"SUSPECT NATIVE", How::of(QUIET)', '"MIRAGE", How::of(QUIET)')])
change(panels / "f1/look.rs", [('        title: "SUSPECT NATIVE".to_owned(),', '        title: "MIRAGE".to_owned(),')])
change(panels / "f1/studio.rs", [('format!("SUSPECT NATIVE \\u{b7} {}"', 'format!("MIRAGE \\u{b7} {}"')])
change(panels / "awards.rs", [('p.text("SUSPECT NATIVE", 1573.0', 'p.text("MIRAGE", 1573.0'), ('p.text(&v.title, 100.0, 25.0,', 'p.text(&v.title, 108.0, 25.0,')])
change(root / "native/crates/suspect-pc/src/system/window.rs", [('const TITLE: &std::ffi::CStr = c"SUSPECT NATIVE";', 'const TITLE: &std::ffi::CStr = c"MIRAGE";')])


def between(path, start, end, new):
    """Remplace ce qui va de `start` (compris) à `end` (non compris)."""
    text = path.read_text(encoding="utf-8")
    if text.count(start) != 1 or text.count(end) != 1 or text.index(start) > text.index(end):
        sys.exit(f"{path}: repères introuvables : {start[:50]!r} … {end[:50]!r}")
    text = text[: text.index(start)] + new + text[text.index(end):]
    path.write_text(encoding="utf-8", data=text)
    print("changé :", path.relative_to(root))


# L'overlay compact de la maquette Mirage : sans cadre, posé sur l'image ; le nombre d'images par seconde en grand et
# fin, « FPS » en petit violet à côté, et le détail (ms, 1 % bas) sur une petite ligne dessous.
between(panels / "overlay/small.rs", "        let high = (HIGH * k).ceil() as u32;\n", "        for (at, mask, colour, size) in &drawn {\n", """        const BIG: f32 = 40.0;
        const UNIT: f32 = 10.0;
        const SUB: f32 = 11.0;
        let pad = 6.0 * k;
        let mut drawn = Vec::new();
        let mut words = self.words.iter();
        let fps = words.next().map_or("-", |(text, _)| text.as_str());
        let _ = words.next();
        let base = (pad + BIG * k * 0.74).round() as i32;
        let big = pen.write(fps, BIG * k, true, "");
        // (Le bord gauche de l'encre, pas celui de la case du chiffre : le nombre et la ligne du dessous commencent au même endroit.)
        let inked = ink(&big);
        let mut x = pad + big.wide - (inked - big.left) as f32 + 5.0 * k;
        drawn.push(([pad.round() as i32 - inked, base - big.line], big, theme::TEXT_MAIN, BIG));
        let unit = pen.write("FPS", UNIT * k, false, "");
        let mut widest = x + unit.wide;
        drawn.push(([x.round() as i32 - unit.left, base - unit.line], unit, theme::ACCENT, UNIT));
        let under = base + ((7.0 + SUB * 0.74) * k).round() as i32;
        x = pad;
        let mut before = None;
        for (text, kind) in words {
            let within = matches!((before, kind), (Some(Kind::Figure | Kind::Shown), Kind::Label) | (Some(Kind::Before | Kind::BeforeShown), _));
            if before.is_some() {
                x += if within { 3.0 } else { 9.0 } * k;
            }
            before = Some(*kind);
            let colour = match kind {
                Kind::Figure => theme::TEXT_MAIN,
                Kind::Shown | Kind::BeforeShown => theme::ACCENT,
                Kind::Label | Kind::Before => theme::TEXT_SECOND,
            };
            let mask = pen.write(text, SUB * k, false, "");
            let wide = mask.wide;
            let left = if x == pad { ink(&mask) } else { mask.left };
            drawn.push(([x.round() as i32 - left, under - mask.line], mask, colour, SUB));
            x += wide;
        }
        widest = widest.max(x);
        let size = [(widest + pad).ceil() as u32, (under as f32 + SUB * k * 0.3 + pad).ceil() as u32];
        let mut laid = Laid { size, texels: vec![[0; 4]; (size[0] * size[1]) as usize] };
        let halo = 1.0;
        let _ = (strength, colours);
""")
change(panels / "overlay/small.rs", [
    ("        laid.glass(strength, colours);\n", ""),
    ("/// How much a text covers of each texel (0 to 255).\nstruct Mask {", "/// La première colonne où le texte a de l'encre.\nfn ink(mask: &Mask) -> i32 {\n    let [w, h] = mask.size;\n    (0..w).find(|&x| (0..h).any(|y| mask.covers[(y * w + x) as usize] > 40)).map_or(mask.left, |x| x as i32)\n}\n\n/// How much a text covers of each texel (0 to 255).\nstruct Mask {"),
    ("//! The small panel, with what Darner's says", "#![allow(dead_code, unused_variables, unused_mut)]\n//! The small panel, with what Darner's says"),
    ('wide(if figure { "Bahnschrift SemiBold Condensed\\0" } else { "Verdana\\0" });', 'wide(if figure { "Segoe UI Light\\0" } else { "Verdana\\0" });'),
    ("let (name, weight) = dfont::ui_family(figure).unwrap_or((before.as_slice(), if figure { FW_SEMIBOLD } else { FW_NORMAL } as i32));",
     "let (name, weight) = if figure { (before.as_slice(), FW_LIGHT as i32) } else { dfont::ui_family(false).unwrap_or((before.as_slice(), FW_NORMAL as i32)) };"),
])

# La vue avancée de la maquette Mirage : sans cadre ni titre, le nombre d'images par seconde en grand, le détail
# dessous, la courbe des dernières images, une barre fine pour le GPU, le CPU, la VRAM et la RAM, puis trois lignes.
ALLOW = "#![allow(dead_code, unused_variables, unused_mut, unused_imports)]\n"
change(panels / "overlay/stats.rs", [
    ("//! The whole panel, with what Darner's F3 says", ALLOW + "//! The whole panel, with what Darner's F3 says"),
    ("const WIDTH: u32 = 272;", "const WIDTH: u32 = 176;"),
    ("    Line(String),\n    Divider,\n", "    Line(String),\n    Divider,\n    /// Mirage : le nombre d'images par seconde en grand, et une petite ligne dessous.\n    Head { fps: String, sub: String },\n    /// Mirage : un nom, sa valeur, ce qu'il y a à droite, et une barre fine remplie d'autant (0 à 1).\n    Gauge { name: &'static str, value: String, right: String, part: f32 },\n"),
    ("            Row::Divider => self.divider,\n", "            Row::Divider => self.divider,\n            Row::Head { .. } => s(54, layout_scale(self.pct)),\n            Row::Gauge { .. } => s(22, layout_scale(self.pct)),\n"),
    ("m.top + rows(&of.rows) + line", "m.bottom + rows(&of.rows) + line"),
    ("let (mut m, w, ground) = (Measures::of(pct), size[0], COVERS * (1.0 - see.clamp(0.0, 1.0)));", "let (mut m, w, ground) = (Measures::of(pct), size[0], 0.0 * see);"),
    ("    c.fill(from, to, theme::GLASS_LOW);\n    let across = to[0].saturating_sub(from[0]) as usize;", "    let across = to[0].saturating_sub(from[0]) as usize;"),
    ("        Row::Divider => c.line(x0, x1, y + m.divider_at),\n", """        Row::Divider => c.line(x0, x1, y + m.divider_at),
        Row::Head { fps, sub } => {
            let (number, unit, small) = (Face::plain(text_px(40, m.pct)), Face::strong(text_px(9, m.pct)), Face::plain(text_px(10, m.pct)));
            let at = (y + of(32)) as i32;
            let wide = c.text([left, at], fps, number, theme::TEXT_MAIN, false);
            c.text([left + wide + of(5) as i32, at], "FPS", unit, theme::ACCENT, false);
            c.text([left, at + of(15) as i32], sub, small, theme::TEXT_SECOND, false);
        }
        Row::Gauge { name, value, right: says, part } => {
            let (label, number) = (Face::strong(text_px(8, m.pct)), Face::strong(text_px(10, m.pct)));
            let at = (y + of(10)) as i32;
            c.text([left, at], name, label, theme::ACCENT, false);
            c.text([left + of(34) as i32, at], value, number, theme::TEXT_MAIN, false);
            c.text([right, at], says, Face::plain(text_px(9, m.pct)), theme::TEXT_SECOND, true);
            let (top, low) = (y + of(14), y + of(14) + of(2).max(1));
            c.fill([x0, top], [x1, low], theme::TRACK);
            let end = x0 + ((x1 - x0) as f32 * part.clamp(0.0, 1.0)).round() as u32;
            c.fill([x0, top], [end, low], theme::ACCENT);
        }
"""),
])
between(panels / "overlay/stats.rs", "    // The head: the signature, and the engine's name in small capitals.\n", "    for row in &of.rows {\n        draw(&mut c, row, y, &m);", "    let mut y = m.bottom;\n")
change(panels / "overlay/draw.rs", [
    ("        dfont::glass_frame(&mut out, [wide, self.size[1]], radius, true);\n", "        if covers > 0 {\n            dfont::glass_frame(&mut out, [wide, self.size[1]], radius, true);\n        }\n"),
])
change(panels / "overlay/mod.rs", [("//! How the game runs, in a corner of the picture, as Darner shows it:", ALLOW + "//! How the game runs, in a corner of the picture, as Darner shows it:")])
between(panels / "overlay/mod.rs", "        let mut parts: Vec<Vec<Row>> = Vec::new();\n", "    /// What held frames up:", """        let whole = |ms: f32| format!("{:.0}", 1000.0 / ms.max(0.001));
        let mut rows = Vec::new();
        if look.has(Part::Fps) {
            let mut sub = n.frame.map_or(String::new(), |ms| format!("{ms:.1} ms"));
            if let Some([hundredth, ..]) = n.slow.filter(|_| n.last.len() >= ENOUGH) {
                sub += &format!(" \\u{b7} 1% {}", whole(hundredth));
            }
            rows.push(Row::Head { fps: n.frame.map_or("-".into(), whole), sub });
            if !n.last.is_empty() {
                rows.push(Row::Trace(n.last[n.last.len().saturating_sub(FRAMES)..].to_vec()));
            }
        }
        if look.has(Part::Gpu) {
            if let Some(busy) = n.card {
                let warm = self.warm.as_ref().map_or(String::new(), |(value, _)| value.clone());
                rows.push(Row::Gauge { name: "GPU", value: format!("{busy:.0} %"), right: warm, part: (busy as f64 / 100.0) as f32 });
            }
        }
        if look.has(Part::Cpu) {
            if let Some([_, all]) = n.processor {
                rows.push(Row::Gauge { name: "CPU", value: format!("{all:.0} %"), right: String::new(), part: (all as f64 / 100.0) as f32 });
            }
        }
        if look.has(Part::Memory) {
            if let Some([[used, given], _]) = self.card {
                let part = (used as f64 / given.max(1) as f64) as f32;
                rows.push(Row::Gauge { name: "VRAM", value: format!("{:.1} GB", gigabytes(used)), right: format!("/ {:.0} GB", gigabytes(given)), part });
            }
            if let Some(m) = self.memory {
                let used = m.all.saturating_sub(m.free);
                let part = (used as f64 / m.all.max(1) as f64) as f32;
                rows.push(Row::Gauge { name: "RAM", value: format!("{:.1} GB", gigabytes(used)), right: format!("/ {:.0} GB", gigabytes(m.all)), part });
            }
        }
        if look.has(Part::Picture) {
            let [w, h] = self.made.output;
            let (rays, _) = reconstruction(&self.made.reconstruction);
            let upscaler = self.made.upscaler.map_or("Title's own".to_owned(), |(name, _)| name.to_owned());
            rows.push(Row::Line(format!("{w}\\u{d7}{h} \\u{b7} {upscaler}{rays}")));
            rows.extend(n.shown.map(|shown| Row::Line(format!("Frame-gen {shown} FPS"))));
            rows.push(Row::Line(format!("Ray-tracing {}", if self.made.rays { "On" } else { "Off" })));
        }
        Stats { rows, graphs: None, below: Vec::new() }
    }

""")

# Retouches de la vue avancée : les mots dans la langue du jeu, le grand nombre en lettres fines, et une ligne de texte
# n'est plus coupée après son premier mot court.
change(panels / "overlay/mod.rs", [
    ('sub += &format!(" \\u{b7} 1% {}", whole(hundredth));', 'sub += &format!(" \\u{b7} {} {}", super::words::say("1% low"), whole(hundredth));'),
    ('let upscaler = self.made.upscaler.map_or("Title\'s own".to_owned(), |(name, _)| name.to_owned());', 'let upscaler = self.made.upscaler.map_or(super::words::say("Title\'s own").into_owned(), |(name, _)| name.to_owned());'),
    ('Row::Line(format!("Frame-gen {shown} FPS"))', 'Row::Line(format!("{} {shown} FPS", super::words::say("With frame gen")))'),
    ('Row::Line(format!("Ray-tracing {}", if self.made.rays { "On" } else { "Off" }))', 'Row::Line(format!("{} {}", super::words::say("Ray tracing"), super::words::say(if self.made.rays { "On" } else { "Off" })))'),
])
change(panels / "overlay/stats.rs", [
    ("match text.split_once(' ').filter(|(about, _)| about.len() <= 4) {", "match text.split_once(' ').filter(|_| false) {"),
])
change(panels / "overlay/draw.rs", [
    ("                let font = unsafe { CreateFontW(-(face.px as i32), 0, 0, 0, weight, 0, 0, 0, u32::from(set), 0, 0, ANTIALIASED_QUALITY as u32, u32::from(family), name.as_ptr()) };",
     "                let thin = wide(\"Segoe UI Light\\0\");\n                let (name, weight) = if face.px >= 28 && !face.strong && !far { (thin.as_slice(), FW_LIGHT as i32) } else { (name, weight) };\n                let font = unsafe { CreateFontW(-(face.px as i32), 0, 0, 0, weight, 0, 0, 0, u32::from(set), 0, 0, ANTIALIASED_QUALITY as u32, u32::from(family), name.as_ptr()) };"),
])

# Le panneau « ce qui limite les images » (F2) : sans le S de Suspect, en français, et pas en multijoueur, où F2 est
# le menu de VI:MP.
change(panels / "limits.rs", [
    ("    p.shape([MARGIN, y], [1.26, 1.38], Shape::Signature);\n    p.words([MARGIN + 2.0, y], [INSIDE - 2.0, 1.4], say(\"What limits the frames\")",
     "    p.words([MARGIN, y], [INSIDE, 1.4], say(\"What limits the frames\")"),
])
change(panels / "mod.rs", [
    ("WM_KEYDOWN | WM_SYSKEYDOWN if ours && wparam == F2 => {", "WM_KEYDOWN | WM_SYSKEYDOWN if ours && wparam == F2 && std::env::var_os(\"VIMP_SERVER\").is_none() => {"),
])
FRENCH = [
    ("What limits the frames", "Ce qui limite les images"),
    ("Not known yet", "Pas encore connu"),
    ("Windows has only {} GB of memory left to give", "Windows n’a plus que {} Go de mémoire à donner"),
    ("Close other programs, or make room for the page file", "Ferme d’autres programmes, ou fais de la place pour le fichier d’échange"),
    ("Pipelines are being made ({})", "Des pipelines sont en cours de création ({})"),
    ("It passes by itself", "Ça passe tout seul"),
    ("The screen's rate: {} real frames a second", "La fréquence de l’écran : {} images réelles par seconde"),
    ("A lower frame generation, or \\\"Stay under the screen's rate\\\" off", "Moins de génération d’images, ou coupe « Rester sous la fréquence de l’écran »"),
    ("The limit of {} frames a second", "La limite de {} images par seconde"),
    ("Set a higher limit", "Mets une limite plus haute"),
    ("The graphics card, busy {}%", "La carte graphique, occupée à {} %"),
    ("A lower render size or upscaler mode, or less ray tracing", "Une taille de rendu ou un mode de mise à l’échelle plus bas, ou moins de ray tracing"),
    ("The graphics card, busy {}%: Reflex holds each frame back {} ms for it", "La carte graphique, occupée à {} % : Reflex retient chaque image {} ms pour elle"),
    ("The graphics card and the processor: the card is busy {}%", "La carte graphique et le processeur : la carte est occupée à {} %"),
    ("A lower render size helps a little, frame generation more", "Baisser la taille de rendu aide un peu, la génération d’images davantage"),
    ("The processor: the card is busy only {}%", "Le processeur : la carte n’est occupée qu’à {} %"),
    ("Frame generation, or fewer programs beside the game; a lower render size will not help", "La génération d’images, ou moins de programmes à côté du jeu ; baisser la taille de rendu n’aidera pas"),
    ("The card's memory is nearly full ({} of {} GB)", "La mémoire de la carte est presque pleine ({} sur {} Go)"),
    ("Lower textures, a higher memory limit, or close what else uses the card", "Baisse les textures, monte la limite de mémoire, ou ferme ce qui utilise aussi la carte"),
    ("The memory runs at {} MT/s and is made for {}", "La mémoire tourne à {} MT/s et elle est faite pour {}"),
    ("Turn on XMP or EXPO in the BIOS", "Active XMP ou EXPO dans le BIOS"),
]
change(panels / "words.rs", [
    ("    let Some(&(_, key, spanish)) = WORDS",
     "    if language == \"fr\" {\n        if let Some(&(_, french)) = FRENCH.iter().find(|word| word.0 == text) {\n            return Cow::Borrowed(french);\n        }\n    }\n    let Some(&(_, key, spanish)) = WORDS"),
    ("/// What limits the frames (F2).\nconst LIMITS",
     "/// (Mirage) Les mêmes en français.\nconst FRENCH: &[(&str, &str)] = &[\n" + "".join(f'    ("{en}", "{fr}"),\n' for en, fr in FRENCH) + "];\n\n/// What limits the frames (F2).\nconst LIMITS"),
])

# La pastille d'une ligne (« FPS : 119 ») : sans le S de Suspect.
change(panels / "overlay/line.rs", [
    ("    let begins = pad + signature_width(sign).ceil() as u32 + of(7);", "    let begins = pad + (0.0 * signature_width(sign)) as u32;"),
    ("    c.signature([pad as f32, (high as f32 - sign) / 2.0], sign);\n", ""),
])

# Quand le jeu est en pause, les chiffres (overlay, pastille, panneau F2) s'effacent : ils ne passent plus sur son menu.
change(panels / "mod.rs", [
    ("        let panes: Vec<_> = self.painted.iter().rev().flatten().cloned().collect();",
     "        let hidden = suspect_input::paused();\n        let panes: Vec<_> = self.painted.iter().enumerate().rev().filter(|(at, _)| !(hidden && matches!(at, 1 | 3 | 5))).filter_map(|(_, pane)| pane.clone()).collect();"),
])

# Les messages du moteur à l'écran, en français quand le jeu est en français.
pc = panels.parent
change(panels / "mod.rs", [
    ("pub fn open() -> bool {", "/// (Mirage) `french` quand le jeu est en français, `english` sinon.\npub fn fr(english: &'static str, french: &'static str) -> &'static str {\n    if suspect_core::i18n::language() == \"fr\" { french } else { english }\n}\n\npub fn open() -> bool {"),
])
change(pc / "advice.rs", [
    ('crate::panels::notice("Graphics driver", "Its room for shaders is small. Start the game as administrator once.");',
     'crate::panels::notice(crate::panels::fr("Graphics driver", "Pilote graphique"), crate::panels::fr("Its room for shaders is small. Start the game as administrator once.", "Sa place pour les shaders est petite. Lance le jeu une fois en administrateur."));'),
    ('crate::panels::notice("Memory", format!("It runs at {runs} MT/s and is made for {made_for}: XMP or EXPO is off in the BIOS."));',
     'crate::panels::notice(crate::panels::fr("Memory", "Mémoire"), if crate::panels::fr("", "fr").is_empty() { format!("It runs at {runs} MT/s and is made for {made_for}: XMP or EXPO is off in the BIOS.") } else { format!("Elle tourne à {runs} MT/s et elle est faite pour {made_for} : XMP ou EXPO est coupé dans le BIOS.") });'),
])
change(pc / "render/promise.rs", [
    ('crate::panels::notice("Memory", "Windows has almost none left to give. Close other programs or make the page file larger.");',
     'crate::panels::notice(crate::panels::fr("Memory", "Mémoire"), crate::panels::fr("Windows has almost none left to give. Close other programs or make the page file larger.", "Windows n’en a presque plus à donner. Ferme d’autres programmes ou agrandis le fichier d’échange."));'),
])
change(pc / "screenshot.rs", [
    ('panels::notice("Screenshot", format!("not taken: {why}"));', 'panels::notice(panels::fr("Screenshot", "Capture d’écran"), if panels::fr("", "fr").is_empty() { format!("not taken: {why}") } else { format!("pas prise : {why}") });'),
    ('panels::notice("Screenshot", path.file_name()', 'panels::notice(panels::fr("Screenshot", "Capture d’écran"), path.file_name()'),
])

# La simulation rapide (code de PengVIn, GPL-3.0-or-later) : ce qui est loin ou caché est calculé moins souvent.
engine = pc / "engine"
own = pathlib.Path(__file__).resolve().parent / "simulation_rapide"
for piece in sorted(own.rglob("*.rs")):
    place = engine / piece.relative_to(own)
    place.parent.mkdir(parents=True, exist_ok=True)
    place.write_bytes(piece.read_bytes().replace(b"\r\n", b"\n"))
    print("ajouté :", place.relative_to(root))
change(engine / "mod.rs", [
    ("mod event_pool;\n", "mod event_pool;\nmod fast_simulation;\n"),
    ("        object_room::install(base)?;\n", "        object_room::install(base)?;\n        fast_simulation::install(base)?;\n"),
])

# Les interfaces du moteur au style Mirage : le M du launcher à la place du S de Suspect, partout où il est dessiné.
M = [(40, 340), (40, 60), (118, 60), (200, 190), (282, 60), (360, 60), (360, 340), (284, 340), (284, 196), (200, 326), (116, 196), (116, 340)]


def half(above):
    """Le M coupé par le trait du logo : ce qui est au-dessus, ou au-dessous. Dans une boîte de 48 sur 42."""
    # (Le trait va de (-50, 282,75) à (450, 135,25) ; il est large de 16, un peu plus ici pour rester visible en petit.)
    def side(p):
        d = p[1] - (268 - 0.295 * p[0]) + (11 if above else -11)
        return -d if above else d

    out = []
    for a, b in zip(M, M[1:] + M[:1]):
        da, db = side(a), side(b)
        if da >= 0:
            out.append(a)
        if (da >= 0) != (db >= 0):
            t = da / (da - db)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return [((x - 40) * 0.15, (y - 60) * 0.15) for x, y in out]


def points(of):
    return "[" + ", ".join(f"({x:.3f}, {y:.3f})" for x, y in of) + "]"


UPPER, LOWER = half(True), half(False)
dfont = panels / "f1/overlay/dfont.rs"
between(dfont, "/// The S as the launcher draws it", "/// How wide the S is when it is so high.", f"""/// (Mirage) Le M du launcher, dans une boîte de 48 sur 42 : ce qui est au-dessus de son trait, et ce qui est dessous.
const SIGNATURE_BOX: (f32, f32) = (48.0, 42.0);
#[rustfmt::skip]
const SIGNATURE_UPPER: [(f32, f32); {len(UPPER)}] = {points(UPPER)};
#[rustfmt::skip]
const SIGNATURE_LOWER: [(f32, f32); {len(LOWER)}] = {points(LOWER)};

""")
change(dfont, [
    ("let lower = SIGNATURE_UPPER.map(|(x, y)| (x0 + (SIGNATURE_BOX.0 - x) * scale, y0 + (SIGNATURE_BOX.1 - y) * scale));",
     "let lower = SIGNATURE_LOWER.map(|(x, y)| (x0 + x * scale, y0 + y * scale));"),
    ("for piece in [&upper, &lower] {", "for piece in [&upper[..], &lower[..]] {"),
])
between(dfont, "    fn the_signature_is_the_launchers_s() {\n", "    #[test]\n    fn a_frame_of_glass_goes_around_a_panel_and_leaves_its_middle() {", """    fn the_signature_is_the_launchers_s() {
        // (Mirage) Le M : quatre fois sa boîte. Ses deux jambes, vides entre elles en bas, et le trait qui le coupe.
        let black = (0, 0, 0);
        assert_eq!(signature_width(168.0), 192.0);
        let mut canvas = Canvas::new(200, 176).unwrap();
        canvas.clear(black);
        canvas.signature((4.0, 4.0), 168.0, Some((255, 255, 255)));
        let white = (255, 255, 255);
        assert_eq!([canvas.pixel(20, 30), canvas.pixel(180, 30), canvas.pixel(20, 160), canvas.pixel(180, 160)], [white; 4]);
        assert_eq!([canvas.pixel(100, 10), canvas.pixel(80, 165), canvas.pixel(1, 1), canvas.pixel(26, 115)], [black; 4]);
    }

""")
change(panels / "theme.rs", [
    ("[(0xFF, 0xFF, 0xFF), (0xC1, 0xD5, 0xEF), (0xF8, 0xFA, 0xFF)];", "[(0xFF, 0xFF, 0xFF), (0xE4, 0xD9, 0xF8), (0xB9, 0xA4, 0xE6)];"),
])
change(panels / "page.rs", [
    ("const S: [f32; 2] = [1.26, 1.38];", "const S: [f32; 2] = [1.58, 1.38];"),
    # (Une fenêtre part du violet du menu, pas du noir.)
    ("round: 1.0, ground: ([INK, GROUND], 1.0)", "round: 1.0, ground: ([super::theme::rgb(super::theme::GLASS_TOP), GROUND], 1.0)"),
])

change(panels / "paint.rs", [("assert!((at(w / 2, 3) & 255) < (at(w / 2, h - 3) & 255), \"deep black at its top, the night's blue below\");", "assert!((at(w / 2, 3) & 255) > (at(w / 2, h - 3) & 255), \"the menu's violet at its top, the night below\");")])

# « Préparation des shaders », avant le jeu : le même panneau que le menu Mirage (en-tête au M, grand titre, carte, bouton argent).
between(panels / "waiting.rs", "    page.signed([MARGIN, 1.25]);\n", "/// How long the rest takes, as it was worked out;", """    page.shape([MARGIN, 1.15], [2.2, 1.93], Shape::Signature);
    page.words([MARGIN + 2.95, 0.95], [16.0, 2.3], "Mirage", How::of(TEXT).em(1.45).bold());
    if over == Spot::Close {
        page.shape(CLOSE[0], CLOSE[1], Shape::Round(0.7, TEXT, 0.15));
    }
    page.words(CLOSE[0], CLOSE[1], "\\u{d7}", How::of(if over == Spot::Close { TEXT } else { QUIET }).em(1.35).at(Side::Middle));
    page.shape([0.1, 4.2], [SIZE_OF[0] - 0.2, 0.1], Shape::Line);
    let title = i18n::text("preload.title");
    let em = (ROOM / super::paint::width(title, true)).clamp(0.9, 1.9);
    page.words([MARGIN, 5.1], [ROOM, 2.6], title, How::of(TEXT).em(em).bold());
    page.words([MARGIN, 7.9], [ROOM, 2.7], i18n::text("preload.description"), How::of(QUIET).em(0.94).wrap());
    // (La carte : un bord fin, un fond violet nuit, une lueur en haut à droite.)
    const CARD: [[f32; 2]; 2] = [[MARGIN, 11.2], [ROOM, 4.9]];
    const IN: f32 = 1.3;
    let [[x, y], [w, h]] = CARD;
    page.shape([x, y], [w, h], Shape::Round(0.95, [0x4D, 0x40, 0x6B], 1.0));
    page.shape([x + 0.07, y + 0.07], [w - 0.14, h - 0.14], Shape::Round(0.9, [0x10, 0x08, 0x20], 1.0));
    let part = if now.begins { 1.0 } else { now.part };
    page.shape([x + IN, y + 3.3], [w - 2.0 * IN, 0.6], Shape::Progress(part));
    if now.begins {
        page.words([x + IN, y + 0.8], [w - 2.0 * IN, 2.2], i18n::text("profiles.launching"), How::of(TEXT).em(1.4).bold());
        return page;
    }
    page.words([x + IN, y + 0.6], [w / 2.0 - IN, 2.5], format!("{} %", (part * 100.0) as u32), How::of(TEXT).em(1.9).bold());
    page.words([x + w / 2.0, y + 1.3], [w / 2.0 - IN, 1.5], how_long(now.left), How::of(QUIET).at(Side::Right));
    let [[x, y], [w, h]] = BUTTON;
    if over == Spot::Button {
        page.shape([x - 0.16, y - 0.16], [w + 0.32, h + 0.32], Shape::Round(0.9, ACCENT, 1.0));
    }
    page.shape([x, y], [w, h], Shape::Round(0.75, [0xF1, 0xEC, 0xFB], 1.0));
    page.words([x + 0.8, y], [w - 1.6, h], i18n::text("preload.play_now"), How::of(INK).bold().at(Side::Middle));
    page.words([MARGIN, y - 0.35], [ROOM - w - 1.6, 3.15], i18n::text("preload.play_now_description"), How::of(FAINT).em(0.82).wrap());
    page
}

""")
change(panels / "waiting.rs", [
    ("const SIZE_OF: [f32; 2] = [36.0, 18.0];", "const SIZE_OF: [f32; 2] = [36.0, 21.0];"),
    ("if now.begins { 14.6 }", "if now.begins { 18.3 }"),
    ("- MARGIN - 11.5, 13.95], [11.5, 2.25]];", "- MARGIN - 11.5, 17.2], [11.5, 2.5]];"),
    ("(at(28.0, 15.0), at(28.0, 13.0), at(5.0, 15.0),", "(at(28.0, 18.0), at(28.0, 16.0), at(5.0, 18.0),"),
    ("spot([560.0, 300.0], 20.0, true)", "spot([560.0, 360.0], 20.0, true)"),
    ("at(18.0, 9.0) >> 24 == 255", "at(18.0, 13.0) >> 24 == 255"),
    ('for part in ["SUSPECT NATIVE", "43 %"', 'for part in ["Mirage", "43 %"'),
    ('wide("SUSPECT NATIVE"));', 'wide("MIRAGE"));'),
])

# La carte « création des shaders » pendant le jeu : le M, et une barre violette à gauche comme les lignes du chat.
change(panels / "building.rs", [
    ("    const LEFT: f32 = MARGIN + 2.15;", "    const LEFT: f32 = MARGIN + 3.6;"),
    ("    page.shape([MARGIN, 1.3], [1.26, 1.38], Shape::Signature);", "    page.shape([MARGIN, 1.35], [2.4, 2.1], Shape::Signature);"),
    ("const SIZE_OF: [f32; 2] = [34.0, 7.9];", "const SIZE_OF: [f32; 2] = [36.0, 7.7];"),
])

# Les messages à l'écran : une barre de couleur à gauche, comme les lignes du chat de Mirage, au lieu du point.
change(panels / "notice.rs", [
    ("        p.shape([MARGIN, y], [DOT, 1.25], dot);\n", "        let colour = if notice.stays == LASTS { WARN } else { ACCENT };\n        p.shape([MARGIN, y + 0.1], [0.2, 2.6], Shape::Round(0.1, colour, 1.0));\n"),
    ("if let Mark::Shape { shape: Shape::Dot(colour), .. } = m { Some(*colour) }", "if let Mark::Shape { shape: Shape::Dot(colour) | Shape::Round(_, colour, _), .. } = m { Some(*colour) }"),
])

# La fenêtre du programme lui-même (préparation des fichiers, erreurs), son choix de profil, et son icône.
suspect = root / "apps/suspect"
change(suspect / "src/preload_ui.rs", [
    ("        ink: (2, 3, 7),", "        ink: (5, 3, 10),"),
    ("        night: (9, 23, 39),", "        night: (18, 11, 34),"),
    ("        line: (42, 60, 85),", "        line: (58, 46, 85),"),
    ("        track: (58, 77, 104),", "        track: (74, 61, 104),"),
    ("        rim: (111, 139, 168),", "        rim: (143, 127, 176),"),
    ("        ring: (19, 47, 82),", "        ring: (46, 27, 85),"),
    ("        accent: (154, 226, 255),", "        accent: (201, 168, 255),"),
    ("        white: (248, 250, 255),", "        white: (250, 248, 255),"),
    ("        text: (195, 209, 228),", "        text: (207, 198, 228),"),
    ("        dim: (147, 163, 187),", "        dim: (167, 156, 192),"),
    ("(204, 221, 243)],", "(224, 212, 248)],"),
    ("        on_silver: (2, 3, 7),", "        on_silver: (20, 10, 38),"),
    ('const NAME: &str = "SUSPECT NATIVE";', 'const NAME: &str = "MIRAGE";'),
    ('format!("SUSPECT NATIVE {}", crate::header::build_name())', 'format!("Mirage {}", crate::header::build_name())'),
])
between(suspect / "src/preload_ui.rs", "    /// The upper of the two pieces of Suspect's S,", "    /// `colour` over the pixel `under`,", "")
between(suspect / "src/preload_ui.rs", "            const STEPS: usize = 12;\n", "            let (w, h) = (self.w, self.h);\n            let pixels = self.pixels();\n            let (x0, x1) = ((l.floor()", f"""            const ROWS: usize = 4;
            // (Mirage) Le M du launcher, ses deux morceaux, dans une boîte de 48 sur 42.
            const PIECES: [&[(f32, f32)]; 2] = [&{points(UPPER)}, &{points(LOWER)}];
            let [l, t, r, b] = at;
            let t = b - (r - l) * 42.0 / 48.0 - (b - t - (r - l) * 42.0 / 48.0) / 2.0;
            let b = t + (r - l) * 42.0 / 48.0;
            let place = |(x, y): (f32, f32)| (l + x / 48.0 * (r - l), t + y / 42.0 * (b - t));
            let mut sides = Vec::new();
            for piece in PIECES {{
                for (i, &from) in piece.iter().enumerate() {{
                    sides.push((place(from), place(piece[(i + 1) % piece.len()])));
                }}
            }}
""")
change(suspect / "src/profile_pick.rs", [
    ('text(c, "SUSPECT NATIVE", name,', 'text(c, "MIRAGE", name,'),
    ('let title = wide("SUSPECT NATIVE");', 'let title = wide("Mirage");'),
])
change(suspect / "src/sdk_offer.rs", [('wide("SUSPECT NATIVE"));', 'wide("Mirage"));')])
(suspect / "victory-suspect.ico").write_bytes((pathlib.Path(__file__).resolve().parent / "interface/mirage.ico").read_bytes())
print("changé : icône du programme")

# Le nom des captures d'écran, et « Suspect » dans les textes de toutes les langues (jamais les étoiles « suspect » du jeu).
change(pc / "screenshot.rs", [
    ('format!("Suspect_{time}.png") } else { format!("Suspect_{time}_{n}.png") }', 'format!("Mirage_{time}.png") } else { format!("Mirage_{time}_{n}.png") }'),
    ('"Suspect_2026-12-17_16-35-12.png"', '"Mirage_2026-12-17_16-35-12.png"'),
    ('"Suspect_2026-12-17_16-35-12_1.png"', '"Mirage_2026-12-17_16-35-12_1.png"'),
])
for path in sorted((root / "locales").glob("*.json")):
    lines = path.read_text(encoding="utf-8").split("\n")
    for i, line in enumerate(lines):
        name, sep, value = line.partition('": "')
        if sep:
            if "achievements.pause_menu_entry" in name:
                value = value.replace("Suspect", "Mirage")
            lines[i] = name + sep + value.replace("SUSPECT NATIVE", "Mirage")
    path.write_text(encoding="utf-8", data="\n".join(lines))
    print("changé :", path.relative_to(root))
