-- Chevaux, côté jeu. Chaque jeu proche fabrique le cheval à partir de l'état du serveur, et le cavalier est accroché au
-- cheval. Le jeu du cavalier mène la course et dit où il est ; le serveur vérifie et le répète aux joueurs proches.
local TROP = 12 -- chevaux fabriqués en même temps, au plus (VI:MP en permet 32 par ressource)
local etats, corps = {}, {} -- joueur -> état du serveur ; joueur -> { ped, m, cavalier, tache… }
local essoufflement = false

local function essai(nom, ...)
    local ok, a, b = pcall(_G[nom], ...)
    if ok then return a, b end
end
local function vrai(v) return v == true or v == 1 end
local function ou(e) return essai('GetEntityCoords', e) end
local function existe(e) return e and e ~= 0 and vrai(essai('DoesEntityExist', e)) end
local function moi_id() return GetPlayerServerId(PlayerId()) end
local function personne(id)
    if id == moi_id() then return PlayerPedId() end
    local j = essai('GetPlayerFromServerId', id) or -1
    local ped = j ~= -1 and essai('GetPlayerPed', j) or 0
    return existe(ped) and ped or nil
end
local function sol(x, y, z)
    local ok, trouve, h = pcall(GetGroundZFor_3dCoord, x + 0.0, y + 0.0, z + 3.0)
    return ok and vrai(trouve) and h or nil
end
local function modele(m) return m:match('^0x%x+$') and math.tointeger(tonumber(m)) or m end

-- ---------------------------------------------------------------- le cavalier
-- Sa pose n'est jouée que sur son propre personnage : VI:MP la montre aux autres (animation, ou scénario de repli).
local function poser(c, e, ped)
    essai('ClearPedTasks', ped, true, false)
    c.pose = true
    CreateThread(function()
        if e.dico and e.clip then
            essai('RequestAnimDict', e.dico)
            local fin = GetGameTimer() + 3000
            while not vrai(essai('HasAnimDictLoaded', e.dico)) and GetGameTimer() < fin do Wait(50) end
            if c.cavalier ~= ped then return end
            if essai('TaskPlayAnim', ped, e.dico, e.clip, 8.0, -8.0, -1) then return end
        end
        if c.cavalier == ped then essai('TaskStartScenarioInPlaceHash', ped, POSE_REPLI, -1, true, 0, -1.0, false) end
    end)
end
local function accrocher(c, ped)
    if c.cavalier == ped and vrai(essai('IsEntityAttachedToEntity', ped, c.ped)) then return end
    c.cavalier = ped
    -- Mêmes réglages que VI:MP pour une personne portée (ridesync.h) : pas de choc entre les deux.
    essai('AttachEntityToEntity', ped, c.ped, ASSIS.os, ASSIS.x, ASSIS.y, ASSIS.z, ASSIS.rx, ASSIS.ry, ASSIS.rz, false, false, false, true, 2)
    -- Sans cela, le cheval heurte son cavalier et le tue (vu en jeu).
    essai('SetEntityNoCollisionEntity', ped, c.ped, false)
    essai('SetEntityNoCollisionEntity', c.ped, ped, false)
end
local function decrocher(c)
    local ped = c.cavalier
    c.cavalier, c.pose = nil, nil
    if not ped or not existe(ped) then return end
    essai('DetachEntity', ped, true, true)
    if ped ~= PlayerPedId() then return end
    if not vrai(essai('IsEntityDead', ped)) then
        essai('SetPedShouldPlayNormalScenarioExit', ped)
        essai('ClearPedTasks', ped, true, false)
        local p, h, la = c.ped and ou(c.ped), c.ped and essai('GetEntityHeading', c.ped) or 0.0, ou(ped)
        -- À gauche du cheval, les pieds au sol ; sauf s'il vient d'être déplacé ailleurs.
        if p and la and PLAT(p, la) < 15 and not vrai(essai('IsPedInAnyVehicle', ped, false)) then
            local x, y = p.x - math.cos(h) * 1.2, p.y - math.sin(h) * 1.2
            essai('SetEntityCoords', ped, x, y, (sol(x, y, p.z) or p.z - 0.9) + 0.05, false, false, false, false)
        end
    end
end

-- ---------------------------------------------------------------- le cheval
local function enlever(id)
    local c = corps[id]
    corps[id] = nil
    if not c then return end
    decrocher(c)
    if c.ped then essai('DeletePed', c.ped) end
end
local function creer(id, m, p)
    local c = { m = m, occupe = true }
    corps[id] = c
    CreateThread(function()
        local ok, ped = pcall(CreatePed, 28, modele(m), p.x + 0.0, p.y + 0.0, (sol(p.x, p.y, p.z) or p.z - 0.9) + 0.0, 0.0)
        ped = ok and tonumber(ped) or 0
        if ped ~= 0 then essai('SetEntityVisible', ped, true, false) end -- un corps créé par un script naît invisible
        if ped == 0 then
            c.occupe, c.attends = false, GetGameTimer() + 30000
            if id == moi_id() and corps[id] == c then TriggerServerEvent('chevaux:descendre') end
            return
        end
        if corps[id] ~= c then essai('DeletePed', ped) return end
        c.ped, c.occupe = ped, false
        essai('SetBlockingOfNonTemporaryEvents', ped, true)
        essai('SetEntityInvincible', ped, true)
        essai('SetPedCanRagdoll', ped, false)
    end)
end
local function placer(c, p)
    essai('SetEntityCoords', c.ped, p.x + 0.0, p.y + 0.0, (sol(p.x, p.y, p.z) or p.z - 0.9) + 0.0, false, false, false, true)
    if p.h then essai('SetEntityHeading', c.ped, p.h + 0.0) end
    c.tache = nil
end
-- allure : 1 au pas, 2 au trot, 3 au galop. L'ordre n'est redonné que s'il change ou vieillit.
local function aller(c, x, y, z, allure)
    local t = GetGameTimer()
    if c.tache == 'aller' and c.allure == allure and t < c.quand and PLAT(c.but, { x = x, y = y }) < 1.5 then return end
    c.tache, c.allure, c.quand, c.but = 'aller', allure, t + 1500, { x = x, y = y }
    essai('TaskGoToCoordAnyMeans', c.ped, x + 0.0, y + 0.0, (sol(x, y, z) or z) + 0.0, allure + 0.0, 0, false, 0, 0.0)
end
local function arreter(c)
    if c.tache == 'arret' then return end
    c.tache = 'arret'
    essai('ClearPedTasks', c.ped, false, false)
    essai('TaskStandStill', c.ped, -1)
end
-- Rejoindre une place et y rester. Bloqué trop longtemps, ou trop loin : il y est posé.
local function rejoindre(c, p, loin)
    local a, t = ou(c.ped), GetGameTimer()
    if not a then return end
    local d = PLAT(a, p)
    if d <= 2.5 then c.pres = nil arreter(c) return end
    if not c.pres or d < c.pres - 0.5 then c.pres, c.depuis = d, t end
    if d > loin or t - c.depuis > 5000 then placer(c, p) c.pres = nil return end
    aller(c, p.x, p.y, p.z, d > 8 and 2 or 1)
end
local function suivre(c, ped)
    local a, b, t = ou(c.ped), ou(ped), GetGameTimer()
    if not a or not b then return end
    local d = PLAT(a, b)
    if d <= 7 then c.pres = nil elseif not c.pres or d < c.pres - 0.5 then c.pres, c.depuis = d, t end
    if d > 40 or c.pres and t - c.depuis > 6000 then
        placer(c, { x = b.x + 2.0, y = b.y, z = b.z })
        c.pres = nil
        return
    end
    local allure = d > 10 and 3 or d > 5 and 2 or 1
    if c.tache ~= 'suivre' or t >= c.quand or allure > c.allure then
        essai('TaskFollowToOffsetOfEntity', c.ped, ped, -1.5, -1.5, 0.0, allure + 0.0, -1, 2.0, true, false, false, false, false)
        c.tache, c.allure, c.quand = 'suivre', allure, t + 8000
    end
end
-- Le cheval qu'un autre monte : il va vers un point un peu en avant de la dernière position reçue.
local DEVANT = { [0] = 0, 4, 8, 16 }
local function courir(c, p)
    local a = ou(c.ped)
    if not a then return end
    if PLAT(a, p) > 14 then placer(c, p) end
    if p.a == 0 or GetGameTimer() - (p.recu or 0) > 2000 then return rejoindre(c, p, 14) end
    local d = DEVANT[p.a]
    aller(c, p.x - math.sin(p.h) * d, p.y + math.cos(p.h) * d, p.z, p.a)
end

RegisterNetEvent('chevaux:etat', function(id, e)
    if type(id) ~= 'number' then return end
    if type(e) ~= 'table' or type(e.m) ~= 'string' then etats[id] = nil enlever(id) return end
    local avant = etats[id]
    etats[id] = e
    if e.moi then essoufflement = e.epuise == true end
    if e.pos then e.pos.recu = GetGameTimer() end
    local c = corps[id]
    if c then
        c.tache, c.pres = nil, nil
        if e.ordre ~= 'monte' then decrocher(c)
        elseif avant and (avant.dico ~= e.dico or avant.clip ~= e.clip) then c.pose = nil end -- un admin vient de changer la pose
    end
end)
RegisterNetEvent('chevaux:pas', function(id, x, y, z, h, a)
    local e = etats[id]
    if e and e.ordre == 'monte' and DEVANT[a] then e.pos = { x = x, y = y, z = z, h = h, a = a, recu = GetGameTimer() } end
end)
RegisterNetEvent('chevaux:souffle', function(vide) essoufflement = vide == true end)

local function tenir(id, e, moi, nombre)
    local ped, c = personne(id), corps[id]
    local but = e.ordre == 'monte' and (e.moi and moi or e.pos) or e.ordre == 'suivre' and ped and ou(ped) or e.la
    if not but or PLAT(moi, but) > VU.sort then if c then enlever(id) end return nombre end
    if c and (c.m ~= e.m or c.ped and not existe(c.ped)) then enlever(id) c = nil end
    if not c then
        if nombre >= TROP then return nombre end
        creer(id, e.m, e.ordre == 'vient' and e.de or e.ordre == 'monte' and e.pos or but)
        return nombre + 1
    end
    nombre = nombre + 1
    if not c.ped then
        if not c.occupe and GetGameTimer() > (c.attends or 0) then corps[id] = nil end
        return nombre
    end
    if e.ordre == 'monte' then
        if ped then accrocher(c, ped) end
        if not e.moi then courir(c, e.pos) end
    elseif e.ordre == 'suivre' then if ped then suivre(c, ped) end
    else rejoindre(c, e.la, 45) end
    return nombre
end
CreateThread(function()
    TriggerServerEvent('chevaux:pret')
    while true do
        local vite = false
        for _, e in pairs(etats) do if e.ordre == 'monte' then vite = true end end
        Wait(vite and 200 or next(etats) and 400 or 1500)
        for id in pairs(corps) do if not etats[id] then enlever(id) end end
        local moi, mien, n = ou(PlayerPedId()), moi_id(), 0
        if moi then
            if etats[mien] then n = tenir(mien, etats[mien], moi, n) end
            for id, e in pairs(etats) do if id ~= mien then n = tenir(id, e, moi, n) end end
        end
    end
end)

-- ---------------------------------------------------------------- mener son cheval
local function touche(...) for _, vk in ipairs({ ... }) do if vrai(essai('IsRawKeyDown', vk)) then return true end end return false end
-- Rend : avance, tourne (1 à gauche, -1 à droite), galope, freine. Clavier ZQSD ou WASD, ou stick et bouton A.
local function commandes()
    local x, y = essai('GetGamepadAxes')
    x, y = tonumber(x) or 0, tonumber(y) or 0
    local bouton = (tonumber((essai('GetGamepadButtons'))) or 0) & 0x1000 ~= 0
    local tourne = (touche(0x51, 0x41) and 1 or 0) - (touche(0x44) and 1 or 0)
    if math.abs(x) > 0.25 then tourne = -x end
    return touche(0x5A, 0x57) or y > 0.3, tourne, touche(0x10) or bouton, touche(0x53) or y < -0.5
end
local BLOQUEES = { 21, 22, 23, 24, 25, 30, 31, 32, 33, 34, 35, 75, 140, 141, 142, 257, 263 }
local function mener(c, e)
    local ped = c.cavalier
    local cap = essai('GetEntityHeading', c.ped) or 0.0
    local avant, dernier, dernier_ordre, arret_dit, chute = GetGameTimer(), 0, 0, false, 0
    while etats[moi_id()] == e and corps[moi_id()] == c and c.cavalier == ped do
        Wait(0)
        local t = GetGameTimer()
        local dt = math.min(0.1, (t - avant) / 1000)
        avant = t
        for _, b in ipairs(BLOQUEES) do essai('DisableControlAction', 0, b, true) end
        if ped ~= PlayerPedId() or vrai(essai('IsEntityDead', ped)) or vrai(essai('IsPedRagdoll', ped)) or not existe(c.ped) then
            -- Redemandé toutes les secondes : le serveur fera descendre.
            if t > chute then chute = t + 1000 TriggerServerEvent('chevaux:descendre') end
        else
            local avance, tourne, galope, freine = commandes()
            local allure = freine and 0 or avance and (galope and not essoufflement and 3 or 2) or tourne ~= 0 and 1 or 0
            cap = (cap + tourne * (allure == 3 and 1.1 or 1.7) * dt) % (2 * math.pi)
            local p = ou(c.ped)
            if p and allure > 0 then
                if t - dernier_ordre > 200 then
                    dernier_ordre = t
                    local d = DEVANT[allure] + 4
                    aller(c, p.x - math.sin(cap) * d, p.y + math.cos(cap) * d, p.z, allure)
                end
                -- Le galop du jeu est le même pour tous ; chaque cheval y met son rythme.
                if allure == 3 then essai('SetPedMoveRateOverride', c.ped, math.max(0.8, math.min(1.2, (e.galop or 22) / 22))) end
            elseif p then arreter(c) cap = essai('GetEntityHeading', c.ped) or cap end
            if p and t - dernier >= 250 and (allure > 0 or not arret_dit) then
                dernier, arret_dit = t, allure == 0
                TriggerServerEvent('chevaux:ici', p.x, p.y, p.z, (essai('GetEntityHeading', c.ped) or cap) % (2 * math.pi), allure)
            end
        end
    end
end
CreateThread(function()
    while true do
        Wait(200)
        local id = moi_id()
        local e, c = etats[id], corps[id]
        if e and e.ordre == 'monte' and c and c.ped and c.cavalier then
            if not c.pose then poser(c, e, c.cavalier) end
            mener(c, e)
        end
    end
end)

-- ---------------------------------------------------------------- la touche
RegisterCommand('mirage_cheval', function()
    local id, p = moi_id(), ou(PlayerPedId())
    local mieux, d = nil, PORTEE_MONTER
    -- Son propre cheval d'abord ; sinon celui qu'on a devant soi, et le serveur dira qu'il est à un autre.
    if not etats[id] and p then
        for j, c in pairs(corps) do
            local la = c.ped and ou(c.ped)
            if la and PLAT(p, la) <= d then mieux, d = j, PLAT(p, la) end
        end
    end
    TriggerServerEvent('chevaux:touche', mieux)
end, false)
RegisterKeyMapping('mirage_cheval', 'Cheval : appeler, monter, descendre', 'keyboard', 'J')

-- ---------------------------------------------------------------- le trajet vers un ranch
RegisterNetEvent('chevaux:gps', function(p)
    if type(p) ~= 'table' then return end
    TriggerEvent('mirage:gps', p)
    CreateThread(function()
        local fin = GetGameTimer() + 1800000
        while GetGameTimer() < fin do
            Wait(1000)
            local c = ou(PlayerPedId())
            if c and PLAT(c, p) < 30 then return TriggerEvent('mirage:gps', nil) end
        end
    end)
end)

-- ---------------------------------------------------------------- essayer un modèle, relever un animal
RegisterNetEvent('chevaux:essai', function(jeton, m)
    if type(m) ~= 'string' then return end
    CreateThread(function()
        local p = ou(PlayerPedId())
        local ok, ped = pcall(CreatePed, 28, modele(m), p.x + 2.0, p.y + 2.0, p.z - 0.9, 0.0)
        ped = ok and tonumber(ped) or 0
        if ped ~= 0 then essai('SetEntityVisible', ped, true, false) end -- un corps créé par un script naît invisible
        local bon = existe(ped)
        -- Un personnage n'est pas un cheval : refusé.
        if bon and vrai(essai('IsPedHuman', ped)) then bon = false end
        if ped ~= 0 then Wait(1500) essai('DeletePed', ped) end
        TriggerServerEvent('chevaux:essai:fini', jeton, bon)
    end)
end)
RegisterNetEvent('chevaux:relever', function()
    local p, mieux, d = ou(PlayerPedId()), nil, 30
    for _, q in ipairs(p and essai('GetGamePool', 'CPed') or {}) do
        local la = not vrai(essai('IsPedAPlayer', q)) and not vrai(essai('IsPedHuman', q)) and ou(q)
        if la and PLAT(p, la) < d then mieux, d = q, PLAT(p, la) end
    end
    local cle = mieux and essai('GetEntityModel', mieux)
    TriggerServerEvent('chevaux:releve', math.type(cle) == 'integer' and ('0x%x'):format(cle) or false)
end)

AddEventHandler('onResourceStop', function(r) if r == GetCurrentResourceName() then for id in pairs(corps) do enlever(id) end end end)
