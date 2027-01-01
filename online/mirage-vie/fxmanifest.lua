fx_version 'cerulean'
game 'gta6'

description 'Mirage Vie : animations, essence et animaux de compagnie'
dependency 'mirage-online'

shared_scripts { 'donnees.lua', 'stations.lua' }
server_scripts { 'animations_serveur.lua', 'essence_serveur.lua', 'animaux_serveur.lua' }
client_scripts { 'animations_client.lua', 'essence_client.lua', 'animaux_client.lua' }
