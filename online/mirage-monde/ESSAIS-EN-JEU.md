# À regarder en jeu

D'abord : appliquer `BRANCHEMENTS.md`. Les z viennent de relevés seulement là où c'est écrit ; ailleurs ils sont inconnus (« z ? ») : se poser au sol.

| # | Geste | Lieu (x, y, z) | Ce qu'on doit voir |
|---|---|---|---|
| 1 | Téléphone, appli « Mon pays », choisir un pays | partout | quatre pays, puis l'accueil avec la température |
| 2 | Traverser la frontière à pied, puis rester au bord | -2436, -2725, z ? | une seule « Bienvenue en République de Vice », rien ne clignote |
| 3 | Entrer en Vice sans visa, loin d'un poste | -1831, -2147, z ? | avertissement, puis une étoile après 45 s |
| 4 | Même chose par la route, au poste | -3000, 700, z ? | question « Payer / Refuser ». **Vérifier que chaque poste est bien sur une route** (liste `POSTES` de `pays.lua`) |
| 5 | Arriver en bateau à une marina étrangère | -5152, -3397, z ? | 4 minutes de sursis, contrôle au port |
| 6 | Policier en service qui passe la frontière | -2168, -2926, z ? | fin de service, tenue rendue |
| 7 | Regarder l'horloge du jeu et la montre | partout | même heure qu'en France, une minute par minute |
| 8 | Changer de pays, attendre 30 s | -2436, -2725, z ? | le ciel change en fondu, sans retour en arrière une minute après |
| 9 | Deux joueurs, un par pays | partout | chacun a son temps |
| 10 | Se promener en Vice puis en Kalaga | -673, -391 puis -5533, 6902, z ? | moins de monde et plus nerveux en Kalaga |
| 11 | Acheter un billet, embarquer, attendre | -1725, -504, 3.7 (relevé) | carte d'embarquement, écran de vol, arrivée |
| 12 | Arriver dans chaque aéroport | Mariana -5904, -2464 ; Gellhorn -7335, 3252 ; Kalaga -3607, 7823, z ? | posé sur le sol, ni sous la carte ni sur un toit |
| 13 | Admin : nommer un roi, qui change une loi | partout | avis aux citoyens, nouvelle loi dans l'appli |
| 14 | Coup d'État, à quatre | -6240, 3064, z ? | jauge dans l'appli, étoiles si c'est manqué |

Pour aller vite, baisser dans `pays.lua` : `MONDE.residence`, `MONDE.candidatures`, `MONDE.vote`, `MONDE.coup.mandat`, `VOLS.toutes`. Les remettre ensuite.
