-- Animations, côté jeu. Lancement et sortie des scénarios d'après animations-gta6 de CluckinDev (GPL 3) :
-- https://github.com/CluckinDev/animations-gta6 ; codes de scénarios de Kerosene (MIT). Récrit pour VI:MP.
local encours, tour = nil, 0
local function essai(nom, ...)
    local ok, a, b = pcall(_G[nom], ...)
    if ok then return a, b end
end
local function trouver(l, cle) for _, p in ipairs(l) do if p.cle == cle then return p end end end

local function arreter(dire)
    local e = encours
    encours = nil
    tour = tour + 1
    if not e then return end
    local ped = PlayerPedId()
    if e.code then essai('SetPedShouldPlayNormalScenarioExit', ped) end
    essai('ClearPedTasks', ped, false, false)
    if e.duo and dire then TriggerServerEvent('vie:anim:fini') end
end

-- ZQSD et WASD, flèches, Espace ; à la manette le stick, A ou B.
local TOUCHES = { 0x5A, 0x51, 0x53, 0x44, 0x57, 0x41, 0x25, 0x27, 0x28, 0x20 }
local function bouge()
    for _, vk in ipairs(TOUCHES) do if essai('IsRawKeyDown', vk) then return true end end
    local x, y = essai('GetGamepadAxes')
    if tonumber(x) and tonumber(y) and (math.abs(x) > 0.5 or math.abs(y) > 0.5) then return true end
    return ((tonumber((essai('GetGamepadButtons'))) or 0) & 0x3000) ~= 0
end

local function jouer(q)
    arreter(false)
    local mien = tour
    local ped = PlayerPedId()
    if essai('IsPedInAnyVehicle', ped, false) or essai('IsEntityDead', ped) then
        if q.duo then TriggerServerEvent('vie:anim:fini') end
        return
    end
    local p, part
    if q.duo then
        p = trouver(DUOS, q.duo)
        part = p and p[q.part]
    else
        p = trouver(POSES, q.pose)
        part = p
    end
    if not part then return end
    local homme = essai('IsPedMale', ped)
    if not q.duo and (p.homme and homme == false or p.dame and homme) then
        return TriggerEvent('chat:addMessage', { args = { 'Mirage', 'Ton personnage n’a pas cette animation.' } })
    end
    if part.dico then
        essai('RequestAnimDict', part.dico)
        local fin = GetGameTimer() + 4000
        while not essai('HasAnimDictLoaded', part.dico) and GetGameTimer() < fin do Wait(50) end
        if tour ~= mien then return end
    end
    essai('ClearPedTasks', ped, true, false)
    if q.place then essai('SetEntityCoords', ped, q.place.x + 0.0, q.place.y + 0.0, q.place.z - 1.0, false, false, false, false, 0.0) end
    if q.cap then essai('SetEntityHeading', ped, q.cap + 0.0) end
    local code = not part.dico and (homme == false and part.femme or part.code) or nil
    local ok
    if code then ok = pcall(TaskStartScenarioInPlaceHash, ped, code, -1, true, 0, -1.0, false)
    else
        local _, joue = pcall(TaskPlayAnim, ped, part.dico, part.clip, 8.0, -8.0, p.ms or -1)
        ok = joue ~= false
    end
    if not ok then
        if q.duo then TriggerServerEvent('vie:anim:fini') end
        return
    end
    encours = { code = code, duo = q.duo ~= nil, depuis = GetGameTimer(), ms = p.ms }
    while encours and tour == mien do
        Wait(30)
        local t = GetGameTimer() - (encours and encours.depuis or 0)
        if tour == mien and encours and (t > 600 and bouge() or encours.ms and t > encours.ms or essai('IsEntityDead', ped) or essai('IsPedInAnyVehicle', ped, false)) then arreter(true) end
    end
end

RegisterNetEvent('vie:anim', function(q)
    if type(q) ~= 'table' then return arreter(false) end
    CreateThread(function() jouer(q) end)
end)
AddEventHandler('onResourceStop', function(r) if r == GetCurrentResourceName() then arreter(false) end end)
