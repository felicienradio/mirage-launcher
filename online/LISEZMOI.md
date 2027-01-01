# Mirage Online

Ce que le serveur de Mirage ajoute à [VI:MP](https://github.com/VI-MP) (GPL-3.0). VI:MP reste tel quel : tout est ici.

- `mirage-ui` : toute l'interface en jeu. Chat, voix, jauges, heure, argent, étoiles, compteur, menu Mirage (F1), liste des joueurs (F3), pause (Échap), écran de mort.
- `mirage-online` : le mode de jeu. Argent, métiers, boutique, livraisons, police. Le menu n'a aucun pouvoir : il envoie les commandes, et le serveur vérifie tout.
- `mirage-perso` : les personnages, leur aspect et leur carte d'identité.
- `mirage-monde` : quatre pays, papiers, métiers par pays, élections, météo, avions.
- `mirage-vie` : animations, essence, animaux de compagnie.
- `mirage-maisons` : 34 maisons. `mirage-liste` : lieux, armes et voitures à trouver.
- `mirage-chevaux` : écuries, achat et monte des chevaux.
- `mirage-action` : dealers, tempêtes, tornades, séismes, mer lumineuse, missions écrites par les admins.
- `mirage-chargement` : l'écran de chargement. Ses scripts viennent de `vimp-loadscreen` (VI:MP, GPL-3.0), sa page est celle de Mirage.

À la manette : Start ouvre la pause, Vue (Select) gardé un instant ouvre le menu Mirage ; croix pour choisir, A valider, B revenir, LB et RB changer d’onglet. Le chat reste au clavier.

## La whitelist

Le panel garde la liste des comptes Discord permis. Le launcher y prend un laissez-passer, que le jeu montre au serveur (le « Discord pass » de VI:MP) ; le serveur demande au panel à qui il est, et `mirage-entree` refuse tout joueur sans réponse. Le serveur doit être lancé avec `VIMP_GAME_LINK_REDEEM=http://<panel>/v1/internal/mp-redeem`. Un compte retiré de la liste sort du serveur en moins d'une minute. Sans panel joignable, personne n'entre.

## L'installer sur un serveur

Copier les dossiers `mirage-*` dans `resources`, puis dans `server.cfg` :

```cfg
# Remplacés par Mirage : ne plus lancer vimp-loadscreen, chat, voice, playerlist
# La whitelist d'abord : rien ne laisse entrer avant elle
set mirage_whitelist "http://<panel>/v1/internal/mp-whitelist"
ensure mirage-entree
ensure mirage-chargement
ensure mirage-langue
ensure mirage-ui
ensure mirage-online
ensure mirage-perso
ensure mirage-monde
ensure mirage-vie
ensure mirage-maisons
ensure mirage-liste
ensure mirage-chevaux
ensure mirage-action

# Les pays : heure réelle, et c'est mirage-monde qui choisit la météo
set vimp_time real
set vimp_time_utc_offset 1
set vimp_weather none
# 0 par défaut : rues vides
# set vimp_npc_dense …
# set vimp_traffic_dense …

setr vimp_ui_chat off
setr vimp_ui_players off
setr vimp_ui_notices off
setr vimp_ui_badge off
setr vimp_game_hud off
# La touche M ouvre notre carte, pas celle du jeu
set vimp_big_map_key none
```

`mirage-ui` va avant `mirage-online`. Les noms au-dessus des joueurs et les points de la carte restent ceux de VI:MP.

Le fond de la carte (`mirage-ui/html/fond/`) est relevé sur la carte du jeu et n’est pas dans ce dépôt : à copier à part sur le serveur. Sans lui, la carte dessine ses propres rues et le trajet est un trait droit.

## Regarder et vérifier sans le jeu

- `apercu.html#boutique` dans un navigateur montre un écran (la liste est dans le fichier).
- `essais/faux-serveur.lua`, lancé depuis ce dossier avec le Lua de VI:MP (`third_party/cfxlua`), joue un serveur et deux joueurs avec le vrai code.

## Les langues

L'online s'affiche dans la langue du launcher : français, anglais, allemand, espagnol, italien, polonais, portugais du Brésil, russe, turc, tchèque, chinois simplifié et traditionnel.

- Le code et les serveurs parlent français. `mirage-langue/html/langue.js` traduit au moment d'afficher ; un texte sans traduction reste en français.
- `mirage-langue/html/langues/<code>.js` : le français est la clé, `{}` est ce qui change. `{1}`, `{2}` servent quand la langue change l'ordre.
- Ce qu'un joueur écrit n'est jamais traduit (`INTACT` dans `langue.js`), ni les commandes comme `/service police`.
- La langue vient de `GetPlayerLanguage()`, que le launcher donne à VI:MP. Une langue inconnue donne l'anglais.
- `ensure mirage-langue` va avant les autres `mirage-*` dans `server.cfg`. À la première venue elle peut arriver après les pages : elles la redemandent.
- L'écran de chargement se montre avant les ressources : ses textes sont dans `mirage-chargement/html/langues.js`.
- Un mot français pour deux sens se traduit mal : écrire deux phrases différentes (« Reprendre » une clé, « Reprendre la partie »).
- `deno run -A essais/langue.js` vérifie le moteur et les dictionnaires.
