-- Mirage Online, côté joueur : les points sur la carte et dans le monde, le repère d'une livraison et ce qu'on achète.
-- Les comptes, les métiers et les prix sont tenus par le serveur.
local TUBE = 0x94FDAE17
local COULEUR = { boutique = 'COLOR_GREEN', metiers = 'COLOR_BLUE', depot = 'COLOR_ORANGE' }
local points, traces, reperes, pres = {}, {}, {}, nil
local cible_repere, cible_point = nil, nil

local function dire(texte)
    TriggerEvent('chat:addMessage', { args = { 'Mirage', texte } })
end

local function sol(x, y, z)
    local ok, trouve, h = pcall(GetGroundZFor_3dCoord, x, y, z + 1.0)
    return (ok and trouve and h or z - 0.9) + 0.05
end

local function tracer(x, y, z, nom, groupe)
    local ok, b = pcall(BlipAddForCoords, GetHashKey('blip_style_buddy'), x, y, z)
    if not (ok and b and b ~= 0) then return nil end
    pcall(SetBlipCustomName, b, nom)
    pcall(SetBlipInLegend, b, true)
    if groupe then pcall(SetBlipMapGroup, b, groupe) end
    return b
end

-- La carte : un onglet « Mirage » avec les boutiques, les agences et les dépôts.
pcall(CreateMapCategory, 'mirage', 'Mirage')
pcall(CreateMapGroup, 'mirage', 'mirage.boutique', 'Boutiques')
pcall(CreateMapGroup, 'mirage', 'mirage.metiers', 'Agences des métiers')
pcall(CreateMapGroup, 'mirage', 'mirage.depot', 'Dépôts de livraison')

RegisterNetEvent('mirage:points', function(liste)
    for _, b in ipairs(traces) do pcall(RemoveBlip, b) end
    for _, r in pairs(reperes) do pcall(DeleteWorldMarker, r) end
    traces, reperes, pres = {}, {}, nil
    TriggerEvent('mirage:point', nil)
    points = type(liste) == 'table' and liste or {}
    for _, p in ipairs(points) do
        local b = tracer(p.x, p.y, p.z, p.nom, 'mirage.' .. p.type)
        if b then traces[#traces + 1] = b end
    end
end)

-- Les repères au sol des points proches (le jeu en accepte peu à la fois), et l'aide quand on entre dans l'un d'eux.
CreateThread(function()
    while true do
        Wait(700)
        local ok, ici = pcall(GetEntityCoords, PlayerPedId())
        if ok and ici then
            local dedans = nil
            for i, p in ipairs(points) do
                local d = math.sqrt((p.x - ici.x) ^ 2 + (p.y - ici.y) ^ 2)
                if d < 250 and not reperes[i] then
                    local okm, id = pcall(CreateWorldMarker, TUBE, p.x, p.y, sol(p.x, p.y, p.z), 0.0, 0.0, 0.0, 3.0, 3.0, 1.0, COULEUR[p.type] or 'COLOR_WHITE', 200)
                    if okm and id then reperes[i] = id end
                elseif d > 300 and reperes[i] then
                    pcall(DeleteWorldMarker, reperes[i])
                    reperes[i] = nil
                end
                if d < 6 then dedans = i end
            end
            if dedans ~= pres then
                pres = dedans
                TriggerEvent('mirage:point', dedans and { nom = points[dedans].nom, type = points[dedans].type } or nil)
            end
        end
    end
end)

RegisterNetEvent('mirage:cible', function(x, y, z)
    if cible_repere then pcall(DeleteWorldMarker, cible_repere) end
    if cible_point then pcall(RemoveBlip, cible_point) end
    cible_repere, cible_point = nil, nil
    if not x then return end
    local ok, id = pcall(CreateWorldMarker, TUBE, x, y, z - 0.8, 0.0, 0.0, 0.0, 6.0, 6.0, 12.0, 'COLOR_YELLOW', 220)
    if ok and id then cible_repere = id end
    cible_point = tracer(x, y, z, 'Livraison Mirage', nil)
end)

RegisterNetEvent('mirage:article', function(quoi, modele, nom)
    local ped = PlayerPedId()
    if quoi == 'voiture' then
        local pos = GetEntityCoords(ped)
        local h = GetEntityHeading(ped)
        local ok, veh = pcall(CreateVehicle, modele, pos.x - math.sin(h) * 4.0, pos.y + math.cos(h) * 4.0, pos.z + 0.5, h)
        if not (ok and veh and veh ~= 0) then dire(nom .. ' n’a pas pu apparaître ici.') end
    elseif quoi == 'soin' then
        local ok, max = pcall(GetEntityMaxHealth, ped, false)
        pcall(SetEntityHealth, ped, ok and max and max > 0 and max or 200, 0, false, false)
    elseif quoi == 'gilet' then
        pcall(SetPedArmour, ped, 100)
    elseif quoi == 'reparer' then
        local ok, veh = pcall(GetVehiclePedIsIn, ped, false)
        if ok and veh and veh ~= 0 then pcall(SetVehicleFixed, veh) else dire('Monte dans le véhicule à réparer, puis rachète la réparation.') end
    end
end)

RegisterNetEvent('mirage:argent', function() end)

AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    for _, b in ipairs(traces) do pcall(RemoveBlip, b) end
    for _, r in pairs(reperes) do pcall(DeleteWorldMarker, r) end
    if cible_repere then pcall(DeleteWorldMarker, cible_repere) end
    if cible_point then pcall(RemoveBlip, cible_point) end
end)

-- Le script vient de démarrer (ou de redémarrer) : demander les points et le compte.
CreateThread(function()
    Wait(3000)
    TriggerServerEvent('mirage:pret')
end)
