# À regarder en jeu

Rien de cette ressource n'a encore tourné dans le jeu. Les lignes marquées (2) demandent deux joueurs.
Le relevé des lieux n'a pas de hauteur : **z est inconnu partout**, à prendre au sol.
Démarrer `mirage-chevaux` après `mirage-online` (et `mirage-monde` si elle est là).

## 1. D'abord trouver le cheval (admin)
Le nom du modèle n'est dans aucune de nos listes. Sans lui, le ranch ne vend rien et ne prend rien.
1. Aller là où il peut y avoir un vrai cheval : ferme de Scrumpy, mini-zoo (-5800, 5291, z ?) ; Broken Oak Ranch
   (-1761, 5858, z ?) ; Martha's Barn (-4009, 8297, z ?) ; Ambrosia Rodeo (-3156, 4368, z ?).
2. S'approcher à moins de 5 m, sans autre animal plus près. Téléphone > Chevaux > Réglages (admin) >
   Prendre l'animal le plus proche. « Le jeu l'a fabriqué : c'est gardé » : c'est bon.
   Un chien ou une vache serait pris aussi : regarder ce qui apparaît 1,5 seconde à côté de soi.
3. Si on connaît le nom, l'écrire dans « Nom du modèle » > Essayer et garder.
4. Noter le modèle affiché, pour le mettre en haut de `donnees.lua`.
S'il n'y a aucun cheval dans le jeu, la ressource reste fermée, sans autre effet.

## 2. Acheter et appeler
1. À Broken Oak Ranch (-1761, 5858, z ?), Chevaux > Les ranchs > Cheval de balade, un nom, Acheter : 2 500 $ en moins.
   Voir si 60 m autour du point suffisent, et si le point tombe bien au ranch.
2. Appeler (ou touche J) : il vient d'environ 30 m et s'arrête à côté. Essayer aussi en pente et près d'un mur.
3. Suis-moi, marcher puis courir ; Attends ; Rentre à l'écurie.

## 3. Monter
1. À côté de lui, J : le personnage est sur son dos. Sa place se règle avec `ASSIS` dans `donnees.lua` (x, y, z en mètres).
2. La pose : sans animation connue, il est « assis par terre » sur le cheval. Si on trouve un clip de cavalier :
   Réglages (admin) > Dictionnaire et Clip > Garder la pose ; il change tout de suite.
3. Avancer (Z ou W), tourner (Q ou A, D), Maj pour galoper, S pour s'arrêter ; à la manette, stick gauche et A.
   Le personnage ne doit pas marcher, sauter ni frapper pendant ce temps.
4. **« Ton cheval s'est arrêté » en jouant normalement** : ses vitesses sont trop basses. Monter `galop` ou `TOLERANCE`.
5. Galoper 90 s : essoufflé, il repasse au trot ; il regalope après un repos.
6. Pentes raides, eau, clôtures, routes : noter où il se bloque.
7. Descendre avec J : debout à gauche du cheval, pas dans le sol.
8. (2) L'autre joueur voit le cheval courir avec le cavalier dessus, sans que les deux se séparent ni tremblent.
9. (2) L'autre joueur appuie sur J à côté du cheval : « Ce cheval n'est pas à toi ».
10. (2) Il s'éloigne de 200 m puis revient : le cheval est de nouveau là, avec son cavalier.

## 4. Limites
1. Passer la frontière sud à cheval, par exemple vers (-1761, 5600, z ?) : descendu, et le cheval rentre.
2. Mourir, être menotté ou tomber de haut en selle : il descend, sans rester accroché.
3. Redémarrer la ressource en selle : ni cheval oublié, ni personnage accroché. Les chevaux achetés sont gardés.
4. Vendre au ranch : la moitié du prix, si la caisse des ranchs a de quoi.
