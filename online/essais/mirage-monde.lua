-- Essai de mirage-monde hors du jeu : le vrai code, un faux serveur, un faux mirage-online et cinq joueurs.
local T0 = 1796900000 -- 10 décembre 2026
local horloge, ms, kvp, n = T0, 1000, {}, 0
json = {}
local function enc(v) local t = type(v) if t == 'table' then local p, seq = {}, #v > 0 if seq then for i = 1, #v do p[i] = enc(v[i]) end else for k, x in pairs(v) do assert(type(k) == 'string', 'clé non texte en JSON : ' .. tostring(k)) p[#p + 1] = ('[%q]=%s'):format(k, enc(x)) end table.sort(p) end return '{' .. table.concat(p, ',') .. '}' end return t == 'string' and ('%q'):format(v) or tostring(v) end
json.encode = enc
json.decode = function(s) return assert(load('return ' .. s))() end
local function voir(quoi, v) n = n + 1 if not v then error('ECHEC : ' .. quoi, 2) end print('ok ' .. n .. ' ' .. quoi) end

-- ------------------------------------------------------------ le faux mirage-online
local J, comptes, recu = {}, {}, {}
local function solde(c) return comptes[c] or 0 end
local function bouge(de, vers, x) x = math.floor(x) if x <= 0 or (de ~= 'monde' and solde(de) < x) then return false end comptes[de] = solde(de) - x comptes[vers] = solde(vers) + x return true end
local function total() local t = 0 for c, x in pairs(comptes) do t = t + x if c ~= 'monde' then assert(x >= 0, 'compte négatif ' .. c) end end return t end
local function joueur(id, lic, perso, x, y) J[id] = { lic = lic, perso = perso or 1, nom = 'Joueur ' .. id, x = x, y = y, metier = 'civil', etoiles = 0, sac = {} } end
local function cle(id) local j = J[tonumber(id)] return j and (j.perso > 1 and j.lic .. '#' .. j.perso or j.lic) end
local P = {}
function P:cle(id) return cle(id) end
function P:qui(c) for i in pairs(J) do if cle(i) == c then return i end end end
function P:nom(id) return J[id].nom end
function P:ou(id) local j = J[tonumber(id)] return j and { x = j.x, y = j.y, z = 3 } end
function P:dire(id, t) J[id].dit = t end
function P:prevenir(id, _, a, b) J[id].notif = a .. ' / ' .. tostring(b) end
function P:dollars(x) return math.floor(x) .. ' $' end
function P:admin(id) return J[id].admin or false end
function P:empeche(id) return J[id].empeche or false end
function P:metier(id) return J[id].metier end
function P:en_service(id) return J[id].service or false end
function P:finir_service(id) J[id].service = false end
function P:etoiles(id) return J[id].etoiles end
function P:rechercher(id, x) J[id].etoiles = J[id].etoiles + x end
function P:argent(id) return solde('b:' .. cle(id)) end
function P:payer(id, c, x) return bouge('b:' .. cle(id), c, x) end
function P:gagner(id, c, x) return bouge(c, 'b:' .. cle(id), x) end
function P:caisse(c) return solde(c) end
function P:virer(a, b, x) return bouge(a, b, x) end
function P:demander(id, q, f) J[id].question, J[id].rep = q, f end
function P:appli() return true end
function P:montrer(id, _, p) J[id].page = p end
function P:sac(id) return J[id].sac end
function P:retirer(id, o, x) for i, s in ipairs(J[id].sac) do if s.cle == o then s.n = s.n - x if s.n <= 0 then table.remove(J[id].sac, i) end return true end end return false end

-- ------------------------------------------------------------ le faux serveur
local M, evts, fils, ex
local function lancer(nom, src, ...) M.source = src for _, f in ipairs(evts[nom] or {}) do f(...) end end
local passages = {}
local function demarrer()
    evts, fils, ex = {}, {}, {}
    M = setmetatable({}, { __index = _G })
    M._G = M
    M.exports = setmetatable({ ['mirage-online'] = P }, { __call = function(_, k, f) ex[k] = f end })
    M.AddEventHandler = function(k, f) evts[k] = evts[k] or {} table.insert(evts[k], f) end
    M.RegisterNetEvent = function(k, f) if f then M.AddEventHandler(k, f) end end
    M.TriggerEvent = function(k, ...) if k == 'mirage:pays' then passages[#passages + 1] = { ... } end lancer(k, '', ...) end
    M.TriggerClientEvent = function(k, id, ...) recu[#recu + 1] = { k, id, ... } end
    M.CreateThread = function(f) fils[#fils + 1] = f end
    M.SetTimeout = function() end
    M.GetPlayers = function() local l = {} for i in pairs(J) do l[#l + 1] = tostring(i) end table.sort(l) return l end
    M.GetGameTimer = function() return ms end
    M.GetPlayerPed = function(i) return tonumber(i) end
    M.GetVehiclePedIsIn = function(p) return J[p].auto or 0 end
    M.GetPlayerIdentifierByType = function(i) return J[tonumber(i)] and J[tonumber(i)].lic end
    M.GetResourceKvpString = function(k) return kvp[k] end
    M.SetResourceKvp = function(k, v) kvp[k] = v end
    M.GetConvar = function(k, d) return k == 'vimp_time' and 'real' or d end
    M.SetConvar = function(k, v) M.convar = { k, v } end
    M.os = { time = function(t) return t and os.time(t) or horloge end, date = function(f, t) return os.date(f, t or horloge) end }
    M.print = function(...) error('panne : ' .. table.concat({ ... }, ' ')) end -- une panne avalée par S.lancer fait échouer l'essai
    for _, f in ipairs({ 'pays', 'frontieres', 'serveur', 'papiers', 'metiers', 'pouvoir', 'temps', 'aeroport', 'appli' }) do assert(loadfile('mirage-monde/' .. f .. '.lua', 't', M))() end
end
local function sec(k) for _ = 1, k or 1 do horloge, ms = horloge + 1, ms + 1000 M.S.seconde() end end
local function sauter(s) horloge, ms = horloge + s, ms + s * 1000 M.S.seconde() end
local function clic(id, action, valeur, champs) ms = ms + 400 lancer('mirage:app:action', '', id, 'pays', action, valeur, champs or {}) return J[id].page end
local function dit(id) local b = J[id].page.blocs[1] return b and b.texte or '' end
local function va(id, x, y) J[id].x, J[id].y = x, y end
local function client(k, id) for i = #recu, 1, -1 do if recu[i][1] == k and recu[i][2] == id then return recu[i][3], recu[i][4] end end end

joueur(1, 'license:aaa', 1, -2609, -6326) joueur(2, 'license:bbb', 1, -2600, -6320)
for i = 1, 2 do bouge('monde', 'b:' .. cle(i), 100000) end
demarrer()

-- ------------------------------------------------------------ 1. frontières
local lieux = {
    vice = { { 'Vice City', -673, -391 }, { 'Vice Beach', 1354, 889 }, { 'VCIA', -2569, -769 }, { 'Belville', -1268, 2718 }, { 'Waning Sands', 58, 3643 }, { 'Little Hardin Island', 463, 5949 }, { 'Barebone', -227, 5748 }, { 'Dalton Island', 1849, -1366 }, { 'Lake Leonida', -1984, 4825 }, { 'Southside', -1831, -2147 }, { 'Leonard County', -964, 4086 } },
    mariana = { { 'Key Lento', -2609, -6326 }, { 'Hamlet', -2743, -3297 }, { 'Watson Bay', -4733, -3392 }, { 'Southwind', -6383, -6486 }, { 'Mile Zero', -7115, -6759 }, { 'Corsair Key', -845, -3911 }, { 'Bobcat Key', -6383, -1895 }, { 'Carrière', -4542, -1167 }, { 'Grassrivers', -4422, -3315 } },
    gellhorn = { { 'Port Gellhorn', -6501, 3968 }, { 'Capri', -7168, 171 }, { 'Ambrosia', -2896, 3852 }, { 'Sandbars', -9013, 2933 }, { 'Belpoint', -8396, 181 }, { 'Buckskin', -4002, 706 }, { 'Wild Hog', -7335, 3252 }, { 'Kelly County', -5773, 3158 } },
    kalaga = { { 'Grayson', -5533, 6902 }, { 'Millport', -895, 6640 }, { 'Bonanza', -3903, 8676 }, { 'Draper Island', -7772, 4754 }, { 'Mount Kalaga', -3367, 6198 }, { 'Mount Hailes', -1068, 5476 }, { 'Hyde Island', -2334, 9025 }, { 'Featherstone', -5329, 8315 }, { 'Zephyr', -6995, 6180 } },
}
for p, l in pairs(lieux) do for _, x in ipairs(l) do voir(x[1] .. ' : ' .. p, ex.pays_a(x[2], x[3]) == p) end end
local function dans(t, x, y) local c, j = false, #t for i = 1, #t do local a, b = t[i], t[j] if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then c = not c end j = i end return c end
do
    local trous, doubles = 0, 0
    for x = -9000, 2200, 97 do for y = -7600, 9300, 97 do
        if not ex.pays_a(x, y) then trous = trous + 1 end
        local k = 0 for _, p in ipairs(ex.trace()) do if dans(p.trace, x, y) then k = k + 1 if ex.pays_a(x, y) ~= p.cle then doubles = doubles + 1 end end end
        if k > 1 then doubles = doubles + 1 end
    end end
    voir('aucun trou sur la carte', trous == 0)
    voir('dessin et calcul d’accord, sans recouvrement', doubles == 0)
end
voir('valeurs folles', ex.pays_a('x', nil) == nil and ex.pays_a(0 / 0, 1) == nil and ex.pays_a(1e9, 0) == nil)
for p, a in pairs(M.AEROPORTS) do voir('aéroport ' .. p .. ' chez lui', ex.pays_a(a.x, a.y) == p) end
do local loin = {} for _, p in ipairs(M.POSTES) do if not (p.port and ex.pays_a(p.x, p.y) or M.BORD_A(p.x, p.y) < 100) then loin[#loin + 1] = p.nom .. ' ' .. math.floor(M.BORD_A(p.x, p.y)) end end voir('postes sur une frontière ' .. table.concat(loin, ', '), #loin == 0) end
sec()
voir('le serveur sait où est chacun', ex.pays_de(1) == 'mariana' and #passages == 2 and passages[1][2] == nil and passages[1][3] == 'mariana')
local p0, dire = client('monde:pays', 1)
voir('bienvenue', p0 == 'mariana' and dire == true)
va(1, -2436, -2735) sec() local k = #passages
for i = 1, 20 do va(1, -2436, -2725 + (i % 2 == 0 and 15 or -15)) sec() end
voir('au bord : aucun clignotement', #passages == k and ex.pays_de(1) == 'mariana')

-- ------------------------------------------------------------ 2. papiers
clic(1, 'ouvrir') voir('premier choix de pays', dit(1):find('Choisis'))
clic(1, 'devenir', 'atlantide') voir('pays inconnu refusé', ex.nationalite(1) == 'mariana' and dit(1):find('inconnu'))
clic(1, 'devenir', 'mariana') clic(2, 'devenir', 'vice')
voir('nationalités', ex.nationalite(1) == 'mariana' and ex.nationalite(2) == 'vice')
clic(1, 'devenir', 'vice') voir('pas deux fois de suite', ex.nationalite(1) == 'mariana' and dit(1):find('Encore'))
-- à terre, loin d'un poste, sans visa
va(1, -1831, -2147) sec() voir('passé en Vice, prévenu', ex.pays_de(1) == 'vice' and J[1].notif:find('sans papiers') and not ex.en_regle(1))
sec(30) voir('pas encore recherché', J[1].etoiles == 0)
sec(20) voir('passage irrégulier : une étoile', J[1].etoiles == 1)
va(1, -2743, -3297) sec(2) va(1, -1831, -2147) sec(60) voir('pas d’étoiles en boucle', J[1].etoiles == 1)
clic(1, 'papiers') clic(1, 'visa', 'vice') voir('visa deux fois plus cher après', solde('e:pays_vice') == 200)
voir('en règle', ex.en_regle(1, 'vice'))
local avant = P:argent(1) clic(1, 'visa', 'vice') voir('pas deux visas', P:argent(1) == avant)
clic(1, 'visa', 'kalaga') voir('Kalaga sans visa', P:argent(1) == avant)
-- demi-tour à temps ; puis au poste
J[1].etoiles = 0
va(1, -4002, 706) sec(10) va(1, -4002, 300) sec(60) voir('demi-tour à temps : rien', J[1].etoiles == 0)
J[1].sac = { { cle = 'pistolet', n = 1, prix = 1800, arme = true }, { cle = 'eau', n = 2, prix = 3 } }
va(1, -3000 - 40, 700) sec(2) voir('le poste demande', J[1].question and J[1].question.titre:find('Buckskin'))
local rep = J[1].rep
va(1, -6501, 3968) rep(true) voir('réponse loin du poste refusée', not ex.en_regle(1, 'gellhorn') and J[1].dit:find('loin'))
va(1, -3040, 700) rep(true) voir('visa payé au poste', ex.en_regle(1, 'gellhorn') and solde('e:pays_gellhorn') == 250)
voir('armes saisies en Gellhorn, le reste gardé', #J[1].sac == 1 and J[1].sac[1].cle == 'eau')
sec(60) voir('aucune étoile', J[1].etoiles == 0)
-- la mer : plus de temps, contrôle au port
M.S.gens(cle(2)).visas = {}
va(2, 1849, -1366) sec() ms = ms + 1000 lancer('monde:moyen', 2, 'mer') va(2, -4733, -3392) sec(100)
voir('en bateau : du temps pour aller au port', J[2].etoiles == 0)
J[2].question = nil va(2, -5152, -3397) sec(2) voir('contrôle au port', J[2].question and J[2].question.titre:find('Watson'))
J[2].rep(false) sec(200) voir('refus puis étoile', J[2].etoiles == 1)
J[2].etoiles = 0 va(2, 1354, 889) sec(2)
J[2].empeche = true sec() J[2].empeche = false va(2, -2341, -5861) sec(120) voir('sorti de prison à l’étranger : pas puni', J[2].etoiles == 0)
va(2, 1354, 889) sec()

-- ------------------------------------------------------------ 3. métiers
va(1, -2609, -6326) sec(2) J[1].metier = 'police' sec(2)
voir('embauché ici, affecté ici', ex.affectation(1) == 'mariana' and ex.peut_exercer(1) == true)
J[1].service = 'police' va(1, -673, -391) sec() local ok, pourquoi = ex.peut_exercer(1)
voir('à l’étranger : plus policier, fin de service', ok == false and pourquoi:find('transfert') and J[1].service == false)
voir('pas de mission à l’étranger, sauf spéciale', ex.mission_permise(1) == false and ex.mission_permise(1, true) == true and ex.mission_permise(2) == true)
clic(1, 'travail') clic(1, 'transfert', 'vice|Paris') voir('ville inconnue refusée', dit(1):find('Choisis'))
clic(1, 'transfert', 'kalaga|Grayson') voir('pas de police en Kalaga', dit(1):find('pas de police'))
clic(1, 'transfert', 'vice|Vice City') voir('demande partie', dit(1):find('envoyée'))
clic(1, 'transfert', 'vice|Belville') voir('une seule demande', dit(1):find('déjà'))
sec(5) voir('pas avant le délai', ex.peut_exercer(1) == false)
sauter(700) voir('sans chef : acceptée après le délai', ex.peut_exercer(1) == true and select(2, ex.affectation(1)) == 'Vice City')
clic(1, 'transfert', 'vice|Belville') voir('pas deux transferts de suite', dit(1):find('Encore'))
J[1].metier = 'civil' sec(2) voir('parti : affectation perdue', M.S.gens(cle(1)).postes.police == nil)

-- ------------------------------------------------------------ 4. pouvoir
joueur(3, 'license:ccc', 1, 1354, 889) joueur(4, 'license:bbb', 2, 1354, 889) joueur(5, 'license:ddd', 1, 1354, 889)
for i = 3, 5 do bouge('monde', 'b:' .. cle(i), 100000) end
sec(12) for i = 3, 5 do clic(i, 'devenir', 'vice') end
voir('élection ouverte d’office', M.S.phase('vice') == 'candidatures' and M.S.phase('gellhorn') == nil)
clic(3, 'elections') clic(3, 'candidat', 'chef', {}) voir('trop nouveau pour se présenter', dit(3):find('résidence'))
sauter(86400) -- un jour de résidence
clic(1, 'candidat', 'chef', {}) voir('un étranger ne se présente pas', dit(1):find('Pas d’élection'))
clic(2, 'candidat', 'chef', { programme = ('é'):rep(200) }) voir('candidate, texte long coupé proprement', dit(2):find('candidat') and utf8.len(M.S.candidats('vice', 'chef')[1].texte))
clic(4, 'candidat', 'chef', {}) voir('même licence : pas deux candidatures', dit(4):find('déjà'))
clic(3, 'candidat', 'chef', {}) clic(5, 'candidat', 'assemblee', {}) clic(3, 'candidat', 'assemblee', {}) voir('une seule fonction', dit(3):find('déjà'))
clic(2, 'voter', 'chef|1') voir('pas de vote avant l’heure', dit(2):find('pas ouvert'))
sauter(86400 + 60)
voir('vote ouvert', M.S.phase('vice') == 'vote')
clic(2, 'voter', 'chef|1') voir('a voté', dit(2):find('A voté'))
clic(2, 'voter', 'chef|1') voir('pas deux fois', dit(2):find('déjà'))
clic(4, 'voter', 'chef|1') voir('ni avec un autre personnage de la même licence', dit(4):find('déjà'))
clic(1, 'voter', 'chef|1') voir('ni un étranger', dit(1):find('Pas d’élection'))
clic(3, 'voter', 'chef|99') voir('candidat inventé', dit(3):find('inconnu'))
clic(3, 'voter', 'chef|-1') clic(3, 'voter', 'chef|x') clic(3, 'voter', 'roi|1') clic(3, 'voter', {}) voir('valeurs folles au vote', not M.S.a_vote(cle(3), 'vice', 'chef'))
clic(3, 'voter', 'chef|2') clic(5, 'voter', 'chef|2') clic(2, 'voter', 'assemblee|1') clic(3, 'voter', 'assemblee|1')
do local e = json.decode(kvp['etat:vice']).election
    local v = 0 for _, x in pairs(e.voix.chef) do v = v + x end
    voir('trois voix, et rien qui relie un votant à son choix', v == 3 and e.votants.chef['license:bbb'] == true and e.votants.chef['license:ccc'] == true) end
demarrer() sec(2) -- redémarrage en plein vote
clic(3, 'voter', 'chef|1') voir('redémarrage : le vote est gardé', dit(3):find('déjà'))
sauter(2 * 86400) sec(12)
voir('le président est élu', M.S.etat('vice').chef.cle == cle(3) and #M.S.etat('vice').assemblee == 1 and M.S.phase('vice') == nil)
clic(3, 'proposer', 'impot|5') voir('le président propose', #M.S.etat('vice').projets == 1 and ex.loi('vice', 'impot') == 10)
clic(3, 'proposer', 'impot|9') clic(3, 'proposer', 'esclavage|1') clic(2, 'proposer', 'visa|1') voir('loi inventée ou sans pouvoir refusée', #M.S.etat('vice').projets == 1)
local projet = M.S.etat('vice').projets[1].n
clic(3, 'loi_oui', projet) voir('le président ne vote pas', ex.loi('vice', 'impot') == 10)
clic(5, 'loi_oui', projet) voir('l’assemblée vote la loi', ex.loi('vice', 'impot') == 20)
clic(3, 'proposer', 'impot|1') voir('pas deux fois dans l’heure', dit(3):find('vient de changer'))
clic(3, 'proposer', 'amendes|4') clic(5, 'loi_oui', M.S.etat('vice').projets[1].n) voir('amendes doublées', ex.amende(3, 100) == 200)
bouge('b:' .. cle(2), 'e:pays_vice', 6000) local c0 = solde('e:pays_vice')
clic(3, 'verser', 2) clic(2, 'verser', 1) clic(3, 'verser', 3) voir('caisse : seul le président, et pas plus que ce qu’il y a', solde('e:pays_vice') == c0 - 5000 and solde('e:ville') == 5000)
J[5].metier = 'police' sec(2) clic(3, 'police_oui', 'Vice City|5') voir('chef de la police', ex.chef_police(5) == 'Vice City')
J[2].metier = 'police' sec(2) clic(2, 'transfert', 'vice|Vice City') sauter(3600) voir('avec un chef, c’est lui qui répond', M.S.demande_de(cle(2)))
do local d = M.S.demande_de(cle(2)) clic(3, 'repondre_oui', d.q .. '|' .. d.nom) voir('pas un autre', M.S.demande_de(cle(2))) clic(5, 'repondre_oui', d.q .. '|' .. d.nom) voir('accepté par le chef', not M.S.demande_de(cle(2)) and select(2, ex.affectation(2)) == 'Vice City') end
-- roi, dictateur, coup d'État
clic(2, 'nommer', 'mariana|1') voir('nommer sans être admin : refusé', not M.S.etat('mariana').chef)
J[2].admin = true clic(2, 'nommer', 'vice|5') voir('un président ne se nomme pas', M.S.etat('vice').chef.cle == cle(3))
clic(2, 'nommer', 'mariana|1') voir('le roi est nommé', M.S.etat('mariana').chef.cle == cle(1))
clic(1, 'proposer', 'visa|3') voir('le roi décide', ex.loi('mariana', 'visa') == 100)
for i = 6, 10 do joueur(i, 'license:g' .. i, 1, -6240, 3064) bouge('monde', 'b:' .. cle(i), 20000) end
sec(2) for i = 6, 10 do clic(i, 'devenir', 'gellhorn') end
clic(2, 'nommer', 'gellhorn|6') clic(6, 'proposer', 'visa|6') voir('le dictateur décrète', ex.loi('gellhorn', 'visa') == 1000)
clic(7, 'coup_oui') voir('coup trop tôt refusé', not M.S.coup('gellhorn')) sauter(90000)
va(7, -7168, 171) clic(7, 'coup_oui') voir('loin de la mairie refusé', not M.S.coup('gellhorn')) va(7, -6240, 3064)
clic(6, 'coup_oui') voir('le dictateur ne se renverse pas', not M.S.coup('gellhorn'))
clic(7, 'coup_oui') voir('coup lancé, 5 000 $ à la caisse', M.S.coup('gellhorn') and solde('e:pays_gellhorn') == 5250)
sec(30) voir('seul, il n’avance pas', M.S.coup('gellhorn').tenu == 0)
clic(8, 'camp_coup') clic(9, 'camp_coup') clic(9, 'camp_ordre') sec(300) voir('à trois contre un, il avance', M.S.coup('gellhorn').tenu >= 290)
va(7, 0, 0) sec(50) voir('le meneur parti : arrêt', M.S.coup('gellhorn').tenu <= 301) va(7, -6240, 3064)
sec(310) voir('le régime tombe', M.S.etat('gellhorn').chef.cle == cle(7) and not M.S.coup('gellhorn'))
sauter(90000) clic(6, 'coup_oui') voir('pas deux coups par semaine', dit(6):find('Encore'))

-- ------------------------------------------------------------ 5. temps
voir('heure d’hiver et d’été', M.S.decalage(os.time({ year = 2027, month = 1, day = 10, hour = 12 })) == 1 and M.S.decalage(os.time({ year = 2027, month = 7, day = 10, hour = 12 })) == 2)
voir('dimanches de changement 2027', M.S.decalage(1806195600 - 4000) == 1 and M.S.decalage(1806195600 + 90000) == 2 and M.S.decalage(1824944400 - 90000) == 2 and M.S.decalage(1824944400 + 90000) == 1)
sec(61) voir('le serveur règle son heure', M.convar[1] == 'vimp_time_utc_offset' and M.convar[2] == '1')
for _, p in ipairs(M.ORDRE_PAYS) do local m = ex.meteo(p) voir('météo ' .. p .. ' : ' .. m.nom, m.degres > -5 and m.degres < 45) for id in pairs(M.PAYS[p].meteo) do assert(M.METEOS[id], id) end end
voir('imposer une tempête', ex.imposer_meteo('mariana', 'am_thunder_storm', 600) and ex.meteo('mariana').id == 'am_thunder_storm' and not ex.imposer_meteo('mariana', 'neige', 1))
M.PAYS.gellhorn.lois.couvre_feu = '22-6' M.S.heure = function() return 23 end voir('couvre-feu la nuit', ex.couvre_feu('gellhorn')) M.S.heure = function() return 12 end voir('pas à midi', not ex.couvre_feu('gellhorn'))

-- ------------------------------------------------------------ 6. avions
va(2, -1725, -504) J[2].metier = 'civil' J[2].etoiles = 0 sec(3)
M.S.gens(cle(2)).visas = {}
local t = M.S.departs('vice', 'kalaga', 2)[1]
clic(2, 'avions') local a0 = P:argent(2)
clic(2, 'billet', 'mariana|' .. M.S.departs('vice', 'mariana', 1)[1]) voir('sans visa, pas de billet', P:argent(2) == a0 and dit(2):find('visa'))
clic(2, 'billet', 'kalaga|' .. (t + 7)) clic(2, 'billet', 'vice|' .. t) clic(2, 'billet', 'kalaga|abc') voir('vol inventé refusé', P:argent(2) == a0)
sauter(t - horloge + 1) t = M.S.departs('vice', 'kalaga', 2)[1]
clic(2, 'billet', 'kalaga|' .. t) local prix = M.S.prix_vol('vice', 'kalaga') voir('billet payé', P:argent(2) == a0 - prix and solde('e:aeroport') == prix)
clic(2, 'billet', 'kalaga|' .. t) voir('un seul billet', P:argent(2) == a0 - prix)
clic(2, 'billet_non') voir('annulé, remboursé', P:argent(2) == a0 and solde('e:aeroport') == 0)
clic(2, 'billet', 'kalaga|' .. t) clic(2, 'embarquer') voir('trop tôt', dit(2):find('Embarquement dans'))
sauter(t - horloge - 200) clic(2, 'billet_non') voir('trop tard pour annuler', P:argent(2) == a0 - prix)
va(2, 0, 0) clic(2, 'embarquer') voir('loin de l’aéroport refusé', dit(2):find('Va à')) va(2, -1725, -504)
J[2].etoiles = 1 clic(2, 'embarquer') voir('recherché refusé', dit(2):find('police')) J[2].etoiles = 0
J[2].auto = 5 clic(2, 'embarquer') voir('en voiture refusé', dit(2):find('véhicule')) J[2].auto = nil
clic(2, 'embarquer') voir('embarqué, carte à l’écran', client('monde:embarque', 2).reste <= 200)
sauter(t - horloge) voir('départ à l’heure', client('monde:vol', 2).x == -3607)
va(2, -3600, 7800) sec(3) voir('arrivé en Kalaga, pays de départ payé', ex.pays_de(2) == 'kalaga' and solde('e:aeroport') == prix - math.floor(prix * 0.3) and J[2].etoiles == 0)
-- un jeu qui n'arrive jamais est remboursé ; un arrêt du serveur aussi ; les places sont comptées
va(2, -1725, -504) sec(2) t = M.S.departs('vice', 'kalaga', 1)[1] if t - horloge > 250 then sauter(t - horloge - 250) end a0 = P:argent(2)
clic(2, 'billet', 'kalaga|' .. t) clic(2, 'embarquer') sauter(t - horloge) sauter(70) voir('jamais arrivé : remboursé', P:argent(2) == a0)
t = M.S.departs('vice', 'kalaga', 2)[2] clic(2, 'billet', 'kalaga|' .. t) voir('payé', P:argent(2) == a0 - prix)
horloge = t + 500 demarrer() sec(2) voir('serveur arrêté au départ : remboursé', P:argent(2) == a0) sec(3) voir('une seule fois', P:argent(2) == a0)
t = M.S.departs('vice', 'kalaga', 2)[2]
M.VOLS.places = 1 clic(2, 'billet', 'kalaga|' .. t) va(3, -1725, -504) sec() local a3 = P:argent(3) clic(3, 'billet', 'kalaga|' .. t) voir('avion plein', P:argent(3) == a3 and dit(3):find('complet'))
sauter(t - horloge + 1) voir('manqué : perdu, une part au pays', P:argent(2) == a0 - prix and J[2].dit:find('manqué'))

-- ------------------------------------------------------------ tout le reste
for _, p in ipairs({ 'accueil', 'choix', 'papiers', 'travail', 'pouvoir', 'lois', 'loi', 'elections', 'police', 'police_ville', 'coup', 'temps', 'avions', 'admin' }) do for id in pairs(J) do J[id].page = nil assert(#clic(id, p, p == 'loi' and 'impot' or p == 'police_ville' and 'Vice City' or nil).blocs > 0, p) end end
voir('toutes les pages s’ouvrent pour tous', true)
for _, x in ipairs({ 'nimporte', 'devenir', 'visa', 'transfert', 'repondre_oui', 'verser', 'proposer', 'loi_oui', 'voter', 'candidat', 'police_oui', 'police_non', 'billet', 'nommer' }) do for _, v in ipairs({ 'x', '|', 'a|b', -1, 1e11, 0.5, true, '' }) do clic(8, x, v) end clic(8, x) end
voir('n’importe quoi envoyé par un jeu modifié : aucune panne', true)
J[2].perso = 3 lancer('mirage:perso', '', 2, 3, 'x') bouge('monde', 'b:' .. cle(2), 10) sec() voir('autre personnage, autres papiers', ex.nationalite(2) == 'mariana')
lancer('mirage-perso:efface', '', 3, 1) voir('président effacé : la place est libre', not M.S.etat('vice').chef and kvp['gens:license:ccc'] == '')
J[5] = nil M.source = 5 lancer('playerDropped', 5) sec(12) voir('départ d’un joueur', ex.pays_de(5) == nil)
local rois = M.S.etat('mariana').chef.cle demarrer() sec(2) voir('redémarrage : lois, roi et dictateur gardés', M.S.etat('mariana').chef.cle == rois and ex.loi('vice', 'impot') == 20 and M.S.etat('gellhorn').chef.cle == cle(7))
voir('l’argent est conservé', total() == 0)

-- ------------------------------------------------------------ côté jeu
do
    local vu, C = {}, setmetatable({}, { __index = _G }) C._G = C
    local h, f2 = {}, {}
    C.AddEventHandler = function(k, f) h[k] = h[k] or {} table.insert(h[k], f) end C.RegisterNetEvent = C.AddEventHandler
    local function ev(k, ...) for _, f in ipairs(h[k] or {}) do f(...) end end
    C.TriggerEvent = function(k, ...) vu[k] = { ... } if h[k] then ev(k, ...) end end C.TriggerServerEvent = function(k, v) vu[k] = v or true end
    C.exports = function() end C.CreateThread = function(f) f2[#f2 + 1] = coroutine.create(f) end C.Wait = function() coroutine.yield() end
    C.GetGameTimer = function() return ms end C.PlayerPedId = function() return 1 end C.GetHashKey = function(s) return #s * 7919 + s:byte(-1) end
    C.IsPedInAnyBoat = function() return 1 end C.vector3 = function(x, y, z) return { x = x, y = y, z = z } end
    C.SetWeatherType = function(x) vu.temps = x vu.n = (vu.n or 0) + 1 end C.SetCurrWeatherState = function(_, _, p) vu.fondu = p end
    C.SetPedDensityMultiplierThisFrame = function(x) vu.foule = x end C.SetPedAlertness = function(p, x) vu.nerf = { p, x } end
    C.GetGamePool = function() return { 1, 2 } end C.IsPedAPlayer = function(p) return p == 1 end
    C.SetEntityCoords = function(_, x, y, z) vu.pos = { x, y, z } end C.FreezeEntityPosition = function(_, o) vu.fige = o end
    C.GetGroundZFor_3dCoord = function() return true, 121.5 end C.GetClosestVehicleNodeWithHeading = function() return true, { x = -3590, y = 7810, z = 121 }, 0 end
    C.SendNUIMessage = function(m) vu.ecran = m.type end
    C.RegisterNUICallback = function(nom, f) vu["nui:" .. nom] = f end
    for _, f in ipairs({ 'pays', 'frontieres', 'client', 'temps_client', 'aeroport_client' }) do assert(loadfile('mirage-monde/' .. f .. '.lua', 't', C))() end
    local function tours(x) for _ = 1, x do ms = ms + 200 for i = #f2, 1, -1 do local ok, e = coroutine.resume(f2[i]) if not ok then error(e) end if coroutine.status(f2[i]) == 'dead' then table.remove(f2, i) end end end end
    ev('monde:temps', { vice = 'am_sunny', kalaga = 'am_fog', gellhorn = 'am_haze', mariana = 'am_rain' }) ev('monde:pays', 'vice', true) tours(4)
    voir('jeu : bienvenue et soleil', vu['mirage-ui:alerte'][1].titre == 'Bienvenue en République de Vice' and vu.temps == C.GetHashKey('am_sunny') and vu['monde:moyen'] == 'mer')
    ev('monde:pays', 'kalaga', false) tours(20) voir('jeu : le temps change en fondu', vu.fondu > 0 and vu.temps == C.GetHashKey('am_sunny')) tours(150) voir('jeu : puis brouillard', vu.temps == C.GetHashKey('am_fog'))
    voir('jeu : moins de monde, plus nerveux, pas les joueurs', vu.foule == 0.3 and vu.nerf[1] == 2 and vu.nerf[2] == 3)
    ev('monde:vol', { x = -3607, y = 7823, z = 120, a = 'Saunders', pays = 'Kalaga', duree = 15 }) tours(3) voir('jeu : en vol, figé', vu.ecran == 'vol' and vu.fige == true) tours(120)
    voir('jeu : posé sur la route, rendu', vu.pos[1] == -3590 and math.abs(vu.pos[3] - 121.6) < 0.01 and vu.fige == false and vu.ecran == 'fin')
    ev('monde:vol', 'x') ev('monde:temps', 3) ev('monde:pays', 'rien') tours(2) voir('jeu : messages faux sans panne', true)
end
