-- Essai hors jeu de mirage-maisons : le vrai code, un faux pont et trois faux joueurs.
local temps, jour, kvp, rien = 1000, 0, {}, function() end
local LOIN = { x = 0, y = 0, z = 3 }
local joueurs = { [1] = { nom = 'Camille', cle = 'l1' }, [2] = { nom = 'Nour', cle = 'l2' }, [3] = { nom = 'Sacha', cle = 'l3' } }
for _, j in pairs(joueurs) do j.x, j.y, j.z = LOIN.x, LOIN.y, LOIN.z end
json = {}
local function enc(v) local t = type(v) if t == 'table' then local p, seq = {}, #v > 0 if seq then for i = 1, #v do p[i] = enc(v[i]) end else for k, x in pairs(v) do p[#p + 1] = ('%q:%s'):format(tostring(k), enc(x)) end end return (seq and '[' or '{') .. table.concat(p, ',') .. (seq and ']' or '}') end return t == 'string' and ('%q'):format(v) or tostring(v) end
json.encode = enc
json.decode = function(s) return assert(load('return ' .. s:gsub('%[', '{'):gsub('%]', '}'):gsub('("[^"]*"):', '[%1]='):gsub('null', 'nil')))() end
local n = 0
local function voir(quoi, v) n = n + 1 if not v then error('ECHEC : ' .. quoi, 2) end print('ok   ' .. quoi) end

-- ---------------------------------------------------------------- le faux pont, avec un vrai grand livre
local soldes, sacs, dits, pages, demandes, notifs, env_joueur, autos_vues, bloque, etoiles = { monde = 0 }, { l1 = { eau = 10 }, l2 = {}, l3 = {} }, {}, {}, {}, {}, {}, {}, {}, {}
local avances = 0
local function virer(de, vers, m) if m <= 0 or de ~= 'monde' and (soldes[de] or 0) < m then return false end soldes[de] = (soldes[de] or 0) - m soldes[vers] = (soldes[vers] or 0) + m return true end
for c, m in pairs({ l1 = 200000, l2 = 200000, l3 = 1000, ['e:ville'] = 5000 }) do virer('monde', c, m) end
local function somme() local s = 0 for _, v in pairs(soldes) do s = s + v end return s end
local plein, sans_objets = false, false
local pont = {
    cle = function(id) return joueurs[id] and joueurs[id].cle end, qui = function(c) for i, j in pairs(joueurs) do if j.cle == c then return i end end end,
    nom = function(id) return joueurs[id].nom end, ou = function(id) local j = joueurs[id] return j and { x = j.x, y = j.y, z = j.z } end,
    dire = function(id, t) dits[id] = t end, dollars = function(m) return m .. ' $' end, empeche = function(id) return bloque[id] or false end, etoiles = function(id) return etoiles[id] or 0 end,
    en_service = function() return false end, argent = function(id) return soldes[joueurs[id].cle] or 0 end,
    payer = function(id, vers, m) return virer(joueurs[id].cle, vers, m) end,
    gagner = function(id, de, m) if (soldes[de] or 0) < m then avances = avances + 1 virer('monde', de, m - (soldes[de] or 0)) end return virer(de, joueurs[id].cle, m) end,
    caisse = function(c) return soldes[c] or 0 end, virer = virer,
    demander = function(id, q, suite) demandes[id] = { q = q, suite = suite } return true end,
    appli = function() return true end, montrer = function(id, _, p) pages[id] = p end, prevenir = function(id, _, t) notifs[id] = t end,
    objets = function(id) local l = {} for o, k in pairs(sacs[joueurs[id].cle]) do l[#l + 1] = { cle = o, nom = o, n = k, poids = 500 } end return l end,
    objet_ajouter = function(id, o, k) if plein then return false end local s = sacs[joueurs[id].cle] s[o] = (s[o] or 0) + k return true end,
    objet_retirer = function(id, o, k) local s = sacs[joueurs[id].cle] if (s[o] or 0) < k then return false end s[o] = s[o] > k and s[o] - k or nil return true end,
    autos = function(id) return id == 1 and { { nom = 'Bison', plaque = 'AB1 23C', etat = 'garage' } } or {} end,
    auto_sortir = function(id, p, ou) autos_vues[#autos_vues + 1] = { id, p, ou } return true end, auto_ranger = function() return true end,
}
local exporte = { ['mirage-online'] = setmetatable({}, { __index = function(_, k) if sans_objets and (k:match('^objet') or k:match('^auto')) then return function() error('No such export ' .. k) end end return function(_, ...) return assert(pont[k], k)(...) end end }) }

local recu = {}
local function monde()
    local e = setmetatable({ evts = {}, fils = {} }, { __index = function(_, k) local v = _G[k] if v == nil and type(k) == 'string' and k:match('^%u%l+%u') then return rien end return v end })
    e._G, e.exports, e.source = e, exporte, 0
    e.os = { time = function() return 1796900000 + jour * 86400 + temps // 1000 end, date = os.date }
    e.AddEventHandler = function(q, f) e.evts[q] = e.evts[q] or {} table.insert(e.evts[q], f) end
    e.RegisterNetEvent = function(q, f) if f then e.AddEventHandler(q, f) end end
    e.CreateThread = function(f) e.fils[#e.fils + 1] = coroutine.create(f) end
    e.Wait = function() coroutine.yield() end
    e.GetGameTimer = function() return temps end
    e.GetResourceKvpString = function(k) return kvp[k] end
    e.SetResourceKvp = function(k, v) kvp[k] = v end
    e.GetPlayers = function() local t = {} for i in pairs(joueurs) do t[#t + 1] = tostring(i) end table.sort(t) return t end
    e.DoesPlayerExist = function(i) return joueurs[i] ~= nil end
    e.GetPlayerIdentifierByType = function(i) return joueurs[i].cle end
    e.GetVehiclePedIsIn = function() return 0 end
    e.GetEntitiesInRadius = function() return {} end
    e.GetHashKey = function(s) return #s end
    e.GetCurrentResourceName = function() return 'mirage-maisons' end
    e.TriggerClientEvent = function(q, id, ...) recu[#recu + 1] = { id, q, ... } end
    return e
end
local function lancer(e, q, src, ...) e.source = src for _, f in ipairs(e.evts[q] or {}) do f(...) end end
local function charger(e, f) assert(loadfile('mirage-maisons/' .. f, 't', e))() end
local S
local function demarrer() S = monde() S.TriggerEvent = function(q, ...) lancer(S, q, 0, ...) recu[#recu + 1] = { 0, q, ... } end charger(S, 'donnees.lua') charger(S, 'server.lua') end
local function tours(e, k) for _ = 1, k do temps = temps + 2000 for i = #e.fils, 1, -1 do local ok, err = coroutine.resume(e.fils[i]) if not ok then error(err) end if coroutine.status(e.fils[i]) == 'dead' then table.remove(e.fils, i) end end end end
local function clic(id, action, valeur, champs) temps = temps + 1600 dits[id] = nil lancer(S, 'mirage:app:action', 0, id, 'maisons', action, valeur, champs or {}) end
local function a_bouton(id, action) for _, b in ipairs(pages[id].blocs) do if b.action == action then return b end end end
local function vu(id, q) for i = #recu, 1, -1 do if recu[i][1] == id and recu[i][2] == q then return recu[i] end end end
local M = {}
demarrer()
for _, m in ipairs(S.MAISONS) do M[m.id] = m end
local function aller(id, m, dx) joueurs[id].x, joueurs[id].y, joueurs[id].z = m.x + (dx or 0), m.y, m.z end
local depart = somme()
local function proprio(id) return (kvp['maison:' .. id] or ''):match('"p":"(.-)"') end

-- ---------------------------------------------------------------- acheter
voir('30 maisons en vente, 4 en attente', #S.MAISONS == 30)
clic(1, 'ouvrir') voir('la page d’accueil propose des maisons', a_bouton(1, 'voir') and a_bouton(1, 'toutes'))
clic(1, 'toutes') voir('les 30 sont à vendre', #pages[1].blocs == 30)
clic(1, 'acheter_oui', 'velvet_palm') voir('acheter de loin : refusé', not proprio('velvet_palm') and soldes.l1 == 200000)
clic(1, 'acheter_oui', 'chateau') clic(1, 'acheter_oui', 12) clic(1, 'acheter_oui', nil) voir('maison inventée : ignorée', soldes.l1 == 200000)
aller(1, M.velvet_palm, 20) aller(2, M.velvet_palm, 21) aller(3, M.velvet_palm, 22)
clic(3, 'acheter_oui', 'velvet_palm') voir('trop pauvre : refusé', not proprio('velvet_palm') and soldes.l3 == 1000)
clic(1, 'entrer', 'velvet_palm') voir('entrer sans droit : refusé', not vu(1, 'maisons:aller'))
lancer(S, 'maisons:agir', 2, 'velvet_palm') voir('E propose la visite', demandes[2])
demandes[2].suite(true) clic(2, 'entrer', 'velvet_palm') voir('visite : on entre', vu(2, 'maisons:aller')[3] == M.velvet_palm.dedans.x)
aller(2, M.velvet_palm)
clic(2, 'voir', 'velvet_palm') clic(2, 'dormir', 'velvet_palm') clic(2, 'coffre', 'velvet_palm') voir('visiteur : ni lit ni coffre', not vu(2, 'maisons:dormir') and pages[2].titre ~= 'Coffre')
clic(1, 'acheter_oui', 'velvet_palm') clic(2, 'acheter_oui', 'velvet_palm')
voir('deux acheteurs : un seul paie, un seul possède', proprio('velvet_palm') == 'l1' and soldes.l1 == 195500 and soldes.l2 == 200000)
voir('le visiteur est raccompagné dehors', vu(2, 'maisons:aller')[3] == M.velvet_palm.x + 21)
voir('la ville a sa taxe', soldes['e:ville'] == 5450)

-- ---------------------------------------------------------------- habiter
aller(1, M.velvet_palm)
clic(1, 'dormir', 'velvet_palm') voir('dormir', vu(1, 'maisons:dormir'))
recu = {} clic(1, 'dormir', 'velvet_palm') voir('dormir deux fois de suite : refusé', not vu(1, 'maisons:dormir'))
clic(1, 'habits', 'velvet_palm') voir('se changer ouvre la cabine', vu(0, 'mirage-perso:cabine')[3] == 1)
clic(1, 'argent_mettre', 'velvet_palm', { somme = '1000' }) voir('argent au coffre', soldes['e:coffre_velvet_palm'] == 1000 and soldes.l1 == 194500)
for _, s in ipairs({ '-5', '0', '1.5', 'abc', '1e99', 'nan', 'inf' }) do clic(1, 'argent_mettre', 'velvet_palm', { somme = s }) clic(1, 'argent_prendre', 'velvet_palm', { somme = s }) end
clic(1, 'argent_prendre', 'velvet_palm', { somme = '1001' })
voir('sommes fausses ou trop grandes : rien ne bouge', soldes['e:coffre_velvet_palm'] == 1000 and soldes.l1 == 194500)
clic(2, 'argent_prendre', 'velvet_palm', { somme = '500' }) voir('un autre ne vide pas le coffre', soldes['e:coffre_velvet_palm'] == 1000)
clic(1, 'coffre', 'velvet_palm')
clic(1, 'objet_mettre', 'eau', { combien = '4' }) voir('objets au coffre', sacs.l1.eau == 6 and kvp['maison:velvet_palm']:find('"n":4'))
clic(1, 'objet_mettre', 'eau', { combien = '99' }) clic(1, 'objet_mettre', 'or', { combien = '1' }) clic(1, 'objet_mettre', 'eau', { combien = '-3' }) voir('objets qu’on n’a pas : refusés', sacs.l1.eau == 6)
plein = true clic(1, 'objet_prendre', 'eau', { combien = '2' }) plein = false voir('sac plein : l’objet reste au coffre', sacs.l1.eau == 6 and kvp['maison:velvet_palm']:find('"n":4'))
clic(1, 'objet_prendre', 'eau', { combien = '1' }) voir('reprendre un objet', sacs.l1.eau == 7 and kvp['maison:velvet_palm']:find('"n":3'))
aller(1, M.velvet_palm, 25) clic(1, 'objet_prendre', 'eau', {}) clic(1, 'argent_prendre', 'velvet_palm', { somme = '10' }) voir('coffre depuis la rue : refusé', sacs.l1.eau == 7 and soldes['e:coffre_velvet_palm'] == 1000)

-- ---------------------------------------------------------------- la porte et les clés
local function ouvert(id) S.TriggerClientEvent = S.TriggerClientEvent temps = temps + 3000 lancer(S, 'maisons:pret', id) return vu(id, 'maisons:etat')[3].velvet_palm end
voir('verrouillée pour les autres, ouverte pour soi', ouvert(1).o and not ouvert(2).o and ouvert(2).s == 'pris')
clic(1, 'verrou', 'velvet_palm') voir('déverrouillée pour tous', ouvert(2).o)
clic(2, 'verrou', 'velvet_palm') voir('un autre ne touche pas au verrou', ouvert(2).o)
clic(1, 'verrou', 'velvet_palm') voir('verrouillée', not ouvert(2).o)
aller(2, M.velvet_palm, 60) clic(1, 'cles', 'velvet_palm') clic(1, 'donner', 2) voir('clé à quelqu’un de loin : refusée', not ouvert(2).o)
aller(2, M.velvet_palm, 26) clic(1, 'donner', 2) voir('clé donnée', ouvert(2).o and ouvert(2).s == 'cle')
clic(1, 'donner', 2) clic(1, 'donner', 77) clic(1, 'donner', 1) voir('pas de clé en double', select(2, kvp['maison:velvet_palm']:gsub('"c":', '')) == 1)
clic(2, 'voir', 'velvet_palm') clic(2, 'vendre_oui', 'velvet_palm') clic(2, 'donner', 3) clic(2, 'reprendre', '1:1') voir('la clé ne donne ni la vente ni les clés', proprio('velvet_palm') == 'l1' and ouvert(2).s == 'cle' and not ouvert(3).o)
aller(2, M.velvet_palm) clic(2, 'coffre', 'velvet_palm') voir('la clé ne donne pas le coffre', pages[2].titre ~= 'Coffre')
clic(2, 'chez', 'velvet_palm') voir('réapparaître chez un ami', kvp['chez:l2'] == 'velvet_palm')
clic(1, 'cles', 'velvet_palm') voir('l’identifiant des autres n’est jamais montré', not enc(pages[1]):find('l2'))
clic(1, 'reprendre', '1:4') voir('page périmée : aucune clé retirée', ouvert(2).o)
clic(1, 'reprendre', '1:1') voir('clé reprise, et plus de réapparition', not ouvert(2).o and kvp['chez:l2'] == '')

-- ---------------------------------------------------------------- redémarrage, réapparition
clic(1, 'chez', 'velvet_palm') demarrer() recu = {}
voir('après un redémarrage : la maison, le coffre et l’argent sont là', ouvert(1).s == 'proprio' and kvp['maison:velvet_palm']:find('"n":3') and soldes['e:coffre_velvet_palm'] == 1000)
aller(1, LOIN) lancer(S, 'mirage:perso', 0, 1) voir('un redémarrage ne déplace personne', not vu(1, 'maisons:aller'))
lancer(S, 'playerDropped', 1) lancer(S, 'mirage:perso', 0, 1) voir('en arrivant en ville : chez soi', vu(1, 'maisons:aller')[3] == M.velvet_palm.dedans.x)
recu = {} lancer(S, 'mirage:perso', 0, 1) voir('une seule fois', not vu(1, 'maisons:aller'))
lancer(S, 'playerRevived', 0, 1) demandes[1].suite(true) voir('après une mort : rentrer si on veut', vu(1, 'maisons:aller'))
recu, demandes[1], etoiles[1] = {}, nil, 2 lancer(S, 'playerRevived', 0, 1) voir('recherché : non', not demandes[1]) etoiles[1] = 0

-- ---------------------------------------------------------------- le garage
local g = M.house_9th_ave
aller(2, g, 20) clic(2, 'acheter_oui', 'house_9th_ave') aller(1, g, 20) clic(1, 'garage', 'house_9th_ave') clic(1, 'auto_sortir', 'AB1 23C') voir('le garage d’un autre : refusé', #autos_vues == 0)
clic(2, 'garage', 'house_9th_ave') voir('garage sans voiture', pages[2].blocs[1].t == 'vide')
clic(2, 'voir', 'house_9th_ave') clic(2, 'cles', 'house_9th_ave') clic(2, 'donner', 1) clic(1, 'garage', 'house_9th_ave') clic(1, 'auto_sortir', 'AB1 23C') voir('avec la clé, sa voiture sort sur une vraie place', #autos_vues == 1 and autos_vues[1][3].cap == 311.8)
sans_objets = true clic(2, 'voir', 'house_9th_ave') voir('sans les exports : bouton Garage caché', not a_bouton(2, 'garage')) aller(1, M.velvet_palm) clic(1, 'coffre', 'velvet_palm') voir('sans les exports : pas d’objets, l’argent marche', a_bouton(1, 'argent_mettre') and not a_bouton(1, 'objet_mettre')) sans_objets = false

-- ---------------------------------------------------------------- revendre
clic(1, 'vendre_oui', 'velvet_palm') voir('coffre plein : pas de vente', proprio('velvet_palm') == 'l1')
clic(1, 'argent_prendre', 'velvet_palm', { somme = '1000' }) clic(1, 'coffre', 'velvet_palm') clic(1, 'objet_prendre', 'eau', { combien = '3' })
local avant = soldes.l1 clic(1, 'vendre_oui', 'velvet_palm') voir('revendue à 70 %', not proprio('velvet_palm') and soldes.l1 == avant + 3150 and sacs.l1.eau == 10)
clic(1, 'vendre_oui', 'velvet_palm') voir('pas deux fois', soldes.l1 == avant + 3150 and kvp['chez:l1'] == '')

-- ---------------------------------------------------------------- en plusieurs fois
aller(3, M.sunrise) virer('monde', 'l3', 1000) clic(3, 'credit_oui', 'sunrise') voir('à crédit : 20 % tout de suite', proprio('sunrise') == 'l3' and soldes.l3 == 900)
tours(S, 16) voir('rien avant le lendemain', soldes.l3 == 900)
jour = 1 tours(S, 16) voir('un prélèvement par jour', soldes.l3 == 405)
jour = 9 tours(S, 40) voir('absent huit jours : premier impayé, un seul avertissement', soldes.l3 == 405 and notifs[3] == 'Impayé' and proprio('sunrise') == 'l3')
clic(3, 'coffre', 'sunrise') clic(3, 'argent_mettre', 'sunrise', { somme = '100' }) sacs.l3.soda = 2 clic(3, 'objet_mettre', 'soda', { combien = '2' })
jour = 10 tours(S, 16) voir('deuxième avertissement', proprio('sunrise') == 'l3')
jour = 11 tours(S, 16) voir('troisième impayé : maison reprise, moitié rendue', not proprio('sunrise') and soldes.l3 == 305 + (1100 + 495) // 2)
clic(3, 'consigne') clic(3, 'consigne_argent') clic(3, 'consigne_objet', 'soda') voir('le contenu du coffre est rendu', soldes.l3 == 405 + (1100 + 495) // 2 and sacs.l3.soda == 2 and soldes['e:consigne_l3'] == 0)
clic(3, 'consigne_objet', 'soda') clic(3, 'consigne_argent') voir('la consigne ne donne pas deux fois', sacs.l3.soda == 2)
aller(1, M.sunrise) clic(1, 'credit_oui', 'sunrise') avant = soldes.l1 clic(1, 'solder', 'sunrise') voir('tout payer d’un coup : prix plus 10 %', soldes.l1 == avant - 4950)
clic(1, 'solder', 'sunrise') clic(1, 'avance', 'sunrise') voir('rien à payer ensuite', soldes.l1 == avant - 4950)
virer('monde', 'l1', 1000000)
for _, m in ipairs({ 'sunlite', 'manatee', 'starlet' }) do aller(1, M[m]) clic(1, 'acheter_oui', m) end voir('trois maisons au plus', proprio('manatee') == 'l1' and not proprio('starlet'))
lancer(S, 'mirage-perso:efface', 0, 1, 1) voir('personnage effacé : ses maisons sont libres', not proprio('sunrise') and not proprio('manatee'))
voir('argent conservé, jamais d’avance créée', somme() == depart and avances == 0)
for c, v in pairs(soldes) do if c ~= 'monde' then assert(v >= 0, c) end end

-- ---------------------------------------------------------------- le côté joueur
local C, portes, clics, blips, montre = monde(), {}, {}, 0, nil
C.PlayerPedId = function() return 1 end
C.GetEntityCoords = function() return { x = joueurs[1].x, y = joueurs[1].y, z = joueurs[1].z } end
C.BlipAddForCoords = function() blips = blips + 1 return blips end
C.RequestSetDoorFlags = function(h, _, _, ferme) portes[h] = ferme end
C.SetEntityCoords = function(_, x, y, z) joueurs[1].x, joueurs[1].y, joueurs[1].z = x, y, z end
C.TriggerServerEvent = function(q, ...) clics[#clics + 1] = { q, ... } end
C.TriggerEvent = function(q, ...) if q == 'mirage-ui:action' then montre = ... end lancer(C, q, 0, ...) end
charger(C, 'donnees.lua') charger(C, 'client.lua')
aller(1, g, 14) tours(C, 3)
local e = {} for id in pairs(M) do e[id] = { s = 'vente', o = false, v = true } end e.house_9th_ave = { s = 'pris', o = false, v = true }
lancer(C, 'maisons:etat', 0, e) tours(C, 4)
voir('client : icônes des maisons à vendre', blips == 29) voir('client : porte verrouillée', portes[C.PORTES.house_9th_ave[1]] == 1 and montre == nil)
e.house_9th_ave = { s = 'proprio', o = true, v = true } lancer(C, 'maisons:etat', 0, e) tours(C, 4)
voir('client : porte ouverte pour soi, invite montrée', portes[C.PORTES.house_9th_ave[1]] == 0 and montre and montre.aide == 'Déverrouiller la porte')
lancer(C, 'mirage:action', 0, true) voir('client : E parle au serveur', clics[#clics][1] == 'maisons:agir')
local nb = #clics C.TriggerEvent('mirage-ui:action', { nom = 'Métier', aide = 'Ramasser' }) tours(C, 2) lancer(C, 'mirage:action', 0, true) voir('client : le métier passe avant', #clics == nb and montre.nom == 'Métier')
C.TriggerEvent('mirage-ui:action', nil) C.TriggerEvent('mirage:point', { nom = 'Banque' }) tours(C, 2) lancer(C, 'mirage:action', 0, true) voir('client : un lieu affiché passe avant', #clics == nb and montre == nil)
lancer(C, 'maisons:aller', 0, 10.0, 20.0, 5.0) tours(C, 40) voir('client : déplacé', joueurs[1].x == 10.0 and joueurs[1].y == 20.0)
lancer(C, 'onResourceStop', 0, 'mirage-maisons')
print(('ok   %d vérifications'):format(n))
