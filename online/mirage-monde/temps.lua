-- L'heure réelle, la météo et la température de chaque pays. Le serveur choisit ; chaque jeu ne montre que son pays.
local actuel = {} -- [pays] = { id, fin }
-- France : été du dernier dimanche de mars au dernier dimanche d'octobre, à 1 h UTC.
local function dernier_dimanche(annee, mois) -- jour du mois ; mars et octobre ont 31 jours
    local t = { 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 }
    local a = mois < 3 and annee - 1 or annee
    return 31 - (a + a // 4 - a // 100 + a // 400 + t[mois] + 31) % 7
end
function S.decalage(t)
    local d = os.date('!*t', t or os.time())
    local ete
    if d.month > 3 and d.month < 10 then ete = true
    elseif d.month == 3 or d.month == 10 then
        local j = dernier_dimanche(d.year, d.month)
        local passe = d.day > j or (d.day == j and d.hour >= 1)
        ete = (d.month == 3) == passe
    else ete = false end
    return ete and 2 or 1
end
local regle
local function regler_heure()
    if not MONDE.heure_france or GetConvar('vimp_time', '') ~= 'real' then return end
    local n = S.decalage()
    if n ~= regle then regle = n SetConvar('vimp_time_utc_offset', tostring(n)) end
end

local function tirer(p)
    local ids, total = {}, 0
    for id, n in pairs(PAYS[p].meteo) do ids[#ids + 1] = id total = total + n end
    table.sort(ids)
    local x = math.random() * total
    for _, id in ipairs(ids) do
        x = x - PAYS[p].meteo[id]
        if x <= 0 then return id end
    end
    return ids[#ids]
end
function S.temperature(p, t)
    t = (t or os.time()) + S.decalage(t) * 3600
    local h = (t % 86400) / 3600
    local jour = 5 * math.cos((h - 15) * math.pi / 12)                    -- le plus chaud à 15 h, le plus froid à 3 h
    local saison = 4 * math.cos((tonumber(os.date('!%j', t)) - 200) * 2 * math.pi / 365) -- et en juillet
    return math.floor(PAYS[p].temperature + jour + saison + METEOS[actuel[p].id][2] + 0.5)
end
function S.meteo(p)
    if not PAYS[p] then return nil end
    return { id = actuel[p].id, nom = METEOS[actuel[p].id][1], degres = S.temperature(p) }
end
exports('meteo', function(p) return S.meteo(p) end)
local function tableau()
    local r = {}
    for _, p in ipairs(ORDRE_PAYS) do r[p] = actuel[p].id end
    return r
end
function S.envoyer_temps(id) TriggerClientEvent('monde:temps', id, tableau()) end
-- Un évènement (tempête…) peut imposer un temps à un pays pour un moment.
exports('imposer_meteo', function(p, id, secondes)
    if not PAYS[p] or not METEOS[id] then return false end
    actuel[p] = { id = id, fin = os.time() + math.max(60, math.min(86400, tonumber(secondes) or 600)) }
    S.envoyer_temps(-1)
    return true
end)
for i, p in ipairs(ORDRE_PAYS) do actuel[p] = { id = tirer(p), fin = os.time() + MONDE.meteo + i * 240 } end
S.quand('seconde', function(t)
    local change = false
    for _, p in ipairs(ORDRE_PAYS) do
        if t >= actuel[p].fin then
            local avant = actuel[p].id
            actuel[p] = { id = tirer(p), fin = t + MONDE.meteo }
            change = change or avant ~= actuel[p].id
        end
    end
    if change then S.envoyer_temps(-1) end
    if t % 60 == 0 or not regle then regler_heure() end
end)
