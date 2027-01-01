-- Essai hors jeu de mirage-action : le vrai code, un faux jeu, un faux mirage-online, une fausse mirage-monde, trois joueurs.
local temps, kvp, DEBUT = 1000, {}, 1796900000
os.time = function() return DEBUT + temps // 1000 end
local json = {}
local function enc(v) if type(v) == 'table' then local p, seq = {}, #v > 0 if seq then for i = 1, #v do p[i] = enc(v[i]) end else for k, x in pairs(v) do p[#p + 1] = ('%q:%s'):format(tostring(k), enc(x)) end end return (seq and '[' or '{') .. table.concat(p, ',') .. (seq and ']' or '}') end return type(v) == 'string' and ('%q'):format(v) or tostring(v) end
json.encode = enc
json.decode = function(s) if not s or s == '' then return nil end return assert(load('return ' .. s:gsub('%[', '{'):gsub('%]', '}'):gsub('("[^"]*"):', '[%1]=')))() end
local joueurs, sous = {}, {}
local caisses = { ['e:rue'] = 0, ['e:commerce'] = 40000, ['e:ville'] = 20000, ['e:missions'] = 0 }
for i, n in ipairs({ 'Camille', 'Nour', 'Sacha' }) do joueurs[i] = { nom = n, x = 90000 + i, y = 0, z = 3, cle = 'p' .. i, metier = 'civil', etoiles = 0, vie = 160 } sous[i] = 5000 end
local pages, notes, recu, dits, pays, meteo, imposes, convars = {}, {}, {}, {}, {}, { mariana = 'am_shower' }, {}, { vimp_weather = 'am_sunny', vimp_time_utc_offset = '1' }
local S, C, monde_la = nil, {}, false
local des = {} -- tirages voulus, dans l'ordre ; sinon toujours le même : le milieu
local rien = function() end
local function monde()
    local e = setmetatable({ evts = {}, fils = {}, net = {} }, { __index = function(_, k) local v = _G[k] if v == nil and type(k) == 'string' and k:match('^%u%l+%u') then return rien end return v end })
    e._G, e.json = e, json
    e.math = setmetatable({ random = function(a, b)
        if not a then return 0.5 end
        if not b then a, b = 1, a end
        local d = table.remove(des, 1)
        return d and math.max(a, math.min(b, d)) or (a + b) // 2
    end }, { __index = math })
    e.AddEventHandler = function(n, f) e.evts[n] = e.evts[n] or {} table.insert(e.evts[n], f) end
    e.RegisterNetEvent = function(n, f) e.net[n] = true if f then e.AddEventHandler(n, f) end end
    e.CreateThread = function(f) e.fils[#e.fils + 1] = { co = coroutine.create(f), a = temps } end
    e.Wait = function(ms) coroutine.yield(ms) end
    e.GetGameTimer = function() return temps end
    e.GetCurrentResourceName = function() return 'mirage-action' end
    e.GetHashKey = function(t) return #t end
    e.vector3 = function(x, y, z) return { x = x, y = y, z = z } end
    e.GetResourceKvpString = function(k) return kvp[k] end
    e.SetResourceKvp = function(k, v) assert(type(v) == 'string') kvp[k] = v end
    e.print = function(t) error('le code a signalé : ' .. tostring(t)) end
    return e
end
local function lancer(e, n, src, ...) e.source = src for _, f in ipairs(e.evts[n] or {}) do f(...) end end
local P, avances = {}, 0
function P:cle(id) return joueurs[id] and joueurs[id].cle end
function P:nom(id) return joueurs[id].nom end
function P:ou(id) local j = joueurs[id] return j and { x = j.x, y = j.y, z = j.z } end
function P:empeche(id) return joueurs[id] and joueurs[id].empeche or false end
function P:admin(id) return id == 1 end
function P:metier(id) return joueurs[id].metier end
function P:en_service(id) return joueurs[id].service or false end
function P:etoiles(id) return joueurs[id].etoiles end
function P:rechercher(id, n) joueurs[id].etoiles = joueurs[id].etoiles + n end
function P:dire(id, t) dits[id] = t end
function P:dollars(n) assert(math.type(n) == 'integer', 'montant à virgule') return n .. ' $' end
function P:caisse(c) return caisses[c] or 0 end
function P:payer(id, c, n) assert(math.type(n) == 'integer' and n > 0 and caisses[c], 'paiement mal formé') if sous[id] < n then return false end sous[id] = sous[id] - n caisses[c] = caisses[c] + n return true end
-- Comme le vrai pont : une caisse trop vide est complétée par l'État. Ici, cela compte comme une faute.
function P:gagner(id, c, n) assert(math.type(n) == 'integer' and n > 0 and caisses[c], 'gain mal formé') if caisses[c] < n then avances = avances + 1 caisses[c] = n end caisses[c] = caisses[c] - n sous[id] = sous[id] + n return true end
function P:virer(a, b, n) assert(math.type(n) == 'integer' and n > 0 and caisses[a] and caisses[b], 'virement mal formé') if caisses[a] < n then return false end caisses[a], caisses[b] = caisses[a] - n, caisses[b] + n return true end
local applis = {}
function P:appli(a) applis[a.cle] = (applis[a.cle] or 0) + 1 end
function P:montrer(id, cle, p) assert(applis[cle]) pages[id] = p for _, b in ipairs(p.blocs) do assert(({ titre = 1, texte = 1, vide = 1, ligne = 1, champ = 1, jauge = 1, bouton = 1 })[b.t], 'bloc inconnu') end end
function P:prevenir(id, cle, t, x) notes[#notes + 1] = { id, cle, t, x } end
local W = {}
function W:pays_de(id) return pays[id] end
function W:nom_pays(p) return ({ mariana = 'Royaume de Mariana', vice = 'République de Vice' })[p] end
function W:meteo(p) return { id = meteo[p] } end
function W:imposer_meteo(p, id, s) imposes[#imposes + 1] = { p, id, s } meteo[p] = id return true end
function W:mission_permise(id) if pays[id] == 'vice' then return false, 'Pas de mission à l’étranger.' end return true end
local function charger(e, f) assert(loadfile('mirage-action/' .. f .. '.lua', 't', e))() end
local function serveur()
    S = monde()
    S.exports = { ['mirage-online'] = P, ['mirage-monde'] = W }
    S.GetResourceState = function(r) return r == 'mirage-monde' and monde_la and 'started' or 'missing' end
    S.GetConvar = function(k, d) return convars[k] or d end
    S.SetConvar = function(k, v) convars[k] = v end
    S.RegisterCommand = function(n, f) S.commande = f end
    S.GetPlayers = function() local l = {} for i in pairs(joueurs) do l[#l + 1] = tostring(i) end return l end
    S.GetPlayerPed = function(i) return joueurs[i] and i or 0 end
    S.GetEntityHealth = function(n) return joueurs[n] and joueurs[n].vie or 0 end
    S.GetVehiclePedIsIn = function(p) return joueurs[p] and joueurs[p].auto or 0 end
    S.TriggerClientEvent = function(n, vers, ...)
        for i = 1, 3 do if joueurs[i] and (vers == -1 or vers == i) then
            recu[#recu + 1] = { i, n, ... }
            if C[i] then
                assert(C[i].net[n] or n == 'metier:alerte', 'évènement non déclaré : ' .. n)
                lancer(C[i], n, 65535, ...)
            end
        end end
    end
    for _, f in ipairs({ 'donnees', 'serveur', 'dealers', 'evenements', 'mer', 'missions' }) do charger(S, f) end
end
local function clients()
    C = {}
    for i = 1, 2 do
        local c = monde()
        C[i] = c
        c.corps, c.nat, c.ui, c.heure, c.objets, c.marques = {}, {}, {}, 12, 0, 0
        local n = 100 * i
        c.PlayerId = function() return i end c.PlayerPedId = function() return i end c.GetPlayerServerId = function(p) return p end
        c.GetEntityCoords = function(e) local x = c.corps[e] or joueurs[e] return { x = x.x, y = x.y, z = x.z } end
        c.DoesEntityExist = function(e) return joueurs[e] ~= nil or c.corps[e] ~= nil end
        c.IsEntityDead = function(e) return c.corps[e] and c.corps[e].mort or false end
        c.GetEntityHealth = function(e) return joueurs[e] and joueurs[e].vie end
        c.GetVehiclePedIsIn = function(p) return joueurs[p].auto or 0 end c.GetPedInVehicleSeat = function() return i end
        c.GetGroundZFor_3dCoord = function(x, y) if c.fond then return true, -8.0 end return true, 2.0 end
        c.GetWaterHeight = function() return c.fond or false, 0.0 end
        c.IsEntityInWater = function() return c.fond or false end
        c.GetClockHours = function() return c.heure end
        c.GetInteriorFromEntity = function() return c.dedans and 7 or 0 end
        c.GetWindSpeed = function() return 1.5 end
        c.HasNamedPtfxAssetLoaded = function() return true end
        c['N_0x98df1d7ac33cd18c'] = function() c.nat.fx = (c.nat.fx or 0) + 1 return c.nat.fx end
        c.Citizen = { PointerValueVector = rien, PointerValueFloat = rien }
        for _, x in ipairs({ 'SetWindSpeed', 'ShakeGameplayCam', 'StopGameplayCamShaking', 'ApplyForceToEntityCenterOfMass', 'ForceLightningFlash', 'ForceLightningFlashAtCoords', 'RemoveParticleFx', 'DrawLightWithRange', 'TaskCombatPed', 'SetParticleFxLoopedOffsets' }) do
            c[x] = function(...) local a = { ... } a.fois = (c.nat[x] and c.nat[x].fois or 0) + 1 c.nat[x] = a end
        end
        c.ApplyDamageToPed = function(p, d) joueurs[p].vie = joueurs[p].vie - d end
        c.CreatePed = function(_, m, x, y, z) n = n + 1 c.corps[n] = { m = m, x = x, y = y, z = z } return n end
        c.DeletePed = function(p) c.corps[p] = nil end
        c.CreateObject = function() c.objets = c.objets + 1 return 900 end c.DeleteObject = function() c.objets = c.objets - 1 end
        c.CreateWorldMarker = function(_, x, y) c.marques = c.marques + 1 c.marque = { x = x, y = y } return 5 end
        c.DeleteWorldMarker = function() c.marques = c.marques - 1 end
        c.TriggerServerEvent = function(nom, ...) assert(S.net[nom], nom) lancer(S, nom, i, ...) end
        c.TriggerEvent = function(nom, x) c.ui[nom] = x or false end
        for _, f in ipairs({ 'donnees', 'client', 'dealers_client', 'evenements_client', 'mer_client', 'missions_client' }) do charger(c, f) end
    end
end
local PASSE = 250
local function tours(sec) for _ = 1, math.ceil(sec * 1000 / PASSE) do
    temps = temps + PASSE
    for _, e in ipairs({ S, C[1], C[2] }) do
        for i = #e.fils, 1, -1 do local f = e.fils[i]
            if f and temps >= f.a then
                local ok, ms = coroutine.resume(f.co)
                if not ok then error(debug and debug.traceback and debug.traceback(f.co, ms) or ms) end
                f.a = temps + (ms or 0)
                if coroutine.status(f.co) == 'dead' then table.remove(e.fils, i) end
            end
        end
    end
end end
local function clic(id, app, action, valeur, champs) temps = temps + 500 lancer(S, 'mirage:app:action', 0, id, app, action, valeur, champs or {}) end
local function vite(id, app, action, valeur) lancer(S, 'mirage:app:action', 0, id, app, action, valeur, {}) end
local function voir(quoi, v) if not v then error('ECHEC : ' .. quoi, 2) end print('ok ' .. quoi) end
local function dit(id, motif) for _, b in ipairs(pages[id].blocs) do if ((b.texte or b.titre or '') .. ' ' .. (b.sous or '')):find(motif, 1, true) then return b end end end
local function dernier(i, n) for k = #recu, 1, -1 do if recu[k][1] == i and recu[k][2] == n then return recu[k] end end end
local function combien(i, n) local t = 0 for _, r in ipairs(recu) do if r[1] == i and r[2] == n then t = t + 1 end end return t end
local function note(i, motif) for _, x in ipairs(notes) do if x[1] == i and (x[3] .. ' ' .. (x[4] or '')):find(motif, 1, true) then return x end end end
local function somme() local t = 0 for _, n in pairs(sous) do t = t + n end for _, n in pairs(caisses) do t = t + n end return t end
local total = somme()
local function livre() return somme() == total and avances == 0 end
local function aller(id, p) joueurs[id].x, joueurs[id].y, joueurs[id].z = p.x, p.y, p.z or 3 end
local function peds(i, m) local n = 0 for _, c in pairs(C[i].corps) do if not m or c.m == m then n = n + 1 end end return n end
local function sac(id) clic(id, 'rue', 'ouvrir') return tonumber(dit(id, 'Sur toi').texte:match('(%d+) sur')) end
local function relancer() lancer(S, 'onResourceStop', 0, 'mirage-action') serveur() clients() tours(2) end

serveur() clients()
S.ACTION.evenements.auto = false
tours(2)
voir('trois applis posées', applis.rue and applis.alertes and applis.defis)
voir('la caisse de la rue vient des boutiques, pas de rien', caisses['e:rue'] == 3000 and caisses['e:commerce'] == 37000 and livre())
tours(5) voir('une seule fois par jour', caisses['e:rue'] == 3000)
lancer(S, 'onResourceStart', 0, 'mirage-online') voir('applis reposées si mirage-online redémarre', applis.rue == 2 and applis.defis == 2)

-- ---------------------------------------------------------------- dealers
local function coin(g) clic(1, 'rue', 'gps', g) local r = dernier(1, 'action:gps')[3] return { x = r.x, y = r.y } end
local F, V = coin('flamants'), coin('passeurs')
voir('chaque bande est à un vrai lieu, loin des autres', F.x ~= V.x and S.ACTION.plat(F, V) > 1000)
clic(1, 'rue', 'acheter', 'flamants:1') voir('trop loin : refusé', dit(1, 'pas ici') and sous[1] == 5000)
aller(1, F) aller(2, F) des = {} clic(1, 'rue', 'acheter', 'flamants:5')
voir('achat : 5 doses payées à la rue', sac(1) == 5 and sous[1] == 4700 and caisses['e:rue'] == 3300 and livre())
vite(1, 'rue', 'acheter', 'flamants:1') vite(1, 'rue', 'acheter', 'flamants:1') voir('deux clics d’un coup : un seul compte', sous[1] == 4640 and sac(1) == 6)
local s0 = sous[1]
for _, v in ipairs({ 'flamants:-5', 'flamants:0', 'flamants:999', 'flamants:', 'inconnu:1', 'flamants:1.5', 'x' }) do clic(1, 'rue', 'acheter', v) end
clic(1, 'rue', 'acheter', nil) clic(1, 'rue', 'acheter', {}) clic(1, 'rue', 'acheter', 5) voir('quantités fausses sans effet', sous[1] == s0)
for _ = 1, 5 do clic(1, 'rue', 'acheter', 'flamants:5') clic(1, 'rue', 'acheter', 'flamants:1') end voir('20 doses au plus', sac(1) == 20) s0 = sac(1)
sous[2], caisses['e:rue'] = 10, caisses['e:rue'] + 4990 clic(2, 'rue', 'acheter', 'flamants:1') voir('sans argent : rien', sac(2) == 0 and sous[2] == 10) sous[2], caisses['e:rue'] = 5000, caisses['e:rue'] - 4990
for _ = 1, 4 do clic(2, 'rue', 'acheter', 'flamants:5') end clic(1, 'rue', 'jeter') voir('tout jeter', sac(1) == 0)
aller(3, F) for _ = 1, 4 do clic(3, 'rue', 'acheter', 'flamants:5') end
voir('le stock du dealer se partage entre tous et finit', s0 == 20 and sac(2) == 20 and sac(3) == 0 and livre())
clic(1, 'rue', 'ouvrir') local reste = tonumber(pages[1].blocs[2].sous:match('%d+')) temps = temps + 3600 * 1000 clic(1, 'rue', 'ouvrir')
F = coin('flamants') aller(1, F) clic(1, 'rue', 'ouvrir') voir('dix doses reviennent en une heure', tonumber(pages[1].blocs[2].sous:match('%d+')) == reste + 10) aller(3, F) clic(3, 'rue', 'acheter', 'flamants:5') clic(3, 'rue', 'acheter', 'flamants:5')
-- Vente
aller(2, F) clic(2, 'rue', 'vendre', 'flamants:flamants') voir('il ne rachète pas son produit', dit(2, 'son propre') and sac(2) == 20)
V = coin('passeurs') aller(2, V) local a2, r2 = sous[2], caisses['e:rue']
clic(2, 'rue', 'vendre', 'passeurs:flamants') voir('vente à une autre bande : 90 $ la dose', sac(2) == 0 and sous[2] == a2 + 1800 and caisses['e:rue'] == r2 - 1800 and livre())
clic(2, 'rue', 'vendre', 'passeurs:flamants') voir('rien à vendre : rien de payé', sous[2] == a2 + 1800)
aller(3, V) local garde = caisses['e:rue'] - 200 caisses['e:rue'], caisses['e:ville'] = 200, caisses['e:ville'] + garde local s3 = sac(3)
clic(3, 'rue', 'vendre', 'passeurs:flamants') voir('caisse presque vide : il prend ce qu’il peut payer', sac(3) == s3 - 2 and caisses['e:rue'] == 20 and livre())
clic(3, 'rue', 'vendre', 'passeurs:flamants') voir('caisse vide : refusé, le produit reste, aucune avance de l’État', dit(3, 'plus d’argent') and sac(3) == s3 - 2 and livre())
caisses['e:rue'], caisses['e:ville'] = caisses['e:rue'] + garde, caisses['e:ville'] - garde
-- Passants
local a3 = sous[3] des = { 1, 100 } clic(3, 'rue', 'passant', 'flamants') voir('un passant achète', sous[3] == a3 + 78 and livre())
clic(3, 'rue', 'passant', 'flamants') voir('même coin : refusé', dit(3, 'Change de coin') and sous[3] == a3 + 78)
joueurs[3].x = joueurs[3].x + 60 clic(3, 'rue', 'passant', 'flamants') voir('trop tôt : refusé', dit(3, 'Attends encore') and sous[3] == a3 + 78)
tours(61) des = { 100, 100 } s3 = sac(3) clic(3, 'rue', 'passant', 'flamants') voir('un passant refuse : le produit reste', sac(3) == s3 and sous[3] == a3 + 78)
tours(61) joueurs[3].x = joueurs[3].x + 60 joueurs[3].auto = 9 clic(3, 'rue', 'passant', 'flamants') voir('en voiture : refusé', dit(3, 'Descends')) joueurs[3].auto = nil
-- Police
aller(3, V) joueurs[2].metier, joueurs[2].service = 'police', true aller(2, { x = V.x + 100, y = V.y }) recu = {} joueurs[3].etoiles = 0 des = { 47 }
clic(3, 'rue', 'acheter', 'passeurs:1') voir('un policier proche augmente le risque : étoile et alerte', joueurs[3].etoiles == 1 and dernier(2, 'metier:alerte') and dernier(2, 'metier:alerte')[5].x == V.x)
aller(2, { x = V.x + 1000, y = V.y }) joueurs[3].etoiles = 0 des = { 47 } clic(3, 'rue', 'acheter', 'passeurs:1') voir('même tirage, policier loin : pas vu', joueurs[3].etoiles == 0)
aller(2, { x = V.x + 30, y = V.y }) s3 = sac(3) clic(3, 'rue', 'acheter', 'passeurs:1') voir('policier trop près : personne ne vend', dit(3, 'police est trop près') and sac(3) == s3)
clic(2, 'rue', 'acheter', 'passeurs:1') voir('un policier en service n’achète pas', sac(2) == 0)
aller(2, { x = V.x + 1, y = V.y }) clic(2, 'rue', 'fouiller') voir('fouille refusée sur quelqu’un de tranquille', dit(2, 'Personne à fouiller') and sac(3) == s3)
clic(1, 'rue', 'fouiller') voir('fouille réservée à la police', dit(1, 'Réservé'))
joueurs[3].etoiles = 1 aller(3, { x = V.x + 9, y = V.y }) clic(2, 'rue', 'fouiller') voir('fouille de loin refusée', sac(3) == s3)
aller(3, V) clic(2, 'rue', 'fouiller') voir('fouille : tout est saisi', dit(2, 'Saisi') and sac(3) == 0) joueurs[2].metier, joueurs[2].service = 'civil', false
joueurs[3].empeche = true clic(3, 'rue', 'acheter', 'passeurs:1') voir('menotté : refusé', sac(3) == 0) joueurs[3].empeche = nil
joueurs[3].vie = 0 clic(3, 'rue', 'acheter', 'passeurs:1') voir('à terre : refusé', sac(3) == 0) joueurs[3].vie = 160
-- Place exacte, corps, personnage, redémarrage
aller(2, V) clic(2, 'rue', 'placer', 'passeurs') voir('placer un dealer : admins seulement', not kvp.places)
aller(1, { x = V.x + 5, y = V.y, z = 7 }) clic(1, 'rue', 'placer', 'passeurs') voir('un admin le place', dernier(2, 'action:dealers')[3].passeurs.exact)
aller(2, { x = V.x - 15, y = V.y }) clic(2, 'rue', 'acheter', 'passeurs:1') voir('place exacte : 20 mètres, c’est trop loin', sac(2) == 0)
aller(2, { x = V.x + 6, y = V.y, z = 7 }) clic(2, 'rue', 'acheter', 'passeurs:5') voir('à côté : ça marche', sac(2) == 5)
tours(4) voir('le dealer est debout dans les deux jeux, une fois', peds(1, 'cmp_boaty_m_00') == 1 and peds(2, 'cmp_boaty_m_00') == 1 and C[2].ui['mirage-ui:alerte'].titre == 'Les Passeurs')
joueurs[1].cle = 'autre' voir('un autre personnage a ses propres poches', sac(1) == 0) joueurs[1].cle = 'p1'
aller(1, { x = 90000, y = 0 }) tours(3) voir('loin : le corps est enlevé', peds(1) == 0)
joueurs[2].cle = nil lancer(S, 'mirage:app:action', 0, 2, 'rue', 'jeter') joueurs[2].cle = 'p2' voir('sans personnage : rien', sac(2) == 5)
local argent = sous[2] relancer() S.ACTION.evenements.auto = false voir('redémarrage : poches, place et argent gardés', sac(2) == 5 and sous[2] == argent and dernier(2, 'action:dealers')[3].passeurs.exact and livre())
local avant = coin('flamants') temps = temps + 2700 * 1000 tours(2) voir('le dealer change de coin, tous les jeux le savent', coin('flamants').x ~= avant.x and dernier(2, 'action:dealers')[3].flamants.x == coin('flamants').x)

-- ---------------------------------------------------------------- événements, sans mirage-monde
for i = 1, 3 do aller(i, { x = -2000 - i, y = -5000 }) joueurs[i].vie = 160 end
clic(2, 'alertes', 'lancer', 'tempete') voir('lancer : admins seulement', convars.vimp_weather == 'am_sunny')
clic(2, 'alertes', 'ajouter', nil, { nom = 'Chez moi' }) clic(2, 'alertes', 'mer') voir('abri et mer : admins seulement', not kvp.abris and not kvp.mer)
clic(1, 'alertes', 'lancer', 'pluie') clic(1, 'alertes', 'lancer', nil) clic(1, 'alertes', 'lancer', {}) voir('genre faux : refusé', convars.vimp_weather == 'am_sunny')
notes, recu = {}, {} clic(1, 'alertes', 'lancer', 'tempete')
voir('alerte au téléphone, avec le bon abri', note(2, 'Dans 2 min') and note(3, 'Centre Donovan Roeder') and dernier(2, 'action:evenement')[3].phase == 'alerte')
clic(1, 'alertes', 'lancer', 'seisme') voir('un seul événement à la fois', dit(1, 'déjà un événement'))
clic(2, 'alertes', 'abri') voir('trajet vers l’abri', dernier(2, 'action:gps')[3].x == -2124.0)
tours(100) voir('pendant l’alerte : aucun dégât, le ciel se couvre', joueurs[1].vie == 160 and convars.vimp_weather == 'am_overcast')
aller(1, { x = -2124, y = -5360 }) joueurs[3].auto = 9 C[2].dedans = true
des = {} tours(25) voir('la tempête commence', dernier(1, 'action:evenement')[3].phase == 'actif' and convars.vimp_weather == 'am_thunder_storm' and C[1].nat.SetWindSpeed[1] == 9.0)
S.GENRES.tempete.chance = 100 tours(25) voir('la foudre ne vise que qui est dehors', C[1].nat.ForceLightningFlashAtCoords and dernier(2, 'action:degats') and not dernier(1, 'action:degats') and not dernier(3, 'action:degats'))
voir('dans un bâtiment : aucun dégât', joueurs[2].vie == 160) C[2].dedans = false tours(21) voir('dehors : blessé', joueurs[2].vie == 150)
joueurs[2].vie = 29 tours(21) voir('jamais mortel', joueurs[2].vie == 29)
notes = {} tours(400) voir('fin : ciel et vent rendus, tout le monde prévenu', convars.vimp_weather == 'am_sunny' and C[1].nat.SetWindSpeed[1] == 1.5 and note(2, 'c’est fini') and dernier(1, 'action:evenement')[3] == false)
joueurs[3].auto = nil joueurs[2].vie = 160 aller(1, { x = -2000, y = -5000 })
-- Séisme
recu = {} clic(1, 'alertes', 'lancer', 'seisme') voir('séisme : le ciel ne change pas', convars.vimp_weather == 'am_sunny') aller(2, { x = -2124, y = -5360 }) tours(130)
voir('secousse chez tous, abrité non blessé', C[1].nat.ShakeGameplayCam and C[2].nat.ShakeGameplayCam and joueurs[1].vie == 155 and joueurs[2].vie == 160)
tours(6) voir('la caméra s’arrête', C[1].nat.StopGameplayCamShaking) local coups = combien(1, 'action:secousse') tours(80)
voir('quelques secousses, puis fin', combien(1, 'action:secousse') >= coups + 2 and combien(1, 'action:secousse') <= 7 and dernier(1, 'action:evenement')[3] == false)
-- Tornade
joueurs[1].vie = 160 aller(1, { x = 0, y = -20000 }) aller(2, { x = 0, y = -20000 }) aller(3, { x = 0, y = -20000 }) recu = {}
clic(1, 'alertes', 'lancer', 'tornade') des = { 1, 360, 0 } tours(122) local t = dernier(1, 'action:evenement')[3]
voir('la tornade part à 550 m et vient vers un joueur', math.abs(S.ACTION.plat(t, joueurs[1]) - 550) < 1 and t.dx > 6.9)
tours(40) voir('encore loin : aucun dégât', joueurs[1].vie == 160) aller(2, { x = 300, y = -20200 }) tours(40)
voir('elle passe : dégâts et souffle au centre, rien à côté', joueurs[1].vie < 160 and joueurs[1].vie >= 100 and joueurs[2].vie == 160 and C[1].nat.ApplyForceToEntityCenterOfMass and not C[2].nat.ApplyForceToEntityCenterOfMass)
voir('la colonne : vingt-quatre effets, déplacés et pas refaits', C[1].nat.fx == 24 and C[1].nat.SetParticleFxLoopedOffsets.fois > 20)
clic(1, 'alertes', 'arreter') tours(1) voir('l’admin arrête : tout est nettoyé', C[1].nat.RemoveParticleFx.fois == 24 and convars.vimp_weather == 'am_sunny')
-- Abri d'admin, console
clic(1, 'alertes', 'ajouter', nil, { nom = '  Cave "de"\n Léa  ' }) clic(3, 'alertes', 'ouvrir') voir('abri ajouté, nom nettoyé', dit(3, 'Tu es à l’abri') and dit(3, 'Cave de Léa'))
joueurs[3].z = 60 clic(3, 'alertes', 'ouvrir') voir('trente étages plus haut : pas à l’abri', not dit(3, 'Tu es à l’abri')) joueurs[3].z = 3
S.commande(2, { 'tempete' }) voir('commande : refusée à un joueur', convars.vimp_weather == 'am_sunny')
S.print = rien S.commande(0, { 'tempete' }) voir('commande : le serveur peut', convars.vimp_weather == 'am_overcast')
recu = {} relancer() S.ACTION.evenements.auto = false voir('redémarrage en pleine alerte : ciel rendu, plus d’événement', convars.vimp_weather == 'am_sunny' and not dernier(1, 'action:evenement')) clic(1, 'alertes', 'ouvrir') voir('abri toujours là', dit(1, 'Cave de Léa'))
clic(1, 'alertes', 'enlever', 9) clic(1, 'alertes', 'enlever', 1) voir('abri enlevé', dit(1, 'Abri enlevé'))
-- Tout seul
S.ACTION.evenements.auto = true recu = {} tours(2) local quand = tonumber(kvp.prochain) voir('le prochain est tiré entre 2 et 4 heures', quand > os.time() and quand <= os.time() + 14400)
temps = temps + 14400 * 1000 tours(2) voir('il arrive tout seul', dernier(1, 'action:evenement') and dernier(1, 'action:evenement')[3]) clic(1, 'alertes', 'arreter') S.ACTION.evenements.auto = false

-- ---------------------------------------------------------------- avec mirage-monde : chaque pays le sien
monde_la = true pays = { 'mariana', 'mariana', 'vice' } imposes, recu, notes = {}, {}, {}
clic(1, 'alertes', 'lancer', 'tempete') tours(2)
voir('le pays seulement : ciel de Mariana, rien en Vice', imposes[1][1] == 'mariana' and imposes[1][2] == 'am_overcast' and dernier(2, 'action:evenement') and not dernier(3, 'action:evenement') and not note(3, 'tempête') and convars.vimp_weather == 'am_sunny')
pays[3] = 'mariana' tours(2) voir('passer la frontière : prévenu et montré', dernier(3, 'action:evenement')[3].genre == 'tempete' and note(3, 'tempête'))
pays[2] = 'vice' tours(2) voir('en sortir : plus rien', dernier(2, 'action:evenement')[3] == false)
tours(120) voir('la tempête est imposée au pays', imposes[#imposes][2] == 'am_thunder_storm' and imposes[#imposes][3] >= 420)
S.print = rien S.commande(0, { 'stop', 'mariana' }) voir('fin : la météo d’avant revient', imposes[#imposes][2] == 'am_shower')

-- ---------------------------------------------------------------- mer lumineuse
local nuits = 0 for _ = 1, 200 do temps = temps + 86400 * 1000 if S.A.mer_ce_soir() then nuits = nuits + 1 end end
voir('certaines nuits seulement', nuits > 30 and nuits < 90) while S.A.mer_ce_soir() do temps = temps + 86400 * 1000 end
S.ACTION.evenements.auto = false
temps = temps + ((22 * 3600 - (os.time() + 3600) % 86400) % 86400) * 1000 while S.A.mer_ce_soir() do temps = temps + 86400 * 1000 end
tours(2) recu, notes = {}, {} pays = { 'mariana', 'vice', 'mariana' } C[1].fond, C[1].heure, C[2].fond, C[2].heure = true, 23, true, 23
clic(1, 'alertes', 'mer') tours(3) voir('allumée par l’admin : Mariana la voit, pas Vice', dernier(1, 'action:mer')[3] == true and not (dernier(2, 'action:mer') or {})[3] and note(1, 'Mer lumineuse') and not note(2, 'Mer lumineuse'))
voir('des lueurs dans l’eau la nuit, une seule annonce', C[1].nat.DrawLightWithRange and not C[2].nat.DrawLightWithRange and #notes == 2)
C[1].heure = 12 tours(2) C[1].nat.DrawLightWithRange = nil tours(2) voir('le jour : aucune lueur', not C[1].nat.DrawLightWithRange)
C[1].heure, C[1].fond = 23, false tours(3) voir('sur la terre : aucune lueur', not C[1].nat.DrawLightWithRange)
local soir = S.A.mer_ce_soir() temps = temps + 4 * 3600 * 1000 voir('après minuit : la même nuit', soir and S.A.mer_ce_soir()) relancer() S.ACTION.evenements.auto = false voir('redémarrage : toujours allumée', S.A.mer_ce_soir())
temps = temps + 24 * 3600 * 1000 local libre = S.A.mer_ce_soir() kvp.mer = nil relancer() S.ACTION.evenements.auto = false voir('le lendemain, le choix de l’admin ne compte plus', S.A.mer_ce_soir() == libre)

-- ---------------------------------------------------------------- écrire une mission
monde_la = false
local base = { x = 1000, y = 1000, z = 3 } local function a(id, x, y) aller(id, { x = 1000 + x, y = 1000 + (y or 0), z = 3 }) end
for i = 1, 3 do a(i, 0) joueurs[i].vie = 160 end
clic(2, 'defis', 'gerer') clic(2, 'defis', 'nouvelle', nil, { nom = 'Triche', prime = '5000' }) voir('écrire : admins seulement', not kvp.missions)
for _, p in ipairs({ '99999', '-5', '', 'abc', '5001' }) do clic(1, 'defis', 'nouvelle', nil, { nom = 'Faux', prime = p }) end clic(1, 'defis', 'nouvelle', nil, { nom = '   ', prime = '10' }) voir('récompense ou nom faux : refusés', not kvp.missions)
clic(1, 'defis', 'nouvelle', nil, { nom = 'La nuit noire', prime = '1001' }) voir('mission créée, fermée', pages[1].titre == 'La nuit noire')
clic(1, 'defis', 'basculer', 1) voir('sans étape : pas ouverte', dit(1, 'Ajoute d’abord'))
a(1, 500) clic(1, 'defis', 'ajouter', 'aller:1', { texte = 'Va au phare' }) clic(1, 'defis', 'ajouter', 'livrer:1') voir('livrer sans colis : refusé', dit(1, 'Pose d’abord'))
a(1, 600) clic(1, 'defis', 'ajouter', 'colis:1') a(1, 610) clic(1, 'defis', 'ajouter', 'livrer:1') voir('livraison collée au colis : refusée', dit(1, 'Trop près')) a(1, 900) clic(1, 'defis', 'ajouter', 'livrer:1')
clic(1, 'defis', 'ajouter', 'tuer:1', { nombre = '50' }) clic(1, 'defis', 'ajouter', 'tuer:1', {}) clic(1, 'defis', 'ajouter', 'tuer:1', { nombre = '3' }) clic(1, 'defis', 'ajouter', 'survivre:1', { nombre = '5' }) clic(1, 'defis', 'ajouter', 'survivre:1', { nombre = '20' })
voir('quatre étapes, nombres vérifiés', dit(1, '1. Aller') and dit(1, '2. Livrer') and dit(1, '3. Combattre : 3 ennemis') and dit(1, '4. Tenir : 20 s') and not dit(1, '5.'))
clic(2, 'defis', 'enlever', '1:1') clic(2, 'defis', 'supprimer', 1) clic(2, 'defis', 'basculer', 1) clic(2, 'defis', 'ouvrir') voir('un joueur n’y touche pas, et ne voit pas une mission fermée', dit(2, 'Pas encore de mission'))
clic(2, 'defis', 'creer', 1) voir('mission fermée : pas jouable', dit(2, 'n’existe plus'))
relancer() S.ACTION.evenements.auto = false clic(1, 'defis', 'modifier', 1) voir('redémarrage : la mission est gardée', dit(1, '4. Tenir : 20 s'))
clic(1, 'defis', 'basculer', 1) clic(1, 'defis', 'enlever', '1:1') voir('ouverte : on ne change plus les étapes', dit(1, 'Ferme d’abord') and dit(1, '1. Aller'))

-- ---------------------------------------------------------------- jouer à deux
for i = 1, 3 do a(i, 0) end local ville = caisses['e:ville']
clic(2, 'defis', 'creer', 1) voir('équipe créée, rien de pris encore', dit(2, 'Chef d’équipe') and caisses['e:ville'] == ville)
clic(1, 'defis', 'ouvrir') clic(1, 'defis', 'rejoindre', dit(1, 'La nuit noire').valeur) voir('un autre la rejoint', dit(1, 'Équipier') and dits[2]:find('Camille'))
clic(1, 'defis', 'partir') voir('seul le chef lance', caisses['e:missions'] == 0) clic(2, 'defis', 'partir') voir('départ : la récompense est mise de côté', caisses['e:missions'] == 1001 and caisses['e:ville'] == ville - 1001 and livre())
clic(3, 'defis', 'rejoindre', 1) voir('partie en route : on n’entre plus', dit(3, 'déjà partie')) clic(3, 'defis', 'rejoindre', {}) clic(3, 'defis', 'rejoindre', nil)
tours(1) voir('trajet et panneau dans les deux jeux', dernier(1, 'action:gps')[3].x == 1500.0 and C[2].ui['mirage-ui:mission'].texte == 'Va au phare')
a(1, 500) tours(1) voir('téléporté : l’étape ne passe pas', dernier(1, 'action:mission')[3].i == 1) a(1, 0) tours(4) a(1, 500) tours(1) voir('arrivé : étape suivante pour les deux', dernier(1, 'action:mission')[3].i == 2 and dernier(2, 'action:mission')[3].i == 2)
tours(3) joueurs[1].auto = 9 a(1, 600) tours(2) voir('en voiture : le colis ne se prend pas', not dernier(1, 'action:mission')[3].porteur and C[1].objets == 1 and C[1].marques == 1) joueurs[1].auto = nil tours(2)
voir('à pied : il le porte, chez tous', dernier(2, 'action:mission')[3].porteur == 1 and C[1].objets == 0 and dernier(1, 'action:gps')[3].x == 1900.0)
a(2, 900) tours(3) voir('l’autre arrive sans le colis : rien', dernier(2, 'action:mission')[3].i == 2)
a(1, 900) tours(2) voir('colis livré', dernier(1, 'action:mission')[3].i == 3) tours(2)
voir('trois ennemis dans chaque jeu', peds(1) == 3 and peds(2) == 3 and C[1].nat.TaskCombatPed)
lancer(S, 'action:mission:ko', 3, 3, 1) lancer(S, 'action:mission:ko', 1, 3, 9) lancer(S, 'action:mission:ko', 1, 3, 1.5) lancer(S, 'action:mission:ko', 1, 3, 'x') lancer(S, 'action:mission:ko', 1, 2, 1) voir('faux ennemis refusés', not next(dernier(1, 'action:mission')[3].morts))
a(1, 700) lancer(S, 'action:mission:ko', 1, 3, 1) voir('de loin : refusé', not next(dernier(1, 'action:mission')[3].morts)) a(1, 900)
lancer(S, 'action:mission:ko', 1, 3, 1) lancer(S, 'action:mission:ko', 1, 3, 2) lancer(S, 'action:mission:ko', 1, 3, 3) local m = dernier(1, 'action:mission')[3] voir('trois d’un coup : un seul compté', m.i == 3 and m.morts[1] and not m.morts[2])
voir('mis au sol chez l’un, enlevé chez les autres', peds(2) == 2) for _, c in pairs(C[2].corps) do c.mort = true end tours(4)
voir('l’équipier finit les autres : étape suivante', dernier(1, 'action:mission')[3].i == 4 and dernier(1, 'action:mission')[3].tenu)
a(1, 0) a(2, 0) tours(5) local tenu = dernier(1, 'action:mission')[3].tenu tours(5) voir('personne sur place : le temps s’arrête', dernier(1, 'action:mission')[3].tenu == tenu)
local s1, s2 = sous[1], sous[2] a(1, 900) a(2, 900) tours(10) voir('des ennemis attaquent pendant qu’on tient', peds(1) == 3) tours(12)
voir('réussi : partagé en parts égales, le dollar restant est rendu', sous[1] == s1 + 500 and sous[2] == s2 + 500 and caisses['e:missions'] == 0 and caisses['e:ville'] == ville - 1000 and livre())
voir('tout est rangé', dernier(1, 'action:mission')[3] == false and peds(1) == 0 and C[1].marques == 0 and C[1].ui['mirage-ui:mission'] == false)
lancer(S, 'action:mission:ko', 1, 4, 1) tours(3) clic(2, 'defis', 'creer', 1) voir('pas deux fois de suite', dit(2, 'Déjà faite') and livre())
relancer() S.ACTION.evenements.auto = false clic(2, 'defis', 'creer', 1) voir('même après un redémarrage', dit(2, 'Déjà faite'))

-- ---------------------------------------------------------------- abandons : l'argent revient toujours
temps = temps + 1801 * 1000 local function rendu() return caisses['e:missions'] == 0 and caisses['e:ville'] == ville - 1000 and livre() end
for i = 1, 3 do a(i, 0) end
local function partir(id, avec) clic(id, 'defis', 'creer', 1) if avec then clic(avec, 'defis', 'ouvrir') clic(avec, 'defis', 'rejoindre', dit(avec, 'La nuit noire').valeur) end clic(id, 'defis', 'partir') assert(caisses['e:missions'] == 1001, 'pas partie') end
partir(2) clic(2, 'defis', 'quitter') voir('abandon : récompense rendue', rendu())
partir(2) joueurs[2].vie = 0 tours(2) voir('à terre : ratée et rendue', rendu() and dits[2]:find('à terre')) joueurs[2].vie = 160
partir(2) lancer(S, 'playerDied', 0, 2, 0) voir('mort dite par le serveur : pareil', rendu())
partir(2) joueurs[2].cle = 'autre' tours(2) voir('changer de personnage : rendue', rendu()) joueurs[2].cle = 'p2'
partir(2) joueurs[2].empeche = true tours(2) voir('arrêté par la police : rendue', rendu()) joueurs[2].empeche = nil
partir(2) temps = temps + 2401 * 1000 tours(2) voir('trop tard : rendue', rendu())
partir(2) lancer(S, 'onResourceStop', 0, 'mirage-action') voir('arrêt de la ressource : rendue', rendu()) serveur() clients() tours(2) S.ACTION.evenements.auto = false
partir(2) serveur() clients() S.ACTION.evenements.auto = false voir('arrêt brutal : rendue au démarrage', rendu()) serveur() clients() tours(2) S.ACTION.evenements.auto = false voir('et pas deux fois', rendu())
clic(2, 'defis', 'creer', 1) tours(302) clic(2, 'defis', 'ouvrir') voir('équipe qui ne part pas : dissoute', not dit(2, 'Chef d’équipe') and rendu())
-- Le porteur s'en va : le colis tombe, l'équipe continue
partir(2, 3) tours(6) a(2, 500) tours(1) tours(3) a(2, 600) tours(2) a(2, 650) tours(1) voir('le chef porte le colis', dernier(3, 'action:mission')[3].porteur == 2)
S.source = 2 local j2 = joueurs[2] joueurs[2] = nil C[2] = nil lancer(S, 'playerDropped', 2) m = dernier(3, 'action:mission')[3] voir('il quitte le jeu : le colis tombe où il était', not m.porteur and m.colis.x == 1650 and caisses['e:missions'] == 1001)
clic(3, 'defis', 'ouvrir') voir('l’équipier devient chef', dit(3, 'Sacha').sous == 'Chef d’équipe') joueurs[2] = j2
a(3, 650) tours(9) voir('l’équipier le ramasse', dernier(3, 'action:mission')[3].porteur == 3) clic(3, 'defis', 'quitter') voir('dernier parti : rendue', rendu()) C[2] = nil clients() tours(2)
-- Caisse trop petite
local gros = caisses['e:ville'] - 500 caisses['e:ville'], caisses['e:commerce'] = 500, caisses['e:commerce'] + gros a(2, 0) clic(2, 'defis', 'creer', 1) clic(2, 'defis', 'partir') voir('caisse trop petite : pas de départ, aucune avance', dit(2, 'La caisse ne peut pas payer') and caisses['e:missions'] == 0 and livre()) clic(2, 'defis', 'quitter')
clic(1, 'defis', 'basculer', 1) clic(1, 'defis', 'payeur', 1) clic(1, 'defis', 'basculer', 1) local com = caisses['e:commerce'] partir(2) voir('autre payeur : les boutiques', caisses['e:commerce'] == com - 1001) clic(2, 'defis', 'quitter') voir('et c’est à elles qu’on rend', caisses['e:commerce'] == com)
-- Service, étranger, deux missions, supprimer
joueurs[2].service = true clic(2, 'defis', 'creer', 1) voir('en service : refusé', dit(2, 'service')) joueurs[2].service = false
monde_la = true pays[2] = 'vice' clic(2, 'defis', 'creer', 1) voir('à l’étranger : refusé par mirage-monde', dit(2, 'étranger')) monde_la = false
clic(2, 'defis', 'creer', 1) clic(2, 'defis', 'creer', 1) voir('une seule mission à la fois', dit(2, 'déjà une mission')) for _ = 1, 2 do clic(2, 'defis', 'quitter') end
clic(1, 'defis', 'supprimer', 1) voir('ouverte : pas supprimée', kvp.missions:find('nuit noire')) clic(1, 'defis', 'basculer', 1) clic(1, 'defis', 'supprimer', 1) clic(1, 'defis', 'nouvelle', nil, { nom = 'Autre', prime = '0' }) voir('supprimée, son numéro ne resert pas', not kvp.missions:find('nuit noire') and kvp.numero == '2')
clic(1, 'defis', 'ajouter', 'aller:2') clic(1, 'defis', 'basculer', 2) clic(2, 'defis', 'creer', 2) clic(2, 'defis', 'partir') tours(2) voir('récompense de 0 : jouable, sans argent', note(2, 'Réussi !') and caisses['e:missions'] == 0)
voir('aucun argent créé ni perdu', livre())
