-- Tempête, tornade et séisme vus et ressentis dans ce jeu. Le serveur envoie l'état ; ici on montre, on pousse, on secoue.
local FX = 'core'
local VOLUTES = 24
local e, recu, colonne, secoue, vent = nil, 0, {}, 0, nil

local function nettoyer()
    for _, h in ipairs(colonne) do pcall(RemoveParticleFx, h, false) end
    colonne = {}
end
-- Le vent d'avant est rendu à la fin.
local function souffler(n)
    if n then
        vent = vent or tonumber(A.essai('GetWindSpeed')) or 0.0
        A.essai('SetWindSpeed', n)
    elseif vent then
        A.essai('SetWindSpeed', vent + 0.0)
        vent = nil
    end
end
RegisterNetEvent('action:evenement', function(x)
    if type(x) ~= 'table' then
        e = nil
        souffler(nil)
        return nettoyer()
    end
    if not e or e.numero ~= x.numero or e.phase ~= x.phase then
        TriggerEvent('mirage-ui:alerte', { titre = x.nom, texte = x.phase == 'alerte' and ('Dans %d s. Trouve un abri : appli Alertes.'):format(x.reste) or 'C’est maintenant !' })
    end
    e, recu = x, GetGameTimer()
    if x.phase == 'actif' and x.genre ~= 'seisme' then souffler(x.genre == 'tornade' and 12.0 or 9.0) end
end)
local function centre()
    if not e or not e.ecoule or not e.x then return end
    local s = (e.ecoule + GetGameTimer() - recu) / 1000
    return { x = e.x + e.dx * s, y = e.y + e.dy * s }
end

-- La colonne : des volutes en spirale, plus larges en haut, déplacées cinq fois par seconde au plus.
-- Mesuré en jeu : ces fumées ne s'affichent plus au-delà de 60 m. Plus loin, la colonne est donc dessinée à 45 m,
-- dans la même direction et plus petite d'autant : à l'œil, elle a la bonne taille et la bonne place.
local PORTEE = 45
local function dessiner(c, sol, moi)
    if not A.vrai(A.essai('HasNamedPtfxAssetLoaded', GetHashKey(FX))) then return A.essai('RequestNamedPtfxAsset', GetHashKey(FX)) end
    local t, k, oeil = GetGameTimer() / 1000, math.min(1, PORTEE / math.max(1, ACTION.plat(moi, c))), moi.z + 0.7
    for i = 1, VOLUTES do
        local a, r = t * 3 + i * 0.8, 1.5 + i * 0.7
        local x, y, z = c.x + math.cos(a) * r, c.y + math.sin(a) * r, sol + (i - 1) * 2.6
        local p = vector3(moi.x + (x - moi.x) * k, moi.y + (y - moi.y) * k, oeil + (z - oeil) * k)
        local taille = math.max(4.0, (17.0 + i * 0.7) * k)
        if colonne[i] then
            A.essai('SetParticleFxLoopedOffsets', colonne[i], p, vector3(0.0, 0.0, 0.0))
            A.essai('SetParticleFxLoopedScale', colonne[i], taille)
        else
            A.essai('UseParticleFxAsset', GetHashKey(FX))
            local h = A.essai('N_0x98df1d7ac33cd18c', GetHashKey('fire_extinguish'), p, vector3(0.0, 0.0, 0.0), taille, false, false, false, false, 0)
            if not h or h == 0 then return end
            colonne[i] = h
        end
    end
end
-- Le souffle ne touche que son propre corps, ou la voiture que l'on conduit : les autres jeux font de même.
local function pousser(moi, c, G)
    local d = ACTION.plat(moi, c)
    if d > G.souffle or A.dedans() then return end
    local ped = PlayerPedId()
    local v = A.essai('GetVehiclePedIsIn', ped, false) or 0
    if v ~= 0 and A.essai('GetPedInVehicleSeat', v, -1) ~= ped then return end
    local force = (1 - d / G.souffle) * (v ~= 0 and 1.6 or 2.2)
    local nx, ny = (c.x - moi.x) / math.max(d, 1), (c.y - moi.y) / math.max(d, 1)
    -- Vers le centre, et autour.
    A.essai('ApplyForceToEntityCenterOfMass', v ~= 0 and v or ped, 1, vector3((nx * 0.6 - ny) * force, (ny * 0.6 + nx) * force, d < G.rayon and force * 0.6 or 0.0), false, false, true, false)
end
CreateThread(function()
    TriggerServerEvent('action:evenement:demande')
    local eclair = 0
    while true do
        local actif = e and e.phase == 'actif'
        Wait(actif and 200 or 1000)
        local moi = actif and A.ici()
        if moi and e and e.phase == 'actif' then
            local t, c = GetGameTimer(), centre()
            if e.genre ~= 'seisme' and t > eclair then
                eclair = t + math.random(6000, 15000)
                A.essai('ForceLightningFlash')
            end
            if c then
                if ACTION.plat(moi, c) < 400 then dessiner(c, A.sol(c.x, c.y, moi.z + 60.0) or moi.z - 1.0, moi) else nettoyer() end
                pousser(moi, c, GENRES[e.genre])
            end
        end
    end
end)
RegisterNetEvent('action:foudre', function(x, y, z)
    if type(x) == 'number' and type(y) == 'number' and type(z) == 'number' then A.essai('ForceLightningFlashAtCoords', vector3(x, y, z)) end
end)
RegisterNetEvent('action:secousse', function(s)
    if type(s) ~= 'number' or s <= 0 or s > 20 then return end
    secoue = secoue + 1
    local moi, fin = secoue, GetGameTimer() + s * 1000
    CreateThread(function()
        -- Mesuré en jeu : cette secousse s’éteint en une demi-seconde. Elle est donc relancée, forte au début, faible à la fin.
        A.essai('ShakeGameplayCam', GetHashKey('MEDIUM_EXPLOSION_SHAKE'), 0.6)
        local debut = GetGameTimer()
        while GetGameTimer() < fin and moi == secoue do
            local reste = (fin - GetGameTimer()) / math.max(1, fin - debut)
            A.essai('ShakeGameplayCam', GetHashKey('SMALL_EXPLOSION_SHAKE'), 0.25 + 0.6 * reste)
            local v = A.essai('GetVehiclePedIsIn', PlayerPedId(), false) or 0
            if v ~= 0 and A.essai('GetPedInVehicleSeat', v, -1) == PlayerPedId() then
                A.essai('ApplyForceToEntityCenterOfMass', v, 1, vector3(math.random() - 0.5, math.random() - 0.5, 0.0), false, false, true, false)
            end
            Wait(250)
        end
        if moi == secoue then A.essai('StopGameplayCamShaking', true) end
    end)
end)
-- Des dégâts dits par le serveur. Jamais mortels, et rien à l'intérieur d'un bâtiment.
RegisterNetEvent('action:degats', function(n)
    n = tonumber(n)
    local ped = PlayerPedId()
    local vie = A.essai('GetEntityHealth', ped)
    if not n or n <= 0 or n > 15 or not vie or vie - n < ACTION.evenements.vie_min or A.dedans() then return end
    A.essai('ApplyDamageToPed', ped, math.floor(n), -1, 0, true, 0)
end)
AddEventHandler('onResourceStop', function(r)
    if r ~= GetCurrentResourceName() then return end
    nettoyer()
    souffler(nil)
    A.essai('StopGameplayCamShaking', true)
end)
