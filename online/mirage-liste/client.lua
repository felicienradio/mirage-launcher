-- La liste à cocher, côté joueur : seulement le trajet. Le reste est tenu par le serveur.
local but, par_moi = nil, false
local function poser(p)
    but, par_moi = p, true
    TriggerEvent('mirage:gps', p)
    par_moi = false
end
AddEventHandler('mirage:gps', function() if not par_moi then but = nil end end) -- un autre trajet a pris la place
RegisterNetEvent('liste:gps', function(x, y, nom)
    x, y = tonumber(x), tonumber(y)
    if x and y then poser({ x = x, y = y, z = 3.0, nom = tostring(nom) }) end
end)
CreateThread(function()
    while true do
        Wait(1000)
        if but then
            local ok, p = pcall(GetEntityCoords, PlayerPedId())
            if ok and p and math.sqrt((p.x - but.x) ^ 2 + (p.y - but.y) ^ 2) < 20 then poser(nil) end
        end
    end
end)
AddEventHandler('onResourceStop', function(nom) if nom == GetCurrentResourceName() and but then poser(nil) end end)
