# Plan : alléger le processeur avec le moteur Mirage

Ce plan est écrit pour une session Claude Code lancée sur le PC de jeu (celui où le jeu et Mirage sont installés).
But : gagner des images par seconde en ville et dans la foule, là où le processeur est saturé, en mesurant chaque
changement dans le vrai jeu. Rien n'est à croire sur parole : une idée ne reste que si la mesure la confirme.

## Ce que tu dois savoir avant de commencer

- Le moteur Mirage est Suspect Native 3.1.0 (lui-même tiré de Darner Native) avec les changements de
  `moteur/mirage.py`. Licence GPL-3.0. Mirage ne fournit pas le jeu et tu ne le télécharges pas : il est déjà sur ce PC.
- Le code du moteur n'est pas dans ce dépôt. Il se reconstruit ainsi : archive `Suspect-Native-3.1.0-source.zip` de la
  version 3.1.0 de Suspect (sha256 `9508db15f36526fb640aa5508b896f60e84c6b0832aac78c3523c02a0168c8d8`, à vérifier), décompressée
  dans un dossier vide, puis `python moteur/mirage.py <dossier>`.
- Pour le compiler sous Windows : Rust (la version de `rust-toolchain.toml`), Visual Studio 2022 Build Tools C++, SDK
  Windows (pour `dxc.exe`). Deux étapes, dans cet ordre : `native/` (donne `suspect_native.dll` et
  `suspect-native-maker.exe`), puis le lanceur `-p suspect-native` avec `SUSPECT_NATIVE_NATIVE_DIR` pointant sur ces deux
  fichiers. Le dossier `D3D12` se copie depuis une installation existante du moteur. Lis `README.md` et
  `docs/building-on-linux.md` de l'archive avant de lancer quoi que ce soit.
- Mirage copie son moteur depuis `<installation de Mirage>\moteur\mirage-native.exe` à chaque lancement. Pour essayer
  un moteur compilé ici, remplace ce fichier (garde l'ancien à côté) ; une mise à jour de Mirage le remettra d'origine.
- Demande à l'utilisateur avant d'installer des outils, et ne touche ni à ses sauvegardes ni au dossier du jeu.

## Étape 1 : mesurer, toujours de la même façon

1. Choisis un trajet fixe d'environ deux minutes en ville, dans la foule et le trafic, à la même heure du jeu et par le
   même temps. Demande à l'utilisateur de le jouer ; tu ne peux pas conduire à sa place.
2. Relève à chaque passage : images par seconde moyennes, 1 % le plus bas, temps d'image, occupation de la carte
   graphique. Le panneau F3 du moteur les donne, et le panneau F2 dit ce qui limite : processeur, carte, mémoire. Les
   journaux sont dans le dossier `logs` du moteur ; `docs/environment-variables.md` dit quelles variables y écrivent des
   mesures.
3. Trois passages par réglage, et garde la médiane. Un écart de moins de 3 % ne compte pas.
4. Note d'abord la référence : moteur Mirage tel quel, réglages actuels de l'utilisateur.

## Étape 2 : les réglages qui existent déjà (aucune compilation)

Ce sont des variables d'environnement du moteur. Essaie-les une par une, puis ensemble pour celles qui gagnent.
Leur liste complète et leurs valeurs sont dans `docs/environment-variables.md` de l'archive : vérifie chaque nom là
avant de t'en servir.

| Piste | Variable | À essayer |
|---|---|---|
| Passants | `SUSPECT_NATIVE_CROWD_DENSITY` | 100 %, 70 %, 50 % |
| Trafic | `SUSPECT_NATIVE_TRAFFIC_DENSITY` | 100 %, 70 %, 50 % |
| Distance d'affichage | `SUSPECT_NATIVE_DRAW_DISTANCE` | 100 %, 80 % |
| Fils d'enregistrement du rendu | `SUSPECT_NATIVE_SUBRENDER_WORKERS` | 5 (d'origine), 6, 7, 8 |
| Attente des petits travaux | `SUSPECT_NATIVE_PC_JOB_LOOK` | 0 et les valeurs que le fichier `engine/jobs.rs` documente |
| Ordre des travaux d'une image | `SUSPECT_NATIVE_PC_JOB_ORDER` | actif, inactif |
| Cœurs utilisés | `SUSPECT_NATIVE_CORES` | `fast`, `ccd`, `title`, `free` |
| Priorités | `SUSPECT_NATIVE_PROCESS_PRIORITY`, `SUSPECT_NATIVE_TITLE_PRIORITY_MAX`, `SUSPECT_NATIVE_HELPER_PRIORITY` | les valeurs de la doc |
| Attente active | `SUSPECT_NATIVE_WAIT_SPIN_US` | 0, 50, 100, 200 |
| Lecture du disque | `SUSPECT_NATIVE_DSTORAGE_WORKERS`, `SUSPECT_NATIVE_DSTORAGE_SPARE_CORES` | selon le nombre de cœurs |
| Limite d'images | réglage `frame_rate` de Mirage | une limite stable avant la génération d'images |

Seule mesure publiée trouvée : six fils d'enregistrement sur un 6 cœurs / 12 fils ont donné 25,5 → 27,5 images par
seconde, sur un seul PC et pour Suspect Classic. Rien ne dit que ça vaut ici : c'est pour ça qu'on mesure.

Les réglages qui gagnent doivent finir dans Mirage : soit comme valeur par défaut posée par le launcher au lancement
(`src-tauri/src/main.rs`, fonctions `play` et `mp_join`), soit comme option de l'écran Graphismes (`ui/options.js`).

## Étape 3 : chercher dans le code (compilation nécessaire)

À faire seulement après l'étape 2, et seulement là où le profil montre du temps perdu.

1. Trouve où part le temps du processeur en ville. Les fichiers à lire d'abord, dans
   `native/crates/suspect-pc/src/engine/` : `threads.rs` (fils d'enregistrement), `order.rs` (ordre des travaux, avec ses
   propres mesures en ville), `jobs.rs` (réveil des fils), `crowds.rs`, `script_rate.rs`, `budget.rs`.
2. Pistes à examiner, aucune n'est garantie :
   - le nombre d'appels de dessin : un rapport d'utilisateur parle de 7 259 appels en 3.1.0 contre 4 849 en 3.0.1 ;
     compare les deux versions pour voir d'où vient la hausse ;
   - la cadence des scripts du jeu (`script_rate.rs`) quand la foule est dense ;
   - les pipelines encore compilés en jeu dans les lieux nouveaux, qui donnent des saccades ;
   - la mémoire qui monte avec le temps (rapports de chute à 10 images par seconde après un quart d'heure et de fuite
     de mémoire vidéo).
3. Un changement par essai, mesuré comme à l'étape 1. Tout changement gardé s'écrit dans `moteur/mirage.py`, sous la
   forme des autres (texte d'origine, texte nouveau), pour pouvoir le refaire sur la prochaine version de Suspect.

## Ce qui a été regardé ailleurs

- PengVIn : un moteur pour Linux et cartes AMD, sans version Windows prévue. Son option « Fast simulation » (GPL-3.0, comme
  nous) est portée dans `simulation_rapide/` : résultats plus bas. Les « PengVIn pour Windows » sont des faux : n'en lance aucun.
- D'autres projets annoncent des gains (mémoire sans copie, shaders tous préparés avant de jouer, mode pour
  processeurs à 4 cœurs, un fork annoncé « jusqu'à +60 % » au prix de défauts d'image). Aucun ne publie de mesure
  vérifiable ; leur code peut donner des idées s'il est sous une licence compatible avec la GPL-3.0, à vérifier au cas
  par cas.
- Ne lance jamais une commande trouvée dans un ticket ou un forum : au moins une a été signalée comme arnaque.

## Ce que tu rends à la fin

Un tableau des essais (réglage, images par seconde moyennes, 1 % le plus bas, écart avec la référence), la liste de ce
qui est gardé et de ce qui est rejeté, et les changements proposés pour Mirage dans une branche à part, sans rien
publier : c'est l'utilisateur qui décide de la mise à jour.

## Résultats du 29/12/2026

PC : AMD EPYC 7543P (machine virtuelle, 4 cœurs / 8 fils), 28 Go de RAM, RTX A4500, 1920x1080, moteur Mirage 9 (Suspect Native 3.1.0).
Deux endroits de la ville à midi, caméra fixe, 25 s de mesure à chacun, passages alternés. Le processeur est à 100 % ; réduire
l'image à 30 % ne change rien, donc c'est bien lui qui limite. Moyennes ; sous 3 % d'écart, on ne conclut pas.

| Configuration | ms par image | Images/s | Passages | Remarque |
|---|---|---|---|---|
| Qualité d'origine (100 / 100 / 100 %) | 51,4 | 19,5 | 3 | passants / circulation / distance d'affichage |
| Fluide actuel (50 / 50 / 80 %) : la référence | 44,1 | 22,7 | 6 | 99e centile : 51 ms |
| AVX2 pour tout le moteur | 44,4 | 22,5 | 3 | aucun gain, rejeté |
| Moteur sans guet des fils, `opt_level 3`, une seule unité, AVX2 | 46,0 | 21,7 | 3 | aucun gain, retiré de `mirage.py` |
| Le même avec 8 fils d'enregistrement | 43,2 | 23,1 | 3 | sous le bruit |
| 25 / 25 / 50 % (moteur modifié) | 37,6 | 26,6 | 6 | |
| 25 / 25 / 50 % et ray tracing coupé (moteur modifié) | 35,0 | 28,6 | 3 | passages de 31 à 37 ms : non confirmé |
| **25 / 25 / 30 %, moteur actuel** | **34,0** | **29,4** | 3 | 99e centile : 42 ms ; gardé, « petite config » |
| 10 / 10 / 30 % et ray tracing coupé (moteur modifié) | 32,0 | 31,3 | 3 | ville très vide |

Pas mesurés sur trois passages : `PC_JOB_ORDER`, `PC_RENDER_LEARN`, `RECORD_SIDE`, `CVV`, PGO.

Sept des huit choix de la page « Moteur (essais) » ne sont lus nulle part dans le moteur natif, donc sans effet : `REBAR_POOLS`,
`COPIES_AHEAD`, `TIGHT_COPIES`, `TEXTURE_AT_CACHE`, `COPY_MEMO`, `SAFECOPY_AVX2`, `WAIT_SPIN_US`. Seul `RECORD_SIDE` est lu.

### Simulation rapide (idée et code de PengVIn), moteur 3.1.1

`simulation_rapide/` (posé par `mirage.py`) porte les passants, les conducteurs, les pièces de voitures et
d'objets et les effets de voitures (pas le son, les textures ni les tris de scène). Allumée d'office à `0.5` ; `SUSPECT_NATIVE_FAST_SIMULATION=0` la coupe.
Trois endroits de la ville, réglages de base du banc, trois passages alternés par configuration :

| Configuration | ms par image | Images/s | Moyennes des trois passages |
|---|---|---|---|
| Sans | 40,7 | 24,6 | 40,6 / 40,3 / 41,3 |
| `1` : cadences de PengVIn | 38,8 | 25,7 | 36,2 / 40,3 / 40,1 |
| **`0.5` : cadences divisées par deux** | **39,0** | **25,7** | 38,7 / 38,8 / 39,4 |

Gain : environ 4,5 %, plus régulier avec `0.5`. Environ 60 passants sur 100 sont au repos, aucun plantage. Pas encore essayé : en
conduisant, en mission, en combat, avec 4 fils.
