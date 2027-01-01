fx_version 'cerulean'
game 'common'
lua54 'yes'

name 'mirage-langue'
description 'Les langues de Mirage en jeu : chaque page de Mirage charge langue.js, qui traduit ce qu’elle affiche'
version '1.0.0'

-- Un dictionnaire par langue, le français pour clé (voir ../LISEZMOI.md, « Les langues »).
-- La page est vide : VI:MP ne donne aux autres pages que les fichiers d’une ressource qui en a une.
ui_page 'html/index.html'
files { 'html/index.html', 'html/langue.js', 'html/langues/*.js' }
