-- Essai hors du jeu de toutes les ressources ENSEMBLE, côté serveur : le vrai mirage-online et ses vrais exports, pas un faux pont.
-- Le faux jeu et les deux joueurs viennent du début de faux-serveur.lua. Chaque ressource garde sa propre mémoire (KVP).
local debut = assert(io.open('essais/faux-serveur.lua')):read('a')
debut = debut:sub(1, assert(debut:find("voir('compte de départ affiché'", 1, true)) - 1)
local F = assert(load(debut .. '\nreturn { S = S, C = C, joueurs = joueurs, kvp = kvp, autos = autos, recu = recu, tours = tours, voir = voir, livre = livre, lancer = lancer, monde = monde, avance = function(x) temps = temps + x end }', '=debut', 't', _G))()
local S, joueurs, kvp, autos, recu, voir, livre, tours = F.S, F.joueurs, F.kvp, F.autos, F.recu, F.voir, F.livre, F.tours
local M, B = S.MIRAGE, S.BANQUE

local exporte, autres, absente = {}, {}, {}
local function table_exports(nom)
    exporte[nom] = exporte[nom] or {}
    return setmetatable({}, {
        __call = function(_, k, f) exporte[nom][k] = f end,
        __index = function(_, r)
            assert(not absente[r], 'ressource arrêtée : ' .. r)
            return setmetatable({}, { __index = function(_, k)
                return function(_, ...) return assert(exporte[r] and exporte[r][k], 'No such export ' .. k .. ' in ' .. r)(...) end
            end })
        end,
    })
end
local pannes = {}
local poses = S.exports['mirage-online'] or {} -- déjà déclarés pendant le début (boutiques.lua…)
S.exports = table_exports('mirage-online')
for k, f in pairs(poses) do exporte['mirage-online'][k] = function(...) return f(nil, ...) end end
S.GetResourceState = function(r) return (r == 'mirage-online' or autres[r]) and not absente[r] and 'started' or 'missing' end
S.print = function(...) pannes[#pannes + 1] = table.concat({ ... }, ' ') end
-- Un évènement serveur est entendu par toutes les ressources.
local function partout(n, src, ...)
    F.lancer(S, n, src, ...)
    for _, e in pairs(autres) do F.lancer(e, n, src, ...) end
end
S.TriggerEvent = function(n, ...) partout(n, 0, ...) end
S.GetInvokingResource = function() return 'autre' end
assert(loadfile('mirage-online/pont.lua', 't', S))()

local function demarrer(nom)
    local e = F.monde(nom .. '|')
    for _, k in ipairs({ 'GetPlayers', 'GetPlayerName', 'GetPlayerPed', 'GetEntityCoords', 'DoesPlayerExist', 'GetPlayerIdentifierByType', 'GetVehiclePedIsIn', 'GetEntitySpeed', 'GetConvar', 'os' }) do e[k] = S[k] end
    e.GetResourceState, e.TriggerEvent = S.GetResourceState, S.TriggerEvent
    e.TriggerClientEvent = function(n, vers, ...) for i in pairs(joueurs) do if vers == -1 or tonumber(vers) == i then recu[#recu + 1] = { i, n, ... } end end end
    e.GetCurrentResourceName = function() return nom end
    e.GetEntitiesInRadius = function() return {} end
    e.DoesEntityExist = function(n) return joueurs[n] ~= nil or autos[n] ~= nil end
    e.exports, e.print = table_exports(nom), S.print
    exporte[nom] = {}
    autres[nom] = e
    local x = setmetatable({}, { __index = function() return function() end end })
    local fichiers = {}
    local function prendre(l) for _, f in ipairs(type(l) == 'table' and l or { l }) do fichiers[#fichiers + 1] = f end end
    x.shared_scripts, x.shared_script, x.server_scripts, x.server_script = prendre, prendre, prendre, prendre
    assert(loadfile(nom .. '/fxmanifest.lua', 't', x))() -- les fichiers du vrai manifeste, dans son ordre
    assert(#fichiers > 0, 'manifeste vide : ' .. nom)
    for _, f in ipairs(fichiers) do assert(loadfile(nom .. '/' .. f, 't', e))() end
    return e
end
local function passe(k) -- k tours de 250 ms pour tout le monde
    for _ = 1, k do
        tours(1)
        for _, e in pairs(autres) do
            local r = e.retard e.retard = {} for _, f in ipairs(r) do f() end
            for i = #e.fils, 1, -1 do local ok, err = coroutine.resume(e.fils[i]) if not ok then error(tostring(err)) end if coroutine.status(e.fils[i]) == 'dead' then table.remove(e.fils, i) end end
        end
    end
end
local function page(id, app) for i = #recu, 1, -1 do local r = recu[i] if r[1] == id and r[2] == 'mirage:app:page' and r[3] == app then return r[4] end end end
local function clic(id, app, action, valeur, champs) F.avance(2000) partout('mirage:app', id, app, action, valeur, champs or {}) passe(1) return page(id, app) end
local function envoye(id, n) for i = #recu, 1, -1 do if recu[i][1] == id and recu[i][2] == n then return recu[i] end end end
local function aller(id, x, y, z) joueurs[id].x, joueurs[id].y, joueurs[id].z = x, y, z or 3 passe(12) end
local function riche(id, n) B.transferer('monde', 'b:' .. M.comptes(id), n, 'essai') end

-- ------------------------------------------------------------ tout démarre
local TOUTES = { 'mirage-monde', 'mirage-vie', 'mirage-maisons', 'mirage-liste', 'mirage-chevaux', 'mirage-action' }
for _, r in ipairs(TOUTES) do demarrer(r) end
passe(20)
local applis = envoye(1, 'mirage:app:liste')[3]
local noms = {} for _, a in ipairs(applis) do noms[a.cle] = true end
for _, a in ipairs({ 'pays', 'animations', 'animaux', 'maisons', 'liste' }) do voir('appli au téléphone : ' .. a, noms[a]) end voir('l’essence est à l’écran, pas au téléphone', not noms.essence)
for _, a in ipairs(applis) do local p = clic(1, a.cle, 'ouvrir') voir('la page s’ouvre : ' .. a.cle, p and type(p.blocs) == 'table' and #p.blocs > 0) end
voir('aucune panne au démarrage', #pannes == 0 or error(table.concat(pannes, ' / ')))
voir('rien ne se crée au démarrage', livre())

-- ------------------------------------------------------------ maisons : le vrai sac et le vrai garage
local maisons = autres['mirage-maisons']
local garage for _, m in ipairs(maisons.MAISONS) do if maisons.PLACES[m.id] and (not garage or m.prix < garage.prix) then garage = m end end
riche(1, garage.prix * 2)
aller(1, garage.x, garage.y, garage.z)
clic(1, 'maisons', 'acheter_oui', garage.id)
voir('maison achetée avec le vrai argent', (kvp['mirage-maisons|maison:' .. garage.id] or ''):find('"p":"' .. M.comptes(1), 1, true) and livre())
local X = exporte['mirage-online']
voir('objet ajouté au vrai sac', X.objet_ajouter(1, 'eau', 5) and M.affaires(1).sac[1].n == 5)
voir('objets faux refusés', not X.objet_ajouter(1, 'lune', 1) and not X.objet_ajouter(1, 'eau', -1) and not X.objet_ajouter(1, 'eau', 1.5) and not X.objet_ajouter(1, 'eau', 9999) and not X.objet_retirer(1, 'eau', 6) and M.affaires(1).sac[1].n == 5)
clic(1, 'maisons', 'coffre', garage.id)
clic(1, 'maisons', 'objet_mettre', 'eau', { combien = '3' })
voir('3 au coffre, 2 dans le sac', M.affaires(1).sac[1].n == 2)
clic(1, 'maisons', 'objet_prendre', 'eau', { combien = '1' })
voir('1 repris', M.affaires(1).sac[1].n == 3)
-- sa voiture : achetée au vrai magasin, sortie puis rangée chez soi
local points, ici = M.points(), { type = 'concession', nom = 'Banc', x = garage.x, y = garage.y, z = garage.z }
points[#points + 1] = ici
F.avance(5000) S.cmds.auto(1, { 'acheter', 'buggy' }) passe(4)
for i = #points, 1, -1 do if points[i] == ici then table.remove(points, i) end end
local auto = M.affaires(1).autos[1]
voir('voiture achetée', auto and auto.etat == 'garage')
clic(1, 'maisons', 'garage', garage.id)
F.C[1].CreateVehicle = function(_, x, y, z, cap) autos[71] = { x = x, y = y, z = z, cap = cap, modele = tonumber(S.AUTOS.buggy.modele) } return 71 end
S.GetEntityType = function(n) return autos[n] and 2 or 1 end
S.DoesEntityExist = function(n) return autos[n] ~= nil end
S.GetEntityModel = function(n) return autos[n] and autos[n].modele end
clic(1, 'maisons', 'auto_sortir', auto.plaque) passe(40)
local place = maisons.PLACES[garage.id][1]
voir('sortie sur la place de la maison, pas dans la rue', autos[71] and math.abs(autos[71].x - place[1]) < .01 and math.abs(autos[71].y - place[2]) < .01 and math.abs(autos[71].cap - place[4]) < .01)
voir('le serveur la sait dehors', M.affaires(1).autos[1].etat == 'dehors')
clic(1, 'maisons', 'auto_sortir', auto.plaque) voir('pas deux fois', M.affaires(1).autos[1].etat == 'dehors')
voir('le garage d’un autre : refusé', not X.auto_ranger(2, auto.plaque) and not X.auto_sortir(2, auto.plaque, { x = 0, y = 0, z = 0 }))
autos[71].x = place[1] + 100 clic(1, 'maisons', 'auto_ranger', auto.plaque) voir('ranger de loin : refusé', M.affaires(1).autos[1].etat == 'dehors')
autos[71].x = place[1] clic(1, 'maisons', 'auto_ranger', auto.plaque) voir('rangée', M.affaires(1).autos[1].etat == 'garage' and not autos[71])
voir('grand livre après la maison et la voiture', livre())

-- ------------------------------------------------------------ pays : service, amende, paie, missions
local monde = autres['mirage-monde']
local function centre(p) -- un point bien à l'intérieur du pays, parmi les vrais lieux de la liste
    for _, t in ipairs(monde.PAYS[p].postes or {}) do if monde.PAYS_A(t.x or t[1], t.y or t[2]) == p then return t.x or t[1], t.y or t[2] end end
    for x = -9000, 9000, 250 do for y = -9000, 9000, 250 do if monde.PAYS_A(x, y) == p and monde.BORD_A(x, y) > 300 then return x, y end end end
end
local vx, vy = centre('vice') local mx, my = centre('mariana')
exporte['mirage-monde'].laisser_passer(1, 600) exporte['mirage-monde'].laisser_passer(2, 600)
points[#points + 1] = { type = 'police', nom = 'Banc Vice', x = vx, y = vy, z = 3 }
points[#points + 1] = { type = 'police', nom = 'Banc Mariana', x = mx, y = my, z = 3 }
aller(1, vx, vy)
voir('le pays est connu de tous', exporte['mirage-monde'].pays_de(1) == 'vice' and M.monde('pays_de', 1) == 'vice')
M.changer_metier(1, 'civil') passe(8)
M.changer_metier(1, 'police') -- embauché à l'instant : la ressource des pays n'a pas encore fait son tour
F.avance(3000) S.cmds.service(1, { 'police' })
voir('embauché à Vice : premier service accepté tout de suite', M.en_service(1))
exporte['mirage-monde'].laisser_passer(1, 600)
aller(1, mx, my) passe(8)
voir('frontière passée : fin de service', exporte['mirage-monde'].pays_de(1) == 'mariana' and not M.en_service(1))
F.avance(3000) S.cmds.service(1, { 'police' }) voir('pas de service à l’étranger', not M.en_service(1))
exporte['mirage-monde'].laisser_passer(1, 600) aller(1, vx, vy) aller(2, vx + 2, vy)
F.avance(3000) S.cmds.service(1, { 'police' }) voir('de retour : service', M.en_service(1))
riche(2, 5000)
local caisse, a2, a1 = B.solde('e:pays_vice'), M.argent(2), M.argent(1)
local ville = B.solde('e:ville')
-- La loi de Vice change le prix : l'effet doit se voir jusque dans l'amende.
local du = exporte['mirage-monde'].amende(2, 200)
F.avance(5000) S.cmds.amende(1, { '2', '200' }) passe(4)
voir('l’amende va à la caisse du pays', M.argent(2) == a2 - du and M.argent(1) > a1 and B.solde('e:pays_vice') - caisse == du - (M.argent(1) - a1) and B.solde('e:ville') == ville and livre())
absente['mirage-monde'] = true
a2, ville, caisse = M.argent(2), B.solde('e:ville'), B.solde('e:pays_vice')
F.avance(65000) S.cmds.amende(1, { '2', '200' }) passe(4)
voir('sans mirage-monde : comme avant, à la ville', M.argent(2) == a2 - 200 and B.solde('e:ville') > ville and B.solde('e:pays_vice') == caisse and livre())
voir('sans mirage-monde : rien n’est interdit', M.monde('peut_exercer', 1, 'police') == nil)
absente['mirage-monde'] = nil
local taux, tresor = exporte['mirage-monde'].impot_de(M.comptes(1), 'police')
voir('la paie suit l’impôt du pays', taux > 0 and taux < 1 and tresor == 'e:pays_vice')
voir('aucune panne à la fin', #pannes == 0 or error(table.concat(pannes, ' / ')))

-- ------------------------------------------------------------ une ressource s'arrête et revient
partout('onResourceStop', 0, 'mirage-maisons')
autres['mirage-maisons'] = nil demarrer('mirage-maisons') passe(8)
clic(1, 'maisons', 'ouvrir')
voir('après un redémarrage, la maison est toujours à lui', (kvp['mirage-maisons|maison:' .. garage.id] or ''):find('"p":"' .. M.comptes(1), 1, true))
for i in pairs(joueurs) do partout('playerDropped', i, 'fin') end
joueurs[1], joueurs[2] = nil, nil passe(12)
voir('tout le monde parti : aucune panne', #pannes == 0 or error(table.concat(pannes, ' / ')))
voir('grand livre : zéro à la fin', livre())
