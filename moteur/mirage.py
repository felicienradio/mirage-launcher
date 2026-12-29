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
change(panels / "awards.rs", [('p.text("SUSPECT NATIVE", 1573.0', 'p.text("MIRAGE", 1573.0')])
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
