// SPDX-License-Identifier: GPL-3.0-or-later
// Les options de Suspect Native 3.0.1 (crates/suspect-game/src/settings.rs, GPL-3.0) : clé du fichier, choix, et
// quand le changement compte (Now : tout de suite, Reset : au prochain chargement, Start : au prochain lancement).
const OPTIONS = [
 {
  "key": "language",
  "group": "game",
  "fr": "Langue",
  "en": "Language",
  "about": "Display language for the menu, performance overlay and advisor. Takes effect immediately.",
  "choices": [
   "en",
   "de",
   "fr",
   "pl",
   "tr",
   "zh-CN",
   "zh-TW",
   "es",
   "pt-BR",
   "ru",
   "it",
   "cs"
  ],
  "when": "Now"
 },
 {
  "key": "resolution",
  "group": "picture",
  "fr": "Résolution",
  "en": "Resolution",
  "about": "Output size the title renders at: its window, its back buffers and the targets sized from the output (the render size is a part of it).",
  "choices": [
   "3840x2160",
   "5120x1440",
   "3440x1440",
   "2560x1440",
   "1920x1080",
   "1664x936",
   "1280x720"
  ],
  "when": "Start"
 },
 {
  "key": "frame_rate",
  "group": "frames",
  "fr": "Limite d’images par seconde",
  "en": "Frame-rate cap",
  "about": "Frames a second the title aims for: the frame interval it asks for and the least step of its game clock.",
  "choices": [
   "30",
   "40",
   "60",
   "120",
   "144",
   "240",
   "unlimited"
  ],
  "when": "Now"
 },
 {
  "key": "upscaler",
  "group": "scale",
  "fr": "Mise à l’échelle",
  "en": "Upscaler",
  "about": "What upscales the picture: NVIDIA DLSS, AMD FSR (FSR 4 on the AMD cards that have it, else FSR 3.1) or DittoSR (its folder dittosr beside suspect-native.exe, or SUSPECT_NATIVE_DITTOSR_PATH). Off: nothing upscales; on Series X the scene is drawn at the full output size up to 3840x2160 with the title's own anti-aliasing (SUSPECT_NATIVE_NATIVE_1440P=0 keeps the title's two thirds, SUSPECT_NATIVE_RENDER_1080P=1 renders 1080 lines at a 1440-line output); on Series S the title's two thirds.",
  "choices": [
   "off",
   "dlss",
   "fsr",
   "dittosr"
  ],
  "when": "Reset"
 },
 {
  "key": "upscaler_mode",
  "group": "scale",
  "fr": "Mode de mise à l’échelle",
  "en": "Upscaler mode",
  "about": "Render size while DLSS, FSR or DittoSR upscales, each side as a part of the output's: native 1 (anti-aliasing alone), ultra quality 0.77, quality 0.667, balanced 0.58, performance 0.5, ultra performance 0.333, to the nearest multiple of 16 pixels.",
  "choices": [
   "native",
   "ultra quality",
   "quality",
   "balanced",
   "performance",
   "ultra performance"
  ],
  "when": "Reset"
 },
 {
  "key": "upscaler_sharpening",
  "group": "scale",
  "fr": "Netteté de la mise à l’échelle",
  "en": "Upscaler sharpening",
  "about": "Sharpening of the upscaled picture: FSR's own under FSR, NVIDIA Image Scaling's under DLSS, none with the title's own upscaler. DittoSR sharpens by its own dittosr.ini (sharpness). The title's own sharpening never runs with an upscaler.",
  "choices": [
   "off",
   "0.1",
   "0.2",
   "0.3",
   "0.4",
   "0.5",
   "0.6",
   "0.7",
   "0.8",
   "0.9",
   "1"
  ],
  "when": "Now"
 },
 {
  "key": "hud_placement",
  "group": "game",
  "fr": "Position de l’interface du jeu",
  "en": "HUD placement",
  "about": "Experimental radar placement on native ultrawide output.",
  "choices": [
   "centered",
   "screen edges"
  ],
  "when": "Now"
 },
 {
  "key": "hud_scale",
  "group": "game",
  "fr": "Taille de l’interface du jeu",
  "en": "HUD scale",
  "about": "Experimental radar size, anchored at the bottom left.",
  "choices": [
   "50%",
   "75%",
   "100%",
   "125%",
   "150%"
  ],
  "when": "Now"
 },
 {
  "key": "exposure",
  "group": "picture",
  "fr": "Exposition (EV)",
  "en": "Exposure (EV)",
  "about": "Live brightness offset in EV for the finished picture (-2.0 to +2.0 EV). Works immediately without restarting.",
  "choices": [
   "-2.0",
   "-1.5",
   "-1.0",
   "-0.75",
   "-0.5",
   "-0.25",
   "0.0",
   "+0.25",
   "+0.5",
   "+0.75",
   "+1.0",
   "+1.5",
   "+2.0"
  ],
  "when": "Now"
 },
 {
  "key": "frame_generation",
  "group": "frames",
  "fr": "Génération d’images",
  "en": "Frame generation",
  "about": "Pictures generated between the title's frames: one to five to each (2x to 6x; FSR and DittoSR make one). Needs DLSS, FSR or DittoSR upscaling.",
  "choices": [
   "off",
   "2x",
   "3x",
   "4x",
   "5x",
   "6x"
  ],
  "when": "Now"
 },
 {
  "key": "frame_generator",
  "group": "frames",
  "fr": "Générateur d’images",
  "en": "Frame generator",
  "about": "What generates the pictures between the title's frames: NVIDIA DLSS frame generation, AMD FSR's, MVFG, the layer's own (any card, up to 6x), or DittoSR's (its ini's frame_gen=1). Each works with each upscaler.",
  "choices": [
   "dlss",
   "fsr",
   "mvfg",
   "ditto"
  ],
  "when": "Now"
 },
 {
  "key": "reflex",
  "group": "frames",
  "fr": "NVIDIA Reflex",
  "en": "NVIDIA Reflex",
  "about": "The driver starts each frame's game tick as late as the card can take the frame, so what the pad does shows sooner. Boost also holds the card at its highest clock. NVIDIA cards.",
  "choices": [
   "off",
   "on",
   "boost"
  ],
  "when": "Now"
 },
 {
  "key": "frame_warp",
  "group": "frames",
  "fr": "NVIDIA Frame Warp",
  "en": "NVIDIA Frame Warp",
  "about": "Just before each frame is shown, it is turned a little to where the mouse or the stick will aim by then, so a turn shows a frame sooner. Needs an RTX card, DLSS available and NVIDIA's nvngx_latewarp.dll (your own copy, in dlss\\\\ beside suspect-native.exe or the DLSS model folder). With DLSS frame generation (Suspect Native's own or Streamline's) the title's frame is turned and the frames between are made to match; not with FSR, MVFG or DittoSR frame generation. The edges a turn brings in show a mirror of the picture's edge.",
  "choices": [
   "off",
   "on"
  ],
  "when": "Now"
 },
 {
  "key": "frame_warp_reach",
  "group": "frames",
  "fr": "Portée de Frame Warp",
  "en": "Frame Warp reach",
  "about": "The most Frame Warp turns a picture. Up to 1.9° NVIDIA's warp stays clean; more follows fast turns further but can leave holes and grain at the edges of things.",
  "choices": [
   "1.0°",
   "1.5°",
   "1.9°",
   "2.5°",
   "3.0°",
   "4.0°"
  ],
  "when": "Now"
 },
 {
  "key": "texture_detail",
  "group": "world",
  "fr": "Détail des textures",
  "en": "Texture detail",
  "about": "Streamed textures one or two levels coarser than the title asks for, at every distance (textures the title loads whole with their object, often close-up props and characters, keep every level): each level down takes about three quarters off the nearest textures' memory on the card. For a card whose memory fills (the VRAM row of the panel, F9).",
  "choices": [
   "full",
   "1 level down",
   "2 levels down"
  ],
  "when": "Now"
 },
 {
  "key": "nvapi_cvv",
  "group": "picture",
  "fr": "Mémoire vidéo visible par le processeur (NVAPI CVV)",
  "en": "NVAPI CPU-Visible VRAM (CVV)",
  "about": "Opt-in NVIDIA NVAPI CPU-visible VRAM for NVIDIA GPUs with Resizable BAR / expanded BAR1 (> 256 MiB) when D3D12 GPU_UPLOAD is unavailable (e.g. RTX 20 Turing or Windows 10 / pre-24H2 RTX 30/40/50). Off by default; takes effect on next start.",
  "choices": [
   "off",
   "on"
  ],
  "when": "Start"
 },
 {
  "key": "first_person",
  "group": "game",
  "fr": "Vue à la première personne",
  "en": "First-person view",
  "about": "The view from the character's eyes, on foot and driving (the title has it, no control of its reaches it). F7 switches it too. Game build 1.0.2.1 only.",
  "choices": [
   "off",
   "on"
  ],
  "when": "Now"
 },
 {
  "key": "crowd_density",
  "group": "world",
  "fr": "Densité de la foule",
  "en": "Crowd density",
  "about": "How many people walk the streets and sit at benches and stalls, as a share of the title's own (0% to 150%). Fewer people take load off the CPU in busy streets. Applies at once to the people who come next; those already there stay until they leave. Game build 1.0.2.1 only.",
  "choices": [
   "0%",
   "10%",
   "25%",
   "40%",
   "50%",
   "65%",
   "75%",
   "85%",
   "100%",
   "125%",
   "150%"
  ],
  "when": "Now"
 },
 {
  "key": "traffic_density",
  "group": "world",
  "fr": "Densité de la circulation",
  "en": "Traffic density",
  "about": "How many vehicles drive the roads and stand parked, as a share of the title's own (0% to 150%). Fewer vehicles take load off the CPU in busy streets. Applies at once to the vehicles that come next; those already there stay until they leave. Game build 1.0.2.1 only.",
  "choices": [
   "0%",
   "10%",
   "25%",
   "40%",
   "50%",
   "65%",
   "75%",
   "85%",
   "100%",
   "125%",
   "150%"
  ],
  "when": "Now"
 },
 {
  "key": "draw_distance",
  "group": "world",
  "fr": "Distance d’affichage",
  "en": "Draw distance",
  "about": "How far objects and grass keep their detail, as a share of the title's own (20% to 150%); below 100% small objects also stop being drawn sooner, which takes load off the CPU. Scales object detail distance, grass detail distance and small object cull size together; one of those set by hand keeps its own value.",
  "choices": [
   "20%",
   "30%",
   "40%",
   "50%",
   "60%",
   "70%",
   "80%",
   "90%",
   "100%",
   "125%",
   "150%"
  ],
  "when": "Now"
 },
 {
  "key": "scaling_mode",
  "group": "scale",
  "fr": "Échelle de rendu du jeu",
  "en": "Render scale (title's)",
  "about": "The title's own render size as a part of the output size; while DLSS or FSR upscales its size is used instead.",
  "choices": [
   "1/1",
   "1/2",
   "2/3",
   "3/4",
   "4/5",
   "5/6",
   "7/8",
   "9/10",
   "11/12",
   "14/15",
   "29/30"
  ],
  "when": "Reset"
 },
 {
  "key": "taa",
  "group": "picture",
  "fr": "Anticrénelage temporel",
  "en": "Temporal anti-aliasing",
  "about": "The title's temporal anti-aliasing: 0 turns it off, above 0 on. Under DLSS, FSR and DittoSR the title already runs its FidelityFX path instead of its own TAA2 pass, so leave it at default (the title's own value).",
  "choices": [
   "0",
   "1",
   "2"
  ],
  "when": "Reset"
 },
 {
  "key": "motion_blur",
  "group": "picture",
  "fr": "Flou de mouvement",
  "en": "Motion blur",
  "about": "The title's motion blur.",
  "choices": [
   "off",
   "on"
  ],
  "when": "Reset"
 },
 {
  "key": "motion_blur_limit",
  "group": "picture",
  "fr": "Limite du flou de mouvement",
  "en": "Motion blur limit",
  "about": "Longest blur, the limit of the motion blur's length (the title's default is 16).",
  "choices": [
   "4",
   "8",
   "12",
   "16",
   "24",
   "32"
  ],
  "when": "Now"
 },
 {
  "key": "motion_blur_scale",
  "group": "picture",
  "fr": "Force du flou de mouvement",
  "en": "Motion blur scale",
  "about": "Strength of the motion blur, a factor on its length (the title's default is 1).",
  "choices": [
   "0.25",
   "0.5",
   "0.75",
   "1",
   "1.5",
   "2"
  ],
  "when": "Now"
 },
 {
  "key": "gamma",
  "group": "picture",
  "fr": "Gamma",
  "en": "Gamma",
  "about": "The picture's gamma, 2.4 at the title's default of 15 (gamma x 0.0533 + 1.6).",
  "choices": [
   "0",
   "1",
   "2",
   "3",
   "4",
   "5",
   "6",
   "7",
   "8",
   "9",
   "10",
   "11",
   "12",
   "13",
   "14",
   "15",
   "16",
   "17",
   "18",
   "19",
   "20",
   "21",
   "22",
   "23",
   "24",
   "25",
   "26",
   "27",
   "28",
   "29",
   "30"
  ],
  "when": "Now"
 },
 {
  "key": "sync_interval",
  "group": "frames",
  "fr": "Intervalle de synchronisation",
  "en": "Sync interval",
  "about": "Display refreshes a frame; it sets the frame rate only while the frame-rate cap is 0.",
  "choices": [
   "1",
   "2",
   "3",
   "4"
  ],
  "when": "Reset"
 }
];
