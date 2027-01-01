fx_version 'cerulean'
game 'gta6'
lua54 'yes'
name 'mirage-liste'
description 'Mirage Online : la liste des lieux, des armes et des voitures à trouver'
version '1.0.0'

dependency 'mirage-online'
server_scripts { 'lieux.lua', 'objets.lua', 'server.lua' }
client_script 'client.lua'
