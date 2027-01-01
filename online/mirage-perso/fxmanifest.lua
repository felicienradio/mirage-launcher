fx_version 'cerulean'
game 'common'
lua54 'yes'

name 'mirage-perso'
description 'Le personnage de chaque joueur : trois emplacements, choix, création, tenue de travail'
version '1.0.0'

-- Elle prend la place de vimp-appearance, dont viennent les listes et la façon de garder un visage (voir LICENSE-Kerosene.txt).
shared_scripts { 'modeles.lua', 'habits.lua', 'regles.lua' }
client_script 'client.lua'
server_scripts { 'lieux.lua', 'server.lua' }

ui_page 'html/index.html'
files { 'html/index.html', 'html/style.css', 'html/app.js', 'html/carte.js', 'html/carte.css', 'html/fonts/*.ttf', 'LICENSE-Kerosene.txt' }
