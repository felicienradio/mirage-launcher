# Mirage Online

Ce que le serveur de Mirage ajoute à [VI:MP](https://github.com/VI-MP) (GPL-3.0). VI:MP reste tel quel : tout est ici.

- `mirage-ui` : toute l'interface en jeu. Chat, voix, jauges, heure, argent, étoiles, compteur, menu Mirage (F1), liste des joueurs (F3), pause (Échap), écran de mort.
- `mirage-online` : le mode de jeu. Argent, métiers, boutique, livraisons, police. Le menu n'a aucun pouvoir : il envoie les commandes, et le serveur vérifie tout.
- `mirage-chargement` : l'écran de chargement. Ses scripts viennent de `vimp-loadscreen` (VI:MP, GPL-3.0), sa page est celle de Mirage.

À la manette : Start ouvre la pause, Vue (Select) gardé un instant ouvre le menu Mirage ; croix pour choisir, A valider, B revenir, LB et RB changer d’onglet. Le chat reste au clavier.

## L'installer sur un serveur

Copier les trois dossiers dans `resources`, puis dans `server.cfg` :

```cfg
# Remplacés par Mirage : ne plus lancer vimp-loadscreen, chat, voice, playerlist
ensure mirage-chargement
ensure mirage-ui
ensure mirage-online

setr vimp_ui_chat off
setr vimp_ui_players off
setr vimp_ui_notices off
setr vimp_ui_badge off
```

`mirage-ui` va avant `mirage-online`. Les noms au-dessus des joueurs et les points de la carte restent ceux de VI:MP.

## Regarder et vérifier sans le jeu

- `apercu.html#boutique` dans un navigateur montre un écran (la liste est dans le fichier).
- `essais/faux-serveur.lua`, lancé depuis ce dossier avec le Lua de VI:MP (`third_party/cfxlua`), joue un serveur et deux joueurs avec le vrai code.
