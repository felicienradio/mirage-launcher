-- La faim et la soif de chaque personnage, de 0 à 100. Le serveur les garde ; mirage-ui les montre dans les petits cercles.
local M = MIRAGE
local DUREE = { faim = 90, soif = 60 } -- minutes de jeu pour passer de 100 à 0
local PAS = 15                         -- secondes entre deux calculs
local etats, clef = {}, {}             -- joueur -> { faim, soif } ; joueur -> son personnage

local function borne(v) v = tonumber(v) return v and v == v and math.max(0, math.min(100, v)) or 100 end
local function lire(cle)
    local ok, v = pcall(json.decode, GetResourceKvpString('besoins:' .. cle) or 'null')
    v = ok and type(v) == 'table' and v or {}
    return { faim = borne(v.faim), soif = borne(v.soif), dit = {} }
end
local function garder(id)
    local e = etats[id]
    if e and clef[id] then SetResourceKvp('besoins:' .. clef[id], json.encode({ faim = math.floor(e.faim + 0.5), soif = math.floor(e.soif + 0.5) })) end
end
local function etat(id)
    local cle = M.comptes(id)
    if not cle then return end
    if clef[id] ~= cle then
        garder(id)
        clef[id], etats[id] = cle, lire(cle)
    end
    return etats[id]
end
local function montrer(id)
    local e = etat(id)
    if e then TriggerClientEvent('mirage:besoins', id, math.ceil(e.faim), math.ceil(e.soif)) end
end
-- Manger ou boire. Rend false si ça ne servirait à rien.
function M.nourrir(id, faim, soif)
    local e = etat(id)
    if not e then return false end
    for q, n in pairs({ faim = faim or 0, soif = soif or 0 }) do
        e[q] = borne(e[q] + n)
        if e[q] > 20 then e.dit[q] = nil elseif e[q] > 0 and e.dit[q] == 2 then e.dit[q] = 1 end
    end
    garder(id)
    montrer(id)
    return true
end
function M.besoins(id) local e = etat(id) return e and { faim = e.faim, soif = e.soif } end

local MOTS = {
    faim = { 'Tu commences à avoir faim. Mange quelque chose.', 'Tu meurs de faim : ta santé baisse. Mange vite !' },
    soif = { 'Tu commences à avoir soif. Bois quelque chose.', 'Tu meurs de soif : ta santé baisse. Bois vite !' },
}
local function tour()
    for _, j in ipairs(GetPlayers()) do
        local id = tonumber(j)
        local e = etat(id)
        -- Menotté ou en prison, on ne peut pas se servir de son sac : rien ne baisse.
        if e and not (M.empeche and M.empeche(id)) then
            for q, minutes in pairs(DUREE) do
                e[q] = math.max(0, e[q] - 100 * PAS / (minutes * 60))
                local a = e[q] <= 0 and 2 or e[q] <= 20 and 1 or 0
                if a > (e.dit[q] or 0) then e.dit[q] = a M.dire(id, MOTS[q][a]) end
            end
            montrer(id)
            if e.faim <= 0 or e.soif <= 0 then TriggerClientEvent('mirage:affaibli', id) end
        end
    end
end
CreateThread(function()
    local n = 0
    while true do
        Wait(PAS * 1000)
        tour()
        n = n + 1
        if n % 8 == 0 then for id in pairs(etats) do garder(id) end end
    end
end)
AddEventHandler('mirage:perso', function(id) SetTimeout(1500, function() montrer(tonumber(id)) end) end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    garder(id)
    etats[id], clef[id] = nil, nil
end)
AddEventHandler('onResourceStop', function(r) if r == GetCurrentResourceName() then for id in pairs(etats) do garder(id) end end end)
