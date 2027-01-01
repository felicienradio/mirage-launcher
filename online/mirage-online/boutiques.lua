-- Le sac, les magasins, les voitures et les papiers. Tout appartient au personnage et se garde sur le serveur.
local M, B = MIRAGE, BANQUE
local sacs, autos, dernier = {}, {}, {}
local dehors, attend, enmain = {}, {}, {} -- plaque -> véhicule ; joueur -> véhicule attendu ; joueur -> arme sortie

local function lire(cle)
    local ok, v = pcall(json.decode, GetResourceKvpString(cle) or 'null')
    return ok and type(v) == 'table' and v or nil
end
local function trop_vite(id, quoi, delai)
    local k, t = id .. quoi, GetGameTimer()
    if dernier[k] and t - dernier[k] < delai then return true end
    dernier[k] = t
    return false
end
local function entier(x, haut)
    local n = tonumber(x)
    return n and n == math.floor(n) and n >= 1 and n <= haut and math.floor(n) or nil
end
local function pres_de(a, b, d)
    a, b = M.ou(a), M.ou(b)
    return a and b and M.distance(a, b) <= d
end

-- ---------------------------------------------------------------- le sac
local function sac(cle)
    if not sacs[cle] then
        sacs[cle] = {}
        for o, n in pairs(lire('sac:' .. cle) or {}) do if OBJETS[o] and entier(n, 9999) then sacs[cle][o] = entier(n, 9999) end end
    end
    return sacs[cle]
end
local function garder_sac(cle) SetResourceKvp('sac:' .. cle, next(sac(cle)) and json.encode(sac(cle)) or '') end
local function poids(cle)
    local g, sortes = 0, 0
    for o, n in pairs(sac(cle)) do g, sortes = g + OBJETS[o].poids * n, sortes + 1 end
    return g, sortes
end
-- `ajout` = { objet = combien }. Tout rentre, ou rien.
local function place(cle, ajout)
    local g, sortes = poids(cle)
    for o, n in pairs(ajout) do
        g = g + OBJETS[o].poids * n
        if not sac(cle)[o] then sortes = sortes + 1 end
    end
    return g <= SAC_MAX and sortes <= SAC_SORTES
end
local function bouger(cle, o, n)
    local s = sac(cle)
    local reste = (s[o] or 0) + n
    if reste < 0 then return false end
    s[o] = reste > 0 and reste or nil
    garder_sac(cle)
    return true
end
local function lacher(id, o)
    if enmain[id] == o then
        enmain[id] = nil
        TriggerClientEvent('mirage:arme', id, false)
    end
end
function M.sac_liste(id)
    local cle, l = M.comptes(id), {}
    if cle then for o, n in pairs(sac(cle)) do l[#l + 1] = { cle = o, nom = OBJETS[o].nom, n = n, prix = OBJETS[o].prix, arme = (OBJETS[o].arme or OBJETS[o].effet == 'munitions') and true or false } end end
    return l
end
function M.sac_retirer(id, o, n)
    local cle = M.comptes(id)
    n = entier(n, 9999)
    if not cle or not OBJETS[o] or not n or not bouger(cle, o, -n) then return false end
    if not sac(cle)[o] then lacher(id, o) end
    return true
end
local function casier(cle) return lire('casier:' .. cle) or {} end
M.casier = casier
function M.noter_casier(id, texte)
    local cle = M.comptes(id)
    if not cle then return end
    local c = casier(cle)
    table.insert(c, 1, { q = os.time(), t = texte })
    while #c > 20 do table.remove(c) end
    SetResourceKvp('casier:' .. cle, json.encode(c))
end
local function permis(cle)
    local p = GetResourceKvpString('permis:' .. cle)
    return p and p ~= '' or false
end
function M.retirer_permis(id) SetResourceKvp('permis:' .. M.comptes(id), '') end

-- /panier eau:2 sandwich:1 : tout le panier est vérifié, puis payé d'un coup.
local function panier(id, articles)
    local cle = M.comptes(id)
    if not cle then return end
    local ajout, total, sortes = {}, 0, 0
    for _, a in ipairs(articles) do
        local o, n = a:match('^(%l+):?(%d*)$')
        n = n == '' and 1 or entier(n, 50)
        local d = o and OBJETS[o]
        if not d or not n then return M.dire(id, 'Article inconnu : ' .. tostring(a):sub(1, 20)) end
        if not M.a_un(id, d.ou) then return M.dire(id, d.ou == 'armurerie' and 'Il faut être dans une armurerie.' or 'Il faut être dans une boutique.') end
        if d.permis and not permis(cle) then return M.dire(id, 'Il faut un permis de port d’arme. Il se demande à l’armurerie.') end
        if ajout[o] then return M.dire(id, 'Le même article est deux fois dans le panier.') end
        ajout[o], total, sortes = n, total + d.prix * n, sortes + 1
    end
    if sortes == 0 then return M.dire(id, 'Exemple : /acheter sandwich 2') end
    if not place(cle, ajout) then return M.dire(id, 'Ton sac serait trop lourd : 20 kg et 16 sortes d’objets au plus.') end
    if M.argent(id) < total then return M.dire(id, ('Il te manque %s.'):format(M.dollars(total - M.argent(id)))) end
    if not B.acheter(cle, 'commerce', total, sortes == 1 and OBJETS[next(ajout)].nom or ('Courses, %d articles'):format(sortes)) then return end
    for o, n in pairs(ajout) do bouger(cle, o, n) end
    M.dire_argent(id)
    M.dire(id, ('Payé : %s. C’est dans ton sac.'):format(M.dollars(total)))
    return true
end
RegisterCommand('panier', function(src, args)
    local id = tonumber(src)
    if id == 0 or trop_vite(id, 'achat', 500) or #args > SAC_SORTES then return end
    panier(id, args)
end, false)
RegisterCommand('acheter', function(src, args)
    local id = tonumber(src)
    if id == 0 or trop_vite(id, 'achat', 500) then return end
    if not args[1] then return M.dire(id, 'Exemple : /acheter sandwich 2') end
    panier(id, { args[1]:lower() .. ':' .. (args[2] or '1') })
end, false)

RegisterCommand('utiliser', function(src, args)
    local id, o = tonumber(src), (args[1] or ''):lower()
    local cle, d = id ~= 0 and M.comptes(id), OBJETS[o]
    if not cle or not d or trop_vite(id, 'utiliser', 1200) then return end
    if not sac(cle)[o] then return M.dire(id, 'Tu n’en as pas dans ton sac.') end
    if M.empeche and M.empeche(id) then return M.dire(id, 'Pas maintenant : tu es menotté ou en prison.') end
    if d.arme then
        if enmain[id] == o then return lacher(id, o) end
        if M.en_service(id) then return M.dire(id, 'En service, tu as déjà ton équipement.') end
        enmain[id] = o
        TriggerClientEvent('mirage:arme', id, d.arme)
        return M.dire(id, ('%s en main. Utilise-le encore pour le ranger.'):format(d.nom))
    end
    if d.effet == 'munitions' and not (enmain[id] and OBJETS[enmain[id]].feu) then return M.dire(id, 'Prends d’abord une arme à feu en main.') end
    if d.effet == 'reparer' then
        local v = GetVehiclePedIsIn(GetPlayerPed(id))
        if not v or v == 0 then return M.dire(id, 'Monte dans le véhicule à réparer.') end
    end
    if not bouger(cle, o, -1) then return end
    TriggerClientEvent('mirage:article', id, d.effet, d.effet == 'munitions' and OBJETS[enmain[id]].arme or d.valeur, d.valeur)
    if d.faim or d.soif then M.nourrir(id, d.faim, d.soif) end
    M.dire(id, d.geste)
end, false)
RegisterCommand('jeter', function(src, args)
    local id, o, n = tonumber(src), (args[1] or ''):lower(), entier(args[2] or 1, 9999)
    local cle = id ~= 0 and M.comptes(id)
    if not cle or not OBJETS[o] or not n or trop_vite(id, 'jeter', 400) then return end
    if not bouger(cle, o, -n) then return M.dire(id, 'Tu n’en as pas autant.') end
    if not sac(cle)[o] then lacher(id, o) end
    M.dire(id, ('Jeté : %s × %d.'):format(OBJETS[o].nom, n))
end, false)
RegisterCommand('offrir', function(src, args)
    local id, vers, o, n = tonumber(src), tonumber(args[1]), (args[2] or ''):lower(), entier(args[3] or 1, 9999)
    if id == 0 or trop_vite(id, 'offrir', 1000) then return end
    if not vers or vers == id or not DoesPlayerExist(vers) or not OBJETS[o] or not n then return M.dire(id, 'Exemple : /offrir 2 eau 1') end
    if not pres_de(id, vers, 5) then return M.dire(id, 'Approche-toi : 5 m au plus.') end
    local a, b = M.comptes(id), M.comptes(vers)
    if not a or not b then return end
    if (sac(a)[o] or 0) < n then return M.dire(id, 'Tu n’en as pas autant.') end
    if not place(b, { [o] = n }) then return M.dire(id, 'Son sac est plein.') end
    bouger(a, o, -n) bouger(b, o, n)
    if not sac(a)[o] then lacher(id, o) end
    M.dire(id, ('Donné : %s × %d.'):format(OBJETS[o].nom, n))
    M.dire(vers, ('%s te donne : %s × %d.'):format(M.nom(id), OBJETS[o].nom, n))
end, false)

-- Le permis de port d'arme : la carte d'identité, un casier vierge depuis 7 jours, et pas de recherche en cours.
RegisterCommand('permis', function(src)
    local id = tonumber(src)
    local cle = id ~= 0 and M.comptes(id)
    if not cle or trop_vite(id, 'permis', 1500) then return end
    if permis(cle) then return M.dire(id, 'Tu as déjà ton permis de port d’arme.') end
    if not M.a_un(id, 'armurerie') then return M.dire(id, 'Le permis se demande à l’armurerie.') end
    if M.etoiles(id) > 0 then return M.dire(id, 'Refusé : tu es recherché.') end
    local c = casier(cle)[1]
    if c and os.time() - c.q < 7 * 86400 then return M.dire(id, 'Refusé : ton casier n’est pas vierge depuis 7 jours.') end
    if not B.payer(cle, 'e:ville', PERMIS_ARME, 'Permis de port d’arme') then return M.dire(id, ('Le permis coûte %s.'):format(M.dollars(PERMIS_ARME))) end
    SetResourceKvp('permis:' .. cle, os.date('%Y-%m-%d'))
    M.dire_argent(id)
    M.dire(id, 'Carte d’identité vérifiée. Ton permis de port d’arme est accordé.')
end, false)

-- ---------------------------------------------------------------- les habits : mirage-perso fait l'essayage, ici on paie
RegisterCommand('essayer', function(src)
    local id = tonumber(src)
    if id == 0 or trop_vite(id, 'essayer', 1500) then return end
    if not M.a_un(id, 'vetements') then return M.dire(id, 'Il faut être dans un magasin de vêtements.') end
    TriggerEvent('mirage-perso:cabine', id)
end, false)
exports('payer_habits', function(id, pieces)
    id = tonumber(id)
    local cle, n = M.comptes(id), entier(pieces, 40)
    if not cle or not n then return false end
    if not B.acheter(cle, 'commerce', n * HABIT_PRIX, ('Vêtements, %d pièce%s'):format(n, n > 1 and 's' or '')) then
        M.dire(id, ('Il te manque de l’argent : %s pour cette tenue.'):format(M.dollars(n * HABIT_PRIX)))
        return false
    end
    M.dire_argent(id)
    M.dire(id, ('Tenue payée : %s.'):format(M.dollars(n * HABIT_PRIX)))
    return true
end)

-- ---------------------------------------------------------------- les voitures
local function garage(cle)
    if not autos[cle] then
        autos[cle] = {}
        for _, a in ipairs(lire('autos:' .. cle) or {}) do if AUTOS[a.m] and a.plaque then table.insert(autos[cle], a) end end
    end
    return autos[cle]
end
local function garder_garage(cle) SetResourceKvp('autos:' .. cle, #garage(cle) > 0 and json.encode(garage(cle)) or '') end
local LETTRES = 'ABCDEFGHJKLMNPRSTVWXYZ'
local function plaque_neuve(cle)
    for _ = 1, 60 do
        local a, b, c = math.random(#LETTRES), math.random(#LETTRES), math.random(#LETTRES)
        local p = ('%s%s%d %02d%s'):format(LETTRES:sub(a, a), LETTRES:sub(b, b), math.random(0, 9), math.random(0, 99), LETTRES:sub(c, c))
        if not GetResourceKvpString('plaque:' .. p) then SetResourceKvp('plaque:' .. p, cle) return p end
    end
end
-- À qui est cette voiture ? Pour la police : le nom vient de la plaque gardée ici, pas de celle qu'un jeu affiche.
function M.proprietaire(net) for _, d in pairs(dehors) do if d.net == net then return d.nom, d.plaque, AUTOS[d.m].nom end end end
-- Le jeu ne donne un numéro à la voiture que lorsqu'on la conduit : jusque-là elle est « en attente » et compte déjà comme dehors.
local function sortir(id, m, plaque, essai, ou)
    local a = { m = m, plaque = plaque, essai = essai, cle = M.comptes(id), jusqu = GetGameTimer() + 25000 }
    attend[id] = a
    TriggerClientEvent('auto:creer', id, AUTOS[m].modele, AUTOS[m].nom, plaque, ou)
    if essai then SetTimeout(300000, function() if attend[id] == a and not a.verif then attend[id] = nil TriggerClientEvent('auto:annuler', id, plaque) end end) end
end
local function en_attente(plaque) for i, a in pairs(attend) do if a.plaque == plaque then return i, a end end end
local function annuler(id)
    local a = attend[id]
    attend[id] = nil
    if a and DoesPlayerExist(id) then TriggerClientEvent('auto:annuler', id, a.plaque) end
    return a ~= nil
end
local function rentrer(plaque)
    local d = dehors[plaque]
    if not d then return end
    dehors[plaque] = nil
    pcall(DeleteEntity, d.net)
end
local ACTES = {}
function ACTES.acheter(id, cle, m)
    local a = AUTOS[m or '']
    if not a then return M.dire(id, 'Ce modèle n’est pas en vente.') end
    if not M.a_un(id, 'concession') then return M.dire(id, 'Il faut être chez le concessionnaire.') end
    if #garage(cle) >= AUTOS_MAX then return M.dire(id, ('Ton garage est plein : %d véhicules au plus.'):format(AUTOS_MAX)) end
    if M.argent(id) < a.prix then return M.dire(id, ('Il te manque %s.'):format(M.dollars(a.prix - M.argent(id)))) end
    local p = plaque_neuve(cle)
    if not p or not B.acheter(cle, 'commerce', a.prix, a.nom) then return end
    table.insert(garage(cle), { m = m, plaque = p, le = os.date('%Y-%m-%d'), etat = 'garage' })
    garder_garage(cle)
    M.dire_argent(id)
    M.dire(id, ('%s est à toi ! Plaque %s, papiers au nom de %s. Elle t’attend au garage.'):format(a.nom, p, M.nom(id)))
end
function ACTES.essayer(id, _, m)
    if not AUTOS[m or ''] or not M.a_un(id, 'concession') then return M.dire(id, 'Les essais se font chez le concessionnaire.') end
    if trop_vite(id, 'essai', 20000) then return M.dire(id, 'Attends un peu avant un autre essai.') end
    rentrer('ESSAI' .. id)
    sortir(id, m, 'ESSAI' .. id, true)
end
function ACTES.sortir(id, cle, n)
    local a = garage(cle)[tonumber(n) or 0]
    if not a then return M.dire(id, 'Ce véhicule n’est pas dans ton garage.') end
    if not M.a_un(id, 'garage') then return M.dire(id, 'Il faut être à un garage.') end
    if dehors[a.plaque] or en_attente(a.plaque) then return M.dire(id, 'Elle est déjà dehors.') end
    if attend[id] and (attend[id].verif or GetGameTimer() < attend[id].jusqu) then return M.dire(id, 'Un véhicule arrive déjà.') end
    if a.etat == 'fourriere' then
        if not B.payer(cle, 'e:ville', FOURRIERE, 'Fourrière') then return M.dire(id, ('La fourrière demande %s.'):format(M.dollars(FOURRIERE))) end
        a.etat = 'garage'
        garder_garage(cle)
        M.dire_argent(id)
        M.dire(id, ('Fourrière payée : %s.'):format(M.dollars(FOURRIERE)))
    end
    sortir(id, a.m, a.plaque)
end
function ACTES.ranger(id, cle, n)
    local a = garage(cle)[tonumber(n) or 0]
    local d = a and dehors[a.plaque]
    if not M.a_un(id, 'garage') then return M.dire(id, 'Il faut être à un garage.') end
    if a and attend[id] and attend[id].plaque == a.plaque and not attend[id].verif then annuler(id) return M.dire(id, 'Rangée au garage.') end
    if not d then return M.dire(id, 'Elle n’est pas dehors.') end
    local ok, p = pcall(GetEntityCoords, d.net)
    local ici = M.ou(id)
    if not ok or not p or not ici or M.distance(p, ici) > 40 then return M.dire(id, 'Amène-la jusqu’ici : elle est trop loin.') end
    rentrer(a.plaque)
    M.dire(id, 'Rangée au garage.')
end
RegisterCommand('auto', function(src, args)
    local id = tonumber(src)
    local cle, f = id ~= 0 and M.comptes(id), ACTES[args[1] or '']
    if not cle or trop_vite(id, 'auto', 900) then return end
    if not f then return M.dire(id, 'Le menu F1, onglets Magasins et Garage, fait tout.') end
    if M.empeche and M.empeche(id) then return M.dire(id, 'Pas maintenant.') end
    f(id, cle, args[2])
end, false)
RegisterNetEvent('auto:cree', function(net)
    local id = tonumber(source)
    local a = attend[id]
    net = entier(net, 2 ^ 31)
    if not a or a.verif or not net then return end
    if M.comptes(id) ~= a.cle or dehors[a.plaque] then return annuler(id) end
    a.verif = true -- tant qu'on vérifie, aucune autre sortie ne passe
    -- Le serveur découvre le véhicule, puis son modèle, un peu après le jeu du joueur.
    CreateThread(function()
    local vu = false
    for _ = 1, 20 do
        local ok, e, t, m = pcall(function() return DoesEntityExist(net), GetEntityType(net), GetEntityModel(net) end)
        if ok and e and t == 2 and m and m ~= 0 then
            vu = ('0x%016X'):format(m):upper() == AUTOS[a.m].modele:upper()
            local ok2, chef = pcall(NetworkGetEntityOwner, net)
            if vu and ok2 and chef and chef ~= id then vu = false else break end -- pas (encore) la sienne
        end
        Wait(400)
    end
    if attend[id] ~= a then return end
    if not vu then print(('auto:cree : véhicule %s non reconnu'):format(net)) return annuler(id) end
    for _, d in pairs(dehors) do if d.net == net then return annuler(id) end end
    if dehors[a.plaque] or not DoesPlayerExist(id) or M.comptes(id) ~= a.cle then return annuler(id) end
    attend[id] = nil
    dehors[a.plaque] = { net = net, m = a.m, cle = a.cle, id = id, nom = M.nom(id), plaque = a.plaque }
    if a.essai then
        M.dire(id, ('Essai de %d secondes. Reviens ensuite l’acheter si elle te plaît.'):format(ESSAI_AUTO))
        SetTimeout(ESSAI_AUTO * 1000, function() if dehors[a.plaque] and dehors[a.plaque].net == net then rentrer(a.plaque) if DoesPlayerExist(id) then M.dire(id, 'Essai terminé.') end end end)
    else
        pcall(SetVehicleNumberPlateText, net, a.plaque)
    end
    end)
end)
-- La voiture n'a pas pu sortir, ou a disparu avant qu'on la conduise : elle est toujours au garage.
RegisterNetEvent('auto:ratee', function(plaque)
    local id = tonumber(source)
    if attend[id] and attend[id].plaque == plaque and not attend[id].verif then attend[id] = nil end
end)
-- Détruite ou disparue sans être rangée : elle attend à la fourrière. Retirée par le serveur lui-même : retour au garage, gratuit.
local PAR_SERVEUR = { expired = true, limit = true, left = true }
AddEventHandler('entityRemoved', function(net, _, _, raison)
    net = tonumber(net)
    for p, d in pairs(dehors) do
        if d.net == net then
            dehors[p] = nil
            for _, a in ipairs(garage(d.cle)) do
                if a.plaque == p and PAR_SERVEUR[raison] then
                    if DoesPlayerExist(d.id) and M.comptes(d.id) == d.cle then M.dire(d.id, ('Ta %s est rentrée au garage.'):format(AUTOS[a.m].nom)) end
                elseif a.plaque == p then
                    a.etat = 'fourriere'
                    garder_garage(d.cle)
                    if DoesPlayerExist(d.id) and M.comptes(d.id) == d.cle then M.dire(d.id, ('Ta %s est à la fourrière. Récupère-la dans un garage.'):format(AUTOS[a.m].nom)) end
                end
            end
            return
        end
    end
end)

-- ---------------------------------------------------------------- le menu, les départs
local RAYONS = {}
for o, d in pairs(OBJETS) do RAYONS[#RAYONS + 1] = { cle = o, nom = d.nom, prix = d.prix, poids = d.poids, ou = d.ou, rayon = d.rayon, permis = d.permis, valeur = d.valeur } end
table.sort(RAYONS, function(a, b) return a.rayon == b.rayon and a.prix < b.prix or a.rayon < b.rayon end)
local VOITURES = {}
for m, a in pairs(AUTOS) do VOITURES[#VOITURES + 1] = { cle = m, nom = a.nom, prix = a.prix } end
table.sort(VOITURES, function(a, b) return a.prix < b.prix end)
M.articles, M.voitures = RAYONS, VOITURES
function M.affaires(id)
    local cle = M.comptes(id)
    if not cle then return nil end
    local s, g = {}, {}
    for _, r in ipairs(RAYONS) do
        local n = sac(cle)[r.cle]
        if n then s[#s + 1] = { cle = r.cle, nom = r.nom, n = n, poids = r.poids, arme = OBJETS[r.cle].arme and true or false, main = enmain[id] == r.cle } end
    end
    for i, a in ipairs(garage(cle)) do g[i] = { nom = AUTOS[a.m].nom, plaque = a.plaque, etat = (dehors[a.plaque] or en_attente(a.plaque)) and 'dehors' or a.etat } end
    return { sac = s, poids = (poids(cle)), max = SAC_MAX, autos = g, permis = permis(cle), prix_permis = PERMIS_ARME, prix_habit = HABIT_PRIX, fourriere = FOURRIERE }
end
-- Quelqu'un d'autre est encore dedans : on ne lui retire pas la voiture sous les pieds.
local function occupee(net)
    for _, j in ipairs(GetPlayers()) do
        local ok, v = pcall(function() return GetVehiclePedIsIn(GetPlayerPed(tonumber(j)), false) end)
        if ok and v == net then return true end
    end
    return false
end
local function rentrer_vide(p, d)
    if dehors[p] ~= d then return end
    if occupee(d.net) then return SetTimeout(15000, function() rentrer_vide(p, d) end) end
    rentrer(p)
end
local function au_revoir(id)
    annuler(id)
    enmain[id] = nil
    -- Ses voitures rentrent au garage avec lui : rien ne traîne en ville.
    for p, d in pairs(dehors) do if d.id == id then rentrer_vide(p, d) end end
end
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    au_revoir(id)
    for _, q in ipairs({ 'achat', 'utiliser', 'jeter', 'offrir', 'permis', 'essayer', 'essai', 'auto' }) do dernier[id .. q] = nil end
end)
AddEventHandler('mirage:perso', function(id)
    id = tonumber(id)
    if enmain[id] then lacher(id, enmain[id]) end
    au_revoir(id)
end)
AddEventHandler('onResourceStop', function(nom) if nom == GetCurrentResourceName() then for p in pairs(dehors) do rentrer(p) end end end)
AddEventHandler('mirage:service', function(id) if enmain[id] then lacher(id, enmain[id]) end end)
-- Un personnage effacé : ce qu'il possédait disparaît, et le prochain à cette place repart de zéro.
AddEventHandler('mirage-perso:efface', function(id, n)
    local l = GetPlayerIdentifierByType(tonumber(id), 'license')
    n = tonumber(n)
    if not l or not n then return end
    local cle = n > 1 and l .. '#' .. n or l
    B.fermer(cle)
    for _, a in ipairs(garage(cle)) do rentrer(a.plaque) SetResourceKvp('plaque:' .. a.plaque, '') end
    sacs[cle], autos[cle] = nil, nil
    for _, q in ipairs({ 'sac', 'autos', 'permis', 'casier', 'metier', 'contrat' }) do SetResourceKvp(q .. ':' .. cle, '') end
end)

-- ---------------------------------------------------------------- pour les autres ressources (mirage-maisons…)
-- Le droit, le lieu et la distance sont vérifiés par la ressource qui appelle.
local function auto_de(id, plaque)
    local cle = M.comptes(id)
    for _, a in ipairs(cle and garage(cle) or {}) do if a.plaque == plaque then return a, cle end end
end
exports('objets', function(id) local a = M.affaires(tonumber(id)) return a and a.sac or nil end)
exports('objet_ajouter', function(id, o, n)
    local cle = M.comptes(tonumber(id))
    n = entier(n, 9999)
    if not cle or not OBJETS[o or ''] or not n or not place(cle, { [o] = n }) then return false end
    return bouger(cle, o, n)
end)
exports('objet_retirer', function(id, o, n)
    id = tonumber(id)
    local cle = M.comptes(id)
    n = entier(n, 9999)
    if not cle or not OBJETS[o or ''] or not n or not bouger(cle, o, -n) then return false end
    if not sac(cle)[o] then lacher(id, o) end
    return true
end)
exports('autos', function(id) local a = M.affaires(tonumber(id)) return a and a.autos or nil end)
-- `ou` = { x, y, z, cap } en degrés : la place où elle sort.
exports('auto_sortir', function(id, plaque, ou)
    id = tonumber(id)
    local a = auto_de(id, plaque)
    if not a or type(ou) ~= 'table' then return false end
    if dehors[plaque] or en_attente(plaque) then M.dire(id, 'Elle est déjà dehors.') return false end
    if a.etat == 'fourriere' then M.dire(id, 'Elle est à la fourrière : va dans un garage.') return false end
    if attend[id] and (attend[id].verif or GetGameTimer() < attend[id].jusqu) then M.dire(id, 'Un véhicule arrive déjà.') return false end
    sortir(id, a.m, plaque, nil, ou)
    return true
end)
exports('auto_ranger', function(id, plaque)
    id = tonumber(id)
    local a, d = auto_de(id, plaque), dehors[plaque]
    if a and attend[id] and attend[id].plaque == plaque and not attend[id].verif then annuler(id) M.dire(id, 'Rangée au garage.') return true end
    if not a or not d then return false end
    local ok, p = pcall(GetEntityCoords, d.net)
    local ici = M.ou(id)
    if not ok or not p or not ici or M.distance(p, ici) > 40 then M.dire(id, 'Amène-la jusqu’ici : elle est trop loin.') return false end
    rentrer(plaque)
    M.dire(id, 'Rangée au garage.')
    return true
end)
