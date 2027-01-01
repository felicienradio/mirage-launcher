-- Trois personnages par joueur, gardés par licence. Le jeu du joueur propose, le serveur vérifie et garde.
local fiches, choisi, dernier = {}, {}, {}

local places, decor = {}, {} -- où chacun est, et où chacun choisit
local licences = {} -- gardée : au départ d'un joueur, le serveur ne la donne plus toujours
local function licence(id)
    if licences[id] then return licences[id] end
    local l = GetPlayerIdentifierByType(id, 'license')
    licences[id] = l and #l > 1 and l or nil
    return licences[id]
end
local function trop_vite(id, quoi, delai)
    local k, t = id .. quoi, GetGameTimer()
    if dernier[k] and t - dernier[k] < delai then return true end
    dernier[k] = t
    return false
end
local function auj() local d = os.date('*t') return { a = d.year, m = d.month, j = d.day } end
-- Un numéro que personne d'autre n'a, gardé pour toujours.
local LETTRES = 'ABCDEFGHJKLMNPRSTUVWXYZ'
local function numero_neuf(l, n)
    for _ = 1, 50 do
        local k = math.random(#LETTRES)
        local num = ('VC%06d%s'):format(math.random(0, 999999), LETTRES:sub(k, k))
        if not GetResourceKvpString('numero:' .. num) then
            SetResourceKvp('numero:' .. num, l .. ':' .. n)
            return num
        end
    end
end
local function lire(id)
    if fiches[id] then return fiches[id] end
    local l, f = licence(id), {}
    for n = 1, EMPLACEMENTS do
        local brut = l and GetResourceKvpString(('perso:%s:%d'):format(l, n))
        local ok, d = pcall(json.decode, brut or 'null')
        local p = ok and type(d) == 'table' and PROFIL(d.profil)
        local nom = p and NOM(d.nom, 40)
        if nom then f[n] = { nom = nom, profil = p, carte = type(d.carte) == 'table' and d.carte.numero and d.carte or nil } end
    end
    fiches[id] = f
    return f
end
local function garder(id, n)
    local l, f = licence(id), fiches[id][n]
    if not l then return false end
    SetResourceKvp(('perso:%s:%d'):format(l, n), f and json.encode(f) or '')
    return true
end
local function etat(id, cle, v) pcall(function() Player(id).state:set(cle, v, true) end) end
local function lu(id, cle)
    local ok, v = pcall(function() return Player(id).state[cle] end)
    return ok and v or nil
end
-- Une liste à trous devient un objet : trois cases, toujours.
local function liste(id)
    local f, t = lire(id), {}
    for n = 1, EMPLACEMENTS do
        local p = f[n] and GetResourceKvpString(('photo:%s:%d'):format(licence(id) or id, n))
        t[n] = f[n] and { nom = f[n].nom, profil = f[n].profil, carte = f[n].carte, photo = p and p ~= '' or false } or false
    end
    return t
end
local function publier(id, p)
    etat(id, 'corps', { taille = p.taille, gras = p.gras, muscle = p.muscle, detail = p.detail })
end
local function occupe(id) return lu(id, 'service') or lu(id, 'menotte') or lu(id, 'prison') end

-- ---------------------------------------------------------------- où l'on arrive
-- La première fois, au hasard sur la carte (lieux.lua). Ensuite, là où ce personnage a quitté la ville.

local function cle_lieu(id, n) return ('lieu:%s:%d'):format(licence(id) or id, n) end
local function noter_lieu(id)
    local n = choisi[id]
    if not n or lu(id, 'prison') then return end
    local ok, p = pcall(GetEntityCoords, GetPlayerPed(id))
    -- Trop haut (en vol, en chute) ou position inconnue : on garde la précédente.
    if not ok or not p or (p.x == 0 and p.y == 0) or p.z < -5 or p.z > 250 then return end
    local okh, h = pcall(GetEntityHeading, GetPlayerPed(id))
    places[id] = { x = math.floor(p.x * 10) / 10, y = math.floor(p.y * 10) / 10, z = math.floor(p.z * 10) / 10, h = okh and tonumber(h) or 0.0 }
end
local function garder_lieu(id)
    if choisi[id] and places[id] then SetResourceKvp(cle_lieu(id, choisi[id]), json.encode(places[id])) end
end
local function lieu_de(id, n)
    local ok, l = pcall(json.decode, GetResourceKvpString(cle_lieu(id, n)) or 'null')
    return ok and type(l) == 'table' and tonumber(l.x) and tonumber(l.y) and tonumber(l.z) and l or nil
end
-- Un lieu que personne n'occupe déjà pour choisir son personnage.
local function lieu_au_hasard(id)
    if #LIEUX == 0 then return nil end
    local pris = {}
    for autre, l in pairs(decor) do if autre ~= id then pris[l] = true end end
    local libres = {}
    for _, l in ipairs(LIEUX) do if not pris[l] then libres[#libres + 1] = l end end
    if #libres == 0 then libres = LIEUX end
    return libres[math.random(#libres)]
end
CreateThread(function()
    while true do
        Wait(5000)
        for id in pairs(choisi) do noter_lieu(id) end
    end
end)
CreateThread(function()
    while true do
        Wait(60000)
        for id in pairs(choisi) do garder_lieu(id) end
    end
end)
AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    for id in pairs(choisi) do noter_lieu(id) garder_lieu(id) end
end)

RegisterNetEvent('perso:demande', function()
    local id = tonumber(source)
    if trop_vite(id, 'demande', 1000) then return end
    if not choisi[id] and not decor[id] then decor[id] = lieu_au_hasard(id) end
    TriggerClientEvent('perso:liste', id, liste(id), choisi[id] or false, false, not choisi[id] and decor[id] or nil)
end)

-- ---------------------------------------------------------------- la cabine d'essayage et les tenues gardées
local cabine = {}
local TENUES = 6
local function tenues(id, n)
    local ok, t = pcall(json.decode, GetResourceKvpString(('tenues:%s:%d'):format(licence(id) or id, n)) or 'null')
    return ok and type(t) == 'table' and t or {}
end
local function garder_tenue(id, n, p)
    local t = tenues(id, n)
    table.insert(t, 1, { le = os.date('%d/%m'), modele = p.modele, visage = p.visage, habits = p.habits, sans = p.sans, tenue = p.tenue })
    while #t > TENUES do table.remove(t) end
    SetResourceKvp(('tenues:%s:%d'):format(licence(id) or id, n), json.encode(t))
end
-- mirage-online a vérifié que le joueur est dans un magasin de vêtements.
AddEventHandler('mirage-perso:cabine', function(id)
    id = tonumber(id)
    if not choisi[id] or occupe(id) then return end
    cabine[id] = true
    -- La tenue qu'on porte en entrant est gardée aussi : on pourra la remettre.
    if #tenues(id, choisi[id]) == 0 then garder_tenue(id, choisi[id], lire(id)[choisi[id]].profil) end
    TriggerClientEvent('perso:cabine', id, #tenues(id, choisi[id]))
end)
RegisterNetEvent('perso:tenue', function(k)
    local id = tonumber(source)
    local n = choisi[id]
    k = tonumber(k)
    if not cabine[id] or not n or not k or trop_vite(id, 'garder', 700) then return end
    local t, p = tenues(id, n)[k], lire(id)[n].profil
    if not t or t.modele ~= p.modele or t.visage ~= p.visage then return TriggerClientEvent('perso:garde', id, false, 'Cette tenue ne va plus à ce corps.') end
    p.habits, p.sans, p.tenue = t.habits or {}, t.sans or {}, t.tenue
    garder(id, n)
    cabine[id] = nil
    TriggerClientEvent('perso:garde', id, true, liste(id), n)
end)

RegisterNetEvent('perso:garder', function(n, identite, profil)
    local id = tonumber(source)
    n = tonumber(n)
    if trop_vite(id, 'garder', 700) then return TriggerClientEvent('perso:garde', id, false, 'Doucement : réessaie dans une seconde.') end
    if occupe(id) or not n or n ~= math.floor(n) or n < 1 or n > EMPLACEMENTS then return TriggerClientEvent('perso:garde', id, false, 'Pas maintenant.') end
    profil = PROFIL(profil)
    if not profil then return TriggerClientEvent('perso:garde', id, false, 'Ce personnage n’est pas valable.') end
    -- L'identité se choisit une fois : après, seule l'allure change.
    local vieux = lire(id)[n]
    local carte = vieux and vieux.carte
    if not carte then
        local i, pourquoi = IDENTITE(identite, auj())
        if not i then return TriggerClientEvent('perso:garde', id, false, pourquoi) end
        local l = licence(id)
        i.numero = l and numero_neuf(l, n)
        if not i.numero then return TriggerClientEvent('perso:garde', id, false, 'Le serveur n’a pas pu faire ta carte. Réessaie.') end
        i.faite = os.date('%Y-%m-%d')
        carte = i
    end
    -- En ville, les habits se paient au magasin de vêtements. Ailleurs, « Modifier » garde la même tenue.
    if vieux and vieux.carte and vieux.profil.modele == profil.modele and vieux.profil.visage == profil.visage then
        if cabine[id] and choisi[id] == n then
            local pieces = 0
            for _, r in ipairs(RAYONS) do
                if vieux.profil.habits[r] ~= profil.habits[r] or vieux.profil.sans[r] ~= profil.sans[r] then pieces = pieces + 1 end
            end
            if pieces == 0 then return TriggerClientEvent('perso:garde', id, false, 'Tu n’as rien changé. « Retour » pour sortir.') end
            local ok, paye = pcall(function() return exports['mirage-online']:payer_habits(id, pieces) end)
            if ok and not paye then return TriggerClientEvent('perso:garde', id, false, ('Tu n’as pas assez pour %d pièce%s.'):format(pieces, pieces > 1 and 's' or '')) end
            garder_tenue(id, n, profil)
        else
            profil.habits, profil.sans, profil.tenue = vieux.profil.habits, vieux.profil.sans, vieux.profil.tenue
        end
    end
    cabine[id] = nil
    fiches[id][n] = { nom = carte.prenom .. ' ' .. carte.nom, profil = profil, carte = carte }
    if not garder(id, n) then return TriggerClientEvent('perso:garde', id, false, 'Le serveur n’a pas pu l’enregistrer.') end
    TriggerClientEvent('perso:garde', id, true, liste(id), n)
end)

RegisterNetEvent('perso:effacer', function(n)
    local id = tonumber(source)
    n = tonumber(n)
    if trop_vite(id, 'garder', 700) or occupe(id) or not n or not lire(id)[n] or choisi[id] == n then return end
    fiches[id][n] = nil
    garder(id, n)
    SetResourceKvp(('photo:%s:%d'):format(licence(id) or id, n), '')
    SetResourceKvp(cle_lieu(id, n), '')
    SetResourceKvp(('tenues:%s:%d'):format(licence(id) or id, n), '')
    TriggerEvent('mirage-perso:efface', id, n)
    TriggerClientEvent('perso:liste', id, liste(id), choisi[id] or false, true)
end)

local function annoncer(id)
    local n = choisi[id]
    local f = n and lire(id)[n]
    if f then TriggerEvent('mirage:perso', id, n, f.nom) end
end
RegisterNetEvent('perso:jouer', function(n)
    local id = tonumber(source)
    n = tonumber(n)
    local f = n and lire(id)[n]
    if not f or not f.carte or trop_vite(id, 'jouer', 700) or occupe(id) then return end
    -- Changer de personnage : l'ancien garde l'endroit où on le laisse.
    if choisi[id] then noter_lieu(id) garder_lieu(id) end
    local premier = not choisi[id]
    if choisi[id] ~= n then
        places[id] = nil
        local l = lieu_de(id, n)
        -- Un personnage neuf commence dans le décor où on l'a choisi, ou ailleurs au hasard si l'on était déjà en ville.
        if not l and not premier then l = lieu_au_hasard(id) end
        if l then TriggerClientEvent('perso:lieu', id, l) end
    end
    decor[id], cabine[id] = nil, nil
    choisi[id] = n
    etat(id, 'nom', f.nom)
    publier(id, f.profil)
    annoncer(id)
end)
-- mirage-online a redémarré et ne sait plus qui est qui.
AddEventHandler('mirage-perso:qui', function(id) annoncer(tonumber(id)) end)

-- ---------------------------------------------------------------- la carte d'identité
-- La photo est prise par le jeu du joueur à l'enregistrement. Une petite image JPEG, rien d'autre.
RegisterNetEvent('perso:photo', function(n, image)
    local id = tonumber(source)
    n = tonumber(n)
    if trop_vite(id, 'photo', 1500) or not n or not lire(id)[n] or type(image) ~= 'string' or #image > 40000 then return end
    if not image:match('^data:image/jpeg;base64,/9j/[%w+/]+=?=?$') then return end
    local l = licence(id)
    if not l then return end
    SetResourceKvp(('photo:%s:%d'):format(l, n), image)
    TriggerClientEvent('perso:photo_ok', id, n)
end)
-- La carte vient toujours d'ici, jamais du jeu de celui qui la montre.
local function carte_de(id, n)
    n = n or choisi[id]
    local f = n and lire(id)[n]
    if not f or not f.carte then return nil end
    local c, photo = f.carte, GetResourceKvpString(('photo:%s:%d'):format(licence(id) or id, n))
    return { prenom = c.prenom, nom = c.nom, ne = c.ne, age = AGE(c.ne, auj()), sexe = f.profil.sexe, numero = c.numero, faite = c.faite, nation = c.nation or 'américaine', parents = c.parents or {}, photo = photo and photo ~= '' and photo or nil }
end
-- La carte qu'on vient de recevoir, dans l'écran des personnages.
RegisterNetEvent('perso:carte', function(n)
    local id = tonumber(source)
    n = tonumber(n)
    if trop_vite(id, 'carte', 800) or not n or not lire(id)[n] then return end
    TriggerClientEvent('perso:carte', id, carte_de(id, n) or false)
end)
local function ou(id)
    local ok, p = pcall(GetEntityCoords, GetPlayerPed(id))
    return ok and p and (p.x ~= 0 or p.y ~= 0) and p or nil
end
local function dire(id, t) TriggerClientEvent('chat:addMessage', id, { args = { 'Mirage', t } }) end
-- Appelé aussi par mirage-online, qui a déjà vérifié le policier et la distance.
AddEventHandler('mirage-perso:montrer', function(de, vers, plus)
    local c = carte_de(tonumber(de))
    if not c then return dire(tonumber(vers), 'Cette personne n’a pas de carte.') end
    if type(plus) == 'table' then for k, v in pairs(plus) do c[k] = v end end
    TriggerClientEvent('mirage-ui:carte', tonumber(vers), c)
end)
RegisterCommand('carte', function(src)
    local id = tonumber(src)
    if id == 0 or trop_vite(id, 'carte', 800) then return end
    local c = carte_de(id)
    if not c then return dire(id, 'Tu n’as pas encore de carte d’identité.') end
    c.moi = true
    TriggerClientEvent('mirage-ui:carte', id, c)
end, false)
RegisterCommand('montrer', function(src, args)
    local id = tonumber(src)
    if id == 0 or trop_vite(id, 'montrer', 2000) then return end
    local c, moi, vers, d = carte_de(id), ou(id), tonumber(args[1]), 5.0
    if not c then return dire(id, 'Tu n’as pas encore de carte d’identité.') end
    if lu(id, 'menotte') then return dire(id, 'Pas avec les menottes.') end
    local mieux
    for _, x in ipairs(GetPlayers()) do
        x = tonumber(x)
        local p = x ~= id and (not vers or vers == x) and moi and ou(x)
        local e = p and math.sqrt((p.x - moi.x) ^ 2 + (p.y - moi.y) ^ 2 + (p.z - moi.z) ^ 2)
        if e and e <= d then mieux, d = x, e end
    end
    if not mieux then return dire(id, 'Personne à moins de 5 m.') end
    TriggerClientEvent('mirage-ui:carte', mieux, c)
    dire(id, 'Tu montres ta carte à la personne en face.')
end, false)

AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    noter_lieu(id)
    garder_lieu(id)
    fiches[id], choisi[id], places[id], decor[id], licences[id], cabine[id] = nil, nil, nil, nil, nil, nil
    for _, q in ipairs({ 'demande', 'garder', 'jouer', 'photo', 'carte', 'montrer' }) do dernier[id .. q] = nil end
end)
