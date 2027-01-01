// SPDX-License-Identifier: GPL-3.0-or-later
// Mirage Launcher : interface. Aucun fichier du jeu n'est fourni ni téléchargé.
const { invoke } = window.__TAURI__.core;
const { listen } = window.__TAURI__.event;
const $ = (id) => document.getElementById(id);

const TEXT = {
  fr: {
    navPlay: 'Jouer', navSaves: 'Sauvegardes', navGraphics: 'Graphismes', navKeys: 'Touches', navMulti: 'Multijoueur', navSettings: 'Réglages',
    soon: 'Bientôt disponible', noServer: 'Aucun serveur connecté pour l’instant', minimize: 'Réduire', close: 'Fermer',
    solo: 'Solo', multi: 'Multijoueur', mpOff: 'Multijoueur indisponible : aucun serveur connecté pour l’instant.',
    engine: 'Moteur', game: 'Jeu', last: 'Dernière session',
    ready: 'Prêt à jouer', notReady: 'À configurer', running: 'Jeu en cours',
    engineFail: "Introuvable",
    party: 'Sauvegarde', newParty: 'Nouvelle partie', newName: 'Nouvelle partie', partyName: 'Nom de la partie', playTime: 'Temps de jeu avec Mirage', slots: 'Emplacements dans le jeu', size: 'Taille', duplicate: 'Dupliquer', active: 'ACTIVE',
    del: 'Supprimer', delSure: 'Confirmer ?', party_active: 'Cette partie est en place dans le jeu : joue d’abord avec une autre pour pouvoir la supprimer.',
    useThis: 'Jouer avec cette partie', isActive: 'Partie en place', hours: ' h ', slotWord: ' emplacement', slotsWord: ' emplacements', empty: 'Partie neuve',
    impTitle: 'Importer une sauvegarde', impIntro: 'Mirage cherche les sauvegardes de tes autres launchers et en fait une copie. L’original ne change pas, ta partie en place non plus.', impBusy: 'Recherche…', impNone: 'Aucune sauvegarde trouvée toute seule. Choisis le dossier de l’autre launcher, ou celui qui s’appelle 7952987A.', impPick: 'Choisir un dossier…', impGo: 'Importer', impDone: 'Sauvegarde importée. Clique sur « {b} » pour y jouer.', err_no_save: 'Aucune sauvegarde du jeu dans ce dossier. Choisis le dossier de l’autre launcher, ou celui qui s’appelle 7952987A.', err_save_ours: 'Ce dossier est celui de Mirage : ses sauvegardes sont déjà dans la liste.', err_save_odd: 'Ce dossier ne ressemble pas à une sauvegarde du jeu : rien n’a été importé.',
    savesNote: 'Changer de partie ne supprime rien : Mirage copie d’abord celle en place. Le temps de jeu est compté par Mirage ; la progression et l’image de chaque partie viendront ensuite.',
    beta: 'BÊTA', optDefault: 'Par défaut', optNote: "Ce sont les réglages du moteur Mirage. « Par défaut » laisse le moteur choisir. Se change jeu fermé.", optStart: 'au prochain lancement', optReset: 'au prochain chargement',
    g_overlay: 'Overlays en jeu (F9)', ov_show: 'Affichage au lancement', ov_size: 'Taille des overlays', ov_corner: 'Position', ov_color: 'Couleur du fond', ov_opacity: 'Opacité du fond',
    ov_off: 'Caché', ov_small: 'Compact', ov_medium: 'Détaillé', 'ov_top-left': 'En haut à gauche', 'ov_top-right': 'En haut à droite', 'ov_bottom-left': 'En bas à gauche', 'ov_bottom-right': 'En bas à droite',
    ov_violet: 'Violet Mirage', ov_midnight: 'Minuit', ov_plum: 'Prune', ov_black: 'Noir', ov_graphite: 'Graphite', ov_navy: 'Marine', ov_petrol: 'Pétrole', ov_forest: 'Forêt', ov_wine: 'Bordeaux', ov_brown: 'Brun',
    g_launch: 'Lancement', console: 'Profil de console', consoleX: 'Xbox Series X', consoleS: 'Xbox Series S', input: 'Jouer avec', inputKeys: 'Clavier et souris', inputPad: 'Manette', inputAuto: 'Les deux (automatique)',
    k_move: 'Déplacement', k_foot: 'À pied', k_car: 'Véhicule', k_air: 'Avion et hélicoptère', k_other: 'Menus et divers', k_mouse: 'Souris', sens: 'Sensibilité de la souris', invertY: 'Inverser l’axe vertical', yes: 'Oui', no: 'Non',
    keyNone: 'Aucune', keyWait: 'Appuie sur une touche…', keyClear: 'Enlever la touche', keyBad: 'Cette touche n’est pas prise en charge par le moteur.', keyNote: 'Clique sur une touche puis appuie sur la nouvelle (Échap pour annuler). AZERTY et QWERTY remettent toutes les touches du préréglage. Se change jeu fermé.',
    ownName: 'Moteur Mirage',
    mirTitle: 'Mises à jour', mirHave: 'Mirage {v} est à jour. Il vérifie à chaque ouverture, pour lui et pour son moteur.', mirBusy: 'Recherche en cours…', mirGet: 'Téléchargement de Mirage {v} · {p} %', mirWait: 'Mirage {v} est prêt : il s’installera à la fermeture du jeu.', mirInstall: 'Installation de Mirage {v} : il va se rouvrir.', mirFail: 'La recherche a échoué. Vérifie ta connexion.',
    updCheck: 'Chercher les mises à jour',
    g_picture: 'Image', g_scale: 'Mise à l’échelle', g_frames: 'Fluidité', g_world: 'Monde', g_game: 'Jeu et interface',
    c_effects: 'Effets', c_memory: 'Mémoire', c_rays: 'Ray tracing', c_shadows: 'Ombres', c_textures: 'Textures', c_water: 'Eau', optAv: 'avancé', c_picture: 'Image', c_scale: 'DLSS et FSR', c_frames: 'Performance', c_world: 'Monde', c_game: 'Jeu', c_overlay: 'Overlays', c_launch: 'Lancement', optFind: 'Chercher un réglage', optNone: 'Aucun réglage ne porte ce nom.', optResetPage: 'Réinitialiser cette page',
    playNow: 'Jouer maintenant',
    stepPrograms: 'Préparation du jeu', stepPipelines: 'Compilation des pipelines', stepWait: "Démarrage du moteur Mirage", stepOf: ' sur ',
    logsTitle: 'Journaux techniques', logsText: 'Mirage envoie à son panel ce qu’il fait (ouverture, moteur, lancement, erreurs) pour trouver les pannes. Aucun nom ni dossier, seulement un identifiant au hasard. Il dit aussi quand il est ouvert ou en jeu, pour compter les joueurs.', logsOn: 'Envoi activé', logsOff: 'Envoi coupé',
    err_no_party: 'Cette partie n’est plus là.', err_engine: "Le moteur Mirage est introuvable. Réinstalle Mirage, puis réessaie.", gameOk: 'Dossier trouvé', gameBad: 'Dossier à choisir',
    never: 'Aucune', minutes: ' min', play: 'Jouer', setup: 'Ouvrir les réglages', launching: 'Lancement',
    noGame: 'Mirage lance ta copie du jeu. Il ne fournit pas le jeu.',
    goTitleMp: 'Connexion au serveur', pipesDone: '{a} pipelines sur {b}', pipesLeft: 'il en reste {n}', left: 'encore environ {t}', leftSoon: 'moins d’une minute', presetAzerty: 'Tout régler · AZERTY', presetQwerty: 'Tout régler · QWERTY', lmb: 'Clic gauche sans arme', lmbOff: 'Gâchette (d’origine)', lmbX: 'Coup de poing', lmbB: 'S’accroupir', lmbBoth: 'Coup de poing + gâchette',
    mpRefused: 'Serveur privé : ton compte Discord n’est pas sur la liste. Demande l’accès à l’équipe de Mirage.', mpChecking: 'Vérification de ton accès…', mpHint: 'Tu rejoindras le serveur de Mirage.', mpDown: 'Le serveur de Mirage ne répond pas pour l’instant. Réessaie dans un moment.',
    cpuLabel: 'Préréglages', cpuQuality: 'Qualité', cpuBalanced: 'Équilibré', cpuSmooth: 'Fluide', bug: "Signaler un bug", bugText: "Dis ce qui s’est passé. Ton message arrive directement à l’équipe de Mirage.", bugPh: "Exemple : le jeu se ferme quand j’entre dans une voiture.", bugGame: "Le jeu", bugLauncher: "Mirage", bugNote: "Mirage joint tes réglages, ton matériel et les derniers journaux. Ton nom Windows et le dossier du jeu sont masqués.", bugSend: "Envoyer", bugSending: "Envoi…", bugSent: "Merci ! Ton rapport n° {n} est bien arrivé.", bugTitle: "Signaler un bug", bugOpen: "Signaler", err_bug_empty: "Écris d’abord ce qui s’est passé.", err_bug_net: "Le rapport n’est pas parti. Vérifie ta connexion et réessaie.", err_bug_many: "Tu as envoyé beaucoup de rapports. Réessaie dans une heure.", mpClosed: "Le multijoueur n’est pas encore disponible.", cardLabel: "Carte graphique", cpuTiny: "Petite config", cpuAuto: "Automatique", cpuNote: 'Tout d’un coup : ray tracing, DLSS, textures, foule, trafic et distance. « Fluide » et « Petite config » coupent le ray tracing. Compte au prochain lancement.',
c_engine: "Moteur (essais)", tuOff: "Désactivé", tuOn: "Activé", tu_fast_simulation: "Simulation rapide", tua_fast_simulation: "Les passants, voitures et objets loin ou cachés sont calculés moins souvent : environ 4 % d’images en plus en ville. Allumée par défaut ; coupe-la si des gens bougent bizarrement au loin.", tu_record_side: "Fils de rendu prioritaires", tua_record_side: "Le fil de rendu du jeu et ses fils d’enregistrement passent au niveau de ses fils de travail.", tuNote: "Essais du moteur, pas encore mesurés : allume-en un seul à la fois et regarde les ms sur l’overlay (F9). Si c’est pire ou instable, remets « Par défaut ».",
    language: 'Langue',
    cleanTitle: 'Nettoyage', cleanIdle: 'Cherche les anciens moteurs (VODKA, LARP, VIctory, Suspect…), leurs pipelines et leurs shaders pour libérer de la place. Mirage et son moteur ne sont jamais touchés.', cleanScan: 'Chercher', cleanBusy: 'Recherche en cours…', cleanNone: 'Rien à nettoyer : il n’y a que Mirage sur ce PC.', cleanFound: '{n} ancien(s) dossier(s) trouvé(s), {s} en tout. Coche ce que tu veux supprimer.', cleanSaves: 'Contient des sauvegardes : elles seront supprimées aussi.', cleanSum: '{s} à libérer', cleanGo: 'Supprimer', cleanSure: 'Confirmer : supprimer {s} pour de bon', cleanCancel: 'Annuler', cleanDoing: 'Suppression…', cleanDone: '{s} libérés.', cleanFail: 'Pas pu tout supprimer (un programme est peut-être ouvert) : ', err_busy: 'Ferme le jeu avant de nettoyer.',
    gateTitle: "Connecte-toi pour le multijoueur", gateText: "Le compte Discord sert seulement au multijoueur. En solo, tu joues sans.", gateGo: 'Se connecter avec Discord', gateNote: 'La connexion se fait dans ton navigateur. Mirage ne voit jamais ton mot de passe.', gateQuit: "Plus tard", gateWait: 'Termine la connexion dans ton navigateur…', gateCheck: 'Vérification du compte…', accTitle: 'Compte Discord', accIn: 'Connecté : {n}', accNone: "Pas connecté : utile seulement pour le multijoueur.", accOut: 'Se déconnecter', err_login: "Connecte-toi avec Discord pour jouer en multijoueur.", err_login_refused: 'La connexion a été annulée. Réessaie.', err_login_banned: 'Ce compte Discord ne peut pas utiliser Mirage.', err_login_timeout: 'La connexion a pris trop de temps. Réessaie.', err_login_browser: 'Le navigateur ne s’est pas ouvert.', err_login_down: 'Discord ne répond pas pour l’instant. Tu peux jouer cette fois ; Mirage te redemandera au prochain lancement.',
    goTitle: 'Le jeu se lance', goText: 'Mirage se range dans la zone de notification, près de l’horloge, et revient quand tu quittes le jeu.',
    gameFolder: 'Dossier du jeu', choose: 'Choisir', notSet: 'Aucun dossier choisi',
    disclaimer: 'Mirage ne contient, ne télécharge et ne partage aucun fichier du jeu. Il faut déjà avoir le jeu.',
    credits: 'Moteur : Suspect Native, du projet Suspect (GPL-3.0). Mirage est un logiciel libre sous licence GPL-3.0.',
    err_no_game: 'Ce dossier ne contient pas le programme du jeu (game_scarlett_master.exe). Choisis le dossier où il se trouve.',
    mpBeta: 'VI:MP · ESSAI', mpAddress: 'Adresse du serveur', mpName: 'Ton nom de joueur', mpPass: 'Mot de passe du serveur', mpJoin: 'Rejoindre', mpLocked: 'Mot de passe demandé.', mpNone: 'Aucun serveur annoncé pour l’instant. Tu peux taper une adresse à droite.', mpLoading: 'Recherche des serveurs…',
    mpGet: 'Téléchargement de VI:MP', mpStarting: 'Lancement du jeu…', mpPlaying: 'En jeu',
    mpNote: 'Le multijoueur passe par VI:MP, un projet libre que Mirage télécharge depuis sa page officielle. Tes sauvegardes du solo sont mises de côté pendant la partie et remises ensuite. Jamais essayé avec le moteur Mirage : dis-nous ce qui se passe.',
    err_mp_never: 'Le jeu ne s’est pas ouvert en multijoueur. Le détail est dans le journal envoyé au panel.', err_mp_address: 'Cette adresse de serveur n’est pas valable (exemple : jeu.exemple.fr:7788).', err_mp_name: 'Choisis un nom de 2 à 24 lettres ou chiffres.', err_mp_password: 'Ce mot de passe contient un caractère refusé.', err_vimp_no_file: 'La version de VI:MP n’a pas été trouvée sur sa page.', err_vimp_no_hash: 'VI:MP n’a pas pu être vérifié : rien n’a été installé.', err_vimp_unpack: 'L’archive de VI:MP n’a pas pu être ouverte.', err_bad_download: 'Le téléchargement est arrivé abîmé : rien n’a été installé. Réessaie.',
    err_running: 'Le jeu est déjà en cours.', err_start: "Le moteur Mirage n’a pas pu démarrer : ",
    err_never: "Le jeu ne s’est pas ouvert. Réessaie, et si ça recommence, clique sur « Signaler un bug ».",
    // Linux et rendu réaliste
    goTextLinux: 'Mirage se réduit pendant la partie et revient quand tu quittes le jeu.', cleanIdleLinux: 'Cherche un PengVIn installé à part et son cache pour libérer de la place. Mirage et son moteur ne sont jamais touchés.', bugNoteLinux: 'Mirage joint tes réglages, ton matériel et les derniers journaux. Ton nom de session et le dossier du jeu sont masqués.',
    keyNoteLinux: 'Clique sur une touche puis appuie sur la nouvelle (Échap pour annuler). AZERTY et QWERTY remettent toutes les touches et changent les lettres affichées. Se change jeu fermé.',
    stepReal: 'Mise en place du rendu réaliste',
    err_linux_cpu: 'Le processeur de ce PC est trop ancien pour le moteur de Linux (il lui faut l’AVX2).', err_linux_card: 'Sous Linux, le moteur a besoin d’une carte graphique AMD. Avec une autre carte, il pourrait figer le PC : Mirage ne le lance pas.', err_linux_driver: 'Le pilote de la carte graphique ne convient pas au moteur.', err_linux_game: 'Le moteur ne reconnaît pas cette version du jeu.', err_linux_locked: 'Le moteur tourne déjà. Ferme le jeu, puis réessaie.', err_linux_requirement: 'Il manque quelque chose sur ce PC pour préparer le moteur.', err_linux_build: 'Le moteur n’a pas pu préparer ses pièces.', err_linux_engine: 'Le moteur n’a pas pu lancer le jeu.', err_linux_card_lost: 'La carte graphique a cessé de répondre et le jeu s’est arrêté.', err_linux_crash: 'Le jeu s’est arrêté tout seul. Si ça recommence, clique sur « Signaler un bug ».',
    err_mp_linux: 'Le multijoueur n’est pas encore possible sous Linux : VI:MP n’existe que pour Windows.', err_network: 'Le téléchargement a échoué. Vérifie ta connexion et réessaie.', err_update_write: 'La mise à jour n’a pas pu être écrite.',
    realTitle: 'Rendu réaliste (KZIOX Real)', realNone: 'Clique sur « Installer Real » : la page de Kziox s’ouvre. Télécharge le fichier là-bas, Mirage le repère et l’installe tout seul. En solo et en multijoueur.', realAuto: 'Installer Real', realStop: 'Arrêter d’attendre', realWait: 'J’attends le fichier de Real dans ton dossier Téléchargements. Laisse Mirage ouvert.', err_real_wait: 'Mirage n’a pas trouvé le fichier dans ton dossier Téléchargements. Choisis-le avec « Choisir le .zip ».', realHas: '{n} · {f} fichiers · {s}. En solo et en multijoueur. Au premier lancement, Mirage prend VISE sur sa page officielle.', realHasLinux: '{n} · {f} fichiers · {s}. Solo seulement. Sous Linux, il faut aussi la version Linux de VISE.', realOdd: 'Attention : ce fichier ne ressemble pas à KZIOX Real.', realBusy: 'Rangement du fichier · {p} %', realZip: 'Choisir le .zip', realFolder: 'Choisir un dossier', realOn: 'Activé', realOff: 'Coupé', realForget: 'Enlever',
    err_real_full: 'Il n’y a pas assez de place sur le disque pour le rendu réaliste.', err_real_write: 'Un fichier du rendu réaliste n’a pas pu être écrit : ', err_real_in_use: 'Un fichier est encore utilisé. Ferme le jeu, puis réessaie : ', err_real_bad: 'Ce fichier est abîmé. Télécharge-le de nouveau.', err_real_too_big: 'Ce fichier est trop gros pour être KZIOX Real.', err_real_open: 'Ce fichier n’a pas pu être ouvert.', err_real_not_zip: 'Ce n’est pas un fichier .zip. Ouvre l’archive, puis choisis son dossier.', err_real_unsafe: 'Ce fichier contient des chemins dangereux : rien n’a été pris.', err_real_method: 'Ce .zip est compressé d’une façon que Mirage ne sait pas lire. Ouvre-le, puis choisis son dossier.', err_real_empty: 'Aucun fichier de mod trouvé (scripts, mods, plugins).', err_real_not_real: 'Ce fichier ne ressemble pas à KZIOX Real.', err_real_ours: 'Ce dossier est celui de Mirage. Choisis celui de KZIOX Real.', err_real_damaged: 'Les fichiers du rendu réaliste ont changé ou manquent. Donne de nouveau le fichier à Mirage.', err_real_journal: 'Mirage ne retrouve pas la liste des fichiers posés : il n’a rien changé.', err_real_missing: 'Choisis d’abord le fichier de KZIOX Real.', err_vise_missing: 'VISE n’est pas là. Vérifie ta connexion, puis relance.', err_vise_bad: 'VISE n’a pas pu être ouvert : rien n’a été installé.', err_real_linux_vise: 'Sous Linux, le rendu réaliste a besoin de la version Linux de VISE, qui n’est pas là. Coupe « Rendu réaliste » dans les réglages pour jouer sans.',
    credits2: 'Sous Linux, moteur : PengVIn (GPL-3.0). Rendu réaliste : KZIOX Real, de Kziox, donné par toi, avec VISE (MIT).',
  },
  en: {
    navPlay: 'Play', navSaves: 'Saves', navGraphics: 'Graphics', navKeys: 'Controls', navMulti: 'Multiplayer', navSettings: 'Settings',
    soon: 'Coming soon', noServer: 'No server connected yet', minimize: 'Minimize', close: 'Close',
    solo: 'Solo', multi: 'Multiplayer', mpOff: 'Multiplayer unavailable: no server connected yet.',
    engine: 'Engine', game: 'Game', last: 'Last session',
    ready: 'Ready to play', notReady: 'Setup needed', running: 'Game running',
    engineFail: "Missing",
    party: 'Save', newParty: 'New game', newName: 'New game', partyName: 'Name of this game', playTime: 'Play time with Mirage', slots: 'Slots in the game', size: 'Size', duplicate: 'Duplicate', active: 'ACTIVE',
    del: 'Delete', delSure: 'Confirm?', party_active: 'This game is in place in the game: play with another one first to delete it.',
    useThis: 'Play with this game', isActive: 'Game in place', hours: ' h ', slotWord: ' slot', slotsWord: ' slots', empty: 'New game',
    impTitle: 'Import a save', impIntro: 'Mirage looks for the saves of your other launchers and makes a copy. The original does not change, nor does your current game.', impBusy: 'Searching…', impNone: 'No save was found automatically. Choose the other launcher’s folder, or the one named 7952987A.', impPick: 'Choose a folder…', impGo: 'Import', impDone: 'Save imported. Click “{b}” to play it.', err_no_save: 'No save of the game in this folder. Choose the other launcher’s folder, or the one named 7952987A.', err_save_ours: 'This is Mirage’s own folder: its saves are already in the list.', err_save_odd: 'This folder does not look like a save of the game: nothing was imported.',
    savesNote: 'Switching games deletes nothing: Mirage first copies the one in place. Play time is counted by Mirage; progress and a picture for each game will come later.',
    beta: 'BETA', optDefault: 'Default', optNote: "These are the settings of the Mirage engine. “Default” lets the engine choose. Change them with the game closed.", optStart: 'at next launch', optReset: 'at next load',
    g_overlay: 'In-game overlays (F9)', ov_show: 'Shown at launch', ov_size: 'Overlay size', ov_corner: 'Position', ov_color: 'Background colour', ov_opacity: 'Background opacity',
    ov_off: 'Hidden', ov_small: 'Compact', ov_medium: 'Detailed', 'ov_top-left': 'Top left', 'ov_top-right': 'Top right', 'ov_bottom-left': 'Bottom left', 'ov_bottom-right': 'Bottom right',
    ov_violet: 'Mirage violet', ov_midnight: 'Midnight', ov_plum: 'Plum', ov_black: 'Black', ov_graphite: 'Graphite', ov_navy: 'Navy', ov_petrol: 'Petrol', ov_forest: 'Forest', ov_wine: 'Wine', ov_brown: 'Brown',
    g_launch: 'Launch', console: 'Console profile', consoleX: 'Xbox Series X', consoleS: 'Xbox Series S', input: 'Play with', inputKeys: 'Keyboard and mouse', inputPad: 'Controller', inputAuto: 'Both (automatic)',
    k_move: 'Movement', k_foot: 'On foot', k_car: 'Vehicle', k_air: 'Plane and helicopter', k_other: 'Menus and misc', k_mouse: 'Mouse', sens: 'Mouse sensitivity', invertY: 'Invert vertical axis', yes: 'Yes', no: 'No',
    keyNone: 'None', keyWait: 'Press a key…', keyClear: 'Remove the key', keyBad: 'The engine does not support this key.', keyNote: 'Click a key, then press the new one (Esc to cancel). AZERTY and QWERTY put back every key of the preset. Change them with the game closed.',
    ownName: 'Mirage engine',
    mirTitle: 'Updates', mirHave: 'Mirage {v} is up to date. It checks at every start, for itself and its engine.', mirBusy: 'Checking…', mirGet: 'Downloading Mirage {v} · {p} %', mirWait: 'Mirage {v} is ready: it will install when the game closes.', mirInstall: 'Installing Mirage {v}: it will reopen.', mirFail: 'The check failed. Check your connection.',
    updCheck: 'Check for updates',
    g_picture: 'Picture', g_scale: 'Upscaling', g_frames: 'Smoothness', g_world: 'World', g_game: 'Game and interface',
    c_effects: 'Effects', c_memory: 'Memory', c_rays: 'Ray tracing', c_shadows: 'Shadows', c_textures: 'Textures', c_water: 'Water', optAv: 'advanced', c_picture: 'Picture', c_scale: 'DLSS and FSR', c_frames: 'Performance', c_world: 'World', c_game: 'Game', c_overlay: 'Overlays', c_launch: 'Launch', optFind: 'Search a setting', optNone: 'No setting has this name.', optResetPage: 'Reset this page',
    playNow: 'Play now',
    stepPrograms: 'Preparing the game', stepPipelines: 'Compiling pipelines', stepWait: "Starting the Mirage engine", stepOf: ' of ',
    logsTitle: 'Technical logs', logsText: 'Mirage sends its panel what it does (opening, engine, launch, errors) to find faults. No name or folder, only a random identifier. It also says when it is open or in game, to count players.', logsOn: 'Sending on', logsOff: 'Sending off',
    err_no_party: 'That game is no longer there.', err_engine: "The Mirage engine is missing. Reinstall Mirage, then try again.", gameOk: 'Folder found', gameBad: 'Folder to choose',
    never: 'None', minutes: ' min', play: 'Play', setup: 'Open settings', launching: 'Starting',
    noGame: 'Mirage launches your copy of the game. It does not provide the game.',
    goTitleMp: 'Joining the server', pipesDone: '{a} of {b} pipelines', pipesLeft: '{n} left', left: 'about {t} left', leftSoon: 'less than a minute', presetAzerty: 'Set everything · AZERTY', presetQwerty: 'Set everything · QWERTY', lmb: 'Left click when unarmed', lmbOff: 'Trigger (original)', lmbX: 'Punch', lmbB: 'Crouch', lmbBoth: 'Punch + trigger',
    mpRefused: 'Private server: your Discord account is not on the list. Ask the Mirage team for access.', mpChecking: 'Checking your access…', mpHint: 'You will join the Mirage server.', mpDown: 'The Mirage server is not answering right now. Try again in a moment.',
    cpuLabel: 'Presets', cpuQuality: 'Quality', cpuBalanced: 'Balanced', cpuSmooth: 'Smooth', bug: "Report a bug", bugText: "Tell us what happened. Your message goes straight to the Mirage team.", bugPh: "Example: the game closes when I get into a car.", bugGame: "The game", bugLauncher: "Mirage", bugNote: "Mirage adds your settings, your hardware and the latest logs. Your Windows name and game folder are hidden.", bugSend: "Send", bugSending: "Sending…", bugSent: "Thank you! Your report no. {n} has arrived.", bugTitle: "Report a bug", bugOpen: "Report", err_bug_empty: "Write what happened first.", err_bug_net: "The report was not sent. Check your connection and try again.", err_bug_many: "You have sent many reports. Try again in an hour.", mpClosed: "Multiplayer is not available yet.", cardLabel: "Graphics card", cpuTiny: "Small PC", cpuAuto: "Automatic", cpuNote: 'All at once: ray tracing, DLSS, textures, crowd, traffic and distance. “Smooth” and “Small PC” turn ray tracing off. Counts at the next launch.',
c_engine: "Engine (trials)", tuOff: "Off", tuOn: "On", tu_fast_simulation: "Fast simulation", tua_fast_simulation: "People, cars and objects that are far away or out of sight are worked out less often: about 4% more frames in the city. On by default; turn it off if people move oddly in the distance.", tu_record_side: "Render threads first", tua_record_side: "The game's render thread and recording threads run at the level of its job threads.", tuNote: "Engine trials, not measured yet: turn on one at a time and watch the ms on the overlay (F9). If it is worse or unstable, set it back to “Default”.",
    language: 'Language',
    cleanTitle: 'Clean up', cleanIdle: 'Looks for old engines (VODKA, LARP, VIctory, Suspect…), their pipelines and shaders to free space. Mirage and its engine are never touched.', cleanScan: 'Search', cleanBusy: 'Searching…', cleanNone: 'Nothing to clean: only Mirage is on this PC.', cleanFound: '{n} old folder(s) found, {s} in total. Tick what you want to delete.', cleanSaves: 'Contains saves: they will be deleted too.', cleanSum: '{s} to free', cleanGo: 'Delete', cleanSure: 'Confirm: delete {s} for good', cleanCancel: 'Cancel', cleanDoing: 'Deleting…', cleanDone: '{s} freed.', cleanFail: 'Could not delete everything (a program may be open): ', err_busy: 'Close the game before cleaning.',
    gateTitle: "Sign in for multiplayer", gateText: "The Discord account is only needed for multiplayer. You can play solo without it.", gateGo: 'Sign in with Discord', gateNote: 'You sign in in your browser. Mirage never sees your password.', gateQuit: "Not now", gateWait: 'Finish signing in in your browser…', gateCheck: 'Checking the account…', accTitle: 'Discord account', accIn: 'Signed in: {n}', accNone: "Not signed in: only needed for multiplayer.", accOut: 'Sign out', err_login: "Sign in with Discord to play multiplayer.", err_login_refused: 'Sign-in was cancelled. Try again.', err_login_banned: 'This Discord account cannot use Mirage.', err_login_timeout: 'Sign-in took too long. Try again.', err_login_browser: 'The browser did not open.', err_login_down: 'Discord is not answering right now. You can play this time; Mirage will ask again next start.',
    goTitle: 'The game is starting', goText: 'Mirage goes to the notification area, next to the clock, and comes back when you quit the game.',
    gameFolder: 'Game folder', choose: 'Choose', notSet: 'No folder chosen',
    disclaimer: 'Mirage does not contain, download or share any game file. You must already have the game.',
    credits: 'Engine: Suspect Native, from the Suspect project (GPL-3.0). Mirage is free software under the GPL-3.0 license.',
    err_no_game: 'This folder does not contain the game program (game_scarlett_master.exe). Choose the folder where it is.',
    mpBeta: 'VI:MP · TEST', mpAddress: 'Server address', mpName: 'Your player name', mpPass: 'Server password', mpJoin: 'Join', mpLocked: 'Password required.', mpNone: 'No server announced yet. You can type an address on the right.', mpLoading: 'Looking for servers…',
    mpGet: 'Downloading VI:MP', mpStarting: 'Starting the game…', mpPlaying: 'In game',
    mpNote: 'Multiplayer goes through VI:MP, a free project that Mirage downloads from its official page. Your solo saves are set aside during the session and put back afterwards. Never tried with the Mirage engine: tell us what happens.',
    err_mp_never: 'The game did not open in multiplayer. The detail is in the log sent to the panel.', err_mp_address: 'This server address is not valid (example: jeu.exemple.fr:7788).', err_mp_name: 'Pick a name of 2 to 24 letters or digits.', err_mp_password: 'This password has a character that is not accepted.', err_vimp_no_file: 'VI:MP’s version was not found on its page.', err_vimp_no_hash: 'VI:MP could not be verified: nothing was installed.', err_vimp_unpack: 'VI:MP’s archive could not be opened.', err_bad_download: 'The download arrived damaged: nothing was installed. Try again.',
    err_running: 'The game is already running.', err_start: "The Mirage engine could not start: ",
    err_never: "The game did not open. Try again, and if it happens again, click “Report a bug”.",
    // Linux and realistic look
    goTextLinux: 'Mirage minimizes while you play and comes back when you quit the game.', cleanIdleLinux: 'Looks for a separately installed PengVIn and its cache to free space. Mirage and its engine are never touched.', bugNoteLinux: 'Mirage adds your settings, your hardware and the latest logs. Your session name and game folder are hidden.',
    keyNoteLinux: 'Click a key, then press the new one (Esc to cancel). AZERTY and QWERTY put back every key and change the letters shown. Change them with the game closed.',
    stepReal: 'Setting up the realistic look',
    err_linux_cpu: 'This PC’s processor is too old for the Linux engine (it needs AVX2).', err_linux_card: 'On Linux, the engine needs an AMD graphics card. With another card it could freeze the PC, so Mirage does not start it.', err_linux_driver: 'The graphics driver does not suit the engine.', err_linux_game: 'The engine does not recognise this version of the game.', err_linux_locked: 'The engine is already running. Close the game, then try again.', err_linux_requirement: 'Something is missing on this PC to prepare the engine.', err_linux_build: 'The engine could not prepare its parts.', err_linux_engine: 'The engine could not start the game.', err_linux_card_lost: 'The graphics card stopped answering and the game closed.', err_linux_crash: 'The game stopped by itself. If it happens again, click “Report a bug”.',
    err_mp_linux: 'Multiplayer is not possible on Linux yet: VI:MP only exists for Windows.', err_network: 'The download failed. Check your connection and try again.', err_update_write: 'The update could not be written.',
    realTitle: 'Realistic look (KZIOX Real)', realNone: 'Click “Install Real”: Kziox’s page opens. Download the file there, and Mirage finds it and installs it by itself. For solo and multiplayer.', realAuto: 'Install Real', realStop: 'Stop waiting', realWait: 'Waiting for the Real file in your Downloads folder. Keep Mirage open.', err_real_wait: 'Mirage did not find the file in your Downloads folder. Pick it with “Choose the .zip”.', realHas: '{n} · {f} files · {s}. For solo and multiplayer. At the first launch, Mirage gets VISE from its official page.', realHasLinux: '{n} · {f} files · {s}. Solo only. On Linux, the Linux version of VISE is needed too.', realOdd: 'Careful: this file does not look like KZIOX Real.', realBusy: 'Storing the file · {p} %', realZip: 'Choose the .zip', realFolder: 'Choose a folder', realOn: 'On', realOff: 'Off', realForget: 'Remove',
    err_real_full: 'There is not enough disk space for the realistic look.', err_real_write: 'A file of the realistic look could not be written: ', err_real_in_use: 'A file is still in use. Close the game, then try again: ', err_real_bad: 'This file is damaged. Download it again.', err_real_too_big: 'This file is too big to be KZIOX Real.', err_real_open: 'This file could not be opened.', err_real_not_zip: 'This is not a .zip file. Open the archive, then choose its folder.', err_real_unsafe: 'This file contains unsafe paths: nothing was taken.', err_real_method: 'This .zip is compressed in a way Mirage cannot read. Open it, then choose its folder.', err_real_empty: 'No mod file found (scripts, mods, plugins).', err_real_not_real: 'This file does not look like KZIOX Real.', err_real_ours: 'This is Mirage’s own folder. Choose the one of KZIOX Real.', err_real_damaged: 'The files of the realistic look changed or are missing. Give the file to Mirage again.', err_real_journal: 'Mirage cannot find the list of the files it placed: it changed nothing.', err_real_missing: 'Choose the KZIOX Real file first.', err_vise_missing: 'VISE is not there. Check your connection, then start again.', err_vise_bad: 'VISE could not be opened: nothing was installed.', err_real_linux_vise: 'On Linux, the realistic look needs the Linux version of VISE, which is not there. Turn “Realistic look” off in the settings to play without it.',
    credits2: 'On Linux, engine: PengVIn (GPL-3.0). Realistic look: KZIOX Real, by Kziox, supplied by you, with VISE (MIT).',
  },
};

let lang = 'fr', st = null, view = 'play', busy = false;
let engine = { phase: '', done: 0, total: 0 }, parties = [], picked = '';
const SHOTS = ['linear-gradient(160deg,#b08cff,#6a3fd0 55%,#150b38)', 'linear-gradient(160deg,#ff9a6b,#c2477d 55%,#2b1558)', 'linear-gradient(160deg,#5fd6ff,#3a6fd8 55%,#150b38)', 'linear-gradient(160deg,#ffd27a,#e0703c 55%,#2b1558)', 'linear-gradient(160deg,#9ff0c8,#2f9a8a 55%,#150b38)'];
let images = [], optValues = {}, launch = null, launchChoices = { console: '', input: 'auto' }, keyValues = {}, waiting = null, overlay = {}, tune = {}, sure = '', mpServers = [], mpLoaded = false, mpGoing = false, selfUp = { phase: 'none', version: '', percent: 0 }, optCat = 'picture', optFind = '';
const shot = (id) => { const n = Number(id.slice(1)); return images.length ? `url("${images[n % images.length]}")` : SHOTS[n % SHOTS.length]; };
const duration = (secs) => !secs ? t('never') : secs < 3600 ? Math.max(1, Math.round(secs / 60)) + t('minutes') : Math.floor(secs / 3600) + t('hours') + String(Math.floor(secs % 3600 / 60)).padStart(2, '0');
const day = (secs) => secs ? new Date(secs * 1000).toLocaleDateString(lang === 'en' ? 'en-GB' : lang, { day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' }) : t('never');
const slotsText = (n) => !n ? t('empty') : n + (n > 1 ? t('slotsWord') : t('slotWord'));
// Les langues de Mirage : celles du moteur. Le français et l'anglais sont ici ; les autres dans `locales/<code>.js`.
const LANGS = [['fr', 'Français'], ['en', 'English'], ['de', 'Deutsch'], ['es', 'Español'], ['it', 'Italiano'], ['pl', 'Polski'], ['pt-BR', 'Português (Brasil)'], ['ru', 'Русский'], ['tr', 'Türkçe'], ['cs', 'Čeština'], ['zh-CN', '简体中文'], ['zh-TW', '繁體中文']];
const LOC = () => (window.LOCALES || {})[lang] || {};
const said = (key) => (TEXT[lang] || {})[key] ?? (LOC().text || {})[key] ?? TEXT.en[key];
// Sous Linux, son moteur ne connaît pas tout : `linux()` dit les réglages et les touches qu'il suit (pengvin.rs). Rien sous Windows.
const linux = () => (st && st.linux) || null;
const t = (key) => (linux() ? said(key + 'Linux') : undefined) ?? said(key) ?? key;
const french = () => lang === 'fr';
// Le nom d'une option ou d'une touche dans la langue choisie (à défaut, en anglais).
const named = (kind, x) => lang === 'fr' ? x.fr : (LOC()[kind] || {})[x.key] ?? x.en;

function explain(error) {
  const text = String(error);
  if (text === 'busy') return t('err_busy');
  for (const k of ['login_down', 'login_refused', 'login_banned', 'login_timeout', 'login_browser', 'login']) if (text.startsWith(k)) return t('err_' + k);
  if (text.startsWith('start_failed')) return t('err_start') + text.slice(13);
  if (text.startsWith('no_engine:')) return t('err_engine');
  // « clé: détail » : la phrase de la clé, et le détail quand il nomme un fichier.
  if (text === 'mp_refused') return t('mpRefused');
  if (text === 'mp_down') return t('mpDown');
  const cut = text.indexOf(':'), key = cut > 0 ? text.slice(0, cut) : text, words = said('err_' + key);
  if (words === undefined) return text;
  return words + (['real_write', 'real_in_use'].includes(key) ? text.slice(cut + 1).trim() : '');
}

function render() {
  document.documentElement.lang = lang;
  queueMicrotask(() => { if (cleanLang !== lang) { cleanLang = lang; cleanNote = cleanFound.length ? t('cleanFound').replace('{n}', cleanFound.length).replace('{s}', sizeText(cleanFound.reduce((a, f) => a + f.bytes, 0))) : ''; } renderClean(); renderAccount(); });
  document.querySelectorAll('[data-t]').forEach((el) => { el.textContent = t(el.dataset.t); });
  document.querySelectorAll('[data-title]').forEach((el) => { el.title = t(el.dataset.title); });
  document.querySelectorAll('[data-ph]').forEach((el) => { el.placeholder = t(el.dataset.ph); el.setAttribute('aria-label', t(el.dataset.ph)); });
  document.querySelectorAll('[data-aria]').forEach((el) => { el.setAttribute('aria-label', t(el.dataset.aria)); });
  $('langNow').textContent = lang.slice(0, 2).toUpperCase();
  document.querySelectorAll('#langMenu button').forEach((b) => { b.classList.toggle('on', b.dataset.lang === lang); b.setAttribute('aria-checked', b.dataset.lang === lang); });
  for (const [id, m] of [['modeSolo', 'solo'], ['modeMulti', 'multi']]) { $(id).classList.toggle('on', mode === m); $(id).setAttribute('aria-pressed', mode === m); }
  $('modeHint').textContent = st && st.missing ? t('err_' + st.missing) : !MP_OPEN ? t('mpClosed') : mode === 'multi' ? t(!account.signed ? 'mpHint' : mpMay === false ? 'mpRefused' : mpMay === null && mpAsking ? 'mpChecking' : mpMay === null ? 'mpDown' : 'mpHint') : '';
  $('modeMulti').classList.toggle('off', !MP_OPEN); $('modeMulti').disabled = !MP_OPEN;
document.querySelectorAll('button.tab').forEach((el) => el.classList.toggle('on', el.dataset.view === view));
  $('view-play').hidden = view !== 'play';
  $('view-settings').hidden = view !== 'settings';
  $('view-saves').hidden = view !== 'saves';
  $('view-graphics').hidden = view !== 'graphics';
  $('view-keys').hidden = view !== 'keys';
  $('view-mp').hidden = view !== 'mp';
  renderMp();
  renderOptions();
  renderKeys();
  renderLaunch();
  renderSaves();
  renderImport();
  renderReal();
  $('mark').style.display = view === 'play' ? '' : 'none';
  if (!st) return;
  const ready = st.game_ok;
  $('ver').textContent = st.version;
  $('state').textContent = busy && !st.running ? t('launching') : st.running ? t('running') : ready ? t('ready') : t('notReady');
  $('dot').className = ready ? 'dot' : 'dot warn';
  $('engine').textContent = !st.engine_ok || engine.phase === 'failed' ? t('engineFail') : t('ownName');
  $('engine').className = st.engine_ok && engine.phase !== 'failed' ? '' : 'bad';
  const active = parties.find((p) => p.active);
  $('party').textContent = active ? active.name : '';
  $('game').textContent = st.game_ok ? t('gameOk') : t('gameBad');
  $('game').className = st.game_ok ? '' : 'bad';
  $('gameRow').hidden = st.game_ok;
  $('cardRow').hidden = !(pcInfo && pcInfo.card);
  $('cardName').textContent = pcInfo ? pcInfo.card.replace(/^(NVIDIA|AMD|Intel(\(R\))?) /, '') : '';
  $('playLabel').textContent = busy || st.running ? t('launching') : ready ? t('play') : t('setup');
  // Multijoueur : le bouton ne marche que pour un compte de la whitelist (sans compte, il ouvre la connexion).
  $('play').disabled = busy || st.running || (mode === 'multi' && account.signed && mpMay !== true);
  $('gamePath').textContent = st.game_dir || t('notSet');
  $('gamePath').className = st.game_ok ? 'v' : 'v bad';
  const up = { check: 'mirBusy', get: 'mirGet', wait: 'mirWait', install: 'mirInstall', failed: 'mirFail' }[selfUp.phase] || 'mirHave';
  $('mirText').textContent = t(up).replace('{v}', up === 'mirHave' ? st.version : selfUp.version).replace('{p}', Math.floor(selfUp.percent));
  $('mirCheck').disabled = !['none', 'failed'].includes(selfUp.phase);
  $('upBar').hidden = !['get', 'wait', 'install'].includes(selfUp.phase);
  $('upBar').textContent = $('upBar').hidden ? '' : $('mirText').textContent;
  $('logsToggle').textContent = st.send_logs ? t('logsOn') : t('logsOff');
}

// Depuis quand l'étape affichée avance, pour dire le temps qui reste.
let pace = null;
function remaining(step) {
  const now = Date.now(), id = step.stage + step.part + '/' + step.total;
  if (!pace || pace.id !== id || step.done < pace.done) pace = { id, at: now, done: step.done };
  const made = step.done - pace.done, spent = (now - pace.at) / 1000;
  if (made < 20 || spent < 8) return '';
  const secs = (step.total - step.done) * spent / made;
  if (secs < 60) return t('leftSoon');
  const mins = Math.round(secs / 60);
  return t('left').replace('{t}', mins >= 60 ? Math.floor(mins / 60) + ' h ' + String(mins % 60).padStart(2, '0') : mins + ' min');
}
function renderLaunch() {
  const step = launch && launch.stage !== 'playing' ? launch : null;
  const count = (n) => Number(n).toLocaleString(lang);
  $('goTitle').textContent = t(mpGoing ? 'goTitleMp' : 'goTitle');
  $('goStep').textContent = !step ? t(mpGoing ? 'mpStarting' : 'stepWait') : (step.stage === 'vimp' ? t('mpGet') : step.stage === 'pipelines' ? t('stepPipelines') : step.stage === 'real' ? t('stepReal') : t('stepPrograms')) + (step.parts > 1 ? ' · ' + step.part + t('stepOf') + step.parts : '') + ' · ' + Math.floor(step.percent) + ' %';
  const more = [];
  if (step && step.stage === 'pipelines' && step.total > 0) {
    more.push(t('pipesDone').replace('{a}', count(step.done)).replace('{b}', count(step.total)), t('pipesLeft').replace('{n}', count(step.total - step.done)));
    const left = remaining(step); if (left) more.push(left);
  }
  $('goMore').textContent = more.join(' · ');
  $('goNow').hidden = !(step && step.stage === 'pipelines');
  $('goFill').style.width = (step ? step.percent : 0) + '%';
  $('goBar').setAttribute('aria-valuenow', step ? Math.floor(step.percent) : 0);
}

// Une liste déroulante à nous : celle de Windows ne suit pas le style de Mirage.
function picker(id, choices, value, change) {
  const box = document.createElement('div'); box.className = 'pick';
  const head = document.createElement('button'); head.type = 'button'; head.id = id; head.setAttribute('aria-haspopup', 'listbox'); head.setAttribute('aria-expanded', 'false');
  const text = (v) => (choices.find((c) => c[0] === v) || choices[0])[1];
  head.textContent = text(value);
  const close = () => { box.querySelector('ul')?.remove(); head.setAttribute('aria-expanded', 'false'); document.removeEventListener('pointerdown', away, true); };
  const away = (event) => { if (!box.contains(event.target)) close(); };
  head.addEventListener('click', () => {
    if (box.querySelector('ul')) return close();
    document.querySelectorAll('.pick ul').forEach((el) => el.remove());
    const list = document.createElement('ul'); list.setAttribute('role', 'listbox');
    for (const [v, label] of choices) {
      const li = document.createElement('li'), b = document.createElement('button');
      b.type = 'button'; b.textContent = label; b.setAttribute('role', 'option'); b.setAttribute('aria-selected', v === value); if (v === value) b.className = 'on';
      b.addEventListener('click', async () => { close(); head.focus(); if (v === value) return; if (await change(v)) { value = v; head.textContent = label; } });
      li.append(b); list.append(li);
    }
    list.addEventListener('keydown', (event) => {
      const all = [...list.querySelectorAll('button')], at = all.indexOf(document.activeElement);
      if (event.key === 'Escape') { close(); head.focus(); } else if (event.key === 'ArrowDown') { all[Math.min(all.length - 1, at + 1)].focus(); event.preventDefault(); } else if (event.key === 'ArrowUp') { all[Math.max(0, at - 1)].focus(); event.preventDefault(); }
    });
    const room = box.closest('.opts').getBoundingClientRect().bottom - box.getBoundingClientRect().bottom;
    box.classList.toggle('up', room < Math.min(236, choices.length * 32 + 14) + 8);
    box.append(list); head.setAttribute('aria-expanded', 'true');
    (list.querySelector('.on') || list.querySelector('button')).focus();
    document.addEventListener('pointerdown', away, true);
  });
  box.append(head);
  return box;
}

function optRow(id, label, about, small, choices, value, change) {
  const row = document.createElement('div'); row.className = 'opt';
  const name = document.createElement('label'); name.htmlFor = id; name.textContent = label; if (about) name.title = about;
  if (small) { const s = document.createElement('small'); s.textContent = small; name.append(s); }
  row.append(name, picker(id, choices, value, change));
  return row;
}

// Des pourcentages : un curseur à nous, une position par valeur que le moteur connaît. Sans choix du joueur, il montre 100 %.
function slider(id, choices, value, change) {
  const box = document.createElement('div'); box.className = 'slide';
  const at = (v) => { const i = choices.findIndex((c) => c[0] === v); return i >= 0 ? i : Math.max(0, choices.findIndex((c) => parseInt(c[1], 10) === 100)); };
  const input = document.createElement('input'), out = document.createElement('span');
  input.type = 'range'; input.id = id; input.min = 0; input.max = choices.length - 1; input.step = 1; input.value = at(value);
  const show = () => { out.textContent = parseInt(choices[input.value][1], 10) + ' %'; input.style.setProperty('--p', input.value * 100 / (choices.length - 1) + '%'); input.setAttribute('aria-valuetext', out.textContent); };
  input.addEventListener('input', show);
  input.addEventListener('change', async () => { const v = choices[input.value][0]; if (v !== value && await change(v)) value = v; else input.value = at(value); show(); renderCpu(); });
  show(); box.append(input, out);
  return box;
}

function heading(text) { const h = document.createElement('h2'); h.textContent = text; return h; }

// L'écran Graphismes, comme la maquette : les catégories à gauche, une carte par réglage à droite, une recherche.
function optCard(id, name, about, hint, choices, value, change) {
  const card = document.createElement('div'); card.className = 'ocard'; if (about) card.title = about;
  const top = document.createElement('div'); top.className = 'otop';
  const nm = document.createElement('span'); nm.className = 'onm'; nm.textContent = name;
  const hn = document.createElement('span'); hn.className = 'ohn'; hn.textContent = hint;
  top.append(nm, hn); card.append(top);
  const parts = choices.filter((c) => c[0] !== 'default');
  if (parts.length > 4 && parts.every((c) => /^\d+ ?%$/.test(c[1]))) { const s = slider(id, parts, value, change); s.firstChild.setAttribute('aria-label', name); card.append(s); return card; }
  const short = choices.length <= 5 && choices.every((c) => String(c[1]).length <= 14) && choices.reduce((n, c) => n + String(c[1]).length, 0) <= 38;
  if (!short) { card.append(picker(id, choices, value, change)); return card; }
  const seg = document.createElement('div'); seg.className = 'oseg'; seg.id = id; seg.setAttribute('role', 'group'); seg.setAttribute('aria-label', name);
  for (const [v, text] of choices) {
    const b = document.createElement('button'); b.type = 'button'; b.textContent = text; b.setAttribute('aria-pressed', v === value); if (v === value) b.className = 'on';
    b.addEventListener('click', async () => {
      if (b.classList.contains('on') || !(await change(v))) return;
      seg.querySelectorAll('button').forEach((x) => { x.classList.toggle('on', x === b); x.setAttribute('aria-pressed', x === b); });
    });
    seg.append(b);
  }
  card.append(seg);
  return card;
}

// Un réglage du moteur dans la langue du joueur : son nom, son aide, le mot d'un choix, et ce qu'il vaut.
const mots = () => REGLAGES[lang] || REGLAGES.en;
const optName = (o) => (mots().n[o.key] || [o.key])[0];
const optAbout = (o) => (mots().n[o.key] || ['', ''])[1];
const optWord = (o, c) => {
  const w = mots().w;
  if (o.key === 'ray_tracing') return c === 'off' ? w.off : w.on;
  if (o.tune && o.choices.every((x) => x === '0' || x === '1')) return c === '1' ? w.on : w.off;
  if (o.key === 'aniso') return c === '0' ? w.off : c + 'x';
  if (/_budget$/.test(o.key)) return c + (lang === 'fr' ? ' Mo' : ' MB');
  return w[c] ?? c;
};
const optIs = (o) => { let v = (o.tune ? tune : optValues)[o.key] ?? 'default'; if (o.key === 'ray_tracing' && v === 'software') v = 'hardware'; return v === 'default' ? o.def ?? 'default' : v; };
const OPT = Object.fromEntries(OPTIONS.map((o) => [o.key, o]));

// Les préréglages : une part pour le processeur (passants, trafic, distance), une pour la carte graphique (ray tracing, DLSS, textures).
// Sans ray tracing, la lumière et les reflets sont estimés, comme dans les préréglages du moteur.
const CPU = {
  quality: { crowd_density: '100%', traffic_density: '100%', draw_distance: '100%' }, balanced: { crowd_density: '75%', traffic_density: '75%', draw_distance: '90%' },
  smooth: { crowd_density: '50%', traffic_density: '50%', draw_distance: '80%' }, tiny: { crowd_density: '25%', traffic_density: '25%', draw_distance: '30%' },
};
const LUM = { light_estimate: '0.8', reflection_estimate: 'on', fog_cap: '1' };
const GPU = {
  quality: { ray_tracing: 'hardware', upscaler_mode: 'quality', texture_detail: 'full', ...LUM }, balanced: { ray_tracing: 'hardware', upscaler_mode: 'balanced', texture_detail: 'full', ...LUM },
  smooth: { ray_tracing: 'off', ray_reconstruction: 'off', upscaler_mode: 'performance', texture_detail: '1 level down', ...LUM }, tiny: { ray_tracing: 'off', ray_reconstruction: 'off', upscaler_mode: 'ultra performance', texture_detail: '2 levels down', ...LUM },
};
function renderCpu() {
  document.querySelectorAll('#cpuSeg button').forEach((b) => { const on = Object.entries({ ...CPU[b.dataset.cpu], ...GPU[b.dataset.cpu] }).every(([k, v]) => optIs(OPT[k]) === v); b.classList.toggle('on', on); b.setAttribute('aria-pressed', on); });
}
async function pickAll(values) {
  $('optError').textContent = '';
  try { await invoke('options_set_all', { values }); Object.assign(optValues, values); } catch (error) { $('optError').textContent = explain(error); render(); return false; }
  render();
  return true;
}
document.querySelectorAll('#cpuSeg button').forEach((b) => b.addEventListener('click', () => { const n = b.dataset.cpu; $('cpuNote').textContent = t('cpuNote'); pickAll({ ...CPU[n], ...GPU[n] }); }));
// Automatique : le processeur et la carte sont jugés chacun de leur côté. « Petite config » abîme trop le lointain pour être prise seule au-dessus de 4 fils.
const cpuFor = (threads) => (threads <= 4 ? 'tiny' : threads <= 12 ? 'smooth' : threads <= 16 ? 'balanced' : 'quality');
const gpuFor = (gb) => (gb > 0 && gb <= 4 ? 'tiny' : gb > 0 && gb <= 6 ? 'smooth' : gb > 0 && gb <= 8 ? 'balanced' : 'quality');
$('cpuAuto').addEventListener('click', async () => {
  try {
    const pc = await invoke('hardware'), c = cpuFor(pc.threads), g = gpuFor(pc.card_gb), unit = lang === 'fr' ? ' Go' : ' GB', of = (n) => t('cpu' + n[0].toUpperCase() + n.slice(1));
    if (!(await pickAll({ ...CPU[c], ...GPU[g], ...(pc.card_gb > 6 && pc.card_gb <= 8 ? { texture_detail: '1 level down' } : {}) }))) return;
    $('cpuNote').textContent = ['CPU ×' + pc.threads + ' → ' + of(c), pc.card ? pc.card + ' ' + pc.card_gb + unit + ' → ' + of(g) : ''].filter(Boolean).join(' · ');
  } catch (error) { $('optError').textContent = explain(error); }
});

async function setOpt(o, v) {
  if (o.tune) { const to = v === o.def ? 'default' : v; await invoke('tune_set', { key: o.key, value: to }); if (to === 'default') delete tune[o.key]; else tune[o.key] = to; } else { await invoke('options_set', { key: o.key, value: v }); optValues[o.key] = v; }
}
function renderOptions() {
  renderCpu();
  document.querySelector('.ofoot .note').textContent = optCat === 'engine' && !optFind ? t('tuNote') : t('optNote');
  const known = linux(), stampNow = () => (known ? 'linux' : '') + lang + optCat + optFind + JSON.stringify(optValues) + JSON.stringify(launchChoices) + JSON.stringify(overlay) + JSON.stringify(tune);
  const box = $('opts'), nav = $('optNav'), stamp = stampNow();
  if (box.dataset.stamp === stamp) return;
  box.dataset.stamp = stamp;
  const fail = (error) => { $('optError').textContent = explain(error); return false; };
  const keep = () => { box.dataset.stamp = stampNow(); };
  const TU = { fast_simulation: ['0'], record_side: ['1'] };
  const OV = { show: ['off', 'small', 'medium'], size: ['50', '60', '75', '90', '100', '125', '150'], corner: ['top-left', 'top-right', 'bottom-left', 'bottom-right'], color: ['violet', 'midnight', 'plum', 'black', 'graphite', 'navy', 'petrol', 'forest', 'wine', 'brown'], opacity: ['0', '25', '50', '75', '100'] };
  // (Le moteur de Linux ne prend ni la couleur du fond, ni les fils de rendu prioritaires.)
  if (known) { delete OV.color; delete TU.record_side; }
  // Chaque réglage : sa catégorie, son nom, et de quoi faire sa carte.
  const all = [{ cat: 'launch', name: t('console'), make: () => optCard('o_console', t('console'), '', t('optStart'), [['', t('optDefault')], ['series-x', t('consoleX')], ['series-s', t('consoleS')]], launchChoices.console, async (v) => {
    $('optError').textContent = '';
    try { await invoke('launch_set', { key: 'console', value: v }); launchChoices.console = v; keep(); return true; } catch (error) { return fail(error); }
  }) }];
  for (const [key, values] of Object.entries(OV)) {
    all.push({ cat: 'overlay', name: t('ov_' + key), make: () => optCard('ov_' + key, t('ov_' + key), '', t('optStart'), values.map((v) => [v, /^\d+$/.test(v) ? v + ' %' : t('ov_' + v)]), overlay[key] ?? values[0], async (v) => {
      $('optError').textContent = '';
      try { await invoke('overlay_set', { key, value: v }); overlay[key] = v; keep(); return true; } catch (error) { return fail(error); }
    }) });
  }
  for (const [key, values] of Object.entries(TU)) {
    all.push({ cat: 'engine', name: t('tu_' + key), make: () => optCard('tu_' + key, t('tu_' + key), t('tua_' + key), t('optStart'), [['default', t('optDefault')], ...values.map((v) => [v, v === '1' ? t('tuOn') : v === '0' ? t('tuOff') : v])], tune[key] ?? 'default', async (v) => {
      $('optError').textContent = '';
      try { await invoke('tune_set', { key, value: v }); if (v === 'default') delete tune[key]; else tune[key] = v; keep(); return true; } catch (error) { return fail(error); }
    }) });
  }
  for (const o of OPTIONS) {
    if (known && !known.options[o.key]) continue;
    const choices = known && known.options[o.key].length ? o.choices.filter((c) => known.options[o.key].includes(c)) : o.choices;
    const name = optName(o), hint = [o.av ? t('optAv') : '', o.when === 'Start' ? t('optStart') : o.when === 'Reset' ? t('optReset') : ''].filter(Boolean).join(' · ');
    all.push({ cat: o.group, name, key: o.key, make: () => optCard('o_' + o.key, name, optAbout(o), hint, [...(o.def ? [] : [['default', t('optDefault')]]), ...choices.map((c) => [c, optWord(o, c)])], optIs(o), async (v) => {
      $('optError').textContent = '';
      try { await setOpt(o, v); keep(); renderCpu(); return true; } catch (error) { return fail(error); }
    }) });
  }
  const cats = ['picture', 'scale', 'rays', 'shadows', 'effects', 'textures', 'world', 'water', 'frames', 'memory', 'game', 'engine', 'overlay', 'launch'].filter((c) => all.some((x) => x.cat === c));
  if (!cats.includes(optCat)) optCat = cats[0];
  nav.replaceChildren(...cats.map((c) => {
    const b = document.createElement('button'); b.type = 'button'; b.className = !optFind && c === optCat ? 'ocat on' : 'ocat';
    const nm = document.createElement('span'); nm.textContent = t('c_' + c);
    const n = document.createElement('span'); n.className = 'n'; n.textContent = all.filter((x) => x.cat === c).length;
    b.append(nm, n);
    b.addEventListener('click', () => { optCat = c; optFind = ''; $('optFind').value = ''; box.scrollTop = 0; renderOptions(); });
    return b;
  }));
  const find = optFind.trim().toLowerCase();
  const shown = all.filter((x) => (find ? x.name.toLowerCase().includes(find) : x.cat === optCat));
  if (!shown.length) { const none = document.createElement('p'); none.className = 'note onone'; none.textContent = t('optNone'); box.replaceChildren(none); } else box.replaceChildren(...shown.map((x) => x.make()));
  const keys = find ? [] : shown.filter((x) => x.key && ((OPT[x.key].tune ? tune : optValues)[x.key] ?? 'default') !== 'default').map((x) => x.key);
  $('optReset').hidden = !keys.length;
  $('optReset').onclick = async () => {
    $('optError').textContent = '';
    for (const key of keys) { try { await setOpt(OPT[key], 'default'); } catch (error) { fail(error); break; } }
    renderOptions();
  };
}

// Les noms de touches que le moteur connaît (parse_vk) : les lettres et chiffres sont ceux du clavier du joueur.
const KEYNAMES = { ' ': 'SPACE', Shift: 'SHIFT', Control: 'CTRL', Alt: 'ALT', Tab: 'TAB', Enter: 'ENTER', Backspace: 'BACKSPACE', ArrowUp: 'UP', ArrowDown: 'DOWN', ArrowLeft: 'LEFT', ArrowRight: 'RIGHT', CapsLock: 'CAPSLOCK', Insert: 'INSERT', Delete: 'DELETE', Home: 'HOME', End: 'END', PageUp: 'PAGEUP', PageDown: 'PAGEDOWN' };
const NUMPAD = { NumpadMultiply: 'NUMMULTIPLY', NumpadAdd: 'NUMADD', NumpadSubtract: 'NUMSUBTRACT', NumpadDecimal: 'NUMDECIMAL', NumpadDivide: 'NUMDIVIDE' };
// Le moteur de Linux connaît les touches par leur place sur le clavier (celles d'un QWERTY), pas par leur lettre.
const PLACES = { Semicolon: 'SEMICOLON', Comma: 'COMMA', Period: 'PERIOD', Slash: 'SLASH', Backslash: 'BACKSLASH', Quote: 'QUOTE', Backquote: 'BACKQUOTE', Minus: 'MINUS', Equal: 'EQUALS', BracketLeft: 'LEFTBRACKET', BracketRight: 'RIGHTBRACKET' };
const SIGNS = { SEMICOLON: ';', COMMA: ',', PERIOD: '.', SLASH: '/', BACKSLASH: '\\', QUOTE: "'", BACKQUOTE: '`', MINUS: '-', EQUALS: '=', LEFTBRACKET: '[', RIGHTBRACKET: ']' };
const AZERTY = { Q: 'A', A: 'Q', W: 'Z', Z: 'W', M: ',', SEMICOLON: 'M', COMMA: ';', PERIOD: ':', SLASH: '!', BACKSLASH: '*', QUOTE: 'Ù', BACKQUOTE: '²', MINUS: ')', EQUALS: '=', LEFTBRACKET: '^', RIGHTBRACKET: '$' };
const placeOf = (code) => (/^Key[A-Z]$/.test(code) ? code.slice(3) : PLACES[code] || null);
// Ce qui est écrit sur chaque touche : le clavier choisi, corrigé par ce que le joueur tape. Seulement pour l'affichage.
let labels = null;
function labelsNow() {
  if (!labels) { try { labels = JSON.parse(localStorage.getItem('labels')); } catch { labels = null; } }
  return labels || (french() ? AZERTY : {});
}
function labelsSet(next) { labels = next; try { localStorage.setItem('labels', JSON.stringify(next)); } catch { /* gardé jusqu'à la fermeture */ } }
addEventListener('keydown', (event) => {
  const place = linux() && placeOf(event.code), letter = event.key.length === 1 ? event.key.toUpperCase() : '';
  if (!place || !letter.trim() || event.shiftKey || event.ctrlKey || event.altKey || event.metaKey || event.getModifierState('AltGraph') || (event.getModifierState('CapsLock') && !/\p{L}/u.test(letter))) return;
  if ((labelsNow()[place] ?? SIGNS[place] ?? place) !== letter) labelsSet({ ...labelsNow(), [place]: letter });
}, true);
function keyName(event) {
  if (linux()) {
    if (/^Numpad\d$/.test(event.code)) return 'NUM' + event.code.slice(6);
    if (/^Digit\d$/.test(event.code)) return event.code.slice(5);
    if (/^F([1-9]|1[0-2])$/.test(event.code)) return event.code;
    return placeOf(event.code) || (event.code.startsWith('Numpad') ? null : KEYNAMES[event.key]) || null;
  }
  if (/^Numpad\d$/.test(event.code)) return 'NUM' + event.code.slice(6);
  if (NUMPAD[event.code]) return NUMPAD[event.code];
  if (/^Digit\d$/.test(event.code)) return event.code.slice(5);
  if (/^F([1-9]|1[0-2])$/.test(event.key)) return event.key;
  if (KEYNAMES[event.key]) return KEYNAMES[event.key];
  return /^[a-z]$/i.test(event.key) ? event.key.toUpperCase() : null;
}
// Sous Linux, une touche jamais réglée (« none ») est celle du moteur, et une touche enlevée s'écrit « off ».
const usual = (c) => linux().keys[c.key].toUpperCase();
const keyRaw = (c) => { const v = keyValues[c.key]; return v && v !== 'none' ? v : usual(c); };
const keyOf = (c) => linux() ? (keyRaw(c) === 'off' ? 'none' : keyRaw(c)) : keyValues[c.key] ?? c.def;
const controls = () => (linux() ? CONTROLS.filter((c) => linux().keys[c.key]) : CONTROLS);
const label = (k) => (linux() ? labelsNow()[k] ?? SIGNS[k] ?? k : k);
const shown = (text) => !text || text.toLowerCase() === 'none' ? t('keyNone') : text.split(',').map((k) => label(k.trim())).join(' · ');

async function keysWrite(changes) {
  $('keyError').textContent = '';
  // Tout le tableau est écrit : le fichier dit alors toutes les touches, pas seulement celle changée.
  const all = { enabled: '1', profile: 'custom' };
  for (const c of controls()) all[c.key] = (linux() ? keyRaw(c) : keyOf(c)) || 'none';
  for (const k of ['sensitivity', 'invert_y', 'lmb_melee']) if (keyValues[k]) all[k] = keyValues[k];
  Object.assign(all, changes);
  try { await invoke('keys_set', { values: all }); keyValues = all; } catch (error) { $('keyError').textContent = explain(error); }
  waiting = null; renderKeys(true);
}

function presetKeys(azerty) {
  if (linux()) return Object.fromEntries(controls().map((c) => [c.key, usual(c)]));
  const swap = { W: 'Z', Z: 'W', A: 'Q', Q: 'A' };
  // Le clic gauche sans arme donne un coup de poing, comme dans les jeux PC ; d'origine il appuie la gâchette, ce qui met à couvert.
  const changes = { lmb_melee: 'x' };
  for (const c of CONTROLS) changes[c.key] = (c.best || c.def || 'none').split(',').map((k) => k.trim()).map((k) => (azerty && swap[k.toUpperCase()]) || k).join(', ');
  return changes;
}
const preset = (azerty) => { if (linux()) labelsSet(azerty ? { ...AZERTY } : {}); return keysWrite(presetKeys(azerty)); };
const isPreset = (azerty) => { const want = presetKeys(azerty); return (!linux() || (label('Q') === 'A') === azerty) && controls().every((c) => (keyOf(c) || 'none') === want[c.key]); };

function renderKeys(force) {
  const box = $('keys'), stamp = (linux() ? 'linux' : '') + lang + launchChoices.input;
  if (!force && box.dataset.stamp === stamp) return;
  box.dataset.stamp = stamp;
  const nodes = [heading(t('k_mouse'))];
  nodes.push(optRow('k_input', t('input'), '', t('optStart'), [['auto', t('inputAuto')], ['keys', t('inputKeys')], ['pad', t('inputPad')]], launchChoices.input, async (v) => {
    try { await invoke('launch_set', { key: 'input', value: v }); launchChoices.input = v; box.dataset.stamp = (linux() ? 'linux' : '') + lang + v; return true; } catch (error) { $('keyError').textContent = explain(error); return false; }
  }));
  nodes.push(optRow('k_sens', t('sens'), '', '', ['0.25', '0.5', '0.75', '1.0', '1.25', '1.5', '2.0', '3.0'].map((v) => [v, v]), keyValues.sensitivity ?? '1.0', async (v) => { await keysWrite({ sensitivity: v }); return false; }));
  nodes.push(optRow('k_inv', t('invertY'), '', '', [['0', t('no')], ['1', t('yes')]], keyValues.invert_y === '1' ? '1' : '0', async (v) => { await keysWrite({ invert_y: v }); return false; }));
  if (!linux()) nodes.push(optRow('k_lmb', t('lmb'), '', '', [['0', t('lmbOff')], ['x', t('lmbX')], ['b', t('lmbB')], ['1', t('lmbBoth')]], keyValues.lmb_melee || '0', async (v) => { await keysWrite({ lmb_melee: v }); return false; }));
  nodes.push(document.createElement('div'));
  for (const group of ['move', 'foot', 'car', 'air', 'other']) {
    nodes.push(heading(t('k_' + group)));
    for (const c of controls().filter((x) => x.group === group)) {
      const row = document.createElement('div'); row.className = 'opt';
      const name = document.createElement('label'); name.textContent = named('controls', c);
      const cap = document.createElement('button'); cap.type = 'button'; const value = keyOf(c);
      cap.className = 'keycap' + (waiting === c.key ? ' wait' : !value || value.toLowerCase() === 'none' ? ' none' : '');
      cap.textContent = waiting === c.key ? t('keyWait') : shown(value); cap.setAttribute('aria-label', name.textContent + ' : ' + cap.textContent);
      cap.addEventListener('click', () => { waiting = waiting === c.key ? null : c.key; $('keyError').textContent = ''; renderKeys(true); });
      const clear = document.createElement('button'); clear.type = 'button'; clear.className = 'keyx'; clear.textContent = '×'; clear.title = t('keyClear'); clear.setAttribute('aria-label', t('keyClear'));
      clear.addEventListener('click', () => keysWrite({ [c.key]: linux() ? 'off' : 'none' }));
      row.append(name, cap, clear); nodes.push(row);
    }
  }
  // Deux colonnes de panneaux, comme la maquette : à pied à gauche, en véhicule à droite.
  const cols = [0, 1].map(() => { const c = document.createElement('div'); c.className = 'kcol'; return c; });
  let panel = null, n = -1;
  for (const node of nodes) {
    if (node.tagName === 'H2') { n++; panel = document.createElement('div'); panel.className = 'kpan'; cols[[1, 0, 0, 1, 1, 0][n]].append(panel); }
    if (node.childElementCount || node.textContent) panel.append(node);
  }
  cols[1].append(cols[1].firstChild);
  for (const [id, az] of [['presetAzerty', true], ['presetQwerty', false]]) { const on = isPreset(az); $(id).classList.toggle('on', on); $(id).setAttribute('aria-pressed', on); }
  const top = box.scrollTop; box.replaceChildren(...cols); box.scrollTop = top;
}

function captured(name) {
  if (!waiting) return;
  if (!name) { $('keyError').textContent = t('keyBad'); return; }
  keysWrite({ [waiting]: name });
}
addEventListener('keydown', (event) => {
  if (!waiting) return;
  event.preventDefault(); event.stopPropagation();
  if (event.key === 'Escape') { waiting = null; renderKeys(true); return; }
  captured(keyName(event));
}, true);
addEventListener('mousedown', (event) => {
  if (!waiting || event.target.closest('.keycap, .keyx')) return;
  event.preventDefault();
  captured(['MOUSE1', 'MOUSE3', 'MOUSE2', 'MOUSE4', 'MOUSE5'][event.button] || null);
}, true);

function renderSaves() {
  const box = $('parties');
  box.replaceChildren(...parties.map((p) => {
    const card = document.createElement('button');
    card.className = p.id === picked ? 'card sel' : 'card';
    card.setAttribute('aria-pressed', p.id === picked);
    const img = document.createElement('span'); img.className = 'img'; img.style.display = 'block'; img.style.background = shot(p.id);
    if (p.active) { const b = document.createElement('span'); b.className = 'badge'; b.textContent = t('active'); img.append(b); }
    const txt = document.createElement('span'); txt.className = 'txt'; txt.style.display = 'block';
    const nm = document.createElement('span'); nm.className = 'nm'; nm.style.display = 'block'; nm.textContent = p.name;
    const sub = document.createElement('span'); sub.className = 'sub'; sub.style.display = 'block'; sub.textContent = slotsText(p.slots) + (p.play_secs ? ' · ' + duration(p.play_secs) : '');
    txt.append(nm, sub); card.append(img, txt);
    card.addEventListener('click', () => { picked = p.id; sure = ''; $('savesError').textContent = ''; renderSaves(); });
    return card;
  }));
  const cur = parties.find((p) => p.id === picked);
  if (!cur) return;
  $('dShot').style.background = shot(cur.id);
  if (document.activeElement !== $('dName')) $('dName').value = cur.name;
  $('dTime').textContent = duration(cur.play_secs);
  $('dLast').textContent = day(cur.last_played);
  $('dSlots').textContent = slotsText(cur.slots);
  $('dSize').textContent = Number((cur.bytes / 1048576).toFixed(1)).toLocaleString(lang) + (french() ? ' Mo' : ' MB');
  $('dUse').textContent = cur.active ? t('isActive') : t('useThis');
  $('dUse').disabled = cur.active || busy || (st && st.running);
  $('dDel').textContent = sure === cur.id ? t('delSure') : t('del');
  $('dDel').className = sure === cur.id ? 'ghost dup del sure' : 'ghost dup del';
  $('dDel').disabled = cur.active || busy || (st && st.running);
}

async function loadSaves() {
  try { parties = (await invoke('saves_list')).parties; } catch (error) { $('savesError').textContent = explain(error); }
  if (!parties.some((p) => p.id === picked)) picked = (parties.find((p) => p.active) || parties[0] || { id: '' }).id;
}

async function savesChange(what, id, name) {
  $('impSaid').textContent = '';
  $('savesError').textContent = '';
  try { await invoke('saves_change', { what, id, name }); } catch (error) { $('savesError').textContent = explain(error); }
  await loadSaves();
  if (what === 'new') picked = (parties.find((p) => p.active) || { id: picked }).id;
  render();
}

// Venir d'un autre launcher : `importing` est nul (fermé), 'busy', ou la liste trouvée.
let importing = null;
function renderImport() {
  $('impBox').hidden = importing === null;
  document.querySelector('#view-saves .cols').hidden = importing !== null;
  if (importing === null) return;
  const busyNow = importing === 'busy', list = busyNow ? [] : importing;
  $('impText').textContent = busyNow ? t('impBusy') : list.length ? t('impIntro') : t('impNone');
  $('impPick').disabled = busyNow;
  $('impList').replaceChildren(...list.map((s, i) => {
    const row = document.createElement('div'), what = document.createElement('span'), nm = document.createElement('b'), sub = document.createElement('small'), go = document.createElement('button');
    row.className = 'improw'; what.className = 'impwhat'; nm.textContent = s.name;
    sub.textContent = [slotsText(s.slots), s.last ? day(s.last) : ''].filter(Boolean).join(' · '); what.title = s.path;
    what.append(nm, sub); go.className = 'ghost'; go.textContent = t('impGo'); go.addEventListener('click', () => importSave(i));
    row.append(what, go); return row;
  }));
}
async function findSaves(command) {
  const before = importing; importing = 'busy'; $('impError').textContent = ''; $('impSaid').textContent = ''; renderImport();
  try { const found = await invoke(command); importing = found === null ? before : found; } catch (error) { importing = Array.isArray(before) ? before : []; $('impError').textContent = explain(error); }
  renderImport();
}
async function importSave(i) {
  importing = 'busy'; $('impError').textContent = ''; renderImport();
  try { const id = await invoke('saves_import', { n: i }); importing = null; await loadSaves(); picked = id; $('impSaid').textContent = t('impDone').replace('{b}', t('useThis')); } catch (error) { importing = []; $('impError').textContent = explain(error); }
  render();
}
$('impOpen').addEventListener('click', () => { if (importing === null) findSaves('saves_find'); else { importing = null; $('impError').textContent = ''; renderImport(); } });
$('impPick').addEventListener('click', () => findSaves('saves_pick'));

// ---------------------------------------------------------------- multijoueur
function renderMp() {
  const box = $('mpList');
  if (!mpServers.length) {
    const none = document.createElement('p'); none.className = 'note'; none.textContent = t(mpLoaded ? 'mpNone' : 'mpLoading');
    box.replaceChildren(none);
  } else {
    box.replaceChildren(...mpServers.map((s) => {
      const row = document.createElement('button');
      row.className = s.address === $('mpAddress').value.trim() ? 'srv sel' : 'srv';
      const nm = document.createElement('span'); nm.className = 'nm'; nm.textContent = s.name;
      const sub = document.createElement('span'); sub.className = 'sub'; sub.textContent = (s.note ? s.note + ' ' : '') + (s.password ? t('mpLocked') : '');
      const ad = document.createElement('span'); ad.className = 'ad'; ad.textContent = s.address;
      row.append(nm, ad, sub);
      row.addEventListener('click', () => { $('mpAddress').value = s.address; $('mpError').textContent = ''; renderMp(); });
      return row;
    }));
  }
  $('mpJoin').disabled = busy || (st && st.running);
}

async function loadMp() {
  try { const me = await invoke('mp_get'); if (!$('mpName').value) $('mpName').value = me.name || ''; } catch (error) { /* pas de nom gardé */ }
  renderMp();
  try { const list = await invoke('mp_servers'); mpServers = Array.isArray(list) ? list : []; } catch (error) { mpServers = []; }
  mpLoaded = true;
  if (!$('mpAddress').value && mpServers.length) $('mpAddress').value = mpServers[0].address;
  renderMp();
}

$('optFind').addEventListener('input', () => { optFind = $('optFind').value; $('opts').scrollTop = 0; renderOptions(); });
$('mpAddress').addEventListener('input', renderMp);
$('goNow').addEventListener('click', () => { invoke('play_now').catch(() => {}); });
$('mpJoin').addEventListener('click', async () => {
  $('mpError').textContent = '';
  busy = true; mpGoing = true; launch = null; pace = null; view = 'play'; setGo(true); render(); renderLaunch();
  try {
    await invoke('mp_join', { address: $('mpAddress').value, name: $('mpName').value });
  } catch (error) {
    busy = false; mpGoing = false; launch = null; setGo(false); view = 'mp'; render();
    $('mpError').textContent = explain(error);
  }
  renderMp();
});

// ---- Nettoyage : anciens moteurs et leurs fichiers. Rien ne part sans être coché puis confirmé.
let cleanFound = [], cleanPicked = new Set(), cleanSure = false, cleanNote = '', cleanLang = '';
function sizeText(bytes) {
  const gb = bytes / 1073741824;
  const n = Number(gb >= 1 ? gb.toFixed(1) : (bytes / 1048576).toFixed(0)).toLocaleString(lang);
  return n + ' ' + (gb >= 1 ? (french() ? 'Go' : 'GB') : (french() ? 'Mo' : 'MB'));
}
function renderClean() {
  const total = cleanFound.filter((f) => cleanPicked.has(f.id)).reduce((a, f) => a + f.bytes, 0);
  $('cleanText').textContent = cleanNote || t('cleanIdle');
  $('cleanBox').hidden = !cleanFound.length;
  const list = $('cleanList'); list.textContent = '';
  for (const f of cleanFound) {
    const row = document.createElement('div'); row.className = 'cleanrow' + (cleanPicked.has(f.id) ? ' on' : ''); row.setAttribute('role', 'checkbox'); row.setAttribute('aria-checked', cleanPicked.has(f.id)); row.tabIndex = 0;
    const box = document.createElement('div'); box.className = 'box'; box.textContent = cleanPicked.has(f.id) ? '✓' : '';
    const what = document.createElement('div'); what.className = 'what';
    const b = document.createElement('b'); b.textContent = f.name; const p = document.createElement('span'); p.textContent = f.path; what.append(b, p);
    if (f.saves) { const w = document.createElement('span'); const em = document.createElement('em'); em.textContent = t('cleanSaves'); w.append(em); what.append(w); }
    const big = document.createElement('div'); big.className = 'big'; big.textContent = sizeText(f.bytes);
    row.append(box, what, big);
    const flip = () => { cleanPicked.has(f.id) ? cleanPicked.delete(f.id) : cleanPicked.add(f.id); cleanSure = false; renderClean(); };
    row.addEventListener('click', flip); row.addEventListener('keydown', (e) => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); flip(); } });
    list.append(row);
  }
  $('cleanSum').textContent = cleanPicked.size ? t('cleanSum').replace('{s}', sizeText(total)) : '';
  $('cleanGo').textContent = cleanSure ? t('cleanSure').replace('{s}', sizeText(total)) : t('cleanGo');
  $('cleanGo').classList.toggle('sure', cleanSure); $('cleanGo').disabled = !cleanPicked.size; $('cleanCancel').hidden = !cleanSure;
}
async function cleanScan() {
  cleanFound = []; cleanPicked = new Set(); cleanSure = false; cleanNote = t('cleanBusy'); renderClean(); $('cleanScan').disabled = true;
  try { cleanFound = await invoke('clean_scan'); } catch (error) { cleanFound = []; }
  $('cleanScan').disabled = false;
  cleanNote = cleanFound.length ? t('cleanFound').replace('{n}', cleanFound.length).replace('{s}', sizeText(cleanFound.reduce((a, f) => a + f.bytes, 0))) : t('cleanNone');
  renderClean();
}
$('cleanScan').addEventListener('click', cleanScan);
$('cleanCancel').addEventListener('click', () => { cleanSure = false; renderClean(); });
$('cleanGo').addEventListener('click', async () => {
  if (!cleanSure) { cleanSure = true; renderClean(); return; }
  const ids = [...cleanPicked]; cleanSure = false; cleanNote = t('cleanDoing'); $('cleanGo').disabled = true; $('cleanText').textContent = cleanNote;
  let note;
  try { const r = await invoke('clean_delete', { ids }); note = t('cleanDone').replace('{s}', sizeText(r.freed)) + (r.failed.length ? ' ' + t('cleanFail') + r.failed.join(' · ') : ''); } catch (error) { note = explain(error); }
  await cleanScan(); cleanNote = note + (cleanFound.length ? '' : ' ' + t('cleanNone')); renderClean();
});

// ---- Rendu réaliste : KZIOX Real, (real.rs). Mirage ne le fournit pas : le joueur le télécharge chez Kziox, Mirage l'installe.
let real = null, realAt = -1, realWaits = false;
function renderReal() {
  const i = real && real.info, going = realAt >= 0, stuck = going || busy || !!(st && st.running);
  $('realText').textContent = realWaits ? t('realWait') : going ? t('realBusy').replace('{p}', realAt) : !i ? t('realNone') : t('realHas').replace('{n}', () => i.name).replace('{f}', i.files.toLocaleString(lang)).replace('{s}', sizeText(i.bytes)) + (i.known ? '' : ' ' + t('realOdd'));
  $('realToggle').textContent = t(real && real.on ? 'realOn' : 'realOff');
  $('realToggle').hidden = $('realForget').hidden = !i;
  $('realZip').hidden = $('realFolder').hidden = !!i || realWaits;
  $('realAuto').hidden = !!i || going; $('realAuto').textContent = t(realWaits ? 'realStop' : 'realAuto'); $('realAuto').disabled = stuck && !realWaits;
  for (const id of ['realToggle', 'realForget', 'realZip', 'realFolder']) $(id).disabled = stuck;
}
async function loadReal() { try { real = await invoke('real_get'); } catch { real = null; } renderReal(); }
async function realDo(command, args) {
  $('setError').textContent = '';
  if (command === 'real_pick') { realAt = 0; renderReal(); }
  try { await invoke(command, args); } catch (error) { $('setError').textContent = explain(error); }
  realAt = -1; realWaits = false; await loadReal();
}
$('realAuto').addEventListener('click', async () => {
  if (realWaits) { invoke('real_stop'); return; }
  realWaits = true; renderReal();
  await realDo('real_auto', {});
});
$('realZip').addEventListener('click', () => realDo('real_pick', { folder: false }));
$('realFolder').addEventListener('click', () => realDo('real_pick', { folder: true }));
$('realToggle').addEventListener('click', () => realDo('real_set', { on: !(real && real.on) }));
$('realForget').addEventListener('click', () => realDo('real_forget', {}));
listen('real', (event) => { if (realAt >= 0 || realWaits) { realWaits = false; realAt = event.payload; renderReal(); } });

let account = { signed: false, name: '', avatar: '' };
// Le compte n'est demandé que pour le multijoueur, ou depuis Réglages ; `gateNext` : la suite, une fois connecté.
let gateNext = null;
function openGate(next) { gateNext = next || null; $('gateState').textContent = ''; $('gate').hidden = false; $('gateGo').focus(); }
function renderAccount() {
  if (account.signed || account.pass) { const next = gateNext; gateNext = null; $('gate').hidden = true; if (next) next(); }
  $('accText').textContent = account.signed ? t('accIn').replace('{n}', account.name || 'Discord') : t('accNone');
  $('accOut').textContent = t(account.signed ? 'accOut' : 'gateGo');
}
async function loadAccount() {
  $('gateState').textContent = t('gateCheck');
  try { account = await invoke('account_get'); } catch (error) { /* le compte gardé reste */ }
  $('gateState').textContent = '';
  renderAccount();
}
$('gateGo').addEventListener('click', async () => {
  $('gateGo').disabled = true; $('gateState').textContent = t('gateWait');
  try { account = await invoke('account_login'); $('gateState').textContent = ''; } catch (error) { $('gateState').textContent = explain(error); if (String(error).startsWith('login_down')) { $('setError').textContent = explain(error); account = { signed: false, pass: true, name: '', avatar: '' }; } }
  $('gateGo').disabled = false; renderAccount();
});
$('gateQuit').addEventListener('click', () => { gateNext = null; $('gate').hidden = true; });
$('accOut').addEventListener('click', async () => { if (!account.signed) { openGate(); return; } try { await invoke('account_logout'); } catch (error) { /* rien */ } account = { signed: false, name: '', avatar: '' }; mpMay = null; render(); });

let pcInfo = null;
// Le multijoueur est ouvert aux comptes de la whitelist (voir aussi `MP_OPEN` dans main.rs).
const MP_OPEN = true;
async function refresh() {
  st = await invoke('status');
  if (!pcInfo) { try { pcInfo = await invoke('hardware'); } catch { pcInfo = null; } }
  await loadSaves();
  try { optValues = await invoke('options_get'); launchChoices = await invoke('launch_get'); overlay = await invoke('overlay_get'); tune = await invoke('tune_get') || {}; keyValues = await invoke('keys_get'); } catch { optValues = {}; }
  if (LANGS.some(([code]) => code === st.lang)) lang = st.lang;
  render();
}

function setGo(on) {
  document.getElementById('app').classList.toggle('go', on);
  $('after').hidden = !on;
}

// Le mode de l'accueil : solo, ou multijoueur sur le serveur de Mirage (le premier que le panel annonce).
let mode = 'solo', mpTarget = null, mpMay = null, mpAsking = false;
$('modeSolo').addEventListener('click', () => { mode = 'solo'; $('error').textContent = ''; render(); });
$('modeMulti').addEventListener('click', () => { mode = 'multi'; $('error').textContent = ''; render(); askAccess(); });
// La whitelist du serveur : true, false, ou null si le panel n'a pas répondu. Redemandée tant que le multijoueur est choisi.
async function askAccess() {
  if (!account.signed || mpAsking) return;
  mpAsking = true; render();
  let may = null;
  try { may = await invoke('mp_access'); } catch (error) { /* pas de réseau */ }
  mpAsking = false; mpMay = may === true || may === false ? may : null; render();
}
setInterval(() => { if (mode === 'multi' && view === 'play' && !busy && mpMay !== true) askAccess(); }, 15000);
async function askMp() {
  if (!account.signed) { openGate(async () => { mpMay = null; await askAccess(); if (mpMay === true) askMp(); }); return; }
  if (mpMay !== true) return;
  let list = [];
  $('play').disabled = true;
  try { list = await invoke('mp_servers'); } catch (error) { list = []; }
  $('play').disabled = false;
  mpTarget = Array.isArray(list) && list.length ? list[0] : null;
  if (!mpTarget) { $('error').textContent = t('mpDown'); return; }
  return joinMp();
}
async function joinMp() {
  if (!mpTarget || busy) return;
  $('error').textContent = '';
  busy = true; mpGoing = true; launch = null; pace = null; view = 'play'; setGo(true); render(); renderLaunch();
  try {
    await invoke('mp_join', { address: mpTarget.address, name: account.name || '' });
  } catch (error) {
    busy = false; mpGoing = false; launch = null; setGo(false);
    // Refusé par la whitelist : la phrase sous le mode le dit déjà, et le bouton se bloque.
    if (error === 'mp_refused') mpMay = false;
    render();
    $('error').textContent = error === 'mp_refused' ? '' : explain(error);
  }
}

async function play() {
  if (!st || busy) return;
  if (!st.game_ok) { view = 'settings'; render(); return; }
  $('error').textContent = '';
  if (mode === 'multi') return askMp();
  if (st.missing) { $('error').textContent = t('err_' + st.missing); return; }
  busy = true; launch = null; pace = null; setGo(true); render(); renderLaunch();
  // Le M se fend, puis le jeu démarre et Mirage se range.
  await new Promise((done) => setTimeout(done, 1500));
  try {
    await invoke('play');
  } catch (error) {
    busy = false; setGo(false);
    $('error').textContent = explain(error);
    await refresh();
  }
}

async function pick(kind) {
  $('setError').textContent = '';
  try { await invoke('pick_folder', { kind }); } catch (error) { $('setError').textContent = explain(error); }
  await refresh();
}

document.querySelectorAll('button.tab').forEach((el) => el.addEventListener('click', () => { view = el.dataset.view; render(); if (view === 'mp') loadMp(); }));
for (const [code, name] of LANGS) {
  const b = document.createElement('button'); b.dataset.lang = code; b.textContent = name; b.setAttribute('role', 'menuitemradio');
  b.addEventListener('click', () => { lang = code; $('langMenu').hidden = true; invoke('set_lang', { lang }); render(); });
  $('langMenu').append(b);
}
$('langNow').addEventListener('click', (e) => { e.stopPropagation(); $('langMenu').hidden = !$('langMenu').hidden; $('langNow').setAttribute('aria-expanded', !$('langMenu').hidden); });
document.addEventListener('click', () => { $('langMenu').hidden = true; });
document.addEventListener('keydown', (e) => { if (e.key === 'Escape') $('langMenu').hidden = true; });
$('min').addEventListener('click', () => invoke('window_action', { action: 'minimize' }));
$('close').addEventListener('click', () => invoke('window_action', { action: 'close' }));
$('play').addEventListener('click', play);
$('pickGame').addEventListener('click', () => pick('game'));
$('presetAzerty').addEventListener('click', () => preset(true));
$('presetQwerty').addEventListener('click', () => preset(false));
$('logsToggle').addEventListener('click', async () => { await invoke('set_send_logs', { on: !st.send_logs }); await refresh(); });
$('newParty').addEventListener('click', () => savesChange('new', '', t('newName')));
$('dUse').addEventListener('click', () => savesChange('use', picked, ''));
$('dDup').addEventListener('click', () => savesChange('duplicate', picked, ''));
// Supprimer ne se rattrape pas : il faut cliquer deux fois.
$('dDel').addEventListener('click', async () => { if (sure !== picked) { sure = picked; renderSaves(); return; } sure = ''; const gone = picked; await savesChange('delete', gone, ''); if (!parties.some((p) => p.id === picked)) picked = (parties.find((p) => p.active) || parties[0] || {}).id; renderSaves(); });
$('dName').addEventListener('change', () => { if ($('dName').value.trim()) savesChange('rename', picked, $('dName').value); });
$('dName').addEventListener('keydown', (event) => { if (event.key === 'Enter') $('dName').blur(); });
listen('launch', (event) => { launch = event.payload; renderLaunch(); renderMp(); });
listen('engine', async (event) => { engine = event.payload; if (engine.phase === 'ready' || engine.phase === 'failed') await refresh(); else render(); });
document.addEventListener('contextmenu', (event) => event.preventDefault());

listen('game-ended', async (event) => {
  busy = false; setGo(false);
  if (mpGoing) { mpGoing = false; launch = null; view = 'play'; $('error').textContent = event.payload.played ? '' : t('err_mp_never'); } else {
    // Le moteur a dit pourquoi (Linux) : sa raison, et ses mots à lui.
    const { why, said: words, played } = event.payload;
    $('error').textContent = why ? t('err_' + why) + (words ? ' (' + words + ')' : '') : played ? '' : t('err_never');
  }
  await refresh();
});

listen('selfupdate', (event) => { selfUp = event.payload; if (st) render(); });
$('mirCheck').addEventListener('click', () => invoke('self_update'));
refresh().then(() => { loadAccount(); loadReal(); invoke('engine_update'); invoke('self_update'); });
invoke('home_images').then((list) => { if (Array.isArray(list) && list.every((u) => /^https:\/\/vi\.felicien\.xyz\/files\/slides\/[0-9]+\.(jpg|png)$/.test(u))) { images = list; render(); } }).catch(() => {});
setTimeout(() => $('intro')?.remove(), 3300);

// « Signaler un bug » : les mots du joueur et les derniers journaux partent au panel de Mirage (bug.rs).
let bugKind = 'game';
function bugPick(kind) { bugKind = kind; for (const [id, k] of [['bugGame', 'game'], ['bugLauncher', 'launcher']]) { const on = k === kind; $(id).classList.toggle('on', on); $(id).setAttribute('aria-pressed', on); } }
function bugShow() { $('bugError').textContent = ''; $('bugDone').textContent = ''; $('bugForm').hidden = false; $('bugSend').hidden = false; $('bugBox').hidden = false; $('bugSaid').focus(); }
$('bugHome').addEventListener('click', bugShow);
$('bugOpen').addEventListener('click', bugShow);
$('bugNo').addEventListener('click', () => { $('bugBox').hidden = true; });
$('bugBox').addEventListener('keydown', (e) => { if (e.key === 'Escape') $('bugNo').click(); });
$('bugGame').addEventListener('click', () => bugPick('game'));
$('bugLauncher').addEventListener('click', () => bugPick('launcher'));
$('bugSend').addEventListener('click', async () => {
  $('bugError').textContent = ''; $('bugSend').disabled = true; $('bugSend').textContent = t('bugSending');
  try {
    const n = await invoke('bug_send', { said: $('bugSaid').value, kind: bugKind });
    $('bugSaid').value = ''; $('bugForm').hidden = true; $('bugSend').hidden = true; $('bugDone').textContent = t('bugSent').replace('{n}', n); $('bugNo').focus();
  } catch (error) { $('bugError').textContent = explain(error); }
  $('bugSend').disabled = false; $('bugSend').textContent = t('bugSend');
});
bugPick('game');
