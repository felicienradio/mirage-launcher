-- Côté jeu : « Bienvenue à … », et dire au serveur si l'on est en bateau.
ICI = nil
RegisterNetEvent('monde:pays', function(p, dire)
    if not PAYS[p] then return end
    ICI = p
    TriggerEvent('monde:ici', p)
    if dire then TriggerEvent('mirage-ui:alerte', { titre = 'Bienvenue ' .. PAYS[p].a, texte = PAYS[p].texte }) end
end)
function VRAI(v) return v == true or (type(v) == 'number' and v ~= 0) end
function ESSAI(nom, ...)
    local f = _G[nom]
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end
CreateThread(function()
    Wait(2000)
    TriggerServerEvent('monde:pret')
    local avant
    while true do
        local m = VRAI(ESSAI('IsPedInAnyBoat', PlayerPedId())) and 'mer' or 'terre'
        if m ~= avant then avant = m TriggerServerEvent('monde:moyen', m) end
        Wait(1500)
    end
end)
-- Les frontières sur la carte Mirage : au démarrage, et chaque fois que l'interface se recharge.
local function frontieres() TriggerEvent('mirage-ui:pays', TRACE_PAYS()) end
AddEventHandler('mirage-ui:pays?', frontieres)
AddEventHandler('onClientResourceStop', function(nom) if nom == GetCurrentResourceName() then TriggerEvent('mirage-ui:pays', {}) end end)
CreateThread(frontieres)

-- La langue du joueur est celle de son launcher ; html : ../mirage-langue/html/langue.js.
local langue -- choisie dans les Réglages (mirage-ui) ; sinon celle du launcher, sinon celle de Windows (langue.js)
RegisterNUICallback('langue', function(_, cb) cb({ langue = langue or GetPlayerLanguage and GetPlayerLanguage() or '' }) end)
AddEventHandler('mirage:langue', function(l) langue = l ~= '' and l or nil; SendNUIMessage({ mirage_langue = langue or GetPlayerLanguage and GetPlayerLanguage() or '' }) end)
TriggerEvent('mirage:langue?')
