-- La mer lumineuse : certains soirs tirés d'avance d'après la date, donc les mêmes après un redémarrage.
-- Le serveur dit qui la voit ; chaque jeu l'allume seulement la nuit, à son horloge.
local P, M = A.P, ACTION.mer
local vus, dits = {}, {}
local force = A.lire('mer') or {} -- { soir, oui } choisi par un admin, pour ce soir seulement

local function local_(t) return t + (tonumber(GetConvar('vimp_time_utc_offset', '1')) or 1) * 3600 end
local function soir(t) return (local_(t) - 43200) // 86400 end -- change à midi : une nuit n'est pas coupée en deux
local function tiree(s) return (((s * 2654435761) & 0xFFFFFFFF) >> 9) % 100 < M.chance end
function A.mer_ce_soir()
    local s = soir(os.time())
    if force.soir == s then return force.oui == true end
    return tiree(s)
end
function A.mer_changer()
    force = { soir = soir(os.time()), oui = not A.mer_ce_soir() }
    A.garder('mer', force)
    dits = {}
end
function A.mer_texte()
    if A.mer_ce_soir() then return 'Mer lumineuse cette nuit' .. (A.avec_monde() and ', en Mariana.' or '.') end
    local s = soir(os.time())
    for i = 1, 30 do if tiree(s + i) then return i == 1 and 'Prochaine mer lumineuse : demain soir.' or ('Prochaine mer lumineuse : dans %d jours.'):format(i) end end
    return 'Pas de mer lumineuse bientôt.'
end
A.secondes[#A.secondes + 1] = function(t)
    local ce_soir, h = A.mer_ce_soir(), (local_(t) % 86400) // 3600
    for _, id in ipairs(A.joueurs()) do
        local oui = ce_soir and (not A.avec_monde() or M.pays[A.monde('pays_de', id) or ''] == true)
        if vus[id] ~= oui then
            vus[id] = oui
            TriggerClientEvent('action:mer', id, oui)
        end
        local cle = P:cle(id)
        if oui and (h >= M.debut or h < M.fin) and dits[cle] ~= soir(t) then
            dits[cle] = soir(t)
            P:prevenir(id, 'alertes', 'Mer lumineuse', 'Cette nuit, l’eau brille quand on y nage.')
        end
    end
end
A.partis[#A.partis + 1] = function(id) vus[id] = nil end
RegisterNetEvent('action:mer:demande', function()
    local id = tonumber(source)
    if id and not A.trop_tot(id, 'mer', 5000) then vus[id] = nil end
end)
