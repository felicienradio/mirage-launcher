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
client_script 'client.lua'

ui_page 'html/index.html'
files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/fonts/*.ttf',
}
