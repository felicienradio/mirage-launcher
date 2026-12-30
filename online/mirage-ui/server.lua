-- L'interface de Mirage, côté serveur : porte le chat, dit qui arrive, qui part et qui meurt.
local LONG, PAUSE, RAFALE = 150, 5, 6 -- 6 messages en 5 secondes au plus
local PRES = 30.0                      -- /me : à combien de mètres on le voit
local dits = {}

local function ligne(vers, genre, nom, texte)
    TriggerClientEvent('mirage-ui:ligne', vers, { genre = genre, nom = nom, texte = texte })
end
local function propre(texte)
    if type(texte) ~= 'string' or #texte > 600 then return nil end
    texte = texte:gsub('%c', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    if texte == '' then return nil end
    -- Coupé entre deux lettres, jamais au milieu d'une lettre accentuée.
    local ok, fin = pcall(utf8.offset, texte, LONG + 1)
    if ok and fin then texte = texte:sub(1, fin - 1) elseif not ok then return nil end
    return texte
end
local function trop(id)
    local t, garde = os.time(), {}
    for _, q in ipairs(dits[id] or {}) do if t - q < PAUSE then garde[#garde + 1] = q end end
    dits[id] = garde
    if #garde >= RAFALE then return true end
    garde[#garde + 1] = t
    return false
end

RegisterNetEvent('mirage-ui:dire', function(texte)
    local id = tonumber(source)
    texte = propre(texte)
    if not texte then return end
    if trop(id) then return ligne(id, 'systeme', nil, 'Doucement : attends quelques secondes.') end
    if texte:sub(1, 1) == '/' then
        -- Avec les droits de ce joueur, comme s'il l'avait écrit dans le chat de VI:MP.
        if not ExecutePlayerCommand(id, texte) then ligne(id, 'systeme', nil, 'Commande inconnue. F1 ouvre le menu Mirage.') end
        return
    end
    local nom = GetPlayerName(id) or '?'
    TriggerEvent('chatMessage', id, nom, texte)
    if WasEventCanceled() then return end
    ligne(-1, 'dire', nom, texte)
end)

RegisterCommand('me', function(src, args)
    local id, texte = tonumber(src), propre(table.concat(args, ' '))
    if not id or id == 0 or not texte then return end
    local ok, ici = pcall(GetEntityCoords, GetPlayerPed(id))
    for _, autre in ipairs(GetPlayers()) do
        local okb, la = pcall(GetEntityCoords, GetPlayerPed(autre))
        if tonumber(autre) == id or (ok and okb and ici and la and math.sqrt((ici.x - la.x) ^ 2 + (ici.y - la.y) ^ 2) <= PRES) then
            ligne(tonumber(autre), 'action', GetPlayerName(id) or '?', texte)
        end
    end
end, false)

AddEventHandler('playerJoining', function() ligne(-1, 'systeme', nil, ('%s arrive en ville'):format(GetPlayerName(source) or '?')) end)
AddEventHandler('playerDropped', function(raison)
    dits[tonumber(source)] = nil
    if raison == 'reconnecting' then return end
    ligne(-1, 'systeme', nil, ('%s %s'):format(GetPlayerName(source) or '?', raison == 'timed out' and 'a perdu la connexion' or 'est parti'))
end)
AddEventHandler('playerDied', function(victime, tueur, arme)
    local v = GetPlayerName(victime) or '?'
    local par = tonumber(tueur) and tonumber(tueur) ~= 0 and tonumber(tueur) ~= tonumber(victime) and GetPlayerName(tueur) or nil
    TriggerClientEvent('mirage-ui:mort', victime, par)
    ligne(-1, 'systeme', nil, not par and ('%s est à terre'):format(v) or (arme == 0 and '%s a renversé %s' or '%s a abattu %s'):format(par, v))
end)
