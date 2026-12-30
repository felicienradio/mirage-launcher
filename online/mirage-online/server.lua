-- Mirage Online : chaque joueur a un compte en dollars gardé d'une session à l'autre, un salaire, un métier, des
-- boutiques et des points posés sur la carte. Tout se décide ici, sur le serveur : le jeu du joueur ne fait qu'afficher.
local DEPART, SALAIRE_MIN = 2500, 10
local PRES = 15.0 -- à combien de mètres d'un point on peut s'en servir
local ARTICLES = {
    buggy = { prix = 500, nom = 'Dominator Buggy', texte = 'Livré devant toi', quoi = 'voiture', modele = '0x10B562DEC1E138AA' },
    montagne = { prix = 1200, nom = 'Vapid Montagne', texte = 'Livré devant toi', quoi = 'voiture', modele = '0xAB8A9425D879B1C4' },
    soin = { prix = 150, nom = 'Soin complet', texte = 'Toute ta santé, tout de suite', quoi = 'soin' },
    gilet = { prix = 400, nom = 'Gilet pare-balles', texte = 'Armure pleine', quoi = 'gilet' },
    reparation = { prix = 250, nom = 'Réparation du véhicule', texte = 'Celui où tu es assis', quoi = 'reparer' },
}
local METIERS = {
    civil = { nom = 'Civil', salaire = 250, texte = 'Pas de métier : le salaire de base.' },
    livreur = { nom = 'Livreur', salaire = 250, texte = 'Tes livraisons paient 25 % de plus. Pars d’un dépôt.' },
    police = { nom = 'Policier', salaire = 400, texte = 'Arrête les joueurs recherchés : 300 $ par étoile.' },
}
local TYPES = { boutique = 'Boutique', metiers = 'Agence des métiers', depot = 'Dépôt de livraison' }
local comptes, metiers, courses, depuis, etoiles, calme = {}, {}, {}, {}, {}, {}

local function dire(id, texte)
    TriggerClientEvent('chat:addMessage', id, { args = { 'Mirage', texte } })
end
local function dollars(n) return ('%d $'):format(n) end
local function licence(id) return GetPlayerIdentifierByType(id, 'license') end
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
local function argent(id)
    id = tonumber(id)
    if comptes[id] == nil then
        local l = licence(id)
        comptes[id] = tonumber(l and GetResourceKvpString('argent:' .. l) or nil) or DEPART
    end
    return comptes[id]
end
local function ajouter(id, montant)
    id = tonumber(id)
    comptes[id] = math.max(0, math.floor(argent(id) + montant))
    local l = licence(id)
    if l then SetResourceKvp('argent:' .. l, tostring(comptes[id])) end
    TriggerClientEvent('mirage:argent', id, comptes[id])
end
local function metier(id)
    id = tonumber(id)
    if metiers[id] == nil then
        local l = licence(id)
        local m = l and GetResourceKvpString('metier:' .. l) or nil
        metiers[id] = METIERS[m] and m or 'civil'
    end
    return metiers[id]
end

-- ---------------------------------------------------------------- points sur la carte
local SPAWN = { x = -2283.9, y = -5936.5, z = 2.9 }
local points = lire('points') or {
    { type = 'boutique', nom = 'Boutique du départ', x = SPAWN.x + 9.0, y = SPAWN.y, z = SPAWN.z },
    { type = 'metiers', nom = 'Agence des métiers', x = SPAWN.x - 9.0, y = SPAWN.y, z = SPAWN.z },
    { type = 'depot', nom = 'Dépôt du départ', x = SPAWN.x, y = SPAWN.y + 9.0, z = SPAWN.z },
}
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
    if not TYPES[type] or not ici then return dire(src, 'Exemple : /poser boutique Garage du port. Types : boutique, metiers, depot.') end
    local nom = table.concat(args, ' ', 2)
    if nom == '' then nom = TYPES[type] end
    points[#points + 1] = { type = type, nom = nom:sub(1, 40), x = ici.x, y = ici.y, z = ici.z }
    garder_points()
    dire(src, ('Point posé ici : %s (%s). Il y en a %d.'):format(nom, TYPES[type], #points))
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
local function nouvelle_course(id)
    local ici, choix = ou(id), {}
    for _, r in ipairs(routes) do
        local d = ici and distance(r, ici) or 0
        if d > 350 and d < 4000 then choix[#choix + 1] = r end
    end
    if #choix == 0 then
        courses[id] = nil
        TriggerClientEvent('mirage:cible', id, nil)
        return dire(id, 'Pas encore de destination connue par ici. Roule un peu en ville : le serveur apprend les routes, puis reviens.')
    end
    local but = choix[math.random(#choix)]
    local d = distance(but, ici)
    local prime = math.max(150, math.floor(d * 0.6))
    if metier(id) == 'livreur' then prime = math.floor(prime * 1.25) end
    courses[id] = { but = but, prime = prime }
    TriggerClientEvent('mirage:cible', id, but.x, but.y, but.z)
    dire(id, ('Livraison : %d m, %s à l’arrivée. Suis le repère jaune. F1 pour l’arrêter.'):format(math.floor(d), dollars(prime)))
end

-- ---------------------------------------------------------------- commandes des joueurs
RegisterCommand('aide', function(src)
    dire(src, '/argent · /donner <numéro> <montant> · /boutique · /acheter <article> · /metier <nom> · /livraison · /stop · /points · /recherches')
end, false)

RegisterCommand('argent', function(src)
    dire(src, ('Ton compte : %s. Métier : %s.'):format(dollars(argent(src)), METIERS[metier(src)].nom))
end, false)

RegisterCommand('donner', function(src, args)
    local vers, montant = tonumber(args[1]), math.floor(tonumber(args[2]) or 0)
    if not vers or montant < 1 or not DoesPlayerExist(vers) or vers == tonumber(src) then
        return dire(src, 'Exemple : /donner 2 500 (le numéro du joueur, puis le montant).')
    end
    if argent(src) < montant then return dire(src, 'Tu n’as pas assez : ' .. dollars(argent(src))) end
    ajouter(src, -montant)
    ajouter(vers, montant)
    dire(src, ('Tu as donné %s à %s.'):format(dollars(montant), GetPlayerName(vers) or '?'))
    dire(vers, ('%s t’a donné %s.'):format(GetPlayerName(src) or '?', dollars(montant)))
end, false)

RegisterCommand('boutique', function(src)
    local t = {}
    for cle, a in pairs(ARTICLES) do t[#t + 1] = ('%s : %s (%s)'):format(cle, a.nom, dollars(a.prix)) end
    table.sort(t)
    dire(src, table.concat(t, ' · '))
    dire(src, a_un(src, 'boutique') and 'Pour acheter : /acheter soin' or 'Va à une boutique pour acheter.')
end, false)

RegisterCommand('acheter', function(src, args)
    local a = ARTICLES[(args[1] or ''):lower()]
    if not a then return dire(src, 'Article inconnu. /boutique donne la liste.') end
    if not a_un(src, 'boutique') then return dire(src, 'Il faut être dans une boutique (repère vert)..') end
    if argent(src) < a.prix then return dire(src, ('Il te manque %s.'):format(dollars(a.prix - argent(src)))) end
    ajouter(src, -a.prix)
    TriggerClientEvent('mirage:article', src, a.quoi, a.modele, a.nom)
    dire(src, ('%s : %s. Il te reste %s.'):format(a.nom, dollars(a.prix), dollars(argent(src))))
end, false)

RegisterCommand('metier', function(src, args)
    local m = (args[1] or ''):lower()
    if not METIERS[m] then
        local t = {}
        for cle, x in pairs(METIERS) do t[#t + 1] = ('%s (salaire %s)'):format(cle, dollars(x.salaire)) end
        table.sort(t)
        return dire(src, ('Ton métier : %s. Métiers : %s. Exemple : /metier police'):format(METIERS[metier(src)].nom, table.concat(t, ', ')))
    end
    if not a_un(src, 'metiers') then return dire(src, 'Il faut être à une agence des métiers (repère bleu)..') end
    metiers[tonumber(src)] = m
    local l = licence(src)
    if l then SetResourceKvp('metier:' .. l, m) end
    dire(src, ('Tu es maintenant %s. %s'):format(METIERS[m].nom, METIERS[m].texte))
end, false)

RegisterCommand('livraison', function(src)
    if not a_un(src, 'depot') then return dire(src, 'Il faut partir d’un dépôt de livraison (repère orange)..') end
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
        if n > 0 and DoesPlayerExist(id) then t[#t + 1] = ('%s (numéro %d) : %d étoile(s)'):format(GetPlayerName(id) or '?', id, n) end
    end
    dire(src, #t > 0 and ('Recherchés : ' .. table.concat(t, ' · ')) or 'Personne n’est recherché.')
end, false)

-- ---------------------------------------------------------------- ce que l'interface (mirage-ui) montre
-- Rien ne s'achète ni ne change ici : le menu envoie les commandes ci-dessus, avec leurs vérifications.
local dit, demandes = {}, {}
local function etat(id)
    local c = courses[id]
    return {
        argent = argent(id), metier = metier(id), metier_nom = METIERS[metier(id)].nom, etoiles = etoiles[id] or 0,
        course = c and { x = c.but.x, y = c.but.y, prime = c.prime } or nil,
    }
end
local function dire_etat(id, toujours)
    local e = etat(id)
    local s = ('%d|%s|%d|%s'):format(e.argent, e.metier, e.etoiles, e.course and ('%.0f,%.0f,%d'):format(e.course.x, e.course.y, e.course.prime) or '')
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
local VITRINE, AGENCE = trie(ARTICLES, 'prix'), trie(METIERS, 'salaire')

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
        joueurs[#joueurs + 1] = { id = j, nom = GetPlayerName(j) or '?', metier = METIERS[metier(j)].nom, etoiles = etoiles[j] or 0, ping = ok and ping or nil }
    end
    table.sort(joueurs, function(a, b) return a.id < b.id end)
    local e = etat(id)
    TriggerClientEvent('mirage:menu', id, {
        nom = GetPlayerName(id) or '?', serveur = GetConvar('sv_hostname', 'Mirage Online'), max = GetConvarInt('sv_maxclients', 0),
        argent = e.argent, metier = e.metier, metier_nom = e.metier_nom, salaire = METIERS[e.metier].salaire, etoiles = e.etoiles,
        salaire_dans = math.ceil((SALAIRE_MIN * 60 - (os.time() - (depuis[id] or os.time()))) / 60),
        articles = VITRINE, metiers = AGENCE, pres = pres, joueurs = joueurs, admin = admin(id), points = #points,
    })
end)

RegisterCommand('annonce', function(src, args)
    if tonumber(src) ~= 0 and not admin(src) then return dire(src, 'Réservé aux admins du serveur.') end
    local texte = table.concat(args, ' '):sub(1, 200)
    if texte ~= '' then TriggerClientEvent('mirage-ui:ligne', -1, { genre = 'annonce', texte = texte }) end
end, false)

-- ---------------------------------------------------------------- arrivées, départs, duels
local function accueillir(id)
    if not DoesPlayerExist(id) then return end
    TriggerClientEvent('mirage:points', id, points)
    TriggerClientEvent('mirage:argent', id, argent(id))
    dire_etat(id, true)
end
RegisterNetEvent('mirage:pret', function() accueillir(tonumber(source)) end)

AddEventHandler('playerJoining', function()
    local id = tonumber(source)
    depuis[id] = os.time()
    SetTimeout(8000, function()
        if not DoesPlayerExist(id) then return end
        accueillir(id)
        dire(id, ('Bienvenue sur Mirage Online. Compte : %s. Métier : %s. F1 ouvre le menu.'):format(dollars(argent(id)), METIERS[metier(id)].nom))
    end)
end)

AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    comptes[id], metiers[id], courses[id], depuis[id], etoiles[id], calme[id], dit[id], demandes[id] = nil, nil, nil, nil, nil, nil, nil, nil
end)

AddEventHandler('playerDied', function(victime, tueur)
    victime, tueur = tonumber(victime), tonumber(tueur)
    if not tueur or tueur == 0 or tueur == victime or not DoesPlayerExist(tueur) then return end
    local n = etoiles[victime] or 0
    if metier(tueur) == 'police' and n > 0 then
        -- Un policier arrête un joueur recherché : il est payé, et le joueur n'est plus recherché.
        etoiles[victime] = 0
        ajouter(tueur, 300 * n)
        dire(tueur, ('Arrestation de %s : +%s.'):format(GetPlayerName(victime) or '?', dollars(300 * n)))
        return dire(victime, 'Tu as été arrêté : tu n’es plus recherché.')
    end
    local perte = math.min(200, math.floor(argent(victime) * 0.05))
    ajouter(victime, -perte)
    ajouter(tueur, 100 + perte)
    dire(tueur, ('Prime : %s.'):format(dollars(100 + perte)))
    if perte > 0 then dire(victime, ('Tu as perdu %s.'):format(dollars(perte))) end
    if n == 0 and metier(tueur) ~= 'police' then
        -- S'en prendre à quelqu'un qui n'était pas recherché rend recherché.
        etoiles[tueur] = math.min(5, (etoiles[tueur] or 0) + 1)
        calme[tueur] = os.time()
        TriggerClientEvent('chat:addMessage', -1, { args = { 'Mirage', ('%s est recherché : %d étoile(s). Les policiers touchent %s pour l’arrêter.'):format(GetPlayerName(tueur) or '?', etoiles[tueur], dollars(300 * etoiles[tueur])) } })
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
                    ajouter(id, c.prime)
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

-- Chaque minute : le salaire toutes les dix minutes de présence, et une étoile en moins après cinq minutes de calme.
CreateThread(function()
    while true do
        Wait(60000)
        local t = os.time()
        for _, sid in ipairs(GetPlayers()) do
            local id = tonumber(sid)
            depuis[id] = depuis[id] or t
            if t - depuis[id] >= SALAIRE_MIN * 60 then
                depuis[id] = t
                local s = METIERS[metier(id)].salaire
                ajouter(id, s)
                dire(id, ('Salaire de %s : +%s. Ton compte : %s.'):format(METIERS[metier(id)].nom, dollars(s), dollars(argent(id))))
            end
            if (etoiles[id] or 0) > 0 and t - (calme[id] or t) >= 300 then
                etoiles[id], calme[id] = etoiles[id] - 1, t
                dire(id, etoiles[id] > 0 and ('Tu es encore recherché : %d étoile(s).'):format(etoiles[id]) or 'Tu n’es plus recherché.')
            end
        end
    end
end)
