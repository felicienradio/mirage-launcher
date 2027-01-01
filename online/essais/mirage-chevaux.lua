-- Essai hors jeu de mirage-chevaux : le vrai code, un faux jeu, un faux mirage-online, deux joueurs (et un troisième au loin).
-- Le faux jeu fait marcher les chevaux et porte les cavaliers accrochés. Il ne prouve ni les natives, ni le modèle, ni les poses.
local temps, kvp = 1000, {}
os.time = function() return 1796900000 + temps // 1000 end
local graine = 7
local hasard = setmetatable({ random = function(a, b) graine = (graine * 16807) % 2147483647 local f = graine / 2147483647 if not a then return f end if not b then a, b = 1, a end return a + math.floor(f * (b - a + 1)) end }, { __index = math })
local json = {}
local function enc(v) if type(v) == 'table' then local p, seq = {}, #v > 0 if seq then for i = 1, #v do p[i] = enc(v[i]) end else for k, x in pairs(v) do p[#p + 1] = ('%q:%s'):format(tostring(k), enc(x)) end end return (seq and '[' or '{') .. table.concat(p, ',') .. (seq and ']' or '}') end return type(v) == 'string' and ('%q'):format(v) or tostring(v) end
json.encode = enc
json.decode = function(s) if not s or s == '' then return nil end return assert(load('return ' .. s:gsub('%[', '{'):gsub('%]', '}'):gsub('("[^"]*"):', '[%1]=')))() end

local joueurs, sous, caisses = {}, {}, { ['e:chevaux'] = 0 }
for i, n in ipairs({ 'Camille', 'Nour', 'Sacha' }) do joueurs[i] = { nom = n, x = -1761 + i, y = 5858, z = 40, cle = 'p' .. i } sous[i] = 20000 end
joueurs[3].x = -4000
local pages, notes, recu, questions, dits, faits, monde = {}, {}, {}, {}, {}, {}, 'started'
local S, C
local vrai_modele = 'faux_cheval_du_banc'
local rien = function() end
local function monde_vide()
    local e = setmetatable({ evts = {}, fils = {}, retard = {}, net = {} }, { __index = function(_, k) local v = _G[k] if v == nil and type(k) == 'string' and k:match('^%u%l+%u') then return rien end return v end })
    e._G, e.json, e.math = e, json, hasard
    e.AddEventHandler = function(n, f) e.evts[n] = e.evts[n] or {} table.insert(e.evts[n], f) end
    e.RegisterNetEvent = function(n, f) e.net[n] = true if f then e.AddEventHandler(n, f) end end
    e.CreateThread = function(f) e.fils[#e.fils + 1] = { co = coroutine.create(f), a = temps } end
    e.Wait = function(ms) coroutine.yield(ms) end
    e.SetTimeout = function(ms, f) e.retard[#e.retard + 1] = { t = temps + ms, f = f } end
    e.GetGameTimer = function() return temps end
    e.GetCurrentResourceName = function() return 'mirage-chevaux' end
    e.GetResourceKvpString = function(k) return kvp[k] end
    e.SetResourceKvp = function(k, v) kvp[k] = v end
    e.print = function(t) error('le code a signalé : ' .. tostring(t)) end
    return e
end
local function lancer(e, n, src, ...) e.source = src for _, f in ipairs(e.evts[n] or {}) do f(...) end end
local function charger(e, f) assert(loadfile(f .. '.lua', 't', e))() end

-- La vraie carte des pays de mirage-monde.
local G = monde_vide() G.exports = rien G.MONDE = {} charger(G, 'mirage-monde/pays') charger(G, 'mirage-monde/frontieres')
local X = {}
function X:pays_a(x, y) return G.PAYS_A(x, y) end
function X:pays_de(id) local j = joueurs[id] return j and G.PAYS_A(j.x, j.y) end

local P = {}
function P:cle(id) return joueurs[id] and joueurs[id].cle end
function P:nom(id) return joueurs[id].nom end
function P:ou(id) local j = joueurs[id] return j and { x = j.x, y = j.y, z = j.z } end
function P:empeche(id) return joueurs[id] and joueurs[id].empeche or false end
function P:admin(id) return joueurs[id] and joueurs[id].admin or false end
function P:dire(id, t) dits[id] = t end
function P:dollars(n) return n .. ' $' end
function P:argent(id) return sous[id] end
function P:caisse(c) return caisses[c] end
function P:payer(id, c, n) assert(math.type(n) == 'integer' and n > 0 and caisses[c], 'paiement mal formé') if sous[id] < n then return false end sous[id] = sous[id] - n caisses[c] = caisses[c] + n return true end
-- Comme le vrai : une caisse vide est complétée par l'État. Le code ne doit jamais en arriver là.
function P:gagner(id, c, n) assert(math.type(n) == 'integer' and n > 0, 'gain mal formé') if caisses[c] < n then caisses[c] = n end caisses[c] = caisses[c] - n sous[id] = sous[id] + n return true end
function P:demander(id, _, suite) if questions[id] then return false end questions[id] = suite return true end
function P:appli(a) faits[a.cle] = true end
function P:montrer(id, _, p) pages[id] = p end
function P:prevenir(id, _, t, x) notes[#notes + 1] = { id, t, x } end

local function pos(n) local j = joueurs[n] if not j then error('pas d’entité') end return { x = j.x, y = j.y, z = j.z } end
local function serveur()
    S = monde_vide()
    S.exports = { ['mirage-online'] = P, ['mirage-monde'] = X }
    S.GetResourceState = function() return monde end
    S.GetPlayers = function() local l = {} for i in pairs(joueurs) do l[#l + 1] = tostring(i) end table.sort(l) return l end
    S.GetPlayerPed = function(i) return joueurs[i] and i or 0 end
    S.DoesPlayerExist = function(i) return joueurs[i] ~= nil end
    S.GetVehiclePedIsIn = function(p) return joueurs[p] and joueurs[p].auto or 0 end
    S.GetPlayerRoutingBucket = function(i) return joueurs[i] and joueurs[i].bulle or 0 end
    S.GetPlayerIdentifierByType = function(i) return 'p' .. i end
    S.TriggerClientEvent = function(n, vers, ...)
        assert(vers ~= -1, 'envoyé à toute la ville : ' .. n)
        recu[#recu + 1] = { vers, n, ... }
        local c = C[vers]
        if c then assert(c.net[n], 'évènement non déclaré : ' .. n) lancer(c, n, 65535, ...) end
    end
    charger(S, 'mirage-chevaux/donnees') S.A_TROUVER.modele, S.A_TROUVER.dico, S.A_TROUVER.clip = nil, nil, nil charger(S, 'mirage-chevaux/serveur')
end
local function client(i)
    local c = monde_vide()
    C[i] = c
    c.corps, c.touches, c.nat, c.lies, c.cmd, c.scenes = {}, {}, {}, {}, {}, {}
    c.PlayerId = function() return i end c.PlayerPedId = function() return i end
    c.GetPlayerServerId = function(p) return p end c.GetPlayerFromServerId = function(s) return joueurs[s] and s < 3 and s or -1 end
    c.GetPlayerPed = function(p) return p end
    c.GetEntityCoords = function(e) local b = c.corps[e] if b then return { x = b.x, y = b.y, z = b.z } end return pos(e) end
    c.GetEntityHeading = function(e) return c.corps[e] and c.corps[e].h or 0.0 end
    c.DoesEntityExist = function(e) return joueurs[e] ~= nil or c.corps[e] ~= nil end
    c.GetGroundZFor_3dCoord = function() return true, 39.0 end
    c.HasAnimDictLoaded = function() return true end
    c.IsRawKeyDown = function(k) return c.touches[k] or false end
    c.IsEntityDead = function(p) return p == i and joueurs[i].mort or false end
    c.IsEntityAttachedToEntity = function(a, b) return c.lies[a] == b end
    c.AttachEntityToEntity = function(a, b) assert(c.corps[b], 'accroché à rien') c.lies[a] = b end
    c.DetachEntity = function(a) c.lies[a] = nil end
    c.TaskPlayAnim = function(p, d, n) assert(p == i, 'pose jouée sur un autre') c.scenes[p] = d .. '/' .. n return true end
    c.TaskStartScenarioInPlaceHash = function(p, h) assert(p == i, 'pose jouée sur un autre') c.scenes[p] = h end
    c.ClearPedTasks = function(e) c.scenes[e] = nil if c.corps[e] then c.corps[e].va = nil end end
    c.TaskStandStill = function(e) c.corps[e].va = nil end
    c.TaskGoToCoordAnyMeans = function(e, x, y, z, a) assert(x == x and y == y and z == z and a >= 1 and a <= 3) c.corps[e].va = { x = x, y = y, v = ({ 2, 6, 13 })[a // 1 | 0] } end
    c.TaskFollowToOffsetOfEntity = function(e, q) c.corps[e].va = { suit = q, v = 6 } end
    c.SetEntityCoords = function(e, x, y, z) local b = c.corps[e] if b then b.x, b.y, b.z = x, y, z elseif e == i then joueurs[i].x, joueurs[i].y, joueurs[i].z = x, y, z + 1 end end
    c.SetEntityHeading = function(e, h) if c.corps[e] then c.corps[e].h = h end end
    local n = 100 * i
    c.CreatePed = function(_, m, x, y, z) if m ~= vrai_modele and m ~= 'un_passant' and m ~= 0x1234abcd5678ef01 then return 0 end n = n + 1 c.corps[n] = { m = m, x = x, y = y, z = z, h = 0.0 } return n end
    c.DeletePed = function(p) for a, b in pairs(c.lies) do assert(b ~= p, 'cheval enlevé sous son cavalier ' .. a) end c.corps[p] = nil end
    c.GetGamePool = function() return c.pnj and { 1, 2, 901, 902 } or { 1, 2 } end
    c.IsPedAPlayer = function(p) return p < 3 end c.IsPedHuman = function(p) return p == 901 or c.corps[p] and c.corps[p].m == 'un_passant' or false end
    c.GetEntityModel = function() return 0x1234abcd5678ef01 end
    c.RegisterCommand = function(q, f) c.cmd[q] = f end
    c.RegisterKeyMapping = function(_, _, _, k) c.cle_touche = k end
    c.TriggerServerEvent = function(nom, ...) assert(S.net[nom], nom) if not c.muet then lancer(S, nom, i, ...) end end
    c.TriggerEvent = function(nom, ...) recu[#recu + 1] = { i, nom, ... } end
    charger(c, 'mirage-chevaux/donnees') charger(c, 'mirage-chevaux/client')
end
local function clients() C = {} client(1) client(2) end
local function bouger(c, i, dt)
    for _, b in pairs(c.corps) do local v = b.va
        if v then
            local x, y = v.x, v.y
            if v.suit then x, y = joueurs[v.suit].x - 1, joueurs[v.suit].y - 1 end
            local dx, dy = x - b.x, y - b.y local d = math.sqrt(dx * dx + dy * dy) local pas = v.v * (v.v > 10 and c.dopage or 1) * dt
            if d <= pas then b.x, b.y = x, y else b.x, b.y, b.h = b.x + dx / d * pas, b.y + dy / d * pas, math.atan(-dx, dy) % (2 * math.pi) end
        end
    end
    local b = joueurs[i] and c.lies[i] and c.corps[c.lies[i]]
    if b then joueurs[i].x, joueurs[i].y, joueurs[i].z = b.x, b.y, b.z + 0.95 end
end
local function tours(sec) for _ = 1, math.floor(sec * 20) do
    temps = temps + 50
    for i, c in pairs(C) do bouger(c, i, 0.05) end
    for _, e in ipairs({ S, C[1], C[2] }) do
        local r = e.retard e.retard = {}
        for _, x in ipairs(r) do if temps >= x.t then x.f() else e.retard[#e.retard + 1] = x end end
        for k = #e.fils, 1, -1 do local f = e.fils[k]
            if temps >= f.a then local ok, ms = coroutine.resume(f.co) if not ok then error(ms) end f.a = temps + (ms or 0) if coroutine.status(f.co) == 'dead' then table.remove(e.fils, k) end end
        end
    end
end end
local function clic(id, action, valeur, champs) lancer(S, 'mirage:app:action', 0, id, 'chevaux', action, valeur, champs or {}) end
local function voir(quoi, v) if not v then error('ECHEC : ' .. quoi, 2) end print('ok ' .. quoi) end
local function dit(id, motif) for _, b in ipairs(pages[id].blocs) do if ((b.texte or '') .. '|' .. (b.titre or '')):find(motif, 1, true) then return b end end end
local function dernier(i, n) for k = #recu, 1, -1 do if recu[k][1] == i and recu[k][2] == n then return recu[k] end end end
local function nombre(i, n) local t = 0 for _, r in ipairs(recu) do if r[1] == i and r[2] == n then t = t + 1 end end return t end
local function chevaux(i) local n, b = 0 for _, x in pairs(C[i].corps) do n = n + 1 b = x end return n, b end
local function ordre(i, de) local r for _, x in ipairs(recu) do if x[1] == i and x[2] == 'chevaux:etat' and x[3] == de then r = x[4] end end return r and r.ordre or r end
local function repondre(id, oui) local q = questions[id] questions[id] = nil q(oui) end
local function ecart(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
local TOTAL = 60000
local function livre() local t = 0 for _, n in ipairs(sous) do t = t + n end for _, n in pairs(caisses) do t = t + n end return t == TOTAL end
local function aupres(r, i) joueurs[i or 1].x, joueurs[i or 1].y, joueurs[i or 1].z = S.RANCHS[r].x + (i or 1), S.RANCHS[r].y, 40 end

C = {} serveur() clients() tours(2)
voir('appli posée, touche J', faits.chevaux and C[1].cle_touche == 'J')
local bien = 0 for _, r in ipairs(S.RANCHS) do if G.PAYS_A(r.x, r.y) == 'kalaga' then bien = bien + 1 end end voir('les trois ranchs sont en Kalaga', bien == 3)
do local n = S.CHEVAUX.nord local bon = true for x = n.x1 + 10, n.x2, 250 do for y = n.y + 10, 9000, 250 do if G.PAYS_A(x, y) ~= 'kalaga' then bon = false end end end voir('la zone de secours est toute en Kalaga', bon) end

-- Sans modèle : rien n'est vendu
clic(1, 'ouvrir') voir('aucun cheval au départ', dit(1, 'pas encore de cheval')) voir('pas de réglages pour un joueur', not dit(1, 'Réglages'))
clic(1, 'page', 'ranch') voir('sans modèle : message clair', dit(1, 'n’ont pas encore de chevaux'))
clic(1, 'acheter', 1, { nom = 'Orage' }) tours(3) voir('sans modèle : rien de payé', sous[1] == 20000 and livre() and dit(1, 'n’ont pas encore'))

-- Réglages
clic(1, 'modele', nil, { modele = vrai_modele }) clic(1, 'page', 'admin') clic(1, 'pose', nil, { dico = 'a', clip = 'b' }) lancer(S, 'chevaux:releve', 1, vrai_modele) tours(3)
voir('réglages refusés à un joueur', not kvp.reglages and pages[1].titre ~= 'Réglages')
joueurs[2].admin = true clic(2, 'page', 'admin') voir('réglages ouverts à un admin', pages[2].titre == 'Réglages')
for _, m in ipairs({ '', 'a b', 'x;y', ('a'):rep(65) }) do clic(2, 'modele', nil, { modele = m }) end clic(2, 'modele', nil, {}) voir('noms de modèle faux refusés', not kvp.reglages and dit(2, 'bien écrit'))
clic(2, 'modele', nil, { modele = 'nexiste_pas' }) tours(3) voir('modèle que le jeu ne fabrique pas : pas gardé', not kvp.reglages and dit(2, 'ne fabrique pas'))
clic(2, 'modele', nil, { modele = 'un_passant' }) tours(3) voir('une personne n’est pas un cheval', not kvp.reglages)
C[2].corps[901] = { m = 'x', x = joueurs[2].x + 1, y = 5858, z = 40, h = 0 } C[2].corps[902] = { m = 'y', x = joueurs[2].x + 9, y = 5858, z = 40, h = 0 } C[2].pnj = true
clic(2, 'relever') tours(3) voir('relever l’animal proche, pas le passant', kvp.reglages and kvp.reglages:find('0x1234abcd5678ef01', 1, true) and dit(2, 'gardé')) C[2].corps, C[2].pnj = {}, nil
clic(2, 'modele', nil, { modele = vrai_modele }) tours(3) voir('modèle gardé', kvp.reglages:find(vrai_modele, 1, true)) voir('aucun cheval d’essai oublié', chevaux(2) == 0)

-- Acheter
clic(1, 'page', 'ranch') voir('trois chevaux à vendre', dit(1, 'Cheval de balade') and dit(1, 'Cheval de course'))
for _, n in ipairs({ '', '<b>x</b>', ('a'):rep(17) }) do clic(1, 'acheter', 1, { nom = n }) end clic(1, 'acheter', 1, {}) clic(1, 'acheter', 99, { nom = 'Orage' }) clic(1, 'acheter', 1.5, { nom = 'Orage' }) clic(1, 'acheter', 'x', { nom = 'Orage' }) tours(3) voir('noms et types faux refusés', sous[1] == 20000)
joueurs[1].x = -1900 clic(1, 'acheter', 1, { nom = 'Orage' }) tours(3) voir('loin du ranch : refusé', sous[1] == 20000 and dit(1, 'dans un ranch')) aupres(1)
clic(1, 'acheter', 1, { nom = 'Orage' }) joueurs[1].x = -1900 tours(3) voir('parti pendant l’essai : rien de payé', sous[1] == 20000) aupres(1)
C[1].muet = true clic(1, 'acheter', 1, { nom = 'Orage' }) lancer(S, 'chevaux:essai:fini', 1, 12, true) lancer(S, 'chevaux:essai:fini', 2, 12, true) tours(14) voir('jeu muet : rien de payé, et un message', sous[1] == 20000 and dit(1, 'Rien n’a été payé')) C[1].muet = nil
joueurs[1].empeche = true clic(1, 'acheter', 1, { nom = 'Orage' }) tours(3) voir('menotté : refusé', sous[1] == 20000) joueurs[1].empeche = nil
clic(1, 'acheter', 1, { nom = '  Éclair ' }) clic(1, 'acheter', 1, { nom = 'Double' }) voir('rien de payé avant l’essai', sous[1] == 20000) tours(3)
voir('acheté une seule fois : 2500 $', sous[1] == 17500 and livre() and pages[1].titre == 'Éclair' and caisses['e:chevaux'] == 2500)
clic(1, 'acheter', 3, { nom = 'Foudre' }) tours(3) voir('cheval de course : 15000 $', sous[1] == 2500 and livre())
clic(1, 'acheter', 2, { nom = 'Trop cher' }) tours(3) voir('sans argent : refusé', sous[1] == 2500 and dit(1, 'assez d’argent'))

-- Appeler
recu = {} clic(1, 'monter', 1) voir('monter sans l’appeler : refusé', dit(1, 'Appelle-le'))
clic(1, 'appeler', 1) tours(1) voir('il apparaît chez les deux', chevaux(1) == 1 and chevaux(2) == 1 and select(2, chevaux(2)).m == vrai_modele)
voir('il vient d’environ 30 m', ordre(1, 1) == 'vient' and ecart(select(2, chevaux(1)), joueurs[1]) > 15) voir('le joueur au loin ne reçoit rien', nombre(3, 'chevaux:etat') == 0)
voir('les autres ne reçoivent pas les réglages', dernier(2, 'chevaux:etat')[4].moi == nil and dernier(1, 'chevaux:etat')[4].moi == true)
clic(1, 'monter', 1) voir('pas monter pendant qu’il arrive', dit(1, 'Il arrive'))
tours(8) voir('il est arrivé et attend', ordre(1, 1) == 'attendre' and ecart(select(2, chevaux(1)), joueurs[1]) < 4 and ecart(select(2, chevaux(2)), joueurs[1]) < 4)

-- Monter, tricheries
lancer(S, 'chevaux:touche', 2, 1) voir('cheval d’un autre : refusé', dits[2] == 'Ce cheval n’est pas à toi.' and ordre(1, 1) == 'attendre')
dits[2] = nil tours(1) C[2].cmd.mirage_cheval() voir('même refus par la touche du jeu', dits[2] == 'Ce cheval n’est pas à toi.')
lancer(S, 'chevaux:ici', 2, joueurs[2].x, 5858, 40, 0, 3) lancer(S, 'chevaux:descendre', 2) clic(2, 'monter', 1) clic(2, 'rentrer', 1) voir('on ne commande pas le cheval d’un autre', ordre(1, 1) == 'attendre')
local x0 = joueurs[1].x joueurs[1].x = x0 + 12 clic(1, 'monter', 1) voir('trop loin pour monter', ordre(1, 1) == 'attendre' and dit(1, 'trop loin')) joueurs[1].x = x0
joueurs[1].z = 60 clic(1, 'monter', 1) voir('vingt mètres au-dessus : refusé', ordre(1, 1) == 'attendre') joueurs[1].z = 40
joueurs[1].empeche = true clic(1, 'monter', 1) voir('menotté : pas monter', ordre(1, 1) == 'attendre') joueurs[1].empeche = nil
joueurs[1].auto = 50 clic(1, 'monter', 1) voir('en voiture : pas monter', ordre(1, 1) == 'attendre') joueurs[1].auto = nil
C[1].cmd.mirage_cheval() tours(1.5) voir('monté avec la touche', ordre(1, 1) == 'monte')
voir('cavalier accroché chez lui et chez l’autre', C[1].lies[1] and C[2].lies[1] and C[2].corps[C[2].lies[1]]) voir('pose de repli, sur son propre personnage', C[1].scenes[1] == S.POSE_REPLI and not C[2].scenes[1])
clic(2, 'pose', nil, { dico = 'faux@dico', clip = 'faux_clip' }) tours(1) voir('la pose change pour un cavalier déjà en selle', C[1].scenes[1] == 'faux@dico/faux_clip' and C[1].lies[1])

-- Galoper
x0 = joueurs[1].y recu = {} C[1].touches[0x5A] = true tours(4) voir('au trot, il avance', joueurs[1].y - x0 > 15 and nombre(1, 'chevaux:etat') == 0)
C[1].touches[0x10] = true local y1 = joueurs[1].y tours(4) voir('au galop, plus vite', joueurs[1].y - y1 > 38)
voir('l’autre joueur voit le même cheval avancer', nombre(2, 'chevaux:pas') > 15 and ecart(select(2, chevaux(2)), joueurs[1]) < 12 and C[2].lies[1])
voir('quatre envois par seconde au plus', nombre(2, 'chevaux:pas') <= 8 * 4 + 2) voir('rien au joueur du lointain', nombre(3, 'chevaux:pas') == 0) voir('aucune chute sans tricher', dits[1] ~= 'Ton cheval s’est arrêté.')
C[1].touches[0x51] = true tours(1.5) C[1].touches[0x51] = nil tours(1) voir('il tourne à gauche', select(2, chevaux(1)).h > 0.5 and select(2, chevaux(1)).h < 4)
C[1].touches = {} tours(2) local a = pos(1) tours(2) voir('touche lâchée : il s’arrête', ecart(a, pos(1)) < 0.1)
clic(1, 'page', 'mien:1') local jauge for _, b in ipairs(pages[1].blocs) do if b.t == 'jauge' then jauge = b.valeur end end voir('jauge de souffle entamée : ' .. jauge, jauge < 100 and jauge > 85)

-- Positions fausses
recu = {} C[1].muet = true a = pos(1)
for _, v in ipairs({ { a.x + 500, a.y, a.z, 0, 3 }, { 0 / 0, a.y, a.z, 0, 1 }, { 'x', a.y, a.z, 0, 1 }, { a.x, a.y, a.z, 0, 9 }, { a.x, a.y, a.z, 1e9, 1 }, { a.x, a.y, a.z + 80, 0, 1 }, { a.x, a.y, a.z, 0, '1' }, {} }) do tours(0.3) lancer(S, 'chevaux:ici', 1, table.unpack(v, 1, 5)) end
voir('positions fausses jamais montrées aux autres', nombre(2, 'chevaux:pas') == 0) 
local loin = 0 for k = 1, 7 do tours(0.3) lancer(S, 'chevaux:ici', 1, a.x + 4 * k, a.y, a.z - 1, 0, 2) end for _, q in ipairs(recu) do if q[1] == 2 and q[2] == 'chevaux:pas' then loin = math.max(loin, q[4] - a.x) end end voir('un cheval qui part sans son cavalier est arrêté à 15 m', loin > 0 and loin <= 15) recu = {}
tours(0.3) for _ = 1, 10 do lancer(S, 'chevaux:ici', 1, a.x, a.y, a.z - 1, 0, 0) end voir('dix envois d’un coup : un seul passe', nombre(2, 'chevaux:pas') == 1)
dits[1] = nil joueurs[1].x = a.x + 90 C[1].corps[C[1].lies[1]].x = a.x + 90 tours(1.2) voir('un saut : le serveur fait descendre', ordre(1, 1) == 'attendre' and dits[1] == 'Ton cheval s’est arrêté.') voir('et le cheval reste où il était', math.abs(dernier(1, 'chevaux:etat')[4].la.x - a.x) < 1)
C[1].muet = nil tours(6) voir('cavalier décroché partout', not C[1].lies[1] and not C[2].lies[1]) voir('la pose s’arrête', not C[1].scenes[1])
tours(5) clic(1, 'appeler', 1) tours(18) clic(1, 'monter', 1) tours(1) voir('il revient et on remonte', ordre(1, 1) == 'monte') dits[1] = nil
C[1].dopage = 4 C[1].touches = { [0x5A] = true, [0x10] = true } tours(6) voir('cheval trop rapide : arrêté', ordre(1, 1) == 'attendre' and dits[1] == 'Ton cheval s’est arrêté.') C[1].dopage = 1 C[1].touches = {} tours(5)
clic(1, 'appeler', 1) tours(18) clic(1, 'monter', 1) tours(1) dits[1] = nil C[1].dopage = 2.9 C[1].touches = { [0x5A] = true, [0x10] = true } tours(1.5) voir('un peu trop vite une seconde : toléré', ordre(1, 1) == 'monte') tours(5) voir('un peu trop vite longtemps : arrêté', ordre(1, 1) == 'attendre' and dits[1] == 'Ton cheval s’est arrêté.') C[1].dopage = 1 C[1].touches = {} tours(5)

-- L'essoufflement
clic(1, 'appeler', 1) tours(18) clic(1, 'monter', 1) tours(1) C[1].touches = { [0x5A] = true, [0x10] = true, [0x51] = true } dits[1] = nil
local garde = 0 while dits[1] ~= 'Ton cheval est essoufflé.' and garde < 150 do tours(1) garde = garde + 1 assert(ordre(1, 1) == 'monte', 'tombé') end
voir('essoufflé après ' .. garde .. ' s de galop', garde > 70 and garde < 110) joueurs[2].x, joueurs[2].y = joueurs[1].x + 20, joueurs[1].y tours(3) recu = {} tours(5) voir('il ne galope plus, sans tomber', dernier(2, 'chevaux:pas')[8] == 2 and dits[1] == 'Ton cheval est essoufflé.')
C[1].touches = { [0x53] = true } tours(16) voir('il reprend son souffle', dernier(1, 'chevaux:souffle')[3] == false) C[1].touches = {}

-- Descendre
tours(1) C[1].cmd.mirage_cheval() tours(1) voir('descendre avec la touche', ordre(1, 1) == 'attendre' and not C[1].lies[1] and not C[1].scenes[1]) voir('à côté du cheval, au sol', ecart(joueurs[1], select(2, chevaux(1))) < 4 and math.abs(joueurs[1].z - 40) < 0.2)
clic(1, 'suivre', 1) joueurs[1].x = joueurs[1].x + 18 tours(5) voir('suis-moi', ordre(1, 1) == 'suivre' and ecart(joueurs[1], select(2, chevaux(1))) < 4 and ecart(joueurs[1], select(2, chevaux(2))) < 4)
clic(1, 'attendre', 1) joueurs[1].x = joueurs[1].x + 30 tours(4) voir('attends', ordre(1, 1) == 'attendre' and ecart(joueurs[1], select(2, chevaux(1))) > 25) joueurs[1].x = joueurs[1].x - 30 tours(1)
clic(1, 'monter', 1) tours(1) joueurs[1].empeche = true tours(1.5) voir('mort ou menotté : il descend', ordre(1, 1) == 'attendre' and not C[1].lies[1]) joueurs[1].empeche = nil
tours(1) clic(1, 'monter', 1) tours(1) joueurs[1].mort = true tours(0.5) voir('chute vue par le jeu : il descend', ordre(1, 1) == 'attendre' and not C[1].lies[1]) joueurs[1].mort = nil
tours(1) clic(1, 'monter', 1) tours(1) joueurs[1].auto = 50 tours(1.5) voir('dans une voiture : il descend', ordre(1, 1) == 'attendre') joueurs[1].auto = nil

-- Qui voit quoi
aupres(1) tours(5) clic(1, 'appeler', 1) tours(12) joueurs[2].x, joueurs[2].y = -4000, 5858 tours(2) voir('l’autre s’éloigne : cheval enlevé chez lui', chevaux(2) == 0 and ordre(2, 1) == false) recu = {}
clic(1, 'monter', 1) tours(1) C[1].touches = { [0x5A] = true } tours(3) C[1].touches = {} voir('plus rien ne lui est envoyé', nombre(2, 'chevaux:pas') == 0 and nombre(2, 'chevaux:etat') == 0)
joueurs[2].x, joueurs[2].y = joueurs[1].x + 20, joueurs[1].y tours(2) voir('arrivé tard : il voit le cheval et son cavalier', chevaux(2) == 1 and C[2].lies[1] and ecart(select(2, chevaux(2)), joueurs[1]) < 3)
C[2] = nil client(2) tours(2) voir('jeu relancé : il le revoit', chevaux(2) == 1 and C[2].lies[1])
joueurs[2].bulle = 9 tours(2) voir('dans une maison : il ne le voit plus', chevaux(2) == 0) joueurs[2].bulle = nil tours(2)

-- Sortie de Kalaga
clic(1, 'descendre', 1) tours(5) joueurs[1].x, joueurs[1].y = -1761, 5700 clic(1, 'appeler', 1) tours(14) clic(1, 'monter', 1) tours(1) voir('en selle près de la frontière', ordre(1, 1) == 'monte')
notes = {} dits[1] = nil C[1].touches = { [0x53] = nil, [0x51] = true, [0x5A] = true } for _ = 1, 60 do tours(1) local h = C[1].lies[1] and C[1].corps[C[1].lies[1]].h if not h then break end C[1].touches[0x51] = math.abs(h - math.pi) > 0.5 or nil end C[1].touches = {} tours(1)
voir('sorti de Kalaga : descendu, cheval rentré', chevaux(1) == 0 and chevaux(2) == 0 and not C[1].lies[1] and notes[1] and notes[1][3]:find('Kalaga') and G.PAYS_A(joueurs[1].x, joueurs[1].y) ~= 'kalaga')
tours(5) clic(1, 'appeler', 1) voir('pas d’appel hors de Kalaga', dit(1, 'restent en Kalaga') and chevaux(1) == 0)
aupres(1) monde = 'missing' tours(5) clic(1, 'appeler', 1) tours(10) voir('sans mirage-monde : marche au nord', ordre(1, 1) == 'attendre') joueurs[1].y = 5500 tours(5) voir('sans mirage-monde : pas au sud', chevaux(1) == 0) monde = 'started'
aupres(1) tours(5) clic(1, 'appeler', 1) tours(10) notes = {} joueurs[1].x = joueurs[1].x + 500 tours(2) voir('oublié trop loin : il rentre', chevaux(2) == 0 and notes[1][3]:find('trop loin'))

-- Deux cavaliers, deux chevaux
aupres(1) aupres(1, 2) clic(2, 'acheter', 1, { nom = 'Nuage' }) tours(5) voir('le deuxième joueur achète', sous[2] == 17500 and livre())
clic(1, 'appeler', 2) clic(2, 'appeler', 1) tours(8) voir('deux chevaux chez chacun', chevaux(1) == 2 and chevaux(2) == 2) C[1].cmd.mirage_cheval() C[2].cmd.mirage_cheval() tours(1.5)
voir('chacun sur le sien, vu des deux côtés', C[1].lies[1] and C[1].lies[2] and C[1].lies[1] ~= C[1].lies[2] and C[2].lies[1] and C[2].lies[2] and C[2].lies[1] ~= C[2].lies[2])
C[2].cmd.mirage_cheval() tours(6) clic(1, 'appeler', 1) voir('changer de cheval en selle', ordre(1, 1) == 'vient') tours(8) voir('un seul cheval dehors par joueur', chevaux(1) == 2 and not C[1].lies[1])

-- Changer de personnage
joueurs[1].cle = 'autre' tours(1.5) voir('autre personnage : le cheval rentre', chevaux(1) == 1 and chevaux(2) == 1) clic(1, 'ouvrir') voir('et il n’en a pas', dit(1, 'pas encore de cheval')) joueurs[1].cle = 'p1'
clic(2, 'rentrer', 1) tours(1) voir('rentré à l’écurie', chevaux(1) == 0 and chevaux(2) == 0)

-- Vendre
joueurs[1].x = -1900 clic(1, 'vendre', 1) voir('vendre loin d’un ranch : refusé', not questions[1]) aupres(1)
local plein = caisses['e:chevaux'] caisses['e:chevaux'] = 100 TOTAL = TOTAL - plein + 100 clic(1, 'vendre', 1) voir('caisse vide : pas d’argent créé', not questions[1] and dit(1, 'pas assez d’argent') and livre()) caisses['e:chevaux'] = plein TOTAL = TOTAL + plein - 100
local s0 = sous[1] clic(1, 'vendre', 1) repondre(1, false) voir('vente refusée : rien', sous[1] == s0)
clic(1, 'vendre', 1) caisses['e:chevaux'] = 100 repondre(1, true) voir('caisse vidée entre-temps : rien', sous[1] == s0) caisses['e:chevaux'] = plein
clic(1, 'vendre', 1) local suite = questions[1] repondre(1, true) suite(true) voir('vendu 1250 $, une seule fois', sous[1] == s0 + 1250 and livre()) clic(1, 'ouvrir') voir('il lui reste Foudre', dit(1, 'Foudre') and not dit(1, 'Éclair'))
clic(1, 'nommer', 1, { nom = '<x>' }) clic(1, 'nommer', 1, { nom = 'Tempête' }) voir('renommé', pages[1].titre == 'Tempête')
sous[1] = sous[1] + 90000 TOTAL = TOTAL + 90000 for i = 1, 4 do clic(1, 'acheter', 1, { nom = 'Bis ' .. i }) tours(3) end clic(1, 'ouvrir') voir('trois chevaux au plus', dit(1, 'Bis 2') and not dit(1, 'Bis 3') and livre())
clic(1, 'gps', 1) voir('trajet vers un ranch', dernier(1, 'mirage:gps')[3].x == -1761) clic(1, 'gps', 99) clic(1, 'gps', 'x') clic(1, 'gps') clic(1, 'page', {}) clic(1, 'vendre', 99) voir('valeurs fausses sans effet', not questions[1])

-- Redémarrage
tours(5) clic(1, 'appeler', 1) tours(8) clic(1, 'monter', 1) tours(1) voir('en selle avant le redémarrage', C[1].lies[1]) s0 = sous[1]
for i = 1, 2 do lancer(C[i], 'onResourceStop', 0, 'mirage-chevaux') end voir('arrêt : aucun cheval ni cavalier oublié', chevaux(1) == 0 and chevaux(2) == 0 and not C[1].lies[1] and not C[2].lies[1] and not C[1].scenes[1])
lancer(S, 'onResourceStop', 0, 'mirage-chevaux') recu = {} C = {} serveur() clients() tours(2)
clic(1, 'ouvrir') voir('redémarrage : ses trois chevaux', dit(1, 'Tempête') and dit(1, 'Bis 1') and dit(1, 'Bis 2') and sous[1] == s0) clic(1, 'appeler', 1) tours(8) clic(1, 'monter', 1) tours(1) voir('modèle et pose gardés', ordre(1, 1) == 'monte' and C[1].scenes[1] == 'faux@dico/faux_clip')
kvp['chevaux:p2'] = '{"t":"dragon"}' lancer(S, 'mirage-perso:efface', 0, 2, 1) voir('personnage effacé : ses chevaux aussi', kvp['chevaux:p2'] == '') clic(2, 'ouvrir') voir('et l’appli est vide', dit(2, 'pas encore de cheval'))
S.source = 1 joueurs[1].cle = nil lancer(S, 'playerDropped', 1) joueurs[1] = nil C[1].fils = {} C[1].corps, C[1].lies = {}, {} tours(2) voir('joueur parti en selle : cheval enlevé chez les autres', chevaux(2) == 0)
voir('aucun argent créé ni perdu', livre())
