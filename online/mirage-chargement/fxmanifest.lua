fx_version 'cerulean'
game 'common'
lua54 'yes'

name 'mirage-chargement'
description 'L’écran de chargement de Mirage Online'
version '1.1.0'

-- client.lua et server.lua viennent de vimp-loadscreen (VI:MP, GPL-3.0) ; la page est celle de Mirage.
shared_script 'config.lua'
client_script 'client.lua'
server_script 'server.lua'

loadscreen 'html/index.html'
loadscreen_manual_shutdown 'yes'
files {
    'html/index.html',
    'html/style.css',
    'html/media.js',
    'html/langues.js',
    'html/chargement.js',
    'html/musiques/*.mp3',
    'html/fonts/*.ttf',
}
