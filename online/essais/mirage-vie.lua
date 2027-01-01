-- Essai hors jeu de mirage-vie : le vrai code, un faux jeu, un faux mirage-online, deux joueurs (et un troisième au loin).
local temps, kvp = 1000, {}
-- Le niveau d'essence de départ est tiré au hasard : fixé ici, sinon un réservoir presque plein refuse parfois 10 litres.
math.random = function(a, b) if not a then return 0.5 end return b and (a + b) // 2 or (a + 1) // 2 end
os.time = function() return 1796900000 + temps // 1000 end
local json = {}
local function enc(v) if type(v) == 'table' then local p, seq = {}, #v > 0 if seq then for i = 1, #v do p[i] = enc(v[i]) end else for k, x in pairs(v) do p[#p + 1] = ('%q:%s'):format(tostring(k), enc(x)) end end return (seq and '[' or '{') .. table.concat(p, ',') .. (seq and ']' or '}') end return type(v) == 'string' and ('%q'):format(v) or tostring(v) end
json.encode = enc
json.decode = function(s) if not s or s == '' then return nil end return assert(load('return ' .. s:gsub('%[', '{'):gsub('%]', '}'):gsub('("[^"]*"):', '[%1]=')))() end
local joueurs, autos, sous, caisses, faits = {}, {}, {}, { ['e:essence'] = 0, ['e:animaux'] = 0 }, {}
for i, n in ipairs({ 'Camille', 'Nour', 'Sacha' }) do joueurs[i] = { nom = n, x = 0 + i, y = 0, z = 3, cle = 'p' .. i } sous[i] = 20000 end
joueurs[3].x = 5000
local pages, notes, recu, questions, dits = {}, {}, {}, {}, {}
local S, C
local rien = function() end
local function monde()
    local e = setmetatable({ evts = {}, fils = {}, retard = {} }, { __index = function(_, k) local v = _G[k] if v == nil and type(k) == 'string' and k:match('^%u%l+%u') then return rien end return v end })
    e._G, e.json = e, json
    e.AddEventHandler = function(n, f) e.evts[n] = e.evts[n] or {} table.insert(e.evts[n], f) end
    e.RegisterNetEvent = function(n, f) e.net = e.net or {} e.net[n] = true if f then e.AddEventHandler(n, f) end end
    e.CreateThread = function(f) e.fils[#e.fils + 1] = { co = coroutine.create(f), a = temps } end
    e.Wait = function(ms) coroutine.yield(ms) end
    e.SetTimeout = function(ms, f) e.retard[#e.retard + 1] = { t = temps + ms, f = f } end
    e.GetGameTimer = function() return temps end
    e.GetCurrentResourceName = function() return 'mirage-vie' end
    e.GetResourceKvpString = function(k) return kvp[k] end
    e.SetResourceKvp = function(k, v) kvp[k] = v end
    e.print = function(t) error('le code a signalé : ' .. tostring(t)) end
    return e
end
local function lancer(e, n, src, ...) e.source = src for _, f in ipairs(e.evts[n] or {}) do f(...) end end
local P = {}
function P:cle(id) return joueurs[id] and joueurs[id].cle end
function P:nom(id) return joueurs[id].nom end
function P:ou(id) local j = joueurs[id] return j and { x = j.x, y = j.y, z = j.z } end
function P:empeche(id) return joueurs[id] and joueurs[id].empeche or false end
function P:dire(id, t) dits[id] = t if t:find('^Panne sèche') or t:find('^Essence :') then notes[#notes + 1] = { id, 'essence', t } end end
function P:dollars(n) return n .. ' $' end
function P:argent(id) return sous[id] end
function P:payer(id, c, n) assert(math.type(n) == 'integer' and n > 0 and caisses[c], 'paiement mal formé') if sous[id] < n then return false end sous[id] = sous[id] - n caisses[c] = caisses[c] + n return true end
function P:demander(id, q, suite) if questions[id] then return false end questions[id] = suite return true end
function P:appli(a) faits[a.cle] = true end
function P:montrer(id, cle, p) pages[id] = p end
function P:prevenir(id, cle, t) notes[#notes + 1] = { id, cle, t } end
local function pos(n) local j = joueurs[n] or autos[n] if not j then error('pas d’entité') end return { x = j.x, y = j.y, z = j.z } end
local function charger(e, f) assert(loadfile('mirage-vie/' .. f .. '.lua', 't', e))() end
local function serveur()
    S = monde()
    S.exports = { ['mirage-online'] = P }
    S.GetPlayers = function() local l = {} for i in pairs(joueurs) do l[#l + 1] = tostring(i) end return l end
    S.GetPlayerPed = function(i) return joueurs[i] and i or 0 end
    S.DoesPlayerExist = function(i) return joueurs[i] ~= nil end
    S.DoesEntityExist = function(n) return joueurs[n] ~= nil or autos[n] ~= nil end
    S.GetEntityCoords = pos
    S.GetEntitySpeed = function(n) return autos[n] and autos[n].v or 0 end
    S.GetVehiclePedIsIn = function(p) return joueurs[p] and joueurs[p].auto or 0 end
    S.GetPedInVehicleSeat = function(v) for i, j in pairs(joueurs) do if j.auto == v and not j.passager then return i end end return 0 end
    S.GetVehicleNumberPlateText = function(v) return autos[v].plaque end
    S.TriggerClientEvent = function(n, vers, ...)
        for i, c in ipairs(C) do if vers == -1 or vers == i then recu[#recu + 1] = { i, n, ... } assert(c.net[n], 'évènement non déclaré : ' .. n) lancer(c, n, 65535, ...) end end
    end
    for _, f in ipairs({ 'donnees', 'stations', 'animations_serveur', 'essence_serveur', 'animaux_serveur' }) do charger(S, f) end
end
local function clients()
    C = {}
    for i = 1, 2 do
        local c = monde()
        C[i] = c
        c.corps, c.touches, c.nat = {}, {}, {}
        c.PlayerId = function() return i end c.PlayerPedId = function() return i end
        c.GetPlayerServerId = function(p) return p end c.GetPlayerFromServerId = function(s) return joueurs[s] and s < 3 and s or -1 end
        c.GetPlayerPed = function(p) return p end
        c.GetEntityCoords = function(e) if c.corps[e] then return c.corps[e] end return pos(e) end
        c.GetEntityHeading = function() return 0.0 end
        c.DoesEntityExist = function(e) return joueurs[e] ~= nil or autos[e] ~= nil or c.corps[e] ~= nil end
        c.IsPedInAnyVehicle = function(p) return joueurs[p] ~= nil and joueurs[p].auto ~= nil end
        c.GetVehiclePedIsIn = S.GetVehiclePedIsIn c.GetPedInVehicleSeat = S.GetPedInVehicleSeat
        c.NetworkGetEntityFromNetworkId = function(n) return autos[n] and n or 0 end
        c.GetEntityModel = function(v) return v end
        local function de(p) local j = joueurs[p] return j and autos[j.auto] and autos[j.auto].genre end
        c.IsPedInAnyBoat = function(p) return de(p) == 'bateau' end c.IsPedOnAnyBike = function(p) return de(p) == 'moto' or de(p) == 'velo' end
        c.GetHeliMainRotorHealth = function(v) return autos[v].genre == 'helico' and 1000.0 or 0.0 end c.AreWingsOfPlaneIntact = function(v) return autos[v].genre == 'avion' end
        c.GetVehicleFuelState = function(v) return autos[v].genre ~= 'velo' and { capacity = 60 } or nil end
        c.IsPedMale = function(p) return p == 1 end
        c.HasAnimDictLoaded = function() return true end
        c.IsRawKeyDown = function(k) return c.touches[k] end
        c.GetEntityHealth = function() return 160 end
        for _, n in ipairs({ 'TaskStartScenarioInPlaceHash', 'TaskPlayAnim', 'ClearPedTasks', 'SetVehicleEngineOn', 'SetVehicleFuelFraction', 'ApplyDamageToPed', 'TaskFollowToOffsetOfEntity', 'TaskStandStill', 'TaskGoToEntity', 'TaskCombatPed', 'AttachEntityToEntity', 'DetachEntity' }) do c[n] = function(...) c.nat[n] = { ... } c.nat[n].fois = (c.nat[n].fois or 0) + 1 end end
        c.SetEntityCoords = function(e, x, y, z) if c.corps[e] then c.corps[e].x, c.corps[e].y, c.corps[e].z = x, y, z end c.nat.SetEntityCoords = { e, x, y, z } end
        local n = 100 * i
        c.CreatePed = function(_, m, x, y, z) n = n + 1 c.corps[n] = { m = m, x = x, y = y, z = z } return n end
        c.DeletePed = function(p) c.corps[p] = nil end
        c.GetGamePool = function() return c.pnj and { 1, 2, 901 } or { 1, 2 } end
        c.IsPedAPlayer = function(p) return p < 3 end c.IsPedHuman = function(p) return p == 901 end
        c.IsPedInCombat = function(p) return p == 901 and c.pnj == 'combat' end
        c.TriggerServerEvent = function(nom, ...) assert(S.net[nom], nom) lancer(S, nom, i, ...) end
        c.TriggerEvent = function(nom, ...) recu[#recu + 1] = { i, nom, ... } end
        for _, f in ipairs({ 'donnees', 'stations', 'animations_client', 'essence_client', 'animaux_client' }) do charger(c, f) end
    end
end
local function tours(sec) for _ = 1, sec * 4 do
    temps = temps + 250
    for _, j in pairs(joueurs) do if j.auto and autos[j.auto] then local a = autos[j.auto] j.x, j.y, j.z = a.x, a.y, a.z end end
    for _, e in ipairs({ S, C[1], C[2] }) do
        local r = e.retard e.retard = {}
        for _, x in ipairs(r) do if temps >= x.t then x.f() else e.retard[#e.retard + 1] = x end end
        for i = #e.fils, 1, -1 do local f = e.fils[i]
            if temps >= f.a then local ok, ms = coroutine.resume(f.co) if not ok then error(debug and debug.traceback and debug.traceback(f.co, ms) or ms) end f.a = temps + (ms or 0) if coroutine.status(f.co) == 'dead' then table.remove(e.fils, i) end end
        end
    end
end end
local function pompe(id, v) lancer(S, 'vie:pompe', id, v) end
local function aide(i) for k = #recu, 1, -1 do if recu[k][1] == i and recu[k][2] == 'vie:pompe:aide' then return recu[k][3] and recu[k][3].nom .. ' ' .. recu[k][3].aide or '' end end return '' end
local function clic(id, app, action, valeur, champs) lancer(S, 'mirage:app:action', 0, id, app, action, valeur, champs or {}) end
local function voir(quoi, v) if not v then error('ECHEC : ' .. quoi, 2) end print('ok ' .. quoi) end
local function dit(id, motif) for _, b in ipairs(pages[id].blocs) do if (b.texte or b.titre or ''):find(motif, 1, true) then return b end end end
local function dernier(i, n) for k = #recu, 1, -1 do if recu[k][1] == i and recu[k][2] == n then return recu[k] end end end
local total = 0 for _, n in ipairs(sous) do total = total + n end
local function livre() local t = 0 for _, n in ipairs(sous) do t = t + n end for _, n in pairs(caisses) do t = t + n end return t == total end
C = {} serveur() clients() tours(2)
voir('deux applis posées, l’essence est à l’écran', faits.animations and not faits.essence and faits.animaux)

-- Animations
clic(1, 'animations', 'ouvrir') voir('menu des animations', #pages[1].blocs >= 7)
clic(1, 'animations', 'jouer', 'hiphop') tours(1)
voir('le scénario part, avec le bon code', C[1].nat.TaskStartScenarioInPlaceHash[2] == 0x2D4B22B4)
C[1].nat.ClearPedTasks = nil C[1].touches[0x5A] = true tours(1) C[1].touches = {}
voir('bouger arrête', C[1].nat.ClearPedTasks)
C[2].nat = {} clic(2, 'animations', 'jouer', 'velo') tours(1) voir('animation d’homme refusée à une femme', not C[2].nat.TaskStartScenarioInPlaceHash)
clic(2, 'animations', 'jouer', 'etirer') tours(1) voir('variante femme', C[2].nat.TaskStartScenarioInPlaceHash[2] == 0x65591ABB)
C[1].nat = {} joueurs[1].empeche = true clic(1, 'animations', 'jouer', 'rock') tours(1) joueurs[1].empeche = nil voir('menotté : refusé', not C[1].nat.TaskStartScenarioInPlaceHash)
clic(1, 'animations', 'jouer', 'truc') clic(1, 'animations', 'jouer', {}) clic(1, 'animations', 'page', 12) clic(1, 'animations', 'inviter', 'battle:1') clic(1, 'animations', 'inviter', 'battle:99') voir('valeurs fausses sans effet', not questions[1] and not questions[2])
clic(1, 'animations', 'inviter', 'battle:3') voir('à deux : trop loin refusé', not questions[3])
clic(1, 'animations', 'inviter', 'battle:2') voir('à deux : question posée', questions[2])
C[1].nat, C[2].nat = {}, {} local q = questions[2] questions[2] = nil q(false) tours(1) voir('à deux : non, rien ne part', not C[2].nat.TaskStartScenarioInPlaceHash)
clic(1, 'animations', 'inviter', 'etreinte:2') q = questions[2] questions[2] = nil joueurs[2].x = 40 q(true) tours(1) voir('parti entre-temps : rien', not C[2].nat.TaskPlayAnim) joueurs[2].x = 2
clic(1, 'animations', 'inviter', 'couple:2') q = questions[2] questions[2] = nil q(true) tours(1)
voir('à deux : chacun sa part', C[1].nat.TaskPlayAnim[2]:find('jason') and C[2].nat.TaskPlayAnim[2]:find('lucia'))
voir('l’un en face de l’autre', math.abs(dernier(2, 'vie:anim')[3].cap - dernier(1, 'vie:anim')[3].cap - math.pi) < 1e-6 and math.abs(C[2].nat.SetEntityCoords[2] - 2) < 1e-6)
C[2].nat.ClearPedTasks = nil C[1].touches[0x20] = true tours(1) C[1].touches = {} voir('l’un bouge, l’autre s’arrête', C[2].nat.ClearPedTasks)

-- Essence
local st = S.STATIONS.auto[1]
autos[50] = { x = 0, y = 0, z = 3, v = 0, plaque = 'AB123', genre = 'auto' }
joueurs[1].auto = 50 tours(3)
local function niveau(i) local r = dernier(i or 1, 'vie:essence') return r and r[4], r and r[5] end
local n0 = niveau() voir('niveau envoyé au conducteur', n0 and n0 >= .4 and n0 <= .91 and C[1].nat.SetVehicleFuelFraction)
autos[50].x = 5000 tours(2) voir('téléporté : rien de brûlé', math.abs(niveau() - n0) < .01)
for _ = 1, 100 do autos[50].x = autos[50].x + 30 tours(1) end
local n1 = niveau() voir('3 km : le niveau baisse', n0 - n1 > .02 and n0 - n1 < .06)
autos[50].plaque = 'NEUF1' tours(12) voir('changer de plaque ne remplit pas', math.abs(niveau() - n1) < .01) autos[50].plaque = 'AB123' tours(2)
lancer(S, 'vie:essence:genre', 1, 'fusee') lancer(S, 'vie:essence:genre', 1, {}) lancer(S, 'vie:essence:genre', 2, 'avion') voir('faux genre sans effet', math.abs(niveau() - n1) < .01)
local a0 = sous[1] pompe(1, 'plein') tours(12) voir('loin d’une station : refusé', sous[1] == a0)
autos[50].x, autos[50].y = st[1] + 5, st[2] tours(2) voir('la station propose le plein', aide(1):find('Faire le plein'))
for _, v in ipairs({ -5, 0, 0.5, 1e9, 0 / 0, 'x', true }) do pompe(1, v) end tours(12) voir('litres faux refusés', sous[1] == a0)
autos[50].v = 20 pompe(1, 'plein') tours(12) voir('en roulant : refusé', sous[1] == a0) autos[50].v = 0
pompe(1, 'plein') tours(1) autos[50].x = autos[50].x + 20 tours(12) voir('parti sans attendre : ni essence ni paiement', sous[1] == a0) autos[50].x = st[1] + 5 tours(2)
pompe(1, 10) pompe(1, 10) tours(12) voir('10 litres : 30 $, une seule fois', sous[1] == a0 - 30 and livre())
pompe(1, 'plein') tours(12) voir('le plein', niveau() > .99 and livre())
local s1 = sous[1] sous[1] = 0 total = total - s1 autos[50].x = 0 for _ = 1, 40 do autos[50].x = autos[50].x + 100 tours(1) end autos[50].x, autos[50].y = st[1], st[2] tours(2)
pompe(1, 'plein') tours(12) voir('sans argent : refusé', niveau() < .97) sous[1] = s1 total = total + s1
autos[50].x, autos[50].y = 0, 1 tours(2) notes = {} local garde = 0
while not select(2, niveau()) and garde < 3000 do autos[50].x = autos[50].x + (garde % 2 == 0 and 140 or -140) garde = garde + 1 tours(1) end
voir(('alertes 20 %%, 10 %%, panne (%d, %s, %s tours)'):format(#notes, tostring(notes[1] and notes[1][3]), garde), #notes == 3 and notes[3][3]:find('Panne sèche'))
tours(2) voir('à sec : moteur coupé', C[1].nat.SetVehicleEngineOn and C[1].nat.SetVehicleEngineOn[2] == false)
local a1 = sous[1] joueurs[1].auto = nil joueurs[1].x = 500 pompe(1) tours(22) voir('dépannage loin du véhicule refusé', sous[1] == a1)
joueurs[1].x, joueurs[1].y = autos[50].x + 3, 0 pompe(1) tours(22) voir('dépannage : 150 $', sous[1] == a1 - 150 and niveau() == .25 and livre())
pompe(1) tours(22) voir('pas deux dépannages', sous[1] == a1 - 150)

autos[60] = { x = S.STATIONS.bateau[1][1], y = S.STATIONS.bateau[1][2], z = 0, v = 0, plaque = '', genre = 'bateau' } joueurs[2].auto = 60 tours(3) voir('bateau à la marina', aide(2):find('Faire le plein')) autos[60].x = st[1] autos[60].y = st[2] tours(2) voir('pas de bateau à la pompe auto', not aide(2):find('Faire le plein'))
autos[61] = { x = 0, y = 0, z = 0, v = 0, plaque = 'VELO', genre = 'velo' } joueurs[2].auto = 61 recu = {} tours(35) voir('un vélo ne consomme pas', not dernier(2, 'vie:essence'))
autos[61].v = 30 tours(3) voir('un « vélo » trop rapide devient une voiture', dernier(2, 'vie:essence')) joueurs[2].auto = nil autos[61] = nil autos[60] = nil

for g, nom in pairs({ moto = 'Moto', helico = 'Hélicoptère', avion = 'Avion' }) do autos[62] = { x = 0, y = 9, z = 0, v = 0, plaque = g:upper(), genre = g } joueurs[2].auto = 62 tours(3) voir('reconnu : ' .. nom, dernier(2, 'vie:essence')[3] == 62) joueurs[2].auto = nil tours(2) autos[62] = nil tours(2) end

-- Animaux
joueurs[1].x, joueurs[1].y, joueurs[2].x, joueurs[2].y = 0, 0, 2, 0 tours(2)
local b0 = sous[1]
clic(1, 'animaux', 'ouvrir') clic(1, 'animaux', 'refuge') voir('26 races au refuge', #pages[1].blocs == 26)
clic(1, 'animaux', 'adopter', 3, { nom = '' }) clic(1, 'animaux', 'adopter', 3, { nom = '<b>x</b>' }) clic(1, 'animaux', 'adopter', 3, { nom = ('a'):rep(17) }) clic(1, 'animaux', 'adopter', 99, { nom = 'Rex' }) clic(1, 'animaux', 'adopter', 1.5, { nom = 'Rex' }) voir('noms et races faux refusés', sous[1] == b0)
clic(1, 'animaux', 'adopter', 3, { nom = '  Médor ' }) voir('adopté : 1200 $', sous[1] == b0 - 1200 and livre() and dit(1, 'Médor'))
clic(1, 'animaux', 'adopter', 20, { nom = 'Panpan' })
local function betes(i) local n, b = 0 for _, x in pairs(C[i].corps) do n = n + 1 b = x end return n, b end
clic(1, 'animaux', 'appeler', 1) tours(3) voir('visible chez les deux joueurs', betes(1) == 1 and betes(2) == 1 and select(2, betes(2)).m == 'crm_dog_retrieverlabrador_m_00')
voir('il suit', C[1].nat.TaskFollowToOffsetOfEntity[2] == 1 and C[2].nat.TaskFollowToOffsetOfEntity[2] == 1)
joueurs[1].x = 50 tours(3) voir('trop loin : ramené', math.abs(select(2, betes(1)).x - 50) < 3) joueurs[1].x = 0 tours(3)
tours(3) clic(1, 'animaux', 'appeler', 2) tours(3) voir('un seul dehors', betes(1) == 1 and select(2, betes(1)).m:find('rabbit')) clic(1, 'animaux', 'attaquer', 2) voir('un lapin n’attaque pas', dernier(1, 'vie:animal')[4].ordre == 'suivre')
tours(3) clic(1, 'animaux', 'appeler', 1) tours(3)
clic(1, 'animaux', 'caresser', 1) tours(2) voir('caresse chez les deux', C[1].nat.TaskPlayAnim[2]:find('dog@medium') and C[2].nat.TaskPlayAnim[3]:find('_animal')) tours(6)
clic(1, 'animaux', 'attendre', 1) joueurs[1].x = 30 tours(2) voir('il attend', C[1].nat.TaskStandStill and dernier(2, 'vie:animal')[4].la.x == 0)
recu = {} clic(1, 'animaux', 'caresser', 1) voir('caresse de loin refusée', not dernier(1, 'vie:animal:caresse')) clic(1, 'animaux', 'suivre', 1) joueurs[1].x = 0 tours(3)
autos[70] = { x = 0, y = 0, z = 3, v = 0, plaque = 'CHIEN', genre = 'auto' } joueurs[1].auto = 70 tours(3) voir('il monte en voiture', dernier(2, 'vie:animal')[4].ordre == 'voiture' and C[2].nat.AttachEntityToEntity[2] == 70)
autos[70].genre = 'moto' tours(2) voir('à moto : caché', betes(1) == 0) joueurs[1].auto = nil tours(3) voir('il redescend et suit', dernier(1, 'vie:animal')[4].ordre == 'suivre' and betes(1) == 1)
lancer(S, 'vie:animal:pnj', 1, true) voir('PNJ non demandé : refusé', dernier(1, 'vie:animal')[4].ordre == 'suivre')
clic(1, 'animaux', 'attaquer', 1) voir('personne n’attaque : il ne bouge pas', dits[1] == 'Personne ne t’attaque.' and dernier(1, 'vie:animal')[4].ordre == 'suivre')
C[1].pnj = 'calme' clic(1, 'animaux', 'attaquer', 1) voir('pas un passant tranquille', dernier(1, 'vie:animal')[4].ordre == 'suivre')
C[1].pnj = 'combat' C[1].corps[901] = { x = 5, y = 0, z = 3 } clic(1, 'animaux', 'attaquer', 1) tours(2) voir('il attaque le PNJ agresseur', C[1].nat.TaskCombatPed[2] == 901) C[1].corps[901] = nil C[1].pnj = nil tours(25)
lancer(S, 'weaponDamageEvent', 0, 2, { hitGlobalId = 1, hitGlobalIds = { 1 } }) C[2].nat = {} recu = {}
clic(1, 'animaux', 'attaquer', 1) clic(1, 'animaux', 'attaquer', 1) tours(14) local m = 0 for _, r in ipairs(recu) do if r[2] == 'vie:morsure' then m = m + 1 assert(r[1] == 2) end end
voir('il mord le joueur agresseur, 5 fois au plus', m >= 4 and m <= 5 and C[2].nat.ApplyDamageToPed[2] == 8 and dernier(1, 'vie:animal')[4].ordre == 'suivre')
tours(25) recu = {} clic(1, 'animaux', 'attaquer', 1) tours(3) voir('20 s après, plus d’attaque', not dernier(2, 'vie:morsure'))
clic(1, 'animaux', 'page', 'mien:1') local c0 = sous[1] clic(1, 'animaux', 'soigner', 1) voir('soins loin du vétérinaire refusés', sous[1] == c0)
joueurs[1].x, joueurs[1].y = S.VETERINAIRES[4][1], S.VETERINAIRES[4][2] tours(1) clic(1, 'animaux', 'soigner', 1) voir('soigné chez le vétérinaire', sous[1] == c0 - 80 and livre() and not dit(1, 'Soigner'))
tours(1260) c0 = sous[1] clic(1, 'animaux', 'nourrir', 1) voir('il a mangé', sous[1] == c0 - 15) clic(1, 'animaux', 'nourrir', 1) clic(1, 'animaux', 'nourrir', 1) clic(1, 'animaux', 'nourrir', 1) voir('plus faim : pas payé pour rien', sous[1] >= c0 - 45 and livre())
clic(1, 'animaux', 'nommer', 1, { nom = 'Rex' }) voir('renommé', pages[1].titre == 'Rex')
for i = 1, 6 do clic(1, 'animaux', 'adopter', 21, { nom = 'Cot ' .. i }) end clic(1, 'animaux', 'ouvrir') voir('5 au plus', dit(1, '5 sur 5') and livre())
clic(1, 'animaux', 'donner', 5) q = questions[1] questions[1] = nil q(true) voir('confié au refuge', dit(1, '4 sur 5'))
clic(2, 'animaux', 'rentrer', 1) clic(2, 'animaux', 'suivre', 1) voir('on ne commande pas l’animal d’un autre', dernier(1, 'vie:animal')[4])
joueurs[1].cle = 'autre' tours(2) voir('changer de personnage : l’animal rentre', betes(1) == 0) clic(1, 'animaux', 'ouvrir') voir('et l’autre personnage n’en a pas', dit(1, 'pas encore')) joueurs[1].cle = 'p1'

-- Redémarrage
clic(1, 'animaux', 'appeler', 1) joueurs[1].auto = 50 autos[50].x, autos[50].y = 0, 0 tours(12) local avant = niveau()
lancer(S, 'onResourceStop', 0, 'mirage-vie') local argent = sous[1] recu = {} serveur() clients() tours(4)
voir('redémarrage : même niveau d’essence', math.abs(niveau() - avant) < .01) clic(1, 'animaux', 'ouvrir') voir('redémarrage : ses 4 animaux', dit(1, '4 sur 5') and dit(1, 'Rex') and sous[1] == argent)
clic(1, 'animaux', 'appeler', 1) joueurs[1].auto = nil tours(4) voir('il revient à l’appel', betes(2) == 1)
S.source = 1 joueurs[1].cle = nil lancer(S, 'playerDropped', 1) joueurs[1] = nil tours(3) voir('joueur parti : animal enlevé chez les autres', betes(2) == 0)
voir('aucun argent créé ni perdu', livre())
