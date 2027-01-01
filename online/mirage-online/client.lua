-- Mirage Online, côté joueur : les points sur la carte et dans le monde, le repère d'une livraison et ce qu'on achète.
-- Les comptes, les métiers et les prix sont tenus par le serveur.
-- À chaque lieu, quelqu'un accueille : pas de cercle au sol.
-- Chacun dans la tenue de son métier. Deux modèles : une femme ou un homme selon le lieu.
local ACCUEIL = {
    banque = { 's_f_x_aa_fleecabankteller_00', 's_m_x_aa_fleecabankteller_00' }, vetements = { 's_f_x_aa_shopkeeperclothingmid_00', 's_m_x_aa_shopkeeperclothingmid_00' },
    armurerie = { 's_m_x_aa_ammunationcity_00', 's_f_x_aa_ammunationcity_00' }, concession = { 's_m_x_aa_shopkeepercarsales_00', 's_f_x_aa_shopkeepercarsales_00' },
    garage = { 's_m_x_aa_genmechanic_00', 's_f_x_aa_genmech_00' }, boutique = { 's_f_x_aa_shopkeeperconveniencestorefranchise_00', 's_m_x_aa_shopkeeperconveniencestorefranchise_00' },
    metiers = { 's_f_x_aa_officeworkermid_00', 's_m_x_aa_officeworkermid_00' }, depot = { 's_m_x_aa_deliverydrivercorporate_00', 's_m_x_aa_warehouseworker_00' },
}
for cle, s in pairs(SERVICES or {}) do ACCUEIL[cle] = { s.accueil } end
local points, traces, gens, pres = {}, {}, {}, nil
local cible_point = nil
local tourne = {} -- jusqu'à quand chaque employé finit son demi-tour

local function dire(texte)
    TriggerEvent('chat:addMessage', { args = { 'Mirage', texte } })
end

local function sol(x, y, z)
    local ok, trouve, h = pcall(GetGroundZFor_3dCoord, x, y, z + 1.0)
    return (ok and trouve and h or z - 0.9) + 0.05
end

-- Les images du jeu qui existent vraiment (essayées une à une) : le jeu accepte tout nom sans dire s'il le connaît.
local ICONES = {
    boutique = 'bag', banque = 'cash', garage = 'garage', concession = 'car', metiers = 'briefcase', depot = 'van', police = 'law',
}
local function tracer(x, y, z, nom, groupe, genre)
    local image = ICONES[genre or '']
    local ok, b = pcall(BlipAddForCoords, GetHashKey(image and 'blip_style_taxi' or 'blip_style_buddy'), x, y, z)
    if not (ok and b and b ~= 0) then return nil end
    if image then pcall(SetBlipSprite, b, GetHashKey('blip_' .. image), true) end
    pcall(SetBlipCustomName, b, nom)
    pcall(SetBlipInLegend, b, true)
    if groupe then pcall(SetBlipMapGroup, b, groupe) end
    return b
end

-- La carte : un onglet « Mirage » avec les boutiques, les agences et les dépôts.
pcall(CreateMapCategory, 'mirage', 'Mirage')
for cle, titre in pairs({ boutique = 'Supérettes', banque = 'Banques et distributeurs', vetements = 'Vêtements', armurerie = 'Armureries', concession = 'Concessionnaires', garage = 'Garages' }) do pcall(CreateMapGroup, 'mirage', 'mirage.' .. cle, titre) end
pcall(CreateMapGroup, 'mirage', 'mirage.metiers', 'Agences des métiers')
pcall(CreateMapGroup, 'mirage', 'mirage.depot', 'Dépôts de livraison')
for cle, s in pairs(SERVICES or {}) do pcall(CreateMapGroup, 'mirage', 'mirage.' .. cle, s.lieu) end

RegisterNetEvent('mirage:points', function(liste)
    for _, b in ipairs(traces) do pcall(RemoveBlip, b) end
    for _, g in pairs(gens) do pcall(DeletePed, g) end
    traces, gens, pres = {}, {}, nil
    TriggerEvent('mirage:point', nil)
    points = type(liste) == 'table' and liste or {}
    for _, p in ipairs(points) do
        local b = tracer(p.x, p.y, p.z, p.nom, 'mirage.' .. p.type, p.type)
        if b then traces[#traces + 1] = b end
    end
end)

-- L'employé est tenu à son poste. Il tourne avec les pas du jeu (TaskTurnPedToFaceCoord), jamais d'un bloc.
local function ecart(a, b) return math.abs((a - b + math.pi) % (2 * math.pi) - math.pi) end
local function tenir(i, p, ici, d)
    local g, t = gens[i], GetGameTimer()
    local ok, la = pcall(GetEntityCoords, g)
    if not ok or not la then return end
    if math.sqrt((la.x - p.x) ^ 2 + (la.y - p.y) ^ 2) > 1.2 then pcall(SetEntityCoords, g, p.x, p.y, sol(p.x, p.y, p.z), false, false, false, true) end
    if t < (tourne[i] or 0) then return end
    local okh, h = pcall(GetEntityHeading, g)
    if not okh or type(h) ~= 'number' then return end
    if d < 7 then
        if ecart(math.atan(-(ici.x - la.x), ici.y - la.y), h) > 0.6 then
            tourne[i] = t + 2200
            pcall(TaskTurnPedToFaceCoord, g, vector3(ici.x, ici.y, ici.z), 2000)
        end
    elseif p.h and ecart(p.h, h) > 0.5 then
        -- Personne : il se remet à sa place, face au comptoir.
        tourne[i] = t + 3000
        pcall(TaskTurnPedToFaceCoord, g, vector3(la.x - math.sin(p.h) * 5, la.y + math.cos(p.h) * 5, la.z), 2500)
    end
end
-- Dans un vrai magasin du jeu, son vendeur est souvent déjà derrière le comptoir : on ne le double pas.
local vu = {}
local function deja_la(i, p, d)
    if not p.vrai then return false end
    if d > 30 then vu[i] = nil return true end -- trop loin pour savoir : on attend d'être plus près
    vu[i] = vu[i] or GetGameTimer()
    local ok, liste = pcall(GetGamePool, 'CPed')
    for _, g in ipairs(ok and liste or {}) do
        if g ~= PlayerPedId() then
            local okc, c = pcall(GetEntityCoords, g)
            if okc and c and math.abs(c.x - p.x) < 2.5 and math.abs(c.y - p.y) < 2.5 and math.abs(c.z - p.z) < 2 and not IsPedAPlayer(g) then return true end
        end
    end
    return GetGameTimer() - vu[i] < 5000 -- le magasin finit peut-être d'arriver
end
-- L'employé des lieux proches, et l'aide quand on s'approche de lui.
CreateThread(function()
    while true do
        Wait(700)
        local ok, ici = pcall(GetEntityCoords, PlayerPedId())
        if ok and ici then
            local dedans = nil
            for i, p in ipairs(points) do
                local d = math.sqrt((p.x - ici.x) ^ 2 + (p.y - ici.y) ^ 2)
                if d < 80 and not gens[i] and not p.seul and ACCUEIL[p.type] and not deja_la(i, p, d) then
                    local okm, g = pcall(CreatePed, 4, ACCUEIL[p.type][1 + (math.floor(p.x) + math.floor(p.y)) % #ACCUEIL[p.type]], p.x, p.y, sol(p.x, p.y, p.z), p.h or math.atan(-(ici.x - p.x), ici.y - p.y))
                    if okm and g and g ~= 0 then
                        gens[i] = g
                        pcall(SetEntityVisible, g, true, false) -- un corps créé par un script naît invisible
                        pcall(SetBlockingOfNonTemporaryEvents, g, true)
                        pcall(SetEntityInvincible, g, true)
                        pcall(SetPedKeepTask, g, true)
                        pcall(TaskStandStill, g, -1)
                    end
                elseif d > 110 and gens[i] then
                    pcall(DeletePed, gens[i])
                    gens[i] = nil
                end
                if gens[i] and d < 25 then tenir(i, p, ici, d) end
                if d < 4 then dedans = i end
            end
            if dedans ~= pres then
                pres = dedans
                TriggerEvent('mirage:point', dedans and { nom = points[dedans].nom, type = points[dedans].type } or nil)
            end
        end
    end
end)

RegisterNetEvent('mirage:cible', function(x, y, z)
    if cible_point then pcall(RemoveBlip, cible_point) end
    cible_point = nil
    TriggerEvent('mirage:gps', x and { x = x, y = y, z = z, nom = 'Livraison' } or nil) -- l'itinéraire, sur la mini-carte et sur notre carte
    if not x then return end
    cible_point = tracer(x, y, z, 'Livraison Mirage', nil)
end)

-- Le trajet choisi sur la carte ou le téléphone.
local trajet = nil
RegisterNetEvent('mirage:gps') -- aussi depuis le serveur des autres ressources : { x, y, z, nom } ou nil
AddEventHandler('mirage:gps', function(p)
    if trajet then pcall(RemoveBlip, trajet) trajet = nil end
    if p then
        local ok, b = pcall(BlipAddForCoords, GetHashKey('blip_style_waypoint'), p.x, p.y, p.z)
        if not (ok and b and b ~= 0) then b = tracer(p.x, p.y, p.z, p.nom, nil) else pcall(SetBlipCustomName, b, p.nom) end
        trajet = b
    end
end)
RegisterNetEvent('mirage:argent', function() end)

-- L'argent de poche du jeu : ce qui y est dépensé ou ramassé va sur le compte Mirage. Le jeu ne laisse pas un script
-- écrire ce montant ; l'interface montre donc celui de Mirage, partout.
CreateThread(function()
    local avant, corps = nil, nil
    while true do
        Wait(1500)
        local ped = PlayerPedId()
        local modele = ped ~= 0 and GetEntityModel(ped) or nil
        local ok, inv = pcall(Citizen.InvokeNative, 0x5C09919CEC2DCB5D, ped, Citizen.ResultAsInteger())
        local ok2, n = false, nil
        if ok and inv and inv ~= -1 and inv ~= 0xFFFFFFFF then ok2, n = pcall(Citizen.InvokeNative, 0x0368842118780FA2, inv, 0x7C407083, false, Citizen.ResultAsInteger()) end
        n = ok2 and tonumber(n) or nil
        if not n or modele ~= corps then
            avant, corps = nil, modele -- un autre corps a une autre poche
            if n then Wait(4000) end
        else
            if avant and n ~= avant and math.abs(n - avant) <= 50000 then TriggerServerEvent('mirage:poche', n - avant) end
            avant = n
        end
    end
end)

AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    for _, b in ipairs(traces) do pcall(RemoveBlip, b) end
    for _, g in pairs(gens) do pcall(DeletePed, g) end
    if cible_point then pcall(RemoveBlip, cible_point) end
    if trajet then pcall(RemoveBlip, trajet) end
end)

-- Le script vient de démarrer (ou de redémarrer) : demander les points et le compte.
CreateThread(function()
    Wait(3000)
    TriggerServerEvent('mirage:pret')
end)
