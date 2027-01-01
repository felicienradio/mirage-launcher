-- Mirage Online : chaque joueur a un compte en dollars gardé d'une session à l'autre, un salaire, un métier, des
-- boutiques et des points posés sur la carte. Tout se décide ici, sur le serveur : le jeu du joueur ne fait qu'afficher.
local PRES = 15.0 -- à combien de mètres d'un point on peut s'en servir
local METIERS = {
    civil = { nom = 'Civil', salaire = 0, texte = 'Sans contrat. La ville verse une petite aide le 1er du mois.' },
    livreur = { nom = 'Livreur', texte = 'Tes livraisons paient 25 % de plus. Pars d’un dépôt.' },
    taxi = { nom = 'Chauffeur de taxi', texte = 'Des clients en ville, et les joueurs qui t’appellent. Tu gardes 80 % du compteur.' },
    police = { nom = 'Policier', texte = 'Appels, menottes, amendes, prison. Service au commissariat.' },
    eboueur = { nom = 'Éboueur', texte = 'Ramasse les sacs de la ville. Service au dépôt de la propreté.' },
    pompier = { nom = 'Pompier', texte = 'Éteins les vrais feux de la ville. Service à la caserne.' },
}
for cle, m in pairs(METIERS) do if ECO.metiers[cle] then m.salaire = ECO.metiers[cle].grades[1][2] end end
local TYPES = { banque = 'Banque', boutique = 'Supérette', vetements = 'Magasin de vêtements', armurerie = 'Armurerie', concession = 'Concessionnaire', garage = 'Garage', metiers = 'Agence des métiers', depot = 'Dépôt de livraison', police = 'Commissariat', eboueur = 'Dépôt de la propreté', pompier = 'Caserne des pompiers' }
local metiers, courses, etoiles, calme = {}, {}, {}, {}

local function dire(id, texte)
    TriggerClientEvent('chat:addMessage', id, { args = { 'Mirage', texte } })
end
local function dollars(n)
    local t = tostring(math.floor(n)):reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^ ', ''):gsub('^%- ', '-')
    return t .. ' $'
end
local function licence(id) return GetPlayerIdentifierByType(id, 'license') end
-- Un joueur a jusqu'à trois personnages (mirage-perso) : chacun son compte et son métier. Le premier garde l'ancien compte.
local persos = {}
local function cle_de(id)
    local l, p = licence(id), persos[tonumber(id)]
    return l and (p and p.n > 1 and l .. '#' .. p.n or l) or nil
end
local function nom(id)
    local p = persos[tonumber(id)]
    return p and p.nom or GetPlayerName(id) or '?'
end
local function distance(a, b)
    local dx, dy = a.x - b.x, a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
end
local function ou(id)
    local ok, p = pcall(GetEntityCoords, GetPlayerPed(id))
    if ok and p and (p.x ~= 0 or p.y ~= 0) then return p end
end
local function lire(cle)
    local brut = GetResourceKvpString(cle)
    if not brut then return nil end
    local ok, v = pcall(json.decode, brut)
    return ok and v or nil
end

-- ---------------------------------------------------------------- comptes et métiers
-- Tout l'argent passe par banque.lua. Ici, on ne fait que relier un joueur à ses comptes.
local function comptes(id)
    local l = cle_de(tonumber(id))
    if l then BANQUE.ouvrir(l) end
    return l
end
local function argent(id)
    local l = comptes(id)
    return l and BANQUE.liquide(l) + BANQUE.banque(l) or 0
end
local function dire_argent(id) TriggerClientEvent('mirage:argent', tonumber(id), argent(id)) end
-- Gagner (versé en banque, payé par `autre`) ou dépenser (liquide puis carte, au profit de `autre`).
local function ajouter(id, montant, motif, autre)
    local l = comptes(id)
    if not l then return false end
    montant = math.floor(montant)
    autre = autre or 'monde'
    local ok
    if montant > 0 then
        if autre ~= 'monde' and BANQUE.solde(autre) < montant then BANQUE.transferer('monde', autre, montant - BANQUE.solde(autre), 'Avance de l’État') end
        ok = BANQUE.transferer(autre, 'b:' .. l, montant, motif or 'Gain')
    else
        ok = BANQUE.payer(l, autre, -montant, motif or 'Dépense')
    end
    dire_argent(id)
    return ok
end
local function metier(id)
    id = tonumber(id)
    if metiers[id] == nil then
        local l = cle_de(id)
        local m = l and GetResourceKvpString('metier:' .. l) or nil
        metiers[id] = METIERS[m] and m or 'civil'
    end
    return metiers[id]
end

-- ---------------------------------------------------------------- points sur la carte
local points = lire('points') or {}
-- Les magasins de la ville (lieux_ville.lua), tant qu'un admin n'en a pas posé du même genre.
do
    local a_lui = {}
    for _, p in ipairs(points) do a_lui[p.type] = true end
    for _, p in ipairs(VILLE or {}) do if not a_lui[p.type] then points[#points + 1] = p end end
end
-- Les lieux des métiers à service, tant qu'un admin n'en a pas posé d'autres.
for cle, s in pairs(SERVICES or {}) do
    local existe = false
    for _, p in ipairs(points) do if p.type == cle then existe = true end end
    if not existe then points[#points + 1] = { type = cle, nom = s.lieu, x = s.x, y = s.y, z = s.z } end
end
local function garder_points()
    SetResourceKvp('points', json.encode(points))
    TriggerClientEvent('mirage:points', -1, points)
end
-- Le joueur est-il à un point de ce type ? S'il n'y en a aucun sur la carte, c'est permis partout.
local function a_un(id, type)
    local ici, existe = ou(id), false
    for _, p in ipairs(points) do
        if p.type == type then
            existe = true
            if ici and distance(p, ici) <= PRES then return true end
        end
    end
    return not existe
end

local admins = lire('admins') or {}
local function admin(id)
    local l = licence(id)
    for _, a in ipairs(admins) do if a == l then return true end end
    return false
end

-- Depuis la console du serveur (ou celle du panel) : mirage_admin <numéro du joueur connecté>
RegisterCommand('mirage_admin', function(src, args)
    if tonumber(src) ~= 0 then return end
    local id = tonumber(args[1])
    local l = id and DoesPlayerExist(id) and licence(id)
    if not l then return print('mirage_admin : joueur introuvable. Donne le numéro d’un joueur connecté (commande players).') end
    if not admin(id) then
        admins[#admins + 1] = l
        SetResourceKvp('admins', json.encode(admins))
    end
    print(('mirage_admin : %s peut maintenant poser des points.'):format(GetPlayerName(id) or id))
    dire(id, 'Tu es admin de Mirage Online : l’onglet Admin est dans le menu (F1).')
end, true)

RegisterCommand('poser', function(src, args)
    if not admin(src) then return dire(src, 'Réservé aux admins du serveur.') end
    local type = (args[1] or ''):lower()
    local ici = ou(src)
    if not TYPES[type] or not ici then return dire(src, 'Exemple : /poser boutique Garage du port. Types : boutique, banque, vetements, armurerie, concession, garage, metiers, depot, police, eboueur, pompier.') end
    local titre = table.concat(args, ' ', 2)
    if titre == '' then titre = TYPES[type] end
    points[#points + 1] = { type = type, nom = titre:sub(1, 40), x = ici.x, y = ici.y, z = ici.z }
    garder_points()
    dire(src, ('Point posé ici : %s (%s). Il y en a %d.'):format(titre, TYPES[type], #points))
end, false)

RegisterCommand('retirer', function(src)
    if not admin(src) then return dire(src, 'Réservé aux admins du serveur.') end
    local ici, mieux, d = ou(src), nil, 25.0
    for i, p in ipairs(points) do
        local di = ici and distance(p, ici) or 1e9
        if di < d then mieux, d = i, di end
    end
    if not mieux then return dire(src, 'Aucun point à moins de 25 m.') end
    local p = table.remove(points, mieux)
    garder_points()
    dire(src, ('Point retiré : %s.'):format(p.nom))
end, false)

RegisterCommand('points', function(src)
    local ici, t = ou(src), {}
    for _, p in ipairs(points) do
        t[#t + 1] = ('%s (%s%s)'):format(p.nom, TYPES[p.type] or p.type, ici and (', %d m'):format(math.floor(distance(p, ici))) or '')
    end
    dire(src, #t > 0 and table.concat(t, ' · ') or 'Aucun point sur la carte.')
end, false)

-- ---------------------------------------------------------------- livraisons
local routes = {}
do
    local brut = GetResourceKvpString('routes')
    if brut then
        for x, y, z in brut:gmatch('(-?[%d.]+),(-?[%d.]+),(-?[%d.]+);') do
            routes[#routes + 1] = { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
        end
    end
end
local function noter_route(p)
    if #routes >= 400 then return end
    for _, r in ipairs(routes) do
        if distance(r, p) < 180 then return end
    end
    routes[#routes + 1] = { x = p.x, y = p.y, z = p.z }
    local t = {}
    for _, r in ipairs(routes) do t[#t + 1] = ('%.1f,%.1f,%.1f;'):format(r.x, r.y, r.z) end
    SetResourceKvp('routes', table.concat(t))
end
local function nouvelle_course(id, lieux)
    local ici, choix = ou(id), {}
    for _, r in ipairs(lieux or routes) do
        local d = ici and distance(r, ici) or 0
        if d > (lieux and 200 or 350) and d < 4000 then choix[#choix + 1] = r end
    end
    if #choix == 0 then
        courses[id] = nil
        TriggerClientEvent('mirage:cible', id, nil)
        if lieux or not ici then return dire(id, 'Aucune adresse trouvée. Réessaie dans un instant.') end
        -- Le serveur ne connaît pas encore les rues d'ici : le jeu du joueur en propose.
        return MIRAGE.demander_lieux(id, 'livraison', ici, 300, 800, 6)
    end
    local but = choix[math.random(#choix)]
    local d = distance(but, ici)
    local prime = math.max(150, math.floor(d * 0.6))
    if metier(id) == 'livreur' then prime = math.floor(prime * 1.25) end
    courses[id] = { but = but, prime = prime }
    TriggerClientEvent('mirage:cible', id, but.x, but.y, but.z)
    dire(id, ('Livraison : %d m, %s à l’arrivée. Suis le repère sur la carte. F1 pour l’arrêter.'):format(math.floor(d), dollars(prime)))
end

-- ---------------------------------------------------------------- commandes des joueurs
RegisterCommand('aide', function(src)
    dire(src, '/argent · /donner <numéro> <montant> · /banque · /facture · /acheter <article> <combien> · /utiliser <objet> · /metier <nom> · /livraison · /stop · /points · /recherches · /service · /perso')
end, false)

RegisterCommand('argent', function(src)
    local l = comptes(src)
    if not l then return end
    dire(src, ('Sur toi : %s. En banque : %s. Métier : %s.'):format(dollars(BANQUE.liquide(l)), dollars(BANQUE.banque(l)), METIERS[metier(src)].nom))
end, false)

RegisterCommand('donner', function(src, args)
    local vers, montant = tonumber(args[1]), math.floor(tonumber(args[2]) or 0)
    if not vers or montant < 1 or not DoesPlayerExist(vers) or vers == tonumber(src) then
        return dire(src, 'Exemple : /donner 2 500 (le numéro du joueur, puis le montant).')
    end
    local a, b = comptes(src), comptes(vers)
    local ici, la = ou(src), ou(vers)
    if not a or not b then return end
    if not ici or not la or distance(ici, la) > 6 then return dire(src, 'De la main à la main : approche-toi. Sinon, fais un virement à la banque.') end
    if not BANQUE.transferer('l:' .. a, 'l:' .. b, montant, ('De %s à %s'):format(nom(src), nom(vers))) then return dire(src, ('Tu n’as que %s sur toi.'):format(dollars(BANQUE.liquide(a)))) end
    dire_argent(src) dire_argent(vers)
    dire(src, ('Tu as donné %s à %s.'):format(dollars(montant), nom(vers)))
    dire(vers, ('%s t’a donné %s.'):format(nom(src), dollars(montant)))
end, false)

RegisterCommand('metier', function(src, args)
    local m = (args[1] or ''):lower()
    if not METIERS[m] then
        local t = {}
        for cle, x in pairs(METIERS) do t[#t + 1] = ('%s (salaire %s)'):format(cle, dollars(x.salaire)) end
        table.sort(t)
        return dire(src, ('Ton métier : %s. Métiers : %s. Exemple : /metier police'):format(METIERS[metier(src)].nom, table.concat(t, ', ')))
    end
    if not a_un(src, 'metiers') then return dire(src, 'Il faut être à une agence des métiers.') end
    if MIRAGE.en_service and MIRAGE.en_service(tonumber(src)) then return dire(src, 'Finis d’abord ton service.') end
    if m == 'civil' then
        if metier(src) ~= 'civil' then MIRAGE.licencier(comptes(src)) end
        return dire(src, ('Tu es maintenant %s. %s'):format(METIERS[m].nom, METIERS[m].texte))
    end
    -- Un métier avec un patron passe par une candidature et un entretien (recrutement.lua).
    local r = MIRAGE.postuler(tonumber(src), m)
    if r then dire(src, r) end
end, false)

RegisterCommand('livraison', function(src)
    if not a_un(src, 'depot') then return dire(src, 'Il faut partir d’un dépôt de livraison.') end
    if metier(src) == 'livreur' then
        local permis, pourquoi = MIRAGE.monde('peut_exercer', tonumber(src), 'livreur')
        if permis == false then return dire(src, pourquoi) end
    end
    nouvelle_course(tonumber(src))
end, false)

RegisterCommand('stop', function(src)
    courses[tonumber(src)] = nil
    TriggerClientEvent('mirage:cible', src, nil)
    dire(src, 'Livraison arrêtée.')
end, false)

RegisterCommand('recherches', function(src)
    local t = {}
    for id, n in pairs(etoiles) do
        if n > 0 and DoesPlayerExist(id) then t[#t + 1] = ('%s (numéro %d) : %d étoile(s)'):format(nom(id), id, n) end
    end
    dire(src, #t > 0 and ('Recherchés : ' .. table.concat(t, ' · ')) or 'Personne n’est recherché.')
end, false)

-- ---------------------------------------------------------------- une question à un joueur : oui ou non
-- `q` = { titre, texte, oui, non, duree }. `suite(reponse)` reçoit true, false, ou nil si personne n'a répondu.
local questions, question_n = {}, 0
local function demander(id, q, suite)
    id = tonumber(id)
    if questions[id] or not DoesPlayerExist(id) then return false end
    question_n = question_n + 1
    questions[id] = { n = question_n, fin = os.time() + (q.duree or 20), suite = suite }
    TriggerClientEvent('mirage-ui:question', id, { n = question_n, titre = q.titre, texte = q.texte, oui = q.oui or 'Accepter', non = q.non or 'Refuser', duree = q.duree or 20 })
    return true
end
local function clore(id, reponse)
    local q = questions[id]
    if not q then return end
    questions[id] = nil
    TriggerClientEvent('mirage-ui:question', id, false)
    q.suite(reponse)
end
RegisterNetEvent('mirage:reponse', function(n, oui)
    local id = tonumber(source)
    if questions[id] and questions[id].n == tonumber(n) and type(oui) == 'boolean' then clore(id, oui) end
end)
AddEventHandler('playerDropped', function() clore(tonumber(source), nil) end)
CreateThread(function()
    while true do
        Wait(1000)
        local finies = {}
        for id, q in pairs(questions) do if os.time() >= q.fin then finies[#finies + 1] = id end end
        for _, id in ipairs(finies) do clore(id, nil) end
    end
end)

-- Ce que metiers_serveur.lua utilise d'ici.
MIRAGE = {
    demander = demander, comptes = comptes, dire_argent = dire_argent, a_un = a_un,
    course = nouvelle_course,
    dire = dire, dollars = dollars, distance = distance, ou = ou, argent = argent, ajouter = ajouter, metier = metier, nom = nom, cle = function(id) return cle_de(id) or tostring(id) end,
    points = function() return points end, admin = admin,
    nom_metier = function(m) return METIERS[m] and METIERS[m].nom or m end, texte_metier = function(m) return METIERS[m] and METIERS[m].texte or '' end,
    etoiles = function(id) return etoiles[id] or 0 end,
    effacer_etoiles = function(id) etoiles[id] = nil end,
    rechercher = function(id, n)
        etoiles[id] = math.min(5, (etoiles[id] or 0) + n)
        calme[id] = os.time()
        TriggerClientEvent('chat:addMessage', -1, { args = { 'Mirage', ('%s est recherché : %d étoile(s).'):format(nom(id), etoiles[id]) } })
    end,
    changer_metier = function(id, m)
        metiers[tonumber(id)] = m
        local l = cle_de(id)
        if l then SetResourceKvp('metier:' .. l, m) end
    end,
    essai = GetConvar('mirage_essai', '') == '1',
}
-- Demander quelque chose à mirage-monde ; rien si elle n'est pas là.
function MIRAGE.monde(quoi, ...)
    if GetResourceState('mirage-monde') ~= 'started' then return nil end
    local r = table.pack(pcall(function(...) local X = exports['mirage-monde'] return X[quoi](X, ...) end, ...))
    if r[1] then return table.unpack(r, 2, r.n) end
end

-- L'argent ramassé ou dépensé dans le jeu lui-même (boutiques, passants) suit le compte. Le jeu du joueur le dit : une
-- dépense est toujours prise ; un gain est plafonné, pour qu'un jeu modifié n'imprime pas de billets.
local gagne = {}
RegisterNetEvent('mirage:poche', function(n)
    local id = tonumber(source)
    n = math.floor(tonumber(n) or 0)
    if n < 0 then
        ajouter(id, -math.min(-n, 50000, argent(id)), 'Dépense en ville')
    elseif n > 0 then
        local t = os.time()
        local g = gagne[id]
        if not g or t - g.debut > 600 then g = { debut = t, total = 0 } gagne[id] = g end
        n = math.min(n, 1000 - g.total)
        if n > 0 then
            g.total = g.total + n
            BANQUE.transferer('monde', 'l:' .. comptes(id), n, 'Ramassé en ville')
            dire_argent(id)
        end
    end
end)

-- mirage-perso dit quel personnage est choisi.
AddEventHandler('mirage:perso', function(id, n, nom_choisi)
    id = tonumber(id)
    persos[id] = { n = tonumber(n) or 1, nom = nom_choisi }
    metiers[id], courses[id] = nil, nil
    TriggerClientEvent('mirage:cible', id, nil)
    TriggerClientEvent('mirage:perso:choisi', id)
    dire(id, ('Salut %s ! Compte : %s. Métier : %s. F1 ouvre le menu.'):format(nom(id), dollars(argent(id)), METIERS[metier(id)].nom))
end)

-- ---------------------------------------------------------------- ce que l'interface (mirage-ui) montre
-- Rien ne s'achète ni ne change ici : le menu envoie les commandes ci-dessus, avec leurs vérifications.
local dit, demandes = {}, {}
local function etat(id)
    local c = courses[id]
    return {
        argent = argent(id), liquide = BANQUE.liquide(comptes(id) or ''), banque = BANQUE.banque(comptes(id) or ''), metier = metier(id), metier_nom = METIERS[metier(id)].nom .. (MIRAGE.en_service and MIRAGE.en_service(id) and ' · en service' or ''), etoiles = etoiles[id] or 0,
        course = c and { x = c.but.x, y = c.but.y, prime = c.prime } or nil,
    }
end
local function dire_etat(id, toujours)
    local e = etat(id)
    local s = ('%d|%d|%s|%d|%s'):format(e.liquide, e.banque, e.metier_nom, e.etoiles, e.course and ('%.0f,%.0f,%d'):format(e.course.x, e.course.y, e.course.prime) or '')
    if toujours or dit[id] ~= s then
        dit[id] = s
        TriggerClientEvent('mirage:etat', id, e)
    end
end
local function trie(t, champ)
    local liste = {}
    for cle, a in pairs(t) do liste[#liste + 1] = { cle = cle, nom = a.nom, texte = a.texte, prix = a.prix, salaire = a.salaire, quoi = a.quoi } end
    table.sort(liste, function(a, b) return a[champ] == b[champ] and a.cle < b.cle or a[champ] < b[champ] end)
    return liste
end
local AGENCE = trie(METIERS, 'salaire')

RegisterNetEvent('mirage:menu:demande', function()
    local id = tonumber(source)
    local t = GetGameTimer()
    if demandes[id] and t - demandes[id] < 200 then return end
    demandes[id] = t
    local ici, pres = ou(id), {}
    for type in pairs(TYPES) do
        local d
        for _, p in ipairs(points) do
            if p.type == type and ici then d = math.min(d or 1e9, distance(p, ici)) end
        end
        pres[type] = { ici = a_un(id, type), m = d and math.floor(d) or nil }
    end
    local joueurs = {}
    for _, sid in ipairs(GetPlayers()) do
        local j = tonumber(sid)
        local ok, ping = pcall(GetPlayerPing, j)
        joueurs[#joueurs + 1] = { id = j, nom = nom(j), metier = METIERS[metier(j)].nom, etoiles = etoiles[j] or 0, ping = ok and ping or nil }
    end
    table.sort(joueurs, function(a, b) return a.id < b.id end)
    local e = etat(id)
    TriggerClientEvent('mirage:menu', id, {
        nom = nom(id), serveur = GetConvar('sv_hostname', 'Mirage Online'), max = GetConvarInt('sv_maxclients', 0),
        argent = e.argent, liquide = e.liquide, banque = e.banque, compte = MIRAGE.compte_menu and MIRAGE.compte_menu(id) or nil, metier = e.metier, metier_nom = e.metier_nom, salaire = METIERS[e.metier].salaire, etoiles = e.etoiles,
        articles = MIRAGE.articles, voitures = MIRAGE.voitures, affaires = MIRAGE.affaires and MIRAGE.affaires(id) or nil, metiers = AGENCE, pres = pres, joueurs = joueurs, admin = admin(id), points = #points, missions = MIRAGE.missions_menu(id), service = MIRAGE.service_menu and MIRAGE.service_menu(id) or nil,
    })
end)

RegisterCommand('annonce', function(src, args)
    if tonumber(src) ~= 0 and not admin(src) then return dire(src, 'Réservé aux admins du serveur.') end
    local texte = table.concat(args, ' '):sub(1, 200)
    if texte ~= '' then TriggerClientEvent('mirage-ui:ligne', -1, { genre = 'annonce', texte = texte }) end
end, false)

-- ---------------------------------------------------------------- arrivées, départs, duels
local function avec_perso()
    local ok, e = pcall(GetResourceState, 'mirage-perso')
    return ok and e == 'started'
end
local function accueillir(id)
    if not DoesPlayerExist(id) then return end
    if not persos[id] and avec_perso() then TriggerEvent('mirage-perso:qui', id) end
    TriggerClientEvent('mirage:points', id, points)
    TriggerClientEvent('mirage:argent', id, argent(id))
    dire_etat(id, true)
end
RegisterNetEvent('mirage:pret', function() accueillir(tonumber(source)) end)

AddEventHandler('playerJoining', function()
    local id = tonumber(source)

    SetTimeout(8000, function()
        if not DoesPlayerExist(id) then return end
        accueillir(id)
        if not avec_perso() then dire(id, ('Bienvenue sur Mirage Online. Compte : %s. Métier : %s. F1 ouvre le menu.'):format(dollars(argent(id)), METIERS[metier(id)].nom)) end
    end)
end)

AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    metiers[id], courses[id], etoiles[id], calme[id], dit[id], demandes[id], persos[id], gagne[id] = nil, nil, nil, nil, nil, nil, nil, nil
end)

AddEventHandler('playerDied', function(victime, tueur)
    victime, tueur = tonumber(victime), tonumber(tueur)
    if not tueur or tueur == 0 or tueur == victime or not DoesPlayerExist(tueur) then return end
    if MIRAGE.mort_de_jeu(victime, tueur) then return end
    local n = etoiles[victime] or 0
    if metier(tueur) == 'police' and n > 0 then
        -- Un policier arrête un joueur recherché : il est payé, et le joueur n'est plus recherché.
        etoiles[victime] = 0
        ajouter(tueur, 300 * n, 'Prime d’arrestation', 'e:ville')
        dire(tueur, ('Arrestation de %s : +%s.'):format(nom(victime), dollars(300 * n)))
        return dire(victime, 'Tu as été arrêté : tu n’es plus recherché.')
    end
    local perte = math.min(200, math.floor(argent(victime) * 0.05))
    -- On ne vole que ce que la victime a sur elle : l'argent en banque est à l'abri.
    local lv, lt = comptes(victime), comptes(tueur)
    perte = lv and math.min(perte, BANQUE.liquide(lv)) or 0
    if perte > 0 and lt then
        BANQUE.transferer('l:' .. lv, 'l:' .. lt, perte, 'Argent pris sur quelqu’un')
        dire_argent(victime) dire_argent(tueur)
        dire(tueur, ('Tu lui as pris %s.'):format(dollars(perte)))
    end
    if perte > 0 then dire(victime, ('Tu as perdu %s.'):format(dollars(perte))) end
    if n == 0 and metier(tueur) ~= 'police' then
        -- S'en prendre à quelqu'un qui n'était pas recherché rend recherché.
        etoiles[tueur] = math.min(5, (etoiles[tueur] or 0) + 1)
        calme[tueur] = os.time()
        TriggerClientEvent('chat:addMessage', -1, { args = { 'Mirage', ('%s est recherché : %d étoile(s). Les policiers touchent %s pour l’arrêter.'):format(nom(tueur), etoiles[tueur], dollars(300 * etoiles[tueur])) } })
    end
end)

-- Chaque seconde : les livraisons arrivées, et les routes apprises des joueurs qui roulent.
CreateThread(function()
    while true do
        Wait(1000)
        for _, sid in ipairs(GetPlayers()) do
            local id = tonumber(sid)
            local ici = ou(id)
            dire_etat(id)
            if ici then
                local c = courses[id]
                if c and distance(c.but, ici) < 14 then
                    -- Le client paie l'entreprise, l'entreprise paie le livreur.
                    BANQUE.transferer('monde', 'e:livraison', math.floor(c.prime * ECO.marge_livraison), 'Course payée par un client')
                    ajouter(id, c.prime, 'Livraison', 'e:livraison')
                    dire(id, ('Livré : +%s. Ton compte : %s.'):format(dollars(c.prime), dollars(argent(id))))
                    nouvelle_course(id)
                end
                local ped = GetPlayerPed(id)
                local okv, veh = pcall(GetVehiclePedIsIn, ped)
                local oks, vitesse = pcall(GetEntitySpeed, ped)
                if okv and veh and veh ~= 0 and oks and (vitesse or 0) > 8 then noter_route(ici) end
            end
        end
    end
end)

-- Chaque minute : les heures de service, la paie si un mois vient de finir, et une étoile en moins après cinq minutes de calme.
local bouge = {}
local function payer_les_mois(id)
    local l = comptes(id)
    if not l then return end
    for _, f in ipairs(BANQUE.verser(l)) do
        dire_argent(id)
        dire(id, ('Paie du mois %s : +%s sur ton compte. La fiche est dans le menu, onglet Banque.'):format(f.mois, dollars(f.net)))
        TriggerClientEvent('mirage-ui:paie', id, f)
    end
end
MIRAGE.payer_les_mois = payer_les_mois
CreateThread(function()
    while true do
        Wait(60000)
        local t = os.time()
        BANQUE.dotation()
        for _, sid in ipairs(GetPlayers()) do
            local id = tonumber(sid)
            local ici, l = ou(id), (persos[id] or not avec_perso()) and comptes(id)
            local b = bouge[id]
            if ici and (not b or distance(b, ici) > 5) then b = { x = ici.x, y = ici.y, t = t } bouge[id] = b end
            if l and b and t - b.t < ECO.pause then
                local m = metier(id)
                local travaille = m == 'livreur' and courses[id] or (MIRAGE.en_service and MIRAGE.en_service(id))
                BANQUE.compter(l, travaille and m or nil)
            end
            if l then payer_les_mois(id) end
            if (etoiles[id] or 0) > 0 and t - (calme[id] or t) >= 300 then
                etoiles[id], calme[id] = etoiles[id] - 1, t
                dire(id, etoiles[id] > 0 and ('Tu es encore recherché : %d étoile(s).'):format(etoiles[id]) or 'Tu n’es plus recherché.')
            end
        end
    end
end)
