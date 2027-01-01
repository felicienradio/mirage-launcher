fx_version 'cerulean'
game 'common'
lua54 'yes'

name 'mirage-ui'
description 'L’interface de Mirage en jeu : chat, voix, jauges, compteur, menu Mirage, joueurs, pause'
version '1.0.0'

-- Elle prend la place du chat et de la voix fournis avec VI:MP (voir ../LISEZMOI.md).
provide 'chat'
provide 'voice'

server_script 'server.lua'
client_scripts { 'armes.lua', 'client.lua' }

ui_page 'html/index.html'
files {
    'html/index.html',
    'html/style.css',
    'html/app.js', 'html/carte.js', 'html/carte.css',
    'html/fond.js', 'html/fond/*.js', 'html/fond/*.png', -- le fond de carte (voir html/fond.js)
    'html/fond/0/*.webp', 'html/fond/1/*.webp', 'html/fond/2/*.webp', 'html/fond/3/*.webp',
    'html/rues.js', 'html/plan.js', 'html/mini.js', 'html/sons.js', 'html/telephone.js', 'html/telephone.css',
    'html/fonts/*.ttf',
}
