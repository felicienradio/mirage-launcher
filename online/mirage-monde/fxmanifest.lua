fx_version 'cerulean'
game 'gta6'
lua54 'yes'

name 'mirage-monde'
description 'Mirage : quatre pays sur un seul serveur. Frontières, papiers, métiers par pays, pouvoir, météo, avions'
version '1.0.0'

dependency 'mirage-online'
shared_scripts { 'pays.lua', 'frontieres.lua' }
server_scripts { 'serveur.lua', 'papiers.lua', 'metiers.lua', 'pouvoir.lua', 'temps.lua', 'aeroport.lua', 'appli.lua' }
client_scripts { 'client.lua', 'temps_client.lua', 'aeroport_client.lua' }
ui_page 'html/index.html'
files { 'html/index.html', 'frontieres.json' }
