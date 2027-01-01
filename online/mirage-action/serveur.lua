-- Ce que les quatre modules partagent côté serveur : joueurs, mémoire, cadence, pays. Tout passe par le pont (PONT.md).
local P = exports['mirage-online']
A = { P = P, secondes = {}, partis = {}, applis = {} }

function A.lire(cle)
    local ok, v = pcall(function() return json.decode(GetResourceKvpString(cle) or '') end)
    return ok and type(v) == 'table' and v or nil
end
function A.garder(cle, v) SetResourceKvp(cle, json.encode(v)) end

local delais = {} -- joueur ou personnage -> { action -> heure }
function A.trop_tot(qui, quoi, ms)
    local d, t = delais[qui] or {}, GetGameTimer()
    delais[qui] = d
    if d[quoi] and t < d[quoi] then return true end
    d[quoi] = t + ms
    return false
end

-- Une demande à mirage-monde ; rien si elle n'est pas démarrée.
function A.monde(quoi, ...)
    if GetResourceState('mirage-monde') ~= 'started' then return nil end
    local X = exports['mirage-monde']
    local r = table.pack(pcall(function(...) return X[quoi](X, ...) end, ...))
    if r[1] then return table.unpack(r, 2, r.n) end
end
function A.avec_monde() return GetResourceState('mirage-monde') == 'started' end

function A.joueurs()
    local l = {}
    for _, j in ipairs(GetPlayers()) do
        j = tonumber(j)
        if P:cle(j) then l[#l + 1] = j end
    end
    table.sort(l)
    return l
end
function A.vivant(id)
    local ok, v = pcall(function() return GetEntityHealth(GetPlayerPed(id)) end)
    return not ok or type(v) ~= 'number' or v > 0
end
function A.a_pied(id)
    local ok, v = pcall(function() return GetVehiclePedIsIn(GetPlayerPed(id), false) end)
    return not ok or not v or v == 0
end
function A.policier(id) return P:metier(id) == 'police' and P:en_service(id) end
function A.policiers()
    local l = {}
    for _, j in ipairs(A.joueurs()) do if A.policier(j) then l[#l + 1] = j end end
    return l
end
-- Pourquoi ce joueur ne peut rien faire, ou nil.
function A.non(id)
    if not P:cle(id) then return 'Choisis d’abord un personnage.' end
    if P:empeche(id) or not A.vivant(id) then return 'Pas maintenant.' end
    if not P:ou(id) then return 'Attends un instant.' end
end

function A.entier(v, min, max)
    v = tonumber(v)
    if not v or v ~= v or v < min or v > max then return nil end
    return math.floor(v)
end
-- Un texte écrit par un joueur : une ligne, sans signe caché, coupé au bon nombre de lettres.
function A.texte(v, max)
    if type(v) ~= 'string' or not utf8.len(v) then return nil end
    v = v:gsub('[%c%[%]{}"\\]', ' '):gsub('%s+', ' '):match('^%s*(.-)%s*$')
    if v == '' then return nil end
    return utf8.len(v) > max and v:sub(1, utf8.offset(v, max + 1) - 1) or v
end
function A.duree(n) return n >= 60 and ('%d min'):format(math.ceil(n / 60)) or ('%d s'):format(math.max(0, n)) end
function A.gps(id, p) TriggerClientEvent('action:gps', id, { x = p.x + 0.0, y = p.y + 0.0, z = (p.z or 5) + 0.0, nom = p.nom or 'Destination' }) end

-- Une appli : sa description, et ce que font les clics.
function A.appli(a, faire)
    A.applis[a.cle] = { a = a, faire = faire }
    P:appli(a)
end
AddEventHandler('mirage:app:action', function(id, cle, action, valeur, champs)
    local x = A.applis[cle]
    id = tonumber(id)
    if x and id and P:cle(id) then x.faire(id, action, valeur, type(champs) == 'table' and champs or {}) end
end)
AddEventHandler('onResourceStart', function(r)
    if r == 'mirage-online' then for _, x in pairs(A.applis) do P:appli(x.a) end end
end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    if not id then return end
    delais[id] = nil
    for _, f in ipairs(A.partis) do f(id) end
end)

CreateThread(function()
    while true do
        Wait(1000)
        for _, f in ipairs(A.secondes) do
            local ok, e = pcall(f, os.time())
            if not ok then print('mirage-action : ' .. tostring(e)) end
        end
    end
end)
