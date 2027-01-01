-- Le pont : ce que les autres ressources de Mirage (mirage-vie, mirage-maisons, mirage-monde…) utilisent d'ici.
-- Serveur : exports['mirage-online']:cle(id), etc. Rien n'est appelable par le jeu d'un joueur, sauf les clics d'une appli,
-- qui passent par mirage:app ci-dessous. Mode d'emploi : ../PONT.md
local M, B = MIRAGE, BANQUE
local applis, ordre, dernier = {}, {}, {}

exports('cle', function(id) return M.comptes(id) end) -- identifiant du personnage choisi, ou nil
exports('qui', function(cle) return M.qui(cle) end)   -- le joueur connecté qui a ce personnage, ou nil
exports('nom', function(id) return M.nom(id) end)
exports('ou', function(id) local p = M.ou(id) return p and { x = p.x, y = p.y, z = p.z } or nil end)
exports('dire', function(id, texte) M.dire(id, texte) end)
exports('dollars', function(n) return M.dollars(n) end)
exports('admin', function(id) return M.admin(id) end)
exports('metier', function(id) return M.metier(id) end)
exports('en_service', function(id) return M.en_service and M.en_service(id) and true or false end)
exports('changer_metier', function(id, m) M.changer_metier(id, m) end)
exports('empeche', function(id) return M.empeche and M.empeche(id) and true or false end) -- menotté, en prison, mort
exports('rechercher', function(id, n) M.rechercher(id, n) end)
exports('etoiles', function(id) return M.etoiles(id) end)
exports('demander', function(id, q, suite) return M.demander(id, q, suite) end)
exports('points', function() return M.points() end)
exports('nourrir', function(id, faim, soif) return M.nourrir(tonumber(id), tonumber(faim), tonumber(soif)) end)
exports('finir_service', function(id) if M.finir_service then M.finir_service(id) end end)
exports('sac', function(id) return M.sac_liste(id) end)          -- { { cle, nom, n, prix, arme }, … }
exports('retirer', function(id, o, n) return M.sac_retirer(id, o, n) end)
-- L'argent. Toujours un entier de dollars ; vrai seulement si c'est fait.
exports('argent', function(id) return M.argent(id) end)
exports('payer', function(id, vers, n, motif)
    n = math.floor(tonumber(n) or 0)
    local cle = M.comptes(id)
    if not cle or n <= 0 or n > 1e9 then return false end
    local ok = B.payer(cle, vers, n, motif)
    if ok then M.dire_argent(id) end
    return ok and true or false
end)
exports('gagner', function(id, de, n, motif)
    n = math.floor(tonumber(n) or 0)
    if not M.comptes(id) or n <= 0 or n > 1e7 then return false end
    return M.ajouter(id, n, motif, de) and true or false
end)
exports('caisse', function(compte) return B.solde(compte) end)
exports('virer', function(de, vers, n, motif) return B.transferer(de, vers, n, motif) and true or false end)

-- ---------------------------------------------------------------- les applis du téléphone
-- appli{ cle, nom, couleurs = '#a,#b', icone = tracé SVG 24×24 } ; puis montrer(id, cle, page). Un clic donne l'évènement
-- serveur mirage:app:action (id, cle, action, valeur, champs). action 'ouvrir' : la page vient d'être ouverte.
local function liste()
    local l = {}
    for _, c in ipairs(ordre) do if applis[c] then l[#l + 1] = applis[c] end end
    return l
end
local function declarer(a)
    if type(a) ~= 'table' or type(a.cle) ~= 'string' or not a.cle:match('^[%l_]+$') then return false end
    if not applis[a.cle] then ordre[#ordre + 1] = a.cle end
    applis[a.cle] = { cle = a.cle, nom = tostring(a.nom or a.cle), couleurs = tostring(a.couleurs or '#8f7bff,#4b36c9'), icone = tostring(a.icone or ''), de = GetInvokingResource and GetInvokingResource() or nil }
    TriggerClientEvent('mirage:app:liste', -1, liste())
    return true
end
exports('appli', declarer)
M.declarer_appli = declarer
local function montrer(id, cle, page) if applis[cle] and type(page) == 'table' then TriggerClientEvent('mirage:app:page', tonumber(id), cle, page) end end
exports('montrer', montrer)
M.montrer_appli = montrer
exports('prevenir', function(id, cle, titre, texte) TriggerClientEvent('tel:notif', tonumber(id), { quoi = 'app:' .. cle, titre = titre, texte = texte }) end)
AddEventHandler('onResourceStop', function(r)
    local change = false
    for c, a in pairs(applis) do if a.de == r then applis[c] = nil change = true end end
    if not change then return end
    local reste = {}
    for _, c in ipairs(ordre) do if applis[c] then reste[#reste + 1] = c end end
    ordre = reste
    TriggerClientEvent('mirage:app:liste', -1, liste())
end)
RegisterNetEvent('mirage:app:demande', function() TriggerClientEvent('mirage:app:liste', tonumber(source), liste()) end)
local function simple(v)
    if type(v) == 'string' then return #v <= 300 and v or v:sub(1, 300) end
    if type(v) == 'number' and v == v and math.abs(v) < 1e12 or type(v) == 'boolean' then return v end
end
RegisterNetEvent('mirage:app', function(cle, action, valeur, champs)
    local id, t = tonumber(source), GetGameTimer()
    if type(cle) ~= 'string' or not applis[cle] or type(action) ~= 'string' or #action > 40 or not M.comptes(id) then return end
    if dernier[id] and t - dernier[id] < 150 then return end
    dernier[id] = t
    local c, n = {}, 0
    if type(champs) == 'table' then for k, v in pairs(champs) do if type(k) == 'string' and #k <= 40 and n < 12 then c[k] = simple(v) n = n + 1 end end end
    TriggerEvent('mirage:app:action', id, cle, action, simple(valeur), c)
end)
AddEventHandler('playerDropped', function() dernier[tonumber(source) or 0] = nil end)
