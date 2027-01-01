-- Ce que font les objets et les voitures chez celui qui s'en sert. Le serveur a déjà vérifié et compté.
local function dire(t) TriggerEvent('chat:addMessage', { args = { 'Mirage', t } }) end
local function essai(nom, ...)
    local f = _G[nom]
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end
local function vrai(x) return x == true or x == 1 end
local en_main = nil

RegisterNetEvent('mirage:article', function(quoi, valeur, combien)
    local ped = PlayerPedId()
    if quoi == 'vie' or quoi == 'soin' then
        local max = essai('GetEntityMaxHealth', ped, false)
        max = max and max > 0 and max or 200
        local v = quoi == 'soin' and max or math.min(max, (essai('GetEntityHealth', ped) or max) + (tonumber(valeur) or 0))
        essai('SetEntityHealth', ped, v, 0, false, false)
    elseif quoi == 'gilet' then
        essai('SetPedArmour', ped, 100)
    elseif quoi == 'reparer' then
        local veh = essai('GetVehiclePedIsIn', ped, false)
        if veh and veh ~= 0 then
            -- SetVehicleFixed refait la carrosserie et les pneus, pas le moteur. Ces fonctions comptent de 0 à 1 ; au-dessus, c'est plein.
            essai('SetVehicleFixed', veh)
            essai('SetVehicleEngineHealth', veh, 1000.0)
            essai('SetVehicleBodyHealth', veh, 1000.0)
            essai('SetVehiclePetrolTankHealth', veh, 1000.0)
            essai('SetVehicleUndriveable', veh, false)
            essai('SetVehicleEngineOn', veh, true, false, false)
        end
    elseif quoi == 'munitions' then
        essai('GiveWeaponToPed', ped, en_main or valeur, tonumber(combien) or 24)
    end
end)
RegisterNetEvent('mirage:arme', function(arme)
    if en_main then essai('RemoveWeaponFromPed', PlayerPedId(), en_main) ranger_arme() end
    en_main = arme or nil
    if not arme then return end
    CreateThread(function()
        local eue = sortir_arme(arme, 0, function() return en_main == arme end)
        if en_main ~= arme then return end
        if not eue then en_main = nil return dire('Ton jeu refuse cette arme pour l’instant.') end
        en_main = eue
    end)
end)

-- Nos voitures sorties, par plaque. Le jeu ne leur donne un numéro réseau que lorsqu'on les conduit : tant que le serveur
-- n'a pas ce numéro, c'est ici qu'on s'en souvient, pour ne jamais en laisser deux.
local sorties, en_attente = {}, nil
local function effacer_auto(plaque)
    local v = sorties[plaque]
    sorties[plaque] = nil
    if en_attente == plaque then en_attente = nil end
    if not v or not vrai(essai('DoesEntityExist', v)) then return end
    -- Un numéro peut resservir : on n'efface que la voiture qui porte bien cette plaque.
    local p = essai('GetVehicleNumberPlateText', v)
    if type(p) == 'string' and p:gsub('%s', '') ~= plaque:gsub('%s', '') then return end
    do essai('SetEntityAsMissionEntity', v, true, true) essai('DeleteEntity', v) end
end
RegisterNetEvent('auto:annuler', function(plaque)
    if plaque then effacer_auto(plaque) elseif en_attente then effacer_auto(en_attente) end
end)
AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    for p in pairs(sorties) do effacer_auto(p) end
end)

RegisterNetEvent('auto:creer', function(modele, nom, plaque, ou)
    if en_attente then effacer_auto(en_attente) end
    effacer_auto(plaque)
    CreateThread(function()
        local p = GetEntityCoords(PlayerPedId())
        local x, y, z, cap = p.x + 4.0, p.y, p.z, 0.0
        -- Au bord de la chaussée la plus proche, dans le sens de la rue.
        local ok, trouve, n, h = pcall(GetClosestVehicleNodeWithHeading, vector3(p.x, p.y, p.z), Citizen.PointerValueVector(), Citizen.PointerValueFloat(), 1, 3.0, false)
        if type(ou) == 'table' then x, y, z, cap = ou.x, ou.y, ou.z, ou.cap or 0.0
        elseif ok and (trouve == true or trouve == 1) and n and n.x ~= 0 and (n.x - p.x) ^ 2 + (n.y - p.y) ^ 2 < 60 ^ 2 then x, y, z, cap = n.x, n.y, n.z, math.deg(h or 0.0) end
        local ok2, veh = pcall(CreateVehicle, modele, x + 0.0, y + 0.0, z + 0.8, cap + 0.0)
        if not (ok2 and veh and veh ~= 0) then TriggerServerEvent('auto:ratee', plaque) return dire('Elle n’a pas pu sortir. Dégage la rue et réessaie.') end
        sorties[plaque], en_attente = veh, plaque
        essai('SetVehicleNumberPlateText', veh, plaque)
        dire(nom .. ' : elle t’attend juste à côté.')
        TriggerEvent('mirage-ui:repere', 'ma-voiture', { x = x, y = y, z = z, nom = nom })
        SetTimeout(20000, function() TriggerEvent('mirage-ui:repere', 'ma-voiture', nil) end)
        while sorties[plaque] == veh do
            Wait(250)
            if not vrai(essai('DoesEntityExist', veh)) then
                if sorties[plaque] == veh then effacer_auto(plaque) TriggerServerEvent('auto:ratee', plaque) end
                return
            end
            local net = essai('NetworkGetNetworkIdFromEntity', veh) or 0
            if net ~= 0 then
                Wait(700) -- le serveur la voit un instant après nous
                if sorties[plaque] ~= veh then return end
                if en_attente == plaque then en_attente = nil end
                return TriggerServerEvent('auto:cree', net)
            end
        end
    end)
end)

-- Le ventre vide, on perd un peu de santé, mais on ne meurt jamais de faim ou de soif.
RegisterNetEvent('mirage:affaibli', function()
    local ped = PlayerPedId()
    local v, max = tonumber((essai('GetEntityHealth', ped))), tonumber((essai('GetEntityMaxHealth', ped, false)))
    if not v or not max or max <= 0 or vrai(essai('IsEntityDead', ped)) then return end
    if v > max * 0.25 then essai('SetEntityHealth', ped, math.max(math.floor(max * 0.25), v - math.ceil(max * 0.02)), 0, false, false) end
end)
