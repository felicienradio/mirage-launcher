-- Les maisons, côté joueur : les icônes, l'invite sur place, les portes et les déplacements. Le serveur a déjà tout vérifié.
-- Les numéros des portes et la commande qui les verrouille viennent de Frosted Homes & Storage (GPL 3),
-- https://github.com/Frosty9999/Frosted-Homes-Storage (src/doors.rs).
local RAYON = { motel = 8, hotel = 10, apartment = 12, cabin = 13, cottage = 13, house = 16, mansion = 32 }
-- Sans liste de portes : jusqu'où une porte est encore celle de la maison (mêmes distances que Frosted Homes).
local PORTEE = { motel = 4.5, hotel = 4.5, apartment = 4.5, mansion = 15.0 }
local etats, icones, but, occupe = {}, {}, nil, false
local par_id = {}
for _, m in ipairs(MAISONS) do par_id[m.id] = m end

local function essai(nom, ...)
    local f = _G[nom]
    if not f then return nil end
    local ok, a, b, c = pcall(f, ...)
    if ok then return a, b, c end
end
local function vrai(x) return x == true or x == 1 end
local function loin(p, m) return math.sqrt((p.x - m.x) ^ 2 + (p.y - m.y) ^ 2) end

-- ---------------------------------------------------------------- la carte
pcall(CreateMapGroup, 'mirage', 'mirage.maisons', 'Maisons')
local function effacer_icones()
    for id, b in pairs(icones) do pcall(RemoveBlip, b.b) TriggerEvent('mirage-ui:repere', 'maison:' .. id, nil) end
    icones = {}
end
local NOMS = { vente = 'À vendre : %s', proprio = 'Chez toi : %s', cle = 'Tu as la clé : %s' }
local function tracer()
    for _, m in ipairs(MAISONS) do
        local s = etats[m.id] and etats[m.id].s
        local vu = icones[m.id]
        if not vu or vu.s ~= s then
            if vu then pcall(RemoveBlip, vu.b) icones[m.id] = nil end
            TriggerEvent('mirage-ui:repere', 'maison:' .. m.id, NOMS[s] and { x = m.x, y = m.y, z = m.z, nom = NOMS[s]:format(m.nom), maison = true } or nil)
            if NOMS[s] then
                local ok, b = pcall(BlipAddForCoords, GetHashKey('blip_style_taxi'), m.x, m.y, m.z)
                if ok and b and b ~= 0 then
                    pcall(SetBlipSprite, b, GetHashKey('blip_house'), true)
                    pcall(SetBlipCustomName, b, NOMS[s]:format(m.nom))
                    pcall(SetBlipInLegend, b, true)
                    pcall(SetBlipMapGroup, b, 'mirage.maisons')
                    icones[m.id] = { b = b, s = s }
                end
            end
        end
    end
end

-- Sommes-nous vraiment à l’intérieur ? Le jeu donne le même numéro à la maison et au personnage.
local function dans(m, d, dz)
    if not m.dedans then return d < RAYON[m.genre] * 0.6 and dz < 5 end -- pièce inconnue du jeu : la distance seule
    local ici = essai('GetInteriorFromEntity', PlayerPedId()) or 0
    local i = m.dedans
    return ici ~= 0 and (i.n == ici or essai('GetInteriorAtCoords', i.x, i.y, i.z) == ici)
end
local annonce

-- ---------------------------------------------------------------- les portes : pour ce joueur seulement
local poses = {} -- maison -> { ouvert, quand }
local function porte(m, ouvert)
    if PORTES[m.id] then
        for _, h in ipairs(PORTES[m.id]) do essai('RequestSetDoorFlags', h, true, 1, ouvert and 0 or 1, 0) end
        return
    end
    for _, o in ipairs(essai('GetGamePool', 'CObject') or {}) do
        local p = essai('GetEntityCoords', o)
        if p and loin(p, m) <= (PORTEE[m.genre] or 9.0) and math.abs(p.z - m.z) < 3.5 then essai('VimpBuildingDoor', o, ouvert and 'unlock' or 'lock', 0) end
    end
end
local function rendre(m)
    for _, h in ipairs(PORTES[m.id] or {}) do essai('ClearDoorFlagsRequest', h, true) end
    poses[m.id] = nil
end

-- ---------------------------------------------------------------- l'invite, partagée avec les métiers et les lieux
local autre, lieu, invite, mienne = nil, nil, nil, false
AddEventHandler('mirage-ui:action', function(a) if not mienne then autre, invite = a, nil end end) -- et la nôtre revient quand la place se libère
AddEventHandler('mirage:point', function(p) lieu = p end)
local function inviter(m)
    local e = m and etats[m.id]
    local aide = e and (e.s == 'vente' and 'Visiter la maison' or (e.s == 'proprio' or e.s == 'cle') and (e.v and 'Déverrouiller la porte' or 'Verrouiller la porte'))
    if autre or lieu or occupe or not aide then m, aide = nil, nil end
    local cle = m and m.id .. aide
    if cle == (invite and invite.cle) then return end
    invite = m and { cle = cle, m = m } or nil
    if autre then return end -- la place est prise : on n'efface pas celle d'un autre
    mienne = true
    TriggerEvent('mirage-ui:action', m and { nom = m.nom, aide = aide } or nil)
    mienne = false
end
AddEventHandler('mirage:action', function(oui) if oui and invite and not autre and not lieu then TriggerServerEvent('maisons:agir', invite.m.id) end end)

CreateThread(function()
    Wait(3500)
    TriggerServerEvent('maisons:pret')
    while true do
        Wait(500)
        local p, t = essai('GetEntityCoords', PlayerPedId()), GetGameTimer()
        if p then
            local mieux, d_mieux = nil, 1e9
            local chez = false
            for _, m in ipairs(MAISONS) do
                local d = loin(p, m)
                local dz = math.abs(p.z - m.z)
                if d < RAYON[m.genre] + 4 and dz < 9 and d + dz < d_mieux then mieux, d_mieux = m, d + dz end
                local dedans = d < RAYON[m.genre] + 8 and dans(m, d, dz)
                if dedans then chez = m.id end
                if d < 70 and etats[m.id] then
                    -- Dedans, la porte reste toujours ouverte de l'intérieur : personne ne peut être enfermé.
                    local ouvert = etats[m.id].o or dedans
                    local x = poses[m.id]
                    if not x or x.o ~= ouvert or t - x.t > 5000 then
                        poses[m.id] = { o = ouvert, t = t }
                        porte(m, ouvert)
                    end
                elseif d > 90 and poses[m.id] then rendre(m) end
            end
            if chez ~= annonce then annonce = chez TriggerServerEvent('maisons:dedans', chez) end
            inviter(not vrai(essai('IsPedInAnyVehicle', PlayerPedId(), false, false, false)) and mieux or nil)
            if but and loin(p, but) < 20 then but = nil TriggerEvent('mirage:gps', nil) end
        end
    end
end)

RegisterNetEvent('maisons:etat', function(l)
    if type(l) ~= 'table' then return end
    etats = l
    tracer()
end)
local pose_par_moi = false
AddEventHandler('mirage:gps', function() if not pose_par_moi then but = nil end end) -- un autre trajet a pris la place
RegisterNetEvent('maisons:gps', function(x)
    but = par_id[x]
    if not but then return end
    pose_par_moi = true
    TriggerEvent('mirage:gps', { x = but.x, y = but.y, z = but.z, nom = but.nom })
    pose_par_moi = false
end)

-- ---------------------------------------------------------------- se déplacer, dormir
-- `arrivee` : le personnage vient d'être choisi ; on laisse d'abord mirage-perso finir de le poser.
RegisterNetEvent('maisons:aller', function(x, y, z, arrivee)
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if not x or not y or not z or occupe then return end
    occupe = true
    CreateThread(function()
        local ped = PlayerPedId()
        if arrivee then
            local avant, calme = nil, 0
            Wait(3000)
            for _ = 1, 40 do
                Wait(500)
                local p = essai('GetEntityCoords', PlayerPedId())
                calme = p and avant and loin(p, avant) < 0.5 and math.abs(p.z - avant.z) < 0.3 and calme + 1 or 0
                avant = p
                if calme >= 4 then break end
            end
            ped = PlayerPedId()
        end
        TriggerEvent('mirage:voile', true, 'Chargement de la maison')
        essai('DoScreenFadeOut', 400)
        Wait(450)
        essai('FreezeEntityPosition', ped, true)
        essai('SetEntityCoords', ped, x, y, z + 0.3, false, false, false, true)
        -- Le temps que l'intérieur se charge ; puis posé sur son sol s'il est bien là.
        for _ = 1, 30 do
            Wait(150)
            local ok, trouve, h = pcall(GetGroundZFor_3dCoord, x, y, z + 1.0)
            if ok and vrai(trouve) and tonumber(h) and math.abs(h - z) < 2.0 then
                essai('SetEntityCoords', ped, x, y, h + 0.1, false, false, false, true)
                break
            end
        end
        Wait(400)
        essai('FreezeEntityPosition', ped, false)
        essai('DoScreenFadeIn', 500)
        TriggerEvent('mirage:voile', false)
        occupe = false
    end)
end)
RegisterNetEvent('maisons:dormir', function()
    if occupe then return end
    occupe = true
    CreateThread(function()
        local ped = PlayerPedId()
        essai('DoScreenFadeOut', 1200)
        essai('FreezeEntityPosition', ped, true)
        Wait(4500)
        local max = essai('GetEntityMaxHealth', ped, false)
        essai('SetEntityHealth', ped, max and max > 0 and max or 200, 0, false, false)
        essai('FreezeEntityPosition', ped, false)
        essai('DoScreenFadeIn', 1500)
        occupe = false
    end)
end)

AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    inviter(nil)
    effacer_icones()
    for _, m in ipairs(MAISONS) do if poses[m.id] then rendre(m) end end
    if but then TriggerEvent('mirage:gps', nil) end
    if occupe then essai('FreezeEntityPosition', PlayerPedId(), false) essai('DoScreenFadeIn', 0) TriggerEvent('mirage:voile', false) end
end)
