// SPDX-License-Identifier: GPL-3.0-or-later
// Les touches de Suspect Native 3.0.1 (native/crates/suspect-pc/src/panels/f1/base/mouse.rs, GPL-3.0) : le nom de la
// ligne dans controls.ini, son libellé et sa touche d'origine (clavier QWERTY).
const CONTROLS = [
 {
  "key": "move_up",
  "group": "move",
  "fr": "Avancer / Accélérer",
  "en": "Move forward / Gas",
  "def": "W"
 },
 {
  "key": "move_down",
  "group": "move",
  "fr": "Reculer / Freiner",
  "en": "Move backward / Brake",
  "def": "S"
 },
 {
  "key": "move_left",
  "group": "move",
  "fr": "Aller à gauche / Tourner à gauche",
  "en": "Move left / Steer left",
  "def": "A"
 },
 {
  "key": "move_right",
  "group": "move",
  "fr": "Aller à droite / Tourner à droite",
  "en": "Move right / Steer right",
  "def": "D"
 },
 {
  "key": "look_up",
  "best": "none",
  "group": "move",
  "fr": "Regarder en haut",
  "en": "Look up",
  "def": "I"
 },
 {
  "key": "look_down",
  "best": "none",
  "group": "move",
  "fr": "Regarder en bas",
  "en": "Look down",
  "def": "K"
 },
 {
  "key": "look_left",
  "best": "none",
  "group": "move",
  "fr": "Regarder à gauche",
  "en": "Look left",
  "def": "J"
 },
 {
  "key": "look_right",
  "best": "none",
  "group": "move",
  "fr": "Regarder à droite",
  "en": "Look right",
  "def": "L"
 },
 {
  "key": "sprint",
  "group": "foot",
  "fr": "Sauter / Valider (A)",
  "en": "Jump / Confirm (A)",
  "def": "Shift"
 },
 {
  "key": "jump",
  "group": "foot",
  "fr": "Corps à corps (X)",
  "en": "Melee (X)",
  "def": "Space"
 },
 {
  "key": "reload",
  "group": "foot",
  "fr": "S’accroupir / Retour (B)",
  "en": "Crouch / Back (B)",
  "def": "R"
 },
 {
  "key": "enter_vehicle",
  "group": "car",
  "fr": "Monter / Voler un véhicule (Y)",
  "en": "Enter / Hijack (Y)",
  "def": "F"
 },
 {
  "key": "interact",
  "group": "foot",
  "fr": "Interagir (croix droite)",
  "en": "Interact (D-pad Right)",
  "def": "E"
 },
 {
  "key": "confirm",
  "group": "other",
  "fr": "Valider (menus)",
  "en": "Confirm (menus)",
  "def": "Enter"
 },
 {
  "key": "cancel",
  "group": "other",
  "fr": "Retour (menus)",
  "en": "Back (menus)",
  "def": "Backspace"
 },
 {
  "key": "weapon_wheel",
  "group": "foot",
  "fr": "Roue des armes (LB)",
  "en": "Weapon wheel (LB)",
  "def": "Tab"
 },
 {
  "key": "cover",
  "group": "foot",
  "fr": "Se mettre à couvert / Inventaire suivant (RB)",
  "en": "Cover / Next inventory (RB)",
  "def": "Q"
 },
 {
  "key": "crouch",
  "group": "foot",
  "fr": "Courir / Klaxon (LS)",
  "en": "Sprint / Horn (LS)",
  "def": "Ctrl"
 },
 {
  "key": "look_behind",
  "best": "C",
  "group": "foot",
  "fr": "Regarder derrière (RS)",
  "en": "Look behind (RS)",
  "def": "C"
 },
 {
  "key": "focus",
  "group": "foot",
  "fr": "Concentration / Spécial (LS+RS)",
  "en": "Focus / Special (LS+RS)",
  "def": "CapsLock"
 },
 {
  "key": "menu",
  "group": "other",
  "fr": "Pause / Menu (Start)",
  "en": "Pause / Menu (Start)",
  "def": "Esc"
 },
 {
  "key": "view",
  "group": "other",
  "fr": "Carte / Vue (Back)",
  "en": "Map / View (Back)",
  "def": "V"
 },
 {
  "key": "dpad_up",
  "group": "other",
  "fr": "Croix haut (téléphone)",
  "en": "D-pad Up (Phone)",
  "def": "Up"
 },
 {
  "key": "dpad_down",
  "group": "other",
  "fr": "Croix bas",
  "en": "D-pad Down",
  "def": "Down"
 },
 {
  "key": "dpad_left",
  "group": "other",
  "fr": "Croix gauche",
  "en": "D-pad Left",
  "def": "Left"
 },
 {
  "key": "dpad_right",
  "group": "other",
  "fr": "Croix droite",
  "en": "D-pad Right",
  "def": "Right"
 },
 {
  "key": "shoot_key",
  "group": "foot",
  "fr": "Tirer, touche de secours (RT)",
  "en": "Shoot fallback (RT)",
  "def": "Mouse1"
 },
 {
  "key": "aim_key",
  "group": "foot",
  "fr": "Viser, touche de secours (LT)",
  "en": "Aim fallback (LT)",
  "def": "Mouse2"
 },
 {
  "key": "handbrake",
  "group": "car",
  "fr": "Frein à main (A)",
  "en": "Driving handbrake (A)",
  "def": "Space"
 },
 {
  "key": "right_stick_mouse",
  "group": "other",
  "fr": "Souris vers stick droit",
  "en": "Mouse -> Right stick",
  "def": "Alt"
 },
 {
  "key": "walk",
  "best": "B",
  "group": "foot",
  "fr": "Marcher (maintenir)",
  "en": "Walk (hold)",
  "def": "none"
 },
 {
  "key": "horn",
  "group": "car",
  "fr": "Klaxon (véhicule)",
  "en": "Horn (in vehicle)",
  "def": "N"
 },
 {
  "key": "nitrous",
  "best": "Mouse4",
  "group": "car",
  "fr": "Nitro (véhicule)",
  "en": "Nitrous (in vehicle)",
  "def": "none"
 },
 {
  "key": "radio_wheel",
  "best": "Y",
  "group": "car",
  "fr": "Radio / menu du véhicule",
  "en": "Radio / vehicle menu (in vehicle)",
  "def": "none"
 },
 {
  "key": "screenshot",
  "group": "other",
  "fr": "Capture d’écran",
  "en": "Screenshot",
  "def": "F12"
 },
 {
  "key": "headlights",
  "group": "car",
  "fr": "Phares (véhicule)",
  "en": "Headlights (in vehicle)",
  "def": "H"
 },
 {
  "key": "headlight_mode",
  "best": "J",
  "group": "car",
  "fr": "Phares : mode suivant (véhicule)",
  "en": "Headlights: next mode (in vehicle)",
  "def": "none"
 },
 {
  "key": "vehicle_duck",
  "best": "Z",
  "group": "car",
  "fr": "Se baisser (véhicule)",
  "en": "Duck (in vehicle)",
  "def": "none"
 },
 {
  "key": "auto_drive",
  "group": "car",
  "fr": "Conduite automatique (véhicule)",
  "en": "Auto drive on / off (in vehicle)",
  "def": "none"
 },
 {
  "key": "cinematic_camera",
  "best": "L",
  "group": "car",
  "fr": "Caméra cinématique (véhicule)",
  "en": "Cinematic camera (in vehicle)",
  "def": "none"
 },
 {
  "key": "indicator_left",
  "best": "Num1",
  "group": "car",
  "fr": "Clignotant gauche (véhicule)",
  "en": "Indicator left (in vehicle)",
  "def": "none"
 },
 {
  "key": "indicator_right",
  "best": "Num3",
  "group": "car",
  "fr": "Clignotant droit (véhicule)",
  "en": "Indicator right (in vehicle)",
  "def": "none"
 },
 {
  "key": "radio_next",
  "best": "O",
  "group": "car",
  "fr": "Station de radio suivante (véhicule)",
  "en": "Next radio station (in vehicle)",
  "def": "none"
 },
 {
  "key": "radio_previous",
  "best": "I",
  "group": "car",
  "fr": "Station de radio précédente (véhicule)",
  "en": "Previous radio station (in vehicle)",
  "def": "none"
 },
 {
  "key": "radio_off",
  "best": "U",
  "group": "car",
  "fr": "Radio marche / arrêt (véhicule)",
  "en": "Radio on / off (in vehicle)",
  "def": "none"
 },
 {
  "key": "exit_vehicle",
  "group": "car",
  "fr": "Sortir du véhicule",
  "en": "Exit vehicle",
  "def": "none"
 },
 {
  "key": "holster",
  "best": "Mouse5",
  "group": "foot",
  "fr": "Ranger / sortir l’arme",
  "en": "Holster / draw weapon",
  "def": "none"
 },
 {
  "key": "sprint_on_foot",
  "group": "foot",
  "fr": "Courir (à pied)",
  "en": "Sprint (on foot)",
  "def": "none"
 },
 {
  "key": "jump_on_foot",
  "group": "foot",
  "fr": "Sauter (à pied)",
  "en": "Jump (on foot)",
  "def": "none"
 },
 {
  "key": "crouch_on_foot",
  "group": "foot",
  "fr": "S’accroupir (à pied)",
  "en": "Crouch (on foot)",
  "def": "none"
 },
 {
  "key": "take_cover",
  "group": "foot",
  "fr": "Se mettre à couvert (à pied)",
  "en": "Take cover (on foot)",
  "def": "none"
 },
 {
  "key": "phone",
  "best": "P",
  "group": "foot",
  "fr": "Téléphone (à pied)",
  "en": "Phone (on foot)",
  "def": "none"
 },
 {
  "key": "switch_character",
  "best": "F5",
  "group": "foot",
  "fr": "Changer de personnage (à pied)",
  "en": "Switch character (on foot)",
  "def": "none"
 },
 {
  "key": "character_wheel",
  "best": "F6",
  "group": "foot",
  "fr": "Roue des personnages (à pied)",
  "en": "Character wheel (on foot)",
  "def": "none"
 },
 {
  "key": "special_ability",
  "group": "foot",
  "fr": "Capacité spéciale (à pied)",
  "en": "Special ability (on foot)",
  "def": "none"
 },
 {
  "key": "map_key",
  "best": "M",
  "group": "other",
  "fr": "Carte",
  "en": "Map",
  "def": "none"
 },
 {
  "key": "skip_cutscene",
  "group": "other",
  "fr": "Passer la cinématique",
  "en": "Skip cutscene",
  "def": "none"
 },
 {
  "key": "left_stick_drag",
  "group": "other",
  "fr": "Énigme : stick gauche (maintenir)",
  "en": "Puzzle drag: left stick (hold)",
  "def": "none"
 },
 {
  "key": "right_stick_drag",
  "group": "other",
  "fr": "Énigme : stick droit (icône R)",
  "en": "Puzzle drag: right stick (R icon)",
  "def": "none"
 },
 {
  "key": "flight_throttle_up",
  "best": "W",
  "group": "air",
  "fr": "Avion : accélérer / monter",
  "en": "Aircraft: throttle up / climb",
  "def": "none"
 },
 {
  "key": "flight_throttle_down",
  "best": "S",
  "group": "air",
  "fr": "Avion : ralentir / descendre",
  "en": "Aircraft: throttle down / descend",
  "def": "none"
 },
 {
  "key": "flight_yaw_left",
  "best": "A",
  "group": "air",
  "fr": "Avion : lacet à gauche (X)",
  "en": "Aircraft: yaw left (X)",
  "def": "Q"
 },
 {
  "key": "flight_yaw_right",
  "best": "D",
  "group": "air",
  "fr": "Avion : lacet à droite (B)",
  "en": "Aircraft: yaw right (B)",
  "def": "E"
 },
 {
  "key": "flight_pitch_down",
  "best": "Num8",
  "group": "air",
  "fr": "Avion : piquer",
  "en": "Aircraft: pitch forward (nose down)",
  "def": "none"
 },
 {
  "key": "flight_pitch_up",
  "best": "Num5",
  "group": "air",
  "fr": "Avion : cabrer",
  "en": "Aircraft: pitch back (nose up)",
  "def": "none"
 },
 {
  "key": "flight_roll_left",
  "best": "Num4",
  "group": "air",
  "fr": "Avion : roulis à gauche",
  "en": "Aircraft: roll left",
  "def": "none"
 },
 {
  "key": "flight_roll_right",
  "best": "Num6",
  "group": "air",
  "fr": "Avion : roulis à droite",
  "en": "Aircraft: roll right",
  "def": "none"
 },
 {
  "key": "flight_fire",
  "best": "Space",
  "group": "air",
  "fr": "Avion : tirer (RB)",
  "en": "Aircraft: fire (RB)",
  "def": "none"
 },
 {
  "key": "flight_gear",
  "best": "G",
  "group": "air",
  "fr": "Avion : train d’atterrissage (L3)",
  "en": "Aircraft: landing gear (L3)",
  "def": "G"
 },
 {
  "key": "trigger_strength_up",
  "group": "other",
  "fr": "Force des gâchettes +",
  "en": "Trigger strength up",
  "def": "none"
 },
 {
  "key": "trigger_strength_down",
  "group": "other",
  "fr": "Force des gâchettes −",
  "en": "Trigger strength down",
  "def": "none"
 },
 {
  "key": "lt_strength_up",
  "group": "other",
  "fr": "Force de LT +",
  "en": "LT strength up",
  "def": "none"
 },
 {
  "key": "lt_strength_down",
  "group": "other",
  "fr": "Force de LT −",
  "en": "LT strength down",
  "def": "none"
 },
 {
  "key": "rt_strength_up",
  "group": "other",
  "fr": "Force de RT +",
  "en": "RT strength up",
  "def": "none"
 },
 {
  "key": "rt_strength_down",
  "group": "other",
  "fr": "Force de RT −",
  "en": "RT strength down",
  "def": "none"
 },
 {
  "key": "quick_throw",
  "group": "foot",
  "fr": "Lancer rapide",
  "en": "Quick throw",
  "def": "G"
 },
 {
  "key": "switch_shoulder",
  "group": "foot",
  "fr": "Changer d’épaule",
  "en": "Switch shoulder",
  "def": "X"
 },
 {
  "key": "dive",
  "group": "foot",
  "fr": "Plonger",
  "en": "Dive",
  "def": "Ctrl"
 },
 {
  "key": "vehicle_aim",
  "group": "car",
  "fr": "Viser depuis un véhicule",
  "en": "Aim from a vehicle",
  "def": "Mouse2"
 }
];
