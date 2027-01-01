-- Animaux, côté jeu. Chaque jeu proche fabrique l'animal de chaque maître à partir de l'état du serveur : VI:MP ne partage
-- pas les animaux des scripts (SYNC-STATUS, N12). Chacun le voit donc près de son maître, pas au centimètre près au même endroit.
-- Suivi, laisse et caresse d'après Frosted Homes, de Frosty9999 (GPL 3), people.rs et life.rs :
-- https://github.com/Frosty9999/Frosted-Homes-Storage. Récrit pour VI:MP.
local VU, TROP = 70.0, 12
local etats, corps = {}, {} -- joueur -> état du serveur ; joueur -> { ped, m, tache... }
local RACE = {}
for _, r in ipairs(RACES) do RACE[r[2]] = r[4] end
local CARESSE = { petit = 'dog@small', chien = 'dog@medium', grand = 'dog@x-large', chat = 'cat' }
local BRAS = { petit = 0.6, chat = 0.6 }
local COTE = { -0.9, -1.3 } -- à gauche et un peu derrière

local function essai(nom, ...)
    local ok, a, b = pcall(_G[nom], ...)
    if ok then return a, b end
end
local function ou(e) return essai('GetEntityCoords', e) end
local function maitre(id)
    if id == GetPlayerServerId(PlayerId()) then return PlayerPedId() end
    local j = essai('GetPlayerFromServerId', id) or -1
    if j == -1 then return end
    local ped = essai('GetPlayerPed', j) or 0
    return ped ~= 0 and essai('DoesEntityExist', ped) and ped or nil
end
local function enlever(id)
    local c = corps[id]
    corps[id] = nil
    if c and c.ped then essai('DetachEntity', c.ped, false, false) essai('DeletePed', c.ped) end
end
local function a_cote(ped)
    local p, h = ou(ped), essai('GetEntityHeading', ped) or 0.0
    if not p then return end
    local fx, fy = -math.sin(h), math.cos(h)
    return p.x + fy * COTE[1] + fx * COTE[2], p.y - fx * COTE[1] + fy * COTE[2], p.z - 0.4, h
end

RegisterNetEvent('vie:animal', function(id, e)
    if type(id) ~= 'number' then return end
    etats[id] = type(e) == 'table' and RACE[e.m] and e or nil
    if corps[id] then corps[id].tache = nil end
end)

local function creer(id, e, x, y, z, h)
    local c = { m = e.m, occupe = true }
    corps[id] = c
    CreateThread(function()
        local ok, ped = pcall(CreatePed, 28, e.m, x, y, z, h)
        ped = ok and tonumber(ped) or 0
        if ped == 0 then c.occupe, c.attends = false, GetGameTimer() + 30000 return end
        if corps[id] ~= c then essai('DeletePed', ped) return end
        c.ped, c.occupe = ped, false
        essai('SetEntityVisible', ped, true, false) -- un corps créé par un script naît invisible
        essai('SetBlockingOfNonTemporaryEvents', ped, true)
        essai('SetEntityInvincible', ped, true)
        essai('SetPedCanRagdoll', ped, false)
    end)
end

-- La place dans la voiture : à côté du conducteur, ou derrière lui si quelqu'un y est.
local function dans_voiture(c, veh)
    local devant = essai('IsVehicleSeatFree', veh, 0)
    essai('AttachEntityToEntity', c.ped, veh, 0, devant and 0.4 or 0.0, devant and 0.1 or -0.8, 0.25, 0.0, 0.0, 0.0, false, false, false, false, 2)
end

local function suivre(c, ped)
    local a, b, t = ou(c.ped), ou(ped), GetGameTimer()
    if not a or not b then return end
    local loin, haut = VIE.plat(a, b), math.abs(a.z - b.z)
    -- La laisse : trop loin, ou bloqué depuis un moment, il est ramené à côté.
    if loin <= 6 and haut <= 3 then c.pres, c.depuis = nil, t
    elseif not c.pres or loin < c.pres - 0.5 then c.pres, c.depuis = loin, t end
    local bloque = t - (c.depuis or t)
    if loin > 35 or loin > 6 and bloque >= 5000 or haut > 3 and bloque >= 3000 then
        local x, y, z, h = a_cote(ped)
        if not x then return end
        essai('ClearPedTasks', c.ped, false, false)
        essai('SetEntityCoords', c.ped, x, y, z, false, false, false, true)
        essai('SetEntityHeading', c.ped, h)
        c.pres, c.depuis, c.tache = nil, t, nil
        return
    end
    local allure = loin > 9 and 3 or loin > 4 and 2 or 1
    if c.tache ~= 'suivre' or t >= (c.quand or 0) or allure > (c.allure or 0) then
        essai('TaskFollowToOffsetOfEntity', c.ped, ped, COTE[1], COTE[2], 0.0, allure + 0.0, -1, 1.5, true, false, false, false, false)
        c.tache, c.quand, c.allure = 'suivre', t + 8000, allure
    end
end

local function tenir(id, e, moi, nombre)
    local ped, c = maitre(id), corps[id]
    local but = e.ordre == 'attendre' and e.la or ped and ou(ped)
    if not but or VIE.distance(moi, but) > VU + (c and 15 or 0) then if c then enlever(id) end return nombre end
    if c and (c.m ~= e.m or c.ped and not essai('DoesEntityExist', c.ped)) then enlever(id) c = nil end
    local veh = ped and essai('GetVehiclePedIsIn', ped, false) or 0
    if e.ordre == 'voiture' then
        -- Moto, bateau, avion : pas de place sûre, il est caché jusqu'à la descente.
        if veh == 0 then return nombre end
        if GENRE_VEHICULE(veh, ped) ~= 'auto' then if c then enlever(id) end return nombre end
    end
    if not c then
        if nombre >= TROP then return nombre end
        local x, y, z, h
        if e.ordre == 'attendre' then x, y, z, h = e.la.x, e.la.y, e.la.z - 0.4, 0.0 elseif ped then x, y, z, h = a_cote(ped) end
        if x then creer(id, e, x + 0.0, y + 0.0, z + 0.0, h) end
        return nombre + 1
    end
    nombre = nombre + 1
    if not c.ped then
        if not c.occupe and GetGameTimer() > (c.attends or 0) then corps[id] = nil end
        return nombre
    end
    if c.caresse and GetGameTimer() < c.caresse then return nombre end
    if e.ordre == 'voiture' then
        if c.dans ~= veh then essai('ClearPedTasks', c.ped, true, false) dans_voiture(c, veh) c.dans, c.tache = veh, nil end
        return nombre
    end
    if c.dans then
        essai('DetachEntity', c.ped, true, true)
        c.dans, c.tache = nil, nil
        local x, y, z = a_cote(ped or c.ped)
        if x then essai('SetEntityCoords', c.ped, x, y, z, false, false, false, true) end
    end
    if e.ordre == 'attendre' then
        local a = ou(c.ped)
        if a and VIE.plat(a, e.la) > 12 then essai('SetEntityCoords', c.ped, e.la.x, e.la.y, e.la.z - 0.4, false, false, false, true) c.tache = nil end
        if c.tache ~= 'attendre' then essai('ClearPedTasks', c.ped, false, false) essai('TaskStandStill', c.ped, -1) c.tache = 'attendre' end
    elseif e.ordre == 'attaque' and e.cible then
        -- Il court sur la cible. Les dégâts viennent du serveur, une seule fois, pas de chacun des jeux.
        local cible = maitre(e.cible)
        if cible and c.tache ~= 'attaque' then essai('TaskGoToEntity', c.ped, cible, 12000, 0.8, 3.0) c.tache = 'attaque' end
    elseif e.ordre == 'attaque' and c.proie then
        if c.tache ~= 'attaque' then essai('TaskCombatPed', c.ped, c.proie, 0, 0, 0, 0) c.tache = 'attaque' end
        if essai('IsEntityDead', c.proie) then c.proie = nil end
    elseif ped then
        if e.ordre ~= 'attaque' then c.proie = nil end
        suivre(c, ped)
    end
    return nombre
end

CreateThread(function()
    TriggerServerEvent('vie:animaux:demande')
    while true do
        Wait(next(etats) and 400 or 1500)
        local moi = ou(PlayerPedId())
        for id in pairs(corps) do if not etats[id] then enlever(id) end end
        if moi then
            local n = 0
            local mien = GetPlayerServerId(PlayerId())
            if etats[mien] then n = tenir(mien, etats[mien], moi, n) end
            for id, e in pairs(etats) do if id ~= mien then n = tenir(id, e, moi, n) end end
        end
    end
end)
AddEventHandler('onResourceStop', function(r) if r == GetCurrentResourceName() then for id in pairs(corps) do enlever(id) end end end)

-- ---------------------------------------------------------------- caresser
RegisterNetEvent('vie:animal:caresse', function(id, n)
    local e, c, ped = etats[id], corps[id], maitre(id)
    local genre = e and CARESSE[RACE[e.m]]
    n = tonumber(n)
    if not genre or not c or not c.ped or c.dans or not ped or not n or n < 1 or n > 3 then return end
    CreateThread(function()
        local qui = essai('IsPedMale', ped) == false and 'female' or 'male'
        local dico = ('gameplay@creatures@land@mammal@%s@interaction@%s@pat'):format(genre, qui)
        essai('RequestAnimDict', dico)
        local fin = GetGameTimer() + 3000
        while not essai('HasAnimDictLoaded', dico) and GetGameTimer() < fin do Wait(50) end
        if not essai('HasAnimDictLoaded', dico) or corps[id] ~= c then return end
        local a, b = ou(ped), ou(c.ped)
        if not a or not b or VIE.distance(a, b) > 6 then return end
        local h = essai('GetEntityHeading', ped) or 0.0
        local bras = BRAS[RACE[e.m]] or 0.85
        c.caresse = GetGameTimer() + 5500
        essai('ClearPedTasks', c.ped, true, false)
        essai('SetEntityCoords', c.ped, a.x - math.sin(h) * bras, a.y + math.cos(h) * bras, b.z, false, false, false, true)
        essai('SetEntityHeading', c.ped, h + math.pi)
        local clip = ('pat_%02d'):format(n)
        -- Son propre personnage seulement : VI:MP montre le geste aux autres.
        if ped == PlayerPedId() then essai('TaskPlayAnim', ped, dico, clip, 8.0, -8.0, 5000) end
        essai('TaskPlayAnim', c.ped, dico, clip .. '_animal', 8.0, -8.0, 5000)
        Wait(5500)
        c.tache = nil
        essai('RemoveAnimDict', dico)
    end)
end)

-- ---------------------------------------------------------------- défendre
-- Le PNJ qui se bat contre moi, le plus proche. Jamais un passant tranquille.
RegisterNetEvent('vie:animal:cherche', function()
    local moi, c = PlayerPedId(), corps[GetPlayerServerId(PlayerId())]
    local p, mieux, d = ou(moi), nil, 25.0
    for _, q in ipairs(c and c.ped and p and essai('GetGamePool', 'CPed') or {}) do
        if q ~= moi and q ~= c.ped and not essai('IsPedAPlayer', q) and essai('IsPedHuman', q) and not essai('IsEntityDead', q)
            and (essai('IsPedInCombat', q, moi) or essai('HasEntityBeenDamagedByEntity', moi, q, true, true)) then
            local la = ou(q)
            local e = la and VIE.distance(p, la)
            if e and e < d then mieux, d = q, e end
        end
    end
    if c then c.proie = mieux end
    TriggerServerEvent('vie:animal:pnj', mieux ~= nil)
end)
RegisterNetEvent('vie:morsure', function(n)
    n = tonumber(n)
    local ped = PlayerPedId()
    local vie = essai('GetEntityHealth', ped)
    if not n or n <= 0 or n > 12 or not vie or vie - n < 20 then return end -- un animal ne tue pas
    essai('ApplyDamageToPed', ped, math.floor(n), -1, 0, true, 0)
end)
