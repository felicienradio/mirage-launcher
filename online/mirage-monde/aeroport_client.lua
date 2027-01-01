-- L'écran d'embarquement, puis l'arrivée : figé en l'air le temps que le sol se charge, puis posé près de la route.
local voyage = 0
local function ecran(m) SendNUIMessage(m) end
RegisterNetEvent('monde:embarque', function(d)
    if type(d) ~= 'table' then return ecran({ type = 'fin' }) end
    ecran({ type = 'carte', de = d.de, a = d.a, pays = d.pays, nom = d.nom, reste = d.reste })
end)
local function sol(x, y, z)
    local ok, trouve, h = pcall(GetGroundZFor_3dCoord, x + 0.0, y + 0.0, z + 0.0)
    if ok and VRAI(trouve) and tonumber(h) and h > -5 then return h end
end
local function bouger(x, y, z) ESSAI('SetEntityCoords', PlayerPedId(), x + 0.0, y + 0.0, z + 0.0, false, false, false, true) end
RegisterNetEvent('monde:vol', function(v)
    if type(v) ~= 'table' or not tonumber(v.x) or not tonumber(v.y) or not tonumber(v.z) then return end
    voyage = voyage + 1
    local moi = voyage
    CreateThread(function()
        local fin = GetGameTimer() + (tonumber(v.duree) or 15) * 1000
        ecran({ type = 'vol', a = v.a, pays = v.pays, duree = v.duree })
        Wait(800)
        ESSAI('FreezeEntityPosition', PlayerPedId(), true)
        local x, y, z = v.x, v.y, v.z
        bouger(x, y, z + 40)
        local h
        for i = 1, 100 do -- vingt secondes au plus pour que le sol arrive
            Wait(200)
            ESSAI('RequestCollisionAtCoord', x + 0.0, y + 0.0, z + 0.0)
            if i == 10 then -- une route proche vaut mieux qu'un toit
                local ok, trouve, p = pcall(GetClosestVehicleNodeWithHeading, vector3(x + 0.0, y + 0.0, z + 0.0))
                if ok and VRAI(trouve) and p and p.x and (p.x - x) ^ 2 + (p.y - y) ^ 2 < 300 ^ 2 then
                    x, y, z = p.x, p.y, p.z
                    bouger(x, y, z + 2)
                end
            end
            h = i > 14 and (sol(x, y, z + 4) or sol(x, y, 400)) or nil
            if h then break end
        end
        bouger(x, y, (h or z) + 0.1)
        while GetGameTimer() < fin do Wait(100) end
        ESSAI('FreezeEntityPosition', PlayerPedId(), false)
        if moi == voyage then ecran({ type = 'fin' }) end
    end)
end)
