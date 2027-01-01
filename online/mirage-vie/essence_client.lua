-- Essence, côté jeu : dire le genre du véhicule, afficher le niveau sur le compteur du jeu, couper le moteur à sec.
local net_vu, veh_vu, vide = nil, nil, false
local function essai(nom, ...)
    local ok, a, b = pcall(_G[nom], ...)
    if ok then return a, b end
end
-- Un script ne peut pas donner un modèle entier (64 bits) à IsThisModelABike, IsThisModelAHeli… : VI:MP le coupe à 32 bits.
-- On lit donc le véhicule lui-même : seul un hélico a un rotor, seul un avion a des ailes, un vélo n’a pas de réservoir.
function GENRE_VEHICULE(veh, ped)
    local m = essai('GetEntityModel', veh)
    if not m then return end
    if essai('IsPedInAnyBoat', ped) or essai('IsThisModelABoat', m & 0xFFFFFFFF) then return 'bateau' end
    if (tonumber((essai('GetHeliMainRotorHealth', veh))) or 0) > 0 then return 'helico' end
    if essai('AreWingsOfPlaneIntact', veh) then return 'avion' end
    if essai('IsPedOnAnyBike', ped) then return essai('GetVehicleFuelState', veh) and 'moto' or 'aucun' end
    return 'auto'
end

RegisterNetEvent('vie:essence', function(net, part, sec)
    if type(net) ~= 'number' or type(part) ~= 'number' then return end
    local veh = essai('NetworkGetEntityFromNetworkId', net) or 0
    if veh == 0 then return end
    net_vu, veh_vu = net, veh
    essai('SetVehicleFuelFraction', veh, math.max(0.0, math.min(1.0, part + 0.0)))
    if vide and not sec then essai('SetVehicleEngineOn', veh, true, false, false) end
    vide = sec == true
    TriggerEvent('mirage:essence', part, vide) -- le petit cercle de mirage-ui
end)
RegisterNetEvent('vie:gps', function(p)
    if type(p) ~= 'table' or not tonumber(p.x) or not tonumber(p.y) then return end
    TriggerEvent('mirage:gps', p)
    CreateThread(function() -- arrivé : le trait s'efface
        local fin = GetGameTimer() + 1800000
        while GetGameTimer() < fin do
            Wait(1000)
            local c = essai('GetEntityCoords', PlayerPedId())
            if c and VIE.plat(c, p) < 25 then return TriggerEvent('mirage:gps', nil) end
        end
    end)
end)

CreateThread(function()
    local annonce, quand = nil, 0
    while true do
        Wait(vide and 250 or 1000)
        local ped = PlayerPedId()
        local veh = essai('GetVehiclePedIsIn', ped, false) or 0
        if veh ~= 0 and essai('GetPedInVehicleSeat', veh, -1) == ped then
            if annonce ~= veh or GetGameTimer() - quand > 15000 then
                local g = GENRE_VEHICULE(veh, ped)
                if g then
                    TriggerServerEvent('vie:essence:genre', g)
                    if annonce ~= veh then vide = false end
                    annonce, quand = veh, GetGameTimer()
                end
            end
            if vide and veh == veh_vu then essai('SetVehicleEngineOn', veh, false, true, true) end
        elseif annonce then
            annonce, vide, veh_vu = nil, false, nil
            TriggerEvent('mirage:essence', nil, false)
        end
    end
end)

-- L'invite « E » : la même place à l'écran que les métiers et les maisons, sans jamais prendre la leur.
local autre, lieu, aide, mienne = nil, nil, nil, false
local function montrer(a)
    mienne = true
    TriggerEvent('mirage-ui:action', a)
    mienne = false
end
AddEventHandler('mirage-ui:action', function(a)
    if mienne then return end
    autre = a
    if not a and aide and not lieu then montrer(aide) end
end)
AddEventHandler('mirage:point', function(p) lieu = p end)
RegisterNetEvent('vie:pompe:aide', function(a)
    aide = type(a) == 'table' and a or nil
    if not autre and not lieu then montrer(aide) end
end)
AddEventHandler('mirage:action', function(oui) if oui and aide and not autre and not lieu then TriggerServerEvent('vie:pompe') end end)
