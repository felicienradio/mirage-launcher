-- Essence. Le serveur garde le niveau (en litres) par plaque, le baisse selon le trajet qu'il voit, et encaisse.
-- Le jeu du conducteur ne dit qu'une chose : le genre de véhicule. Le reste est décidé ici.
local P = exports['mirage-online']
local COMPTE, CLE, MAX, JOURS = 'e:essence', 'essence', 2000, 45
local niveaux = {}   -- plaque -> { litres, genre, dernier jour d'usage }
local vus = {}       -- numéro réseau -> { plaque, genre, p, t, alerte, envoye, vide }
local occupe = {}    -- joueur -> plein ou dépannage en cours
local muets = {}     -- véhicule conduit dont le jeu ne dit rien, ou « sans moteur » -> { secondes, vélo }
local dernier = {}   -- joueur -> dernier véhicule conduit
local invites = {}  -- joueur -> invite affichée
local sale = false

local function jour() return os.time() // 86400 end
do
    local ok, l = pcall(function() return json.decode(GetResourceKvpString(CLE) or '') end)
    for _, e in ipairs(ok and type(l) == 'table' and l or {}) do
        if type(e.p) == 'string' and MOTEURS[e.g] and tonumber(e.l) and jour() - (tonumber(e.j) or 0) <= JOURS then
            niveaux[e.p] = { l = math.max(0, math.min(MOTEURS[e.g].litres, e.l)), g = e.g, j = e.j }
        end
    end
end
local function garder()
    if not sale then return end
    sale = false
    local l = {}
    for p, n in pairs(niveaux) do if p:sub(1, 1) ~= '#' then l[#l + 1] = { p = p, l = math.floor(n.l * 10 + 0.5) / 10, g = n.g, j = n.j } end end
    table.sort(l, function(a, b) if a.j ~= b.j then return a.j > b.j end return a.p < b.p end)
    while #l > MAX do niveaux[l[#l].p] = nil l[#l] = nil end
    SetResourceKvp(CLE, json.encode(l))
end
AddEventHandler('onResourceStop', function(r) if r == GetCurrentResourceName() then garder() end end)

local function plaque_de(net)
    local ok, p = pcall(GetVehicleNumberPlateText, net)
    if ok and type(p) == 'string' and p:match('%S') then return p end
    return '#' .. net -- sans plaque : gardé jusqu'à ce que le véhicule parte
end
local function ici(net)
    local ok, p = pcall(GetEntityCoords, net)
    if ok and p and not (p.x == 0 and p.y == 0) then return { x = p.x, y = p.y, z = p.z } end
end
local function vitesse(net) local ok, v = pcall(GetEntitySpeed, net) return ok and tonumber(v) or 0 end
local function conduit(id)
    local ped = GetPlayerPed(id)
    if not ped or ped == 0 then return end
    local v = GetVehiclePedIsIn(ped, false) or 0
    if v ~= 0 and GetPedInVehicleSeat(v, -1) == ped then return v end
end

-- La fiche d'un véhicule. La plaque d'un même véhicule peut changer : le niveau la suit, changer de plaque ne remplit rien.
local function fiche(net, genre)
    local v, p = vus[net], plaque_de(net)
    if not v then
        if not MOTEURS[genre] then return end
        v = { plaque = p, genre = genre, p = ici(net), t = GetGameTimer() }
        vus[net] = v
    elseif p ~= v.plaque then
        local n = niveaux[v.plaque]
        if n then
            niveaux[p] = { l = math.min(n.l, niveaux[p] and niveaux[p].l or n.l), g = n.g, j = jour() }
            if v.plaque:sub(1, 1) == '#' then niveaux[v.plaque] = nil end
        end
        v.plaque = p
    end
    local n = niveaux[p]
    if not n then
        n = { l = MOTEURS[v.genre].litres * math.random(45, 90) / 100, g = v.genre, j = jour() }
        niveaux[p] = n
        sale = true
    end
    v.genre = n.g -- le premier genre dit pour cette plaque reste
    return v, n, MOTEURS[n.g]
end
local function part(n) return n.l / MOTEURS[n.g].litres end
local function envoyer(id, net, v, n)
    v.envoye, v.quand, v.pour = part(n), GetGameTimer(), id
    TriggerClientEvent('vie:essence', id, net, math.floor(part(n) * 1000 + 0.5) / 1000, n.l <= 0)
end

local function alerter(id, v, n)
    local f = part(n)
    local a = n.l <= 0 and 3 or f <= 0.1 and 2 or f <= 0.2 and 1 or 0
    if a > (v.alerte or 0) then
        P:dire(id, ('%s. %s'):format(a == 3 and 'Panne sèche' or ('Essence : %d %%'):format(math.floor(f * 100 + 0.5)),
            a == 3 and 'Le moteur est coupé : appuie sur E pour un dépannage.' or a == 2 and 'Presque vide ! Va vite à une station.' or 'Pense à faire le plein.'))
    end
    v.alerte = a
end

-- Toutes les secondes : la distance vue par le serveur, plus un peu de ralenti.
local function tour()
    local t, conduits = GetGameTimer(), {}
    for _, j in ipairs(GetPlayers()) do
        local id = tonumber(j)
        local net = conduit(id)
        if net and not vus[net] then -- jeu muet ou menteur : passé 25 s, ou trop rapide pour un vélo, c’est une voiture
            local x = muets[net] or { n = 0 }
            muets[net] = x
            x.n = x.n + 1
            if x.n > 25 and not x.velo or x.velo and vitesse(net) > 20 then fiche(net, 'auto') end
        end
        if net and vus[net] then
            muets[net] = nil
            conduits[net] = true
            local v, n, m = fiche(net)
            local p = ici(net)
            local dt = math.min(5, math.max(0, (t - v.t) / 1000))
            if v.id ~= id then v.id, v.alerte = id, 0 dt = 0 end
            if p and v.p and dt > 0 and n.l > 0 then
                local d = VIE.distance(p, v.p)
                if d > 150 * dt + 20 then d = 0 end -- téléporté : pas un trajet
                n.l = math.max(0, n.l - (d / 100000 * m.cent + dt / 3600 * m.heure) * FACTEUR)
                n.j = jour()
                sale = true
            end
            if p then v.p = p end
            v.t = t
            dernier[id] = net
            alerter(id, v, n)
            if v.pour ~= id or math.abs((v.envoye or 9) - part(n)) >= 0.01 or t - (v.quand or 0) > 10000 or (n.l <= 0) ~= (v.vide or false) then
                v.vide = n.l <= 0
                envoyer(id, net, v, n)
            end
        end
    end
    for net in pairs(muets) do if not DoesEntityExist(net) then muets[net] = nil end end
    for net, v in pairs(vus) do
        if not conduits[net] then
            v.id, v.t, v.p = nil, t, ici(net) or v.p
            if not DoesEntityExist(net) then
                if v.plaque:sub(1, 1) == '#' then niveaux[v.plaque] = nil end
                vus[net] = nil
            end
        end
    end
end
CreateThread(function()
    local n = 0
    while true do
        Wait(1000)
        local ok, e = pcall(tour)
        if not ok then print('essence : ' .. tostring(e)) end
        n = n + 1
        if n % 30 == 0 then garder() end
    end
end)

-- Le jeu du conducteur annonce son véhicule. Un faux genre ne donne rien : il est figé par plaque, et un vélo rapide est une moto.
local cadence = {}
RegisterNetEvent('vie:essence:genre', function(genre)
    local id = tonumber(source)
    local t = GetGameTimer()
    if type(genre) ~= 'string' or not (MOTEURS[genre] or genre == 'aucun') or cadence[id] and t - cadence[id] < 500 then return end
    cadence[id] = t
    local net = conduit(id)
    if not net or not P:cle(id) then return end
    if genre == 'aucun' then
        if not vus[net] then muets[net] = muets[net] or { n = 0 } muets[net].velo = true end
        return
    end
    local v, n = fiche(net, genre)
    if v then envoyer(id, net, v, n) dernier[id] = net end
end)

-- ---------------------------------------------------------------- stations
local function station(p, genre)
    local mieux, d
    for _, s in ipairs(STATIONS[genre]) do
        local e = VIE.plat(p, { x = s[1], y = s[2] })
        if not d or e < d then mieux, d = s, e end
    end
    return mieux, d
end
-- Le véhicule dont on s'occupe : celui qu'on conduit, sinon le dernier, s'il est à côté.
local function mien(id)
    local net = conduit(id)
    if not net then
        net = dernier[id]
        local a, b = net and vus[net] and DoesEntityExist(net) and ici(net), P:ou(id)
        if not a or not b or VIE.distance(a, b) > 12 then return end
        local qui = GetPedInVehicleSeat(net, -1) or 0
        if qui ~= 0 then return end
    end
    if not vus[net] then return end
    local v, n, m = fiche(net)
    return net, v, n, m
end
-- ---------------------------------------------------------------- à l'écran : la jauge et l'invite, rien dans le téléphone
local function prix_plein(l, m) return math.ceil(l) * m.prix end
-- Ce que E fait maintenant : le plein à la pompe, un dépannage à l'arrêt, ou le chemin de la pompe la plus proche.
local function proposer(id)
    local net, v, n, m = mien(id)
    if not net or occupe[id] or P:empeche(id) then return end
    local s, d = station(ici(net) or P:ou(id), m.station)
    local lent = vitesse(net) <= 1
    if d <= m.portee then
        local manque = m.litres - n.l
        if lent and manque >= 1 then return 'plein', s[3], ('Faire le plein : %s'):format(P:dollars(prix_plein(manque, m))) end
    elseif lent and part(n) <= 0.1 then return 'secours', m.nom .. ' presque à sec', ('Appeler un dépannage : %s'):format(P:dollars(m.secours))
    elseif part(n) <= 0.2 and not v.guide then return 'gps', 'Essence basse', 'Aller à la pompe la plus proche' end
end
local function inviter(id)
    local quoi, nom, aide = proposer(id)
    local cle = quoi and nom .. aide or false
    if cle == (invites[id] or false) then return end
    invites[id] = cle
    TriggerClientEvent('vie:pompe:aide', id, quoi and { nom = nom, aide = aide } or false)
end
local function page(id, note)
    if note then P:dire(id, note) end
    inviter(id)
end

-- Sert `l` litres après `attente` secondes, si le véhicule n'a pas bougé. Payé à la fin, jamais avant.
local function servir(id, net, combien, prix, attente, motif, ok_encore)
    local depart, cle, plaque = ici(net), P:cle(id), vus[net].plaque
    for _, x in pairs(occupe) do if x == plaque then return page(id, 'Quelqu’un s’en occupe déjà.') end end
    occupe[id] = plaque
    page(id, ('Patiente %d secondes sans bouger.'):format(attente))
    SetTimeout(attente * 1000, function()
        occupe[id] = nil
        if not DoesPlayerExist(id) or P:cle(id) ~= cle then return end
        local n2, v, n, m = mien(id)
        local p = n2 == net and ici(net)
        if not p or v.plaque ~= plaque or not depart or VIE.distance(p, depart) > 6 or vitesse(net) > 2 or ok_encore and not ok_encore(n) then return page(id, 'Annulé : le véhicule a bougé.') end
        local l = math.min(combien, m.litres - n.l)
        if l <= 0 then return page(id) end
        local cout = prix or prix_plein(l, m)
        if not P:payer(id, COMPTE, cout, motif) then return page(id, 'Tu n’as pas assez d’argent.') end
        n.l = math.min(m.litres, n.l + l)
        n.j, v.alerte, v.vide, v.guide, sale = jour(), 0, false, nil, true
        garder()
        envoyer(id, net, v, n)
        page(id, ('%d litres, %s payés.'):format(math.ceil(l), P:dollars(cout)))
    end)
end

local ACTES = {}
function ACTES.gps(id)
    local net, v, _, m = mien(id)
    if not net then return end
    local s = station(ici(net) or P:ou(id), m.station)
    v.guide = true
    TriggerClientEvent('vie:gps', id, { x = s[1] + 0.0, y = s[2] + 0.0, z = 3.0, nom = s[3] })
    page(id, 'Le trajet est sur ta carte.')
end
function ACTES.servir(id, valeur)
    if occupe[id] then return end
    local net, _, n, m = mien(id)
    if not net or P:empeche(id) then return page(id) end
    local p = ici(net)
    local _, d = station(p, m.station)
    if d > m.portee then return page(id, 'Tu n’es pas à une station.') end
    if vitesse(net) > 1 then return page(id, 'Arrête-toi d’abord.') end
    local manque = m.litres - n.l
    if manque < 1 then return page(id) end
    local l = valeur == 'plein' and manque or tonumber(valeur)
    if not l or l ~= l or l <= 0 or l > m.litres or valeur ~= 'plein' and l ~= math.floor(l) then return end
    l = math.min(l, manque)
    -- Pas assez pour le plein : on sert ce que la personne peut payer.
    if valeur == 'plein' then l = math.min(l, P:argent(id) // m.prix) end
    if l <= 0 or P:argent(id) < prix_plein(l, m) then return page(id, 'Tu n’as pas assez d’argent.') end
    servir(id, net, l, nil, math.max(3, math.min(10, math.ceil(l / 8))), 'Essence')
end
function ACTES.secours(id)
    if occupe[id] then return end
    local net, _, n, m = mien(id)
    if not net or P:empeche(id) then return page(id) end
    if part(n) > 0.1 then return page(id, 'Il te reste assez pour rouler.') end
    if vitesse(net) > 1 then return page(id, 'Arrête-toi d’abord.') end
    if P:argent(id) < m.secours then return page(id, 'Tu n’as pas assez d’argent.') end
    servir(id, net, m.litres * 0.25, m.secours, 20, 'Dépannage essence', function(x) return part(x) <= 0.1 end)
end

RegisterNetEvent('vie:pompe', function(valeur)
    local id = tonumber(source)
    if occupe[id] or not P:cle(id) then return end
    if valeur ~= nil then return ACTES.servir(id, valeur) end
    local quoi = proposer(id)
    if quoi == 'plein' then ACTES.servir(id, 'plein') elseif quoi then ACTES[quoi](id) end
end)
-- L'invite suit la voiture : une fois par seconde suffit.
CreateThread(function()
    while true do
        Wait(1000)
        for _, j in ipairs(GetPlayers()) do pcall(inviter, tonumber(j)) end
    end
end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    if id then dernier[id], cadence[id], occupe[id], invites[id] = nil, nil, nil, nil end
end)
