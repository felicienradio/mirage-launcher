-- La mer lumineuse : des lueurs bleues dans l'eau, autour du joueur, plus vives là où l'on nage et derrière les bateaux.
-- Ce sont de vraies lumières du jeu, posées à la surface ; la couleur de l'eau elle-même ne se change pas.
local PAS, COTES, MAX = 14.0, 3, 16
local oui, points, sillage = false, {}, {}

RegisterNetEvent('action:mer', function(v) oui = v == true end)
local function nuit()
    local h = A.essai('GetClockHours')
    return type(h) == 'number' and (h >= ACTION.mer.debut or h < ACTION.mer.fin)
end
-- La surface à cet endroit ; nil sur la terre (le jeu répond parfois l'eau qui passe dessous).
local function surface(x, y, z)
    local trouve, h = A.essai('GetWaterHeight', vector3(x, y, z))
    if not A.vrai(trouve) or type(h) ~= 'number' then return nil end
    local s = A.sol(x, y, h + 30.0)
    return (not s or s < h) and h or nil
end
local function chercher(moi)
    local l = {}
    -- Une grille fixe dans le monde : les lueurs ne suivent pas le joueur.
    local gx, gy = math.floor(moi.x / PAS + 0.5), math.floor(moi.y / PAS + 0.5)
    for i = -COTES, COTES do
        for j = -COTES, COTES do
            local a, b = gx + i, gy + j
            local x, y = a * PAS + math.sin(a * 7 + b * 3) * 4, b * PAS + math.cos(a * 5 - b * 11) * 4
            local h = surface(x, y, moi.z + 5.0)
            if h then l[#l + 1] = { x = x, y = y, z = h, p = (a * 13 + b * 29) % 17, d = ACTION.plat(moi, { x = x, y = y }) } end
        end
    end
    table.sort(l, function(a, b) return a.d < b.d end)
    for i = #l, MAX + 1, -1 do l[i] = nil end
    return l
end
CreateThread(function()
    TriggerServerEvent('action:mer:demande')
    local avant
    while true do
        Wait(700)
        local moi = oui and nuit() and A.ici()
        if not moi then points, sillage, avant = {}, {}, nil
        else
            points = chercher(moi)
            local ped, t = PlayerPedId(), GetGameTimer()
            local bouge = avant and ACTION.plat(moi, avant) > 0.7
            if bouge and (A.vrai(A.essai('IsEntityInWater', ped)) or A.vrai(A.essai('IsPedInAnyBoat', ped))) then
                local h = surface(moi.x, moi.y, moi.z + 5.0)
                if h then sillage[#sillage + 1] = { x = moi.x, y = moi.y, z = h, t = t } end
            end
            while sillage[1] and (t - sillage[1].t > 6000 or #sillage > 10) do table.remove(sillage, 1) end
            avant = moi
        end
    end
end)
CreateThread(function()
    while true do
        if #points == 0 and #sillage == 0 then Wait(500)
        else
            local t = GetGameTimer()
            for _, p in ipairs(points) do
                A.essai('DrawLightWithRange', vector3(p.x, p.y, p.z + 0.3), 40, 150, 255, 9.0, 1.2 + math.sin(t / 900 + p.p) * 0.7)
            end
            for _, p in ipairs(sillage) do
                A.essai('DrawLightWithRange', vector3(p.x, p.y, p.z + 0.2), 90, 220, 255, 5.0, math.max(0.0, 4.0 * (1 - (t - p.t) / 6000)))
            end
            Wait(0)
        end
    end
end)
