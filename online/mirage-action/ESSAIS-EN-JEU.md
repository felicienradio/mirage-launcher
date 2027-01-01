# À regarder en jeu

Rien de cette ressource n'a encore tourné dans le jeu. (2) : il faut deux joueurs. (A) : il faut être admin.
Le relevé des lieux n'a pas de hauteur : « z ? » veut dire inconnu, se poser au sol.

## Dealers (appli La rue)
Le dealer change de coin toutes les 45 minutes : l'appli dit où il est, « GPS » y mène.
| # | Geste | Lieu (x, y, z) | Ce qu'on doit voir |
|---|---|---|---|
| 1 | Ouvrir La rue, toucher Les Passeurs | -2470, -5979, z ? ou -2483, -3407, z ? ou -4989, -3596, z ? | trajet sur la carte ; une personne debout **dehors**, pas dans un mur ni sur la route |
| 2 | Acheter 1, puis 5 | là | argent en moins, « Sur toi : 6 sur 20 » |
| 3 | (2) L'autre joueur regarde le dealer | là | il est au même endroit chez les deux |
| 4 | (A) Se mettre au bon endroit, « Placer ce dealer ici » | là, un essai par coin | il y revient exactement ; il faut alors être à moins de 8 m |
| 5 | Vendre à une autre bande : Les Flamants | -672, 1177, z ? ou -200, -112, z ? ou -978, 1373, z ? | 67 $ la dose |
| 6 | La rue > un produit > passant ; recommencer 40 m plus loin après 1 min | partout, à pied | vendu ou refusé, parfois une étoile |
| 7 | (2) Un policier en service à 100 m pendant un achat, puis « Fouiller la personne » à 2 m d'une personne recherchée | près d'un dealer | alerte chez le policier ; produits saisis |

Les autres coins : Les Rouilles (-6394, 4090), (-6843, 15), (-3215, 4257) ; Les Corbeaux (-3652, 7213), (-1103, 6481), (-3611, 8027), z ? partout.

## Alertes
| # | Geste | Lieu | Ce qu'on doit voir |
|---|---|---|---|
| 8 | (A) Alertes > Tempête, attendre 2 min | partout | notification, ciel couvert, puis tempête, vent, éclairs ; à la fin le temps d'avant revient |
| 9 | « Abri le plus proche », y aller | -2124, -5360, z ? | « Tu es à l'abri ici » ; plus aucun dégât |
| 10 | (A) Alertes > Tornade | terrain plat et vide | une colonne de vapeur en spirale qui avance vers un joueur. **Le plus incertain** : taille, hauteur, fluidité |
| 11 | Rester devant à pied, puis en voiture | là | poussé autour du centre, un peu de vie en moins, jamais mort. Régler `force` dans `evenements_client.lua` si c'est trop fort ou nul |
| 12 | (A) Alertes > Séisme | partout | l'écran tremble 5 s, plusieurs fois. S'il ne tremble pas : le nom `SMALL_EXPLOSION_SHAKE` n'existe pas dans GTA VI |
| 13 | (2) Un joueur dans chaque pays | -2436, -2725, z ? (frontière) | seul le pays touché a l'alerte et le ciel |

## Mer lumineuse
| # | Geste | Lieu | Ce qu'on doit voir |
|---|---|---|---|
| 14 | (A) Alertes > Allumer la mer, la nuit (21 h à 6 h à l'horloge du jeu) | bord de l'eau à Key Lento Marina, -2582, -5782, z ? | lueurs bleues dans l'eau, aucune sur la terre ; jeu toujours fluide |
| 15 | Nager, puis passer en bateau | là | une traînée plus claire derrière soi |

## Missions
| # | Geste | Lieu | Ce qu'on doit voir |
|---|---|---|---|
| 16 | (A) Missions > Écrire des missions : nom, récompense 100, Créer | partout | page de la mission |
| 17 | (A) Aller à chaque endroit et toucher : Aller ici ; Poser le colis ici ; 100 m plus loin Livrer ici ; Combattre ici (2) ; Tenir ici (20) ; puis Ouvrir aux joueurs | endroits plats, dehors | cinq étapes dans la liste, avec le bon z pris sur soi |
| 18 | La faire seul | là | panneau, trajet, flèche violette au-dessus du but, sac au sol, ennemis qui attaquent à mains nues |
| 19 | (2) La faire à deux | là | un ennemi mis au sol chez l'un disparaît chez l'autre ; récompense partagée |
| 20 | Quitter en route | là | Banque de la ville : l'argent est revenu |
