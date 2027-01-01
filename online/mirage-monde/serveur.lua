-- Le socle : ce que chaque partie utilise, et le suivi de qui est dans quel pays. Tout se décide ici.
local P = exports['mirage-online']
S = { crochets = { passage = {}, seconde = {}, arrivee = {}, depart = {}, efface = {} } }
local ici, connus, bienvenue, dernier = {}, {}, {}, {}

function S.lire(k)
    local brut = GetResourceKvpString(k)
    if not brut or brut == '' then return nil end
    local ok, v = pcall(json.decode, brut)
    return ok and type(v) == 'table' and v or nil
end
function S.garder(k, v) SetResourceKvp(k, v and json.encode(v) or '') end
function S.quand(quoi, f) table.insert(S.crochets[quoi], f) end
-- Une partie qui tombe en panne ne doit pas arrêter les autres.
function S.lancer(quoi, ...)
    for _, f in ipairs(S.crochets[quoi]) do
        local ok, e = pcall(f, ...)
        if not ok then print('[mirage-monde] ' .. quoi .. ' : ' .. tostring(e)) end
    end
end
function S.trop_vite(id, quoi, delai)
    local k, t = id .. ':' .. quoi, GetGameTimer()
    if dernier[k] and t - dernier[k] < delai then return true end
    dernier[k] = t
    return false
end
function S.essai(nom, ...) -- une fonction du pont qui n'existe peut-être pas encore
    local a = table.pack(...)
    local ok, r = pcall(function() return P[nom](P, table.unpack(a, 1, a.n)) end)
    if ok then return r end
end
function S.licence(cle) return (tostring(cle):gsub('#%d+$', '')) end -- les personnages d'un même joueur
function S.compte(pays) return 'e:pays_' .. pays end
function S.pres(p, x, y, m) return p and (p.x - x) ^ 2 + (p.y - y) ^ 2 <= m * m or false end
function S.duree(s)
    s = math.max(0, math.floor(s))
    if s >= 2 * 86400 then return ('%d jours'):format(s // 86400) end
    if s >= 5400 then return ('%d h'):format((s + 1800) // 3600) end
    if s >= 60 then return ('%d min'):format((s + 59) // 60) end
    return ('%d s'):format(s)
end
function S.prevenir(cle, titre, texte)
    local id = cle and P:qui(cle)
    if id then P:prevenir(id, 'pays', titre, texte) end
end

-- ------------------------------------------------------------ l'état civil d'un personnage
-- { pays, depuis, choisi, visas = { [pays] = fin }, postes = { [metier] = { pays, ville, q } }, la }
local gens = {}
function S.gens(cle)
    if not gens[cle] then
        local g = S.lire('gens:' .. cle)
        if not g or not PAYS[g.pays] then
            g = { pays = MONDE.depart, depuis = os.time() }
            S.garder('gens:' .. cle, g)
        end
        g.visas, g.postes = g.visas or {}, g.postes or {}
        gens[cle] = g
    end
    return gens[cle]
end
function S.garder_gens(cle) S.garder('gens:' .. cle, gens[cle]) end
function S.nationalite(id) local c = P:cle(id) return c and S.gens(c).pays end

-- ------------------------------------------------------------ dans quel pays ?
function S.pays_de(id) return ici[tonumber(id) or 0] end
exports('pays_de', function(id) return S.pays_de(id) end)
exports('nom_pays', function(p) return PAYS[p] and PAYS[p].nom or nil end)
exports('nationalite', function(id) return S.nationalite(id) end)

local venus = {}
local function suivre(id)
    local cle = P:cle(id)
    if not cle then return end
    if connus[id] ~= cle then -- un autre personnage, ou l'arrivée en ville
        if connus[id] then ici[id] = nil end
        connus[id] = cle
        venus[id] = { q = os.time() }
        S.lancer('arrivee', id, cle)
    end
    local p = P:ou(id)
    if not p then return end
    -- En arrivant, il saute de l’endroit où l’on choisit son personnage jusqu’à la ville : ce n’est pas une frontière.
    local v = venus[id]
    if v then
        if os.time() - v.q > 15 then venus[id] = nil
        elseif v.x and (p.x - v.x) ^ 2 + (p.y - v.y) ^ 2 > 90000 then ici[id] = nil end
        v.x, v.y = p.x, p.y
    end
    local vu, avant = PAYS_A(p.x, p.y), ici[id]
    if vu and vu ~= avant and (not avant or BORD_A(p.x, p.y) >= MONDE.bord) then
        ici[id] = vu
        S.lancer('passage', id, cle, avant, vu, p)
        TriggerEvent('mirage:pays', id, avant, vu)
        local b = bienvenue[id] or {}
        bienvenue[id] = b
        local dire = not b[vu] or os.time() - b[vu] >= MONDE.redire
        if dire then b[vu] = os.time() end
        TriggerClientEvent('monde:pays', id, vu, dire)
    end
end
-- `souffler` : rend la main entre deux groupes de joueurs, pour que les positions de tout le monde continuent de passer.
function S.seconde(souffler)
    for i, j in ipairs(GetPlayers()) do
        if souffler and i % 5 == 0 then souffler() end
        local ok, e = pcall(suivre, tonumber(j))
        if not ok then print('[mirage-monde] suivi : ' .. tostring(e)) end
    end
    S.lancer('seconde', os.time())
end
CreateThread(function() while true do Wait(1000) S.seconde(function() Wait(0) end) end end)

local function oublier(id)
    ici[id], connus[id], bienvenue[id] = nil, nil, nil
    local d = id .. ':'
    for k in pairs(dernier) do if k:sub(1, #d) == d then dernier[k] = nil end end
end
AddEventHandler('mirage:perso', function(id) ici[tonumber(id)], connus[tonumber(id)] = nil, nil end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    if not id then return end
    S.lancer('depart', id, connus[id])
    if connus[id] then gens[connus[id]] = nil end
    oublier(id)
end)
AddEventHandler('mirage-perso:efface', function(id, n)
    local l = GetPlayerIdentifierByType(tonumber(id), 'license')
    n = tonumber(n)
    if not l or not n then return end
    local cle = n > 1 and l .. '#' .. n or l
    S.lancer('efface', cle)
    gens[cle] = nil
    S.garder('gens:' .. cle, nil)
end)
-- Le jeu d'un joueur vient de charger la ressource : il redemande où il est.
RegisterNetEvent('monde:pret', function()
    local id = tonumber(source)
    if S.trop_vite(id, 'pret', 2000) then return end
    if ici[id] then TriggerClientEvent('monde:pays', id, ici[id], false) end
    if S.envoyer_temps then S.envoyer_temps(id) end
end)
