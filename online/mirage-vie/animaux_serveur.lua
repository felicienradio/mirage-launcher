-- Animaux de compagnie. VI:MP ne partage pas un animal créé par un script : le serveur tient son état (race, ordre, cible)
-- et chaque jeu proche fabrique le sien à partir de là (animaux_client.lua).
local P = exports['mirage-online']
local COMPTE, GARDES, PROCHE = 'e:animaux', 5, 25
local fiches = {}   -- clé du personnage -> liste d'animaux { m, n, faim, sante }
local dehors = {}   -- joueur -> { cle, i, ordre, ... }
local agresse = {}  -- joueur -> { id, t } : le dernier joueur qui l'a frappé
local delais = {}   -- joueur -> { action -> heure }
local cherche = {}  -- joueur -> heure limite pour désigner un PNJ
local RACE = {}
for _, r in ipairs(RACES) do RACE[r[2]] = { nom = r[1], modele = r[2], prix = r[3], genre = r[4] } end
local CROC = { petit = 4, chien = 8, grand = 12 }
local CROQUETTES = 15

local function trop_tot(id, quoi, ms)
    local d, t = delais[id] or {}, GetGameTimer()
    delais[id] = d
    if d[quoi] and t < d[quoi] then return true end
    d[quoi] = t + ms
    return false
end
local function borne(n, defaut) n = tonumber(n) or defaut return math.max(0, math.min(100, n)) end
local function liste(cle)
    if fiches[cle] then return fiches[cle] end
    local ok, l = pcall(function() return json.decode(GetResourceKvpString('animaux:' .. cle) or '') end)
    local r = {}
    for _, a in ipairs(ok and type(l) == 'table' and l or {}) do
        if RACE[a.m] and type(a.n) == 'string' and #r < GARDES then r[#r + 1] = { m = a.m, n = a.n, faim = borne(a.faim, 80), sante = borne(a.sante, 100) } end
    end
    fiches[cle] = r
    return r
end
local function garder(cle)
    local l = fiches[cle]
    if l then SetResourceKvp('animaux:' .. cle, #l > 0 and json.encode(l) or '') end
end

-- Ce que les autres jeux reçoivent : jamais la clé du personnage.
local function vue(d)
    return { m = d.a.m, n = d.a.n, ordre = d.ordre, la = d.la, cible = d.cible, pnj = d.pnj }
end
local function dire_etat(id) TriggerClientEvent('vie:animal', -1, id, dehors[id] and vue(dehors[id]) or false) end
local function rentrer(id)
    local d = dehors[id]
    if not d then return end
    dehors[id], cherche[id] = nil, nil
    garder(d.cle)
    dire_etat(id)
end
local function ordonner(id, ordre, plus)
    local d = dehors[id]
    d.ordre, d.la, d.cible, d.pnj, d.fin, d.morsures = ordre, nil, nil, nil, nil, nil
    for k, v in pairs(plus or {}) do d[k] = v end
    dire_etat(id)
end
local function vehicule(id)
    local ped = GetPlayerPed(id)
    local v = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
    return v ~= 0 and v or nil
end
-- L'animal est-il à portée de son maître ? Il ne s'éloigne que quand on le fait attendre, ou qu'il attaque.
local function pres(id, m)
    local d, p = dehors[id], P:ou(id)
    if not d or not p then return false end
    if d.ordre == 'attendre' then return VIE.distance(p, d.la) <= (m or 5) end
    return d.ordre == 'suivre'
end
local function veterinaire(p)
    local mieux, d
    for _, v in ipairs(VETERINAIRES) do
        local e = VIE.plat(p, { x = v[1], y = v[2] })
        if not d or e < d then mieux, d = v, e end
    end
    return mieux, d
end
local function prix_soins(a) return math.max(50, math.ceil(100 - a.sante) * 5) end

local ORDRES = { suivre = 'Te suit', attendre = 'T’attend', voiture = 'Dans ton véhicule', attaque = 'Attaque !' }
local function page(id, quoi, note)
    local cle = P:cle(id)
    if not cle then return end
    local l, b, d = liste(cle), {}, dehors[id]
    local function plus(x) b[#b + 1] = x end
    if note then plus{ t = 'texte', texte = note } end
    quoi = tostring(quoi or '')
    local race, n = RACES[tonumber(quoi:match('^race:(%d+)$') or 0)], tonumber(quoi:match('^mien:(%d+)$') or 0)
    local titre, retour = 'Animaux', nil
    if quoi == 'adopter' then
        titre, retour = 'Adopter', 'ouvrir'
        for i, r in ipairs(RACES) do plus{ t = 'ligne', titre = r[1], fin = P:dollars(r[3]), action = 'page', valeur = 'race:' .. i } end
    elseif race then
        titre, retour = race[1], 'refuge'
        plus{ t = 'champ', cle = 'nom', texte = 'Son nom', max = 16 }
        plus{ t = 'bouton', texte = ('Adopter : %s'):format(P:dollars(race[3])), action = 'adopter', valeur = tonumber(quoi:match('%d+')), genre = 'vert' }
    elseif n and l[n] then
        local a = l[n]
        local sorti = d and d.a == a
        titre, retour = a.n, 'ouvrir'
        plus{ t = 'texte', texte = RACE[a.m].nom .. (sorti and ' · ' .. ORDRES[d.ordre] or ' · À la maison') }
        plus{ t = 'jauge', titre = 'Santé', valeur = math.floor(a.sante + 0.5) }
        plus{ t = 'jauge', titre = 'Repas', valeur = math.floor(a.faim + 0.5) }
        if sorti then
            plus{ t = 'bouton', texte = 'Viens ici', action = 'suivre', valeur = n, genre = 'vert' }
            plus{ t = 'bouton', texte = 'Attends', action = 'attendre', valeur = n }
            if RACE[a.m].genre ~= 'autre' then plus{ t = 'bouton', texte = 'Caresser', action = 'caresser', valeur = n } end
            plus{ t = 'bouton', texte = 'Monte en voiture', action = 'voiture', valeur = n }
            if CROC[RACE[a.m].genre] then plus{ t = 'bouton', texte = 'Défends-moi !', action = 'attaquer', valeur = n } end
            plus{ t = 'bouton', texte = 'Rentre à la maison', action = 'rentrer', valeur = n }
        else plus{ t = 'bouton', texte = 'Appeler', action = 'appeler', valeur = n, genre = 'vert' } end
        plus{ t = 'bouton', texte = ('Nourrir : %s'):format(P:dollars(CROQUETTES)), action = 'nourrir', valeur = n }
        if a.sante < 100 then plus{ t = 'bouton', texte = ('Soigner chez le vétérinaire : %s'):format(P:dollars(prix_soins(a))), action = 'soigner', valeur = n } end
        plus{ t = 'ligne', titre = 'Vétérinaire le plus proche', sous = 'Montrer le trajet', action = 'gps', valeur = n }
        plus{ t = 'champ', cle = 'nom', texte = 'Nouveau nom', max = 16 }
        plus{ t = 'bouton', texte = 'Changer son nom', action = 'nommer', valeur = n }
        plus{ t = 'bouton', texte = 'Le confier au refuge', action = 'donner', valeur = n }
    else
        for i, a in ipairs(l) do plus{ t = 'ligne', titre = a.n, sous = RACE[a.m].nom, fin = d and d.a == a and 'Dehors' or nil, action = 'page', valeur = 'mien:' .. i } end
        if #l == 0 then plus{ t = 'vide', texte = 'Tu n’as pas encore d’animal.' } end
        if #l < GARDES then plus{ t = 'bouton', texte = 'Adopter', action = 'refuge', genre = 'vert' } end
        plus{ t = 'texte', texte = ('%d sur %d. Un seul dehors à la fois.'):format(#l, GARDES) }
    end
    P:montrer(id, 'animaux', { titre = titre, retour = retour, vider = { 'nom' }, blocs = b })
end

-- Lettres (accents compris), chiffres, espace, tiret, apostrophe ; 1 à 16 signes.
local function nom_propre(s)
    if type(s) ~= 'string' then return end
    s = s:gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ')
    local n = utf8.len(s)
    if not n or n < 1 or n > 16 or not s:gsub('’', ''):match('^[%w%s\'%-\128-\255]+$') then return end
    return s
end

local ACTES = {}
function ACTES.ouvrir(id) page(id) end
function ACTES.refuge(id) page(id, 'adopter') end
function ACTES.page(id, _, _, _, valeur) page(id, valeur) end
function ACTES.adopter(id, cle, l, _, valeur, champs)
    local r = type(valeur) == 'number' and RACES[valeur]
    if not r then return end
    local ici = 'race:' .. math.floor(valeur)
    if #l >= GARDES then return page(id, nil, ('Tu as déjà %d animaux.'):format(GARDES)) end
    local nom = nom_propre(champs.nom)
    if not nom then return page(id, ici, 'Donne-lui un nom de 1 à 16 lettres.') end
    if P:argent(id) < r[3] or not P:payer(id, COMPTE, r[3], 'Adoption : ' .. r[1]) then return page(id, ici, 'Tu n’as pas assez d’argent.') end
    l[#l + 1] = { m = r[2], n = nom, faim = 80, sante = 100 }
    garder(cle)
    page(id, 'mien:' .. #l, ('Bienvenue, %s !'):format(nom))
end
function ACTES.nommer(id, cle, _, a, valeur, champs)
    local nom = nom_propre(champs.nom)
    if not nom then return page(id, 'mien:' .. valeur, 'Un nom a 1 à 16 lettres.') end
    a.n = nom
    garder(cle)
    if dehors[id] and dehors[id].a == a then dire_etat(id) end
    page(id, 'mien:' .. valeur)
end
function ACTES.appeler(id, cle, _, a, valeur)
    if dehors[id] and dehors[id].a == a then return ACTES.suivre(id, cle, nil, a, valeur) end
    if P:empeche(id) or trop_tot(id, 'appeler', 3000) then return page(id, 'mien:' .. valeur, 'Pas maintenant.') end
    if a.sante < 15 then return page(id, 'mien:' .. valeur, 'Il est trop faible : emmène-le se faire soigner.') end
    rentrer(id)
    dehors[id] = { cle = cle, a = a, ordre = vehicule(id) and 'voiture' or 'suivre' }
    dire_etat(id)
    page(id, 'mien:' .. valeur)
end
function ACTES.suivre(id, _, _, a, valeur)
    if not dehors[id] or dehors[id].a ~= a then return end
    ordonner(id, vehicule(id) and 'voiture' or 'suivre')
    page(id, 'mien:' .. valeur)
end
function ACTES.attendre(id, _, _, a, valeur)
    local p = P:ou(id)
    if not dehors[id] or dehors[id].a ~= a or not p then return end
    if vehicule(id) then return page(id, 'mien:' .. valeur, 'Descends d’abord.') end
    ordonner(id, 'attendre', { la = p })
    page(id, 'mien:' .. valeur)
end
function ACTES.voiture(id, _, _, a, valeur)
    if not dehors[id] or dehors[id].a ~= a then return end
    if not vehicule(id) then return page(id, 'mien:' .. valeur, 'Monte d’abord dans un véhicule.') end
    if dehors[id].ordre == 'attendre' and not pres(id, 15) then return page(id, 'mien:' .. valeur, 'Il est trop loin.') end
    ordonner(id, 'voiture')
    page(id, 'mien:' .. valeur)
end
function ACTES.rentrer(id, _, _, a, valeur)
    if dehors[id] and dehors[id].a == a then rentrer(id) end
    page(id, 'mien:' .. valeur)
end
function ACTES.caresser(id, _, _, a, valeur)
    if not dehors[id] or dehors[id].a ~= a or RACE[a.m].genre == 'autre' then return end
    if P:empeche(id) or vehicule(id) or not pres(id) then return page(id, 'mien:' .. valeur, 'Il n’est pas à côté de toi.') end
    if trop_tot(id, 'caresser', 8000) then return end
    TriggerClientEvent('vie:animal:caresse', -1, id, math.random(1, 3))
end
function ACTES.nourrir(id, cle, _, a, valeur)
    if a.faim >= 95 then return page(id, 'mien:' .. valeur, 'Il n’a plus faim.') end
    if P:argent(id) < CROQUETTES or not P:payer(id, COMPTE, CROQUETTES, 'Croquettes') then return page(id, 'mien:' .. valeur, 'Tu n’as pas assez d’argent.') end
    a.faim = math.min(100, a.faim + 40)
    garder(cle)
    page(id, 'mien:' .. valeur, 'Miam !')
end
function ACTES.soigner(id, cle, _, a, valeur)
    local p = P:ou(id)
    if not p or a.sante >= 100 then return page(id, 'mien:' .. valeur) end
    local _, d = veterinaire(p)
    if d > 60 then return page(id, 'mien:' .. valeur, 'Il faut être chez un vétérinaire.') end
    local prix = prix_soins(a)
    if P:argent(id) < prix or not P:payer(id, COMPTE, prix, 'Vétérinaire') then return page(id, 'mien:' .. valeur, 'Tu n’as pas assez d’argent.') end
    a.sante = 100
    garder(cle)
    page(id, 'mien:' .. valeur, 'Il est en pleine forme.')
end
function ACTES.gps(id, _, _, _, valeur)
    local p = P:ou(id)
    if not p then return end
    local v = veterinaire(p)
    TriggerClientEvent('vie:gps', id, { x = v[1] + 0.0, y = v[2] + 0.0, z = 3.0, nom = v[3] })
    page(id, 'mien:' .. valeur, 'Le trajet est sur ta carte.')
end
function ACTES.donner(id, cle, l, a)
    P:demander(id, { titre = ('Confier %s au refuge ?'):format(a.n), texte = 'Il ne reviendra pas, et rien n’est remboursé.', oui = 'Oui', non = 'Non' }, function(oui)
        if not oui or P:cle(id) ~= cle then return end
        for i, x in ipairs(l) do
            if x == a then
                if dehors[id] and dehors[id].a == a then rentrer(id) end
                table.remove(l, i)
                garder(cle)
                return page(id)
            end
        end
    end)
end

-- ---------------------------------------------------------------- défendre son maître
-- Un joueur : seulement celui que le serveur a vu frapper le maître il y a moins de 20 s. Un PNJ : le jeu du maître
-- désigne celui qui se bat contre lui (les PNJ ne vivent que dans un jeu, le serveur ne les voit pas).
AddEventHandler('weaponDamageEvent', function(de, info)
    de = tonumber(de)
    if not de or type(info) ~= 'table' then return end
    local touches = type(info.hitGlobalIds) == 'table' and info.hitGlobalIds or { info.hitGlobalId }
    for _, v in ipairs(touches) do
        v = tonumber(v)
        if v and v ~= de and DoesPlayerExist(v) then agresse[v] = { id = de, t = GetGameTimer() } end
    end
end)
local function agresseur(id)
    local g, p = agresse[id], P:ou(id)
    if not g or not p or GetGameTimer() - g.t > 20000 or not DoesPlayerExist(g.id) or P:empeche(g.id) then return end
    local la = P:ou(g.id)
    if la and VIE.distance(p, la) <= PROCHE then return g.id end
end
function ACTES.attaquer(id, _, _, a, valeur)
    local d = dehors[id]
    if not d or d.a ~= a or not CROC[RACE[a.m].genre] then return end
    if P:empeche(id) or vehicule(id) or d.ordre == 'attaque' or d.ordre == 'attendre' and not pres(id, 15) then return page(id, 'mien:' .. valeur, 'Pas maintenant.') end
    if a.sante < 25 or a.faim < 5 then return page(id, 'mien:' .. valeur, 'Il est trop faible pour se battre.') end
    if trop_tot(id, 'attaquer', 20000) then return page(id, 'mien:' .. valeur, 'Laisse-le souffler.') end
    local g = agresseur(id)
    if g then
        a.sante = math.max(10, a.sante - 8)
        ordonner(id, 'attaque', { cible = g, fin = GetGameTimer() + 12000, morsures = 0 })
        return page(id, 'mien:' .. valeur)
    end
    cherche[id] = GetGameTimer() + 4000
    TriggerClientEvent('vie:animal:cherche', id)
end
RegisterNetEvent('vie:animal:pnj', function(trouve)
    local id = tonumber(source)
    local d = dehors[id]
    if not cherche[id] or GetGameTimer() > cherche[id] or not d or P:cle(id) ~= d.cle then return end
    cherche[id] = nil
    if trouve ~= true then
        delais[id].attaquer = nil
        return P:dire(id, 'Personne ne t’attaque.')
    end
    d.a.sante = math.max(10, d.a.sante - 8)
    ordonner(id, 'attaque', { pnj = true, fin = GetGameTimer() + 12000 })
end)

-- ---------------------------------------------------------------- le temps qui passe
local function tour(n)
    local t = GetGameTimer()
    for id, d in pairs(dehors) do
        if not DoesPlayerExist(id) or P:cle(id) ~= d.cle then rentrer(id)
        else
            local v = vehicule(id)
            if d.ordre == 'attaque' then
                if d.cible and n % 2 == 0 and d.morsures < 5 then
                    local p, la = P:ou(id), DoesPlayerExist(d.cible) and not P:empeche(d.cible) and P:ou(d.cible)
                    if p and la and VIE.distance(p, la) <= PROCHE and not vehicule(d.cible) then
                        d.morsures = d.morsures + 1
                        TriggerClientEvent('vie:morsure', d.cible, CROC[RACE[d.a.m].genre])
                    else d.fin = 0 end
                end
                if t >= d.fin or v then ordonner(id, v and 'voiture' or 'suivre') end
            elseif d.ordre == 'suivre' and v then ordonner(id, 'voiture')
            elseif d.ordre == 'voiture' and not v then ordonner(id, 'suivre') end
            if n % 60 == 0 then
                d.a.faim = math.max(0, d.a.faim - 1)
                if d.a.faim == 0 then d.a.sante = math.max(10, d.a.sante - 1) end
                if d.a.faim == 20 then P:prevenir(id, 'animaux', d.a.n, 'Il a faim.') end
                if n % 300 == 0 then garder(d.cle) end
            end
        end
    end
end
CreateThread(function()
    local n = 0
    while true do
        Wait(1000)
        n = n + 1
        local ok, e = pcall(tour, n)
        if not ok then print('animaux : ' .. tostring(e)) end
    end
end)

RegisterNetEvent('vie:animaux:demande', function()
    local id = tonumber(source)
    if trop_tot(id, 'liste', 5000) then return end
    for j, d in pairs(dehors) do TriggerClientEvent('vie:animal', id, j, vue(d)) end
end)

local function appli() P:appli{ cle = 'animaux', nom = 'Animaux', couleurs = '#7be0a3,#23875f', icone = 'M12 11c3 0 6 4 6 7 0 2-1.5 3-3 3-1 0-2-.5-3-.5s-2 .5-3 .5c-1.5 0-3-1-3-3 0-3 3-7 6-7zM8 3a2 3 0 1 1 0 6 2 3 0 0 1 0-6zM16 3a2 3 0 1 1 0 6 2 3 0 0 1 0-6zM3.5 9a2 2.5 0 1 1 0 5 2 2.5 0 0 1 0-5zM20.5 9a2 2.5 0 1 1 0 5 2 2.5 0 0 1 0-5z' } end
appli()
AddEventHandler('onResourceStart', function(r) if r == 'mirage-online' then SetTimeout(500, appli) end end)
AddEventHandler('onResourceStop', function(r) if r == GetCurrentResourceName() then for _, d in pairs(dehors) do garder(d.cle) end end end)
local SANS_FICHE = { ouvrir = true, refuge = true, page = true, adopter = true }
AddEventHandler('mirage:app:action', function(id, app, action, valeur, champs)
    if app ~= 'animaux' or not ACTES[action] then return end
    local cle = P:cle(id)
    if not cle then return end
    if dehors[id] and dehors[id].cle ~= cle then rentrer(id) end
    local l = liste(cle)
    local a = type(valeur) == 'number' and l[valeur] or nil
    if not SANS_FICHE[action] and not a then return page(id) end
    ACTES[action](id, cle, l, a, valeur, type(champs) == 'table' and champs or {})
end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    if not id then return end
    rentrer(id)
    agresse[id], delais[id], cherche[id] = nil, nil, nil
end)
