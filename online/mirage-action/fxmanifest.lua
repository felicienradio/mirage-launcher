fx_version 'cerulean'
game 'gta6'
lua54 'yes'

description 'Mirage Action : dealers, tempêtes et séismes, mer lumineuse, missions des admins'
dependency 'mirage-online'

shared_script 'donnees.lua'
server_scripts { 'serveur.lua', 'dealers.lua', 'evenements.lua', 'mer.lua', 'missions.lua' }
client_scripts { 'client.lua', 'dealers_client.lua', 'evenements_client.lua', 'mer_client.lua', 'missions_client.lua' }
