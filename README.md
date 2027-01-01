<p align="center"><img src="logo.png" width="160" alt="Logo de Mirage : un M argenté traversé par une fente"></p>

# Mirage Launcher

Mirage est un launcher pour lancer **ta propre copie** du jeu avec le moteur Suspect Native, et jouer en multijoueur.

> **Mirage ne fournit pas le jeu.** Il ne contient, ne télécharge et ne partage aucun fichier du jeu. Il faut déjà avoir le jeu : Mirage est seulement un logiciel qui le lance.

Site : <https://felicienradio.github.io/mirage-launcher/>

## Où en est le projet

Mirage est en version bêta. Ce qui marche aujourd’hui :

- **Solo** : Mirage installe son moteur, le garde à jour, prépare le jeu et le lance. S'il trouve une installation de Suspect sur le PC, il reprend son dossier (jeu déjà préparé, sauvegardes, réglages).
- **Graphismes** et **Touches** : les réglages du moteur (`settings.ini`, `controls.ini`), avec des préréglages AZERTY et QWERTY.
- **Sauvegardes** : plusieurs parties séparées, à nommer, copier ou supprimer.
- **Multijoueur** (sur invitation : la whitelist du panel dit quels comptes Discord peuvent entrer) : Mirage télécharge le client [VI:MP](https://github.com/VI-MP/VI-MP) depuis sa page de versions, le vérifie, et lui fait lancer le jeu vers un serveur.
- **Rendu réaliste** : [KZIOX Real](https://libertycity.net/files/file252065.html), de Kziox. Mirage ne le contient pas : il ouvre la page de l’auteur, puis installe le fichier que tu y as téléchargé, avec [VISE](https://github.com/letilav0/VISE) (MIT).
- **Mises à jour automatiques** : à chaque ouverture, Mirage regarde la dernière version publiée ici, télécharge son installateur, contrôle sa taille et son empreinte SHA-256, l'installe et se rouvre. Le moteur Mirage est dans l'installateur : il suit.

| Écran | Maquette | Capture |
| --- | --- | --- |
| Accueil | [accueil.html](maquettes/accueil.html) | [image](captures/accueil.png) |
| Accueil, jeu lancé | [accueil-jeu-lance.html](maquettes/accueil-jeu-lance.html) | [image](captures/accueil-jeu-lance.png) |
| Sauvegardes | [sauvegardes.html](maquettes/sauvegardes.html) | [image](captures/sauvegardes.png) |
| Réglages graphiques | [graphismes.html](maquettes/graphismes.html) | [image](captures/graphismes.png) |
| Touches | [touches.html](maquettes/touches.html) | [image](captures/touches.png) |
| Multijoueur | [multijoueur.html](maquettes/multijoueur.html) | [image](captures/multijoueur.png) |
| Interface en jeu | [interface-en-jeu.html](maquettes/interface-en-jeu.html) | [image](captures/interface-en-jeu.png) |
| Intro d'ouverture | [intro.html](maquettes/intro.html) | [image](captures/intro.png) |

Les fichiers de `maquettes/` s'ouvrent dans un navigateur par un double-clic. Ce sont des versions figées : les boutons ne réagissent pas. Les versions interactives sont dans `maquettes/sources/` (format du canevas de maquettes).

![Accueil de Mirage](captures/accueil.png)

## Ce qui est prévu

- Un seul moteur : le **moteur Mirage**, livré et mis à jour avec le launcher.
- Tous les réglages du moteur, rangés à notre façon.
- Des préréglages de touches (AZERTY, QWERTY, QWERTZ, manette), avec la possibilité d'effacer une touche et l'alerte en cas de doublon.
- L'interface du multijoueur en jeu, au style de Mirage.
- Au clic sur Jouer, le M se fend en deux, puis Mirage se range dans la zone de notification pendant le jeu.
- Statut Discord « Joue à GTA VI depuis Mirage ».
- Interface en 12 langues.

## Le moteur Mirage

Mirage lance le jeu avec le moteur Mirage : Suspect Native (GPL-3.0-or-later) avec quelques changements, décrits dans [moteur/LISEZMOI.md](moteur/LISEZMOI.md). C'est le seul moteur du launcher.

## Journaux

Mirage note ce qu'il fait (ouverture, moteur, lancement du jeu, erreurs) dans `%LOCALAPPDATA%\\Mirage\\mirage.log` et l'envoie au panel du projet pour trouver les pannes. Il n'y a ni nom ni dossier du joueur dedans, seulement un identifiant au hasard de l'installation. L'envoi se coupe dans Réglages. Mirage dit aussi, une fois par minute, s’il est ouvert ou en jeu (identifiant au hasard, version, langue, et compte Discord si on est connecté), pour compter les joueurs. Le même bouton coupe les deux.

## Compiler

Depuis Linux, pour Windows, avec Rust et `cargo-xwin` :

```sh
sh installer/build.sh
```

Le script compile le launcher puis son installateur (`dist/Mirage-Launcher-Setup-<version>.exe`, avec `nsis`).

## Crédits et licence

Mirage s'appuie sur [Suspect](https://github.com/DKSus17/Suspect) (GPL-3.0) et sur [VI:MP](https://github.com/VI-MP/VI-MP) (GPL-3.0). Le code de Mirage est publié sous licence GPL-3.0-or-later : voir [LICENSE](LICENSE). La police de l’interface est [Inter](https://github.com/rsms/inter) (SIL Open Font License 1.1, [texte](ui/fonts/Inter-LICENSE.txt)).
