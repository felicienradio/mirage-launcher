-- Essai hors jeu de mirage-liste : le vrai code, un faux pont et deux faux joueurs.
local temps, kvp, rien = 1000, {}, function() end
local joueurs = { [1] = { nom = 'Camille', cle = 'l1', x = 9000, y = 9000 }, [2] = { nom = 'Nour', cle = 'l2', x = 9000, y = 9000 } }
local n = 0
local function voir(quoi, v) n = n + 1 if not v then error('ECHEC : ' .. quoi, 2) end print('ok   ' .. quoi) end
local pages, notifs, dits, recu, appli = {}, {}, {}, {}, nil
local pont = {
    cle = function(id) return joueurs[id] and joueurs[id].cle end, ou = function(id) local j = joueurs[id] return j and j.x and { x = j.x, y = j.y, z = 3 } or nil end,
    dire = function(id, t) dits[id] = t end, appli = function(a) appli = a end, montrer = function(id, _, p) pages[id] = p end,
    prevenir = function(id, _, t, d) notifs[id] = { t, d, n = (notifs[id] and notifs[id].n or 0) + 1 } end,
}
local exporte = { ['mirage-online'] = setmetatable({}, { __index = function(_, k) return function(_, ...) return assert(pont[k], k)(...) end end }) }
local function monde()
    local e = setmetatable({ evts = {}, fils = {} }, { __index = function(_, k) local v = _G[k] if v == nil and type(k) == 'string' and k:match('^%u%l+%u') then return rien end return v end })
    e._G, e.exports, e.source = e, exporte, 0
    e.AddEventHandler = function(q, f) e.evts[q] = e.evts[q] or {} table.insert(e.evts[q], f) end
    e.RegisterNetEvent = function(q, f) if f then e.AddEventHandler(q, f) end end
    e.CreateThread = function(f) e.fils[#e.fils + 1] = coroutine.create(f) end
    e.Wait = function() coroutine.yield() end
    e.GetResourceKvpString = function(k) return kvp[k] end
    e.SetResourceKvp = function(k, v) kvp[k] = v end
    e.GetPlayers = function() local t = {} for i in pairs(joueurs) do t[#t + 1] = tostring(i) end return t end
    e.GetPlayerIdentifierByType = function(i) return joueurs[i].cle end
    e.GetPlayerPed = function(i) return i end
    e.GetHashKey = function(s) local h = 0 for i = 1, #s do h = (h * 31 + s:byte(i)) & 0xFFFFFFFF end return h end
    e.GetSelectedPedWeapon = function(i) return joueurs[i].arme or 0 end
    e.GetVehiclePedIsIn = function(i) return joueurs[i].auto and 50 or 0 end
    e.GetEntityModel = function() return joueurs[1].auto end
    e.TriggerClientEvent = function(q, id, ...) recu[id] = { q, ... } end
    e.GetCurrentResourceName = function() return 'mirage-liste' end
    return e
end
local function lancer(e, q, src, ...) e.source = src for _, f in ipairs(e.evts[q] or {}) do f(...) end end
local function charger(e, f) assert(loadfile('mirage-liste/' .. f, 't', e))() end
local S, brut
local function demarrer() S = monde() charger(S, 'lieux.lua') brut = S.LIEUX charger(S, 'objets.lua') charger(S, 'server.lua') end
local function tours(e, k) for _ = 1, k do temps = temps + 1500 for i = #e.fils, 1, -1 do local ok, err = coroutine.resume(e.fils[i]) if not ok then error(err) end end end end
local function clic(id, action, valeur, champs) lancer(S, 'mirage:app:action', 0, id, 'liste', action, valeur, champs or {}) end
demarrer()
local lieux = {}
for l in brut:gmatch('[^\n]+') do local g, i, x, y, nom, z = l:match('^(%l+)|(%d+)|(%-?%d+)|(%-?%d+)|([^|]+)|(.*)$') assert(g, 'ligne illisible : ' .. l) lieux[#lieux + 1] = { g = g, id = i, x = tonumber(x), y = tonumber(y), nom = nom, z = z } end
voir('le fichier des lieux se lit en entier', #lieux > 700)
voir('l’appli est inscrite', appli and appli.cle == 'liste')
clic(1, 'ouvrir')
local cat, total, credit = 0, 0, false
for _, b in ipairs(pages[1].blocs) do if b.action == 'genre' then cat = cat + 1 total = total + tonumber(b.fin:match('/(%d+)')) end if b.texte and b.texte:find('https://map.gtadb.org', 1, true) then credit = true end end
voir('20 catégories, aucune vide, tout est rangé', cat == 20 and total == #lieux + #S.ARSENAL + #S.VOITURES)
for _, b in ipairs(pages[1].blocs) do if b.action == 'genre' then assert(not b.fin:find('/0$'), b.titre) end end
voir('le crédit est à l’écran', credit)

local a for _, l in ipairs(lieux) do if l.g == 'arme' then a = l break end end
joueurs[1].x, joueurs[1].y = a.x + 500, a.y
clic(1, 'proches') voir('les 10 plus proches, dans l’ordre', #pages[1].blocs == 10)
clic(1, 'genre', 'arme:1') voir('une catégorie, page par page', pages[1].titre == 'Armureries' and #pages[1].blocs <= 13)
clic(1, 'genre', 'arme:999') clic(1, 'genre', 'x') clic(1, 'genre', 5) clic(1, 'genre', nil) voir('page inventée : sans erreur', pages[1])
clic(1, 'aller', a.id) voir('GPS en une touche', recu[1] and recu[1][1] == 'liste:gps' and recu[1][2] == a.x and recu[1][4] == a.nom)
clic(1, 'chercher', nil, { mots = 'ÉTOILE inconnue xyz' }) voir('recherche sans résultat', pages[1].blocs[1].t == 'vide')
clic(1, 'chercher', nil, { mots = 'vice BEACH police' }) voir('recherche par nom et quartier', pages[1].blocs[1].action == 'aller')
clic(1, 'chercher', nil, { mots = 'arretee %d+ [' }) clic(1, 'chercher', nil, { mots = '%' }) clic(1, 'chercher', nil, { mots = 12 }) voir('recherche piégée : sans erreur', pages[1])
clic(1, 'chercher', nil, { mots = 'arrêt' }) voir('les accents ne gênent pas', pages[1].blocs[1].valeur == 'a_cran')

-- ---------------------------------------------------------------- la coche automatique
tours(S, 3) voir('à 500 m : rien', not kvp['liste:l1'])
joueurs[1].x = a.x + 9000 tours(S, 2) joueurs[1].x = a.x + 10 tours(S, 1) voir('arrivé d’un saut : rien tout de suite', not kvp['liste:l1'])
tours(S, 1) voir('resté sur place : coché, vu par le serveur', (kvp['liste:l1'] or ''):find(a.id .. '!', 1, true) and notifs[1][1]:find(a.nom, 1, true))
local fois = notifs[1].n tours(S, 5) voir('une seule notification', notifs[1].n == fois)
voir('l’autre joueur n’a rien', not kvp['liste:l2'])
joueurs[1].arme = S.GetHashKey('weaponspec_melee_bat_metal') tours(S, 1) voir('une arme en main se coche', kvp['liste:l1']:find('a_batte!', 1, true))
joueurs[1].auto = 0x090032E09079F6FE tours(S, 1) voir('une voiture conduite se coche', kvp['liste:l1']:find('v_bison!', 1, true)) joueurs[1].auto = nil

-- ---------------------------------------------------------------- à la main, les pièges, le redémarrage
local h for _, l in ipairs(lieux) do if l.g == 'hotel' then h = l break end end
clic(2, 'cocher', h.id) voir('coché à la main, sans « vu »', kvp['liste:l2'] == h.id)
clic(2, 'cocher', 'zzz') clic(2, 'cocher', 7) clic(2, 'cocher', '1! 2 3') clic(2, 'cocher', nil) clic(2, 'nimporte', h.id) voir('identifiants inventés : ignorés', kvp['liste:l2'] == h.id)
lancer(S, 'mirage:app:action', 0, 2, 'maisons', 'decocher', h.id, {}) voir('le clic d’une autre appli : ignoré', kvp['liste:l2'] == h.id)
local garde = kvp['liste:l1'] demarrer() clic(1, 'genre', 'arme:1') voir('après un redémarrage : tout est gardé', pages[1].blocs[1].titre:match('^1 sur') and kvp['liste:l1'] == garde)
local der = pages[1].blocs[#pages[1].blocs] clic(1, 'aller', a.id) clic(1, 'retour') voir('retour revient à la catégorie', pages[1].titre == 'Armureries' and der)
clic(2, 'decocher', h.id) voir('décocher', kvp['liste:l2'] == '')
joueurs[2].x = nil clic(2, 'proches') clic(2, 'ouvrir') tours(S, 2) voir('position inconnue : sans erreur', pages[2])
joueurs[2].cle = nil pages[2] = nil clic(2, 'ouvrir') voir('sans personnage : rien', not pages[2])
joueurs[1].cle = 'l1#2' lancer(S, 'mirage:perso', 0, 1) clic(1, 'ouvrir') voir('un autre personnage repart de zéro', pages[1].blocs[1].titre:match('^0 '))
joueurs[1].cle = 'l1' lancer(S, 'mirage-perso:efface', 0, 1, 1) voir('personnage effacé : sa liste aussi', kvp['liste:l1'] == '')

-- ---------------------------------------------------------------- le côté joueur
local C, gps = monde(), 'rien'
C.PlayerPedId = function() return 1 end
C.GetEntityCoords = function() return { x = joueurs[1].x, y = joueurs[1].y, z = 3 } end
C.TriggerEvent = function(q, p) gps = p lancer(C, q, 0, p) end
charger(C, 'client.lua') tours(C, 1)
lancer(C, 'liste:gps', 0, a.x + 0.0, a.y + 900.0, 'Là') voir('client : trajet posé', gps.nom == 'Là')
tours(C, 2) voir('client : il reste en route', gps) joueurs[1].x, joueurs[1].y = a.x, a.y + 895 tours(C, 1) voir('client : effacé à l’arrivée', gps == nil)
print(('ok   %d vérifications'):format(n))
