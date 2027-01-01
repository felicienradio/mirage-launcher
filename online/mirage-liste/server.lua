-- La liste à cocher : des lieux, des armes et des voitures à trouver. Chaque personnage a la sienne.
-- Un lieu se coche seul quand le serveur voit le joueur tout près. On peut aussi cocher à la main : ce n'est qu'un carnet,
-- il ne rapporte rien ; la différence reste écrite (« vu sur place » ou « coché »).
local P = exports['mirage-online']
local APPLI = 'liste'
local PRES, SAUT, PAGE = 30, 250, 10 -- mètres ; plus vite que ça entre deux regards, c'est une téléportation ; lignes par page
local CASE = 100
local GENRES, ORDRE, TOUT, grille = {}, {}, {}, {}
for _, g in ipairs({
    { 'arme', 'Armureries' }, { 'banque', 'Banques' }, { 'garage', 'Garages' }, { 'police', 'Commissariats' }, { 'caserne', 'Casernes' },
    { 'hopital', 'Hôpitaux' }, { 'plage', 'Plages, parcs, nature' }, { 'curiosite', 'Curiosités' }, { 'port', 'Ports et marinas' }, { 'gare', 'Gares et aéroports' },
    { 'sport', 'Sport' }, { 'bar', 'Bars et clubs' }, { 'hotel', 'Hôtels' }, { 'habits', 'Vêtements' }, { 'coiffeur', 'Coiffeurs, tatoueurs' },
    { 'superette', 'Supérettes' }, { 'essence', 'Stations-service' }, { 'preteur', 'Prêteurs sur gages' }, { 'arsenal', 'Armes à trouver' }, { 'auto', 'Voitures à conduire' },
}) do GENRES[g[1]] = { nom = g[2], liste = {} } ORDRE[#ORDRE + 1] = g[1] end

local ACCENTS = { ['à'] = 'a', ['â'] = 'a', ['á'] = 'a', ['ä'] = 'a', ['ç'] = 'c', ['é'] = 'e', ['è'] = 'e', ['ê'] = 'e', ['ë'] = 'e', ['î'] = 'i', ['ï'] = 'i', ['í'] = 'i', ['ñ'] = 'n', ['ô'] = 'o', ['ó'] = 'o', ['ö'] = 'o', ['ù'] = 'u', ['û'] = 'u', ['ü'] = 'u', ['ú'] = 'u',
    ['À'] = 'a', ['Â'] = 'a', ['Ç'] = 'c', ['É'] = 'e', ['È'] = 'e', ['Ê'] = 'e', ['Î'] = 'i', ['Ô'] = 'o', ['œ'] = 'oe' }
local function plat(t)
    t = t:gsub('[\195\197][\128-\191]', ACCENTS):lower()
    return (t:gsub('’', ' '):gsub('[^%w]+', ' '))
end
local function ajouter(genre, o)
    local g = GENRES[genre]
    if not g or TOUT[o.id] then return end
    o.genre, o.cherche = genre, ' ' .. plat(o.nom .. ' ' .. (o.sous or '') .. ' ' .. g.nom)
    TOUT[o.id] = o
    g.liste[#g.liste + 1] = o
    if o.x then
        local k = o.x // CASE .. ':' .. o.y // CASE
        grille[k] = grille[k] or {}
        table.insert(grille[k], o)
    end
end
for ligne in LIEUX:gmatch('[^\r\n]+') do
    local genre, n, x, y, nom, sous = ligne:match('^(%l+)|(%d+)|(%-?%d+)|(%-?%d+)|([^|]+)|([^|]*)$')
    if genre then ajouter(genre, { id = n, x = tonumber(x), y = tonumber(y), nom = nom, sous = sous }) end
end
local par_arme, par_auto = {}, {}
for _, a in ipairs(ARSENAL) do
    local o = { id = 'a_' .. a[1], nom = a[2], sous = a[3] }
    ajouter('arsenal', o)
    for i = 4, #a do
        local ok, h = pcall(GetHashKey, 'weaponspec_' .. a[i])
        if ok and tonumber(h) then par_arme[math.floor(h) & 0xFFFFFFFF] = o end
    end
end
for _, a in ipairs(VOITURES) do
    local o = { id = 'v_' .. a[1], nom = a[2], sous = 'Au volant' }
    ajouter('auto', o)
    par_auto[a[3]:upper()] = o
end
LIEUX = nil

-- ---------------------------------------------------------------- ce que chacun a coché
-- Une seule ligne de texte par personnage : « 12! 408 a_batte » ; « ! » veut dire vu par le serveur.
local faits, vues, places, dernier = {}, {}, {}, {}
local function carnet(cle)
    if not faits[cle] then
        local f = {}
        for n, v in (GetResourceKvpString('liste:' .. cle) or ''):gmatch('([%w_]+)(!?)') do if TOUT[n] then f[n] = v == '!' and 'vu' or 'main' end end
        faits[cle] = f
    end
    return faits[cle]
end
local function garder(cle)
    local t = {}
    for n, v in pairs(carnet(cle)) do t[#t + 1] = n .. (v == 'vu' and '!' or '') end
    table.sort(t)
    SetResourceKvp('liste:' .. cle, table.concat(t, ' '))
end
local function compte(cle, genre)
    local f, n = carnet(cle), 0
    for _, o in ipairs(GENRES[genre].liste) do if f[o.id] then n = n + 1 end end
    return n, #GENRES[genre].liste
end

-- ---------------------------------------------------------------- les pages
local function loin(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
local function metres(d) return d >= 1000 and (('%.1f km'):format(d / 1000):gsub('%.', ',')) or ('%.0f m'):format(d) end
local function trier(liste, ici, f)
    local t = {}
    for i, o in ipairs(liste) do t[i] = { o = o, d = o.x and ici and loin(o, ici) or 1e9, f = f[o.id] and 1 or 0 } end
    table.sort(t, function(a, b)
        if a.f ~= b.f then return a.f < b.f end
        if a.d ~= b.d then return a.d < b.d end
        return a.o.nom < b.o.nom
    end)
    return t
end
local function ligne(x)
    local o = x.o
    return { t = 'ligne', titre = (x.f == 1 and '✓ ' or '') .. o.nom, sous = o.sous ~= '' and o.sous or GENRES[o.genre].nom, fin = o.x and x.d < 1e9 and metres(x.d) or nil, action = 'aller', valeur = o.id }
end
local PAGES = {}
local function montrer(id, titre, retour, b) P:montrer(id, APPLI, { titre = titre, retour = retour, blocs = b }) end
function PAGES.accueil(id, cle)
    local b, n, total = {}, 0, 0
    local function add(x) b[#b + 1] = x end
    local lignes = {}
    for _, g in ipairs(ORDRE) do
        local a, t = compte(cle, g)
        n, total = n + a, total + t
        lignes[#lignes + 1] = { t = 'ligne', titre = GENRES[g].nom, sous = a == t and 'Tout est trouvé !' or ('Encore %d'):format(t - a), fin = a .. '/' .. t, action = 'genre', valeur = g .. ':1' }
    end
    add { t = 'jauge', titre = ('%d trouvés sur %d'):format(n, total), valeur = math.floor(100 * n / total) }
    add { t = 'bouton', texte = 'Les 10 plus proches', action = 'proches', genre = 'vert' }
    add { t = 'champ', cle = 'mots', texte = 'Chercher un nom, un quartier…', max = 40 }
    add { t = 'bouton', texte = 'Chercher', action = 'chercher' }
    add { t = 'titre', texte = 'Catégories' }
    for _, l in ipairs(lignes) do add(l) end
    add { t = 'texte', texte = 'Lieux : GTA VI Landmarks Data (CC BY 4.0) — https://map.gtadb.org' }
    montrer(id, 'Liste', nil, b)
end
function PAGES.genre(id, cle, v)
    local g, p = tostring(v):match('^(%l+):(%d+)$')
    if not GENRES[g or ''] then return PAGES.accueil(id, cle) end
    local t, a, total = trier(GENRES[g].liste, P:ou(id), carnet(cle)), compte(cle, g)
    local pages = math.max(1, math.ceil(#t / PAGE))
    p = math.max(1, math.min(pages, tonumber(p) or 1))
    local b = { { t = 'jauge', titre = ('%d sur %d'):format(a, total), valeur = math.floor(100 * a / math.max(1, total)) } }
    for i = (p - 1) * PAGE + 1, math.min(#t, p * PAGE) do b[#b + 1] = ligne(t[i]) end
    if p < pages then b[#b + 1] = { t = 'bouton', texte = ('Suite (%d sur %d)'):format(p, pages), action = 'genre', valeur = g .. ':' .. p + 1 } end
    if p > 1 then b[#b + 1] = { t = 'bouton', texte = 'Avant', action = 'genre', valeur = g .. ':' .. p - 1 } end
    vues[id] = { 'genre', g .. ':' .. p }
    montrer(id, GENRES[g].nom, 'ouvrir', b)
end
function PAGES.proches(id, cle)
    local ici, b, l = P:ou(id), {}, {}
    if ici then
        local f = carnet(cle)
        for _, o in pairs(TOUT) do if o.x and not f[o.id] then l[#l + 1] = o end end
        local t = trier(l, ici, f)
        for i = 1, math.min(10, #t) do b[i] = ligne(t[i]) end
    end
    if #b == 0 then b[1] = { t = 'vide', texte = ici and 'Tu as tout trouvé !' or 'Position inconnue pour l’instant.' } end
    vues[id] = { 'proches' }
    montrer(id, 'Les plus proches', 'ouvrir', b)
end
function PAGES.chercher(id, cle, mots)
    mots = plat(tostring(mots or ''):sub(1, 60))
    local cherche, l, b = {}, {}, {}
    for m in mots:gmatch('%w+') do if #cherche < 6 then cherche[#cherche + 1] = m end end
    if #cherche > 0 then
        for _, o in pairs(TOUT) do
            local ok = true
            for _, m in ipairs(cherche) do if not o.cherche:find(' ' .. m, 1, true) then ok = false break end end
            if ok then l[#l + 1] = o end
        end
    end
    local t = trier(l, P:ou(id), carnet(cle))
    for i = 1, math.min(15, #t) do b[i] = ligne(t[i]) end
    if #t > 15 then b[#b + 1] = { t = 'texte', texte = ('Et %d autres : précise ta recherche.'):format(#t - 15) } end
    if #b == 0 then b[1] = { t = 'vide', texte = #cherche == 0 and 'Écris au moins un mot.' or 'Rien trouvé.' } end
    vues[id] = { 'chercher', mots }
    montrer(id, 'Recherche', 'ouvrir', b)
end
function PAGES.fiche(id, cle, o)
    local f, ici, b = carnet(cle)[o.id], P:ou(id), {}
    b[1] = { t = 'ligne', titre = o.nom, sous = o.sous ~= '' and o.sous or nil, fin = o.x and ici and metres(loin(o, ici)) or nil }
    b[2] = { t = 'texte', texte = GENRES[o.genre].nom .. ' · ' .. (f == 'vu' and (o.x and 'vu sur place' or 'vu en jeu') or f and 'coché à la main' or 'à trouver') }
    if o.x then b[#b + 1] = { t = 'bouton', texte = 'Y aller (GPS)', action = 'gps', valeur = o.id } end
    b[#b + 1] = { t = 'bouton', texte = f and 'Décocher' or 'C’est fait', action = f and 'decocher' or 'cocher', valeur = o.id, genre = not f and 'vert' or nil }
    if o.x and not f then b[#b + 1] = { t = 'texte', texte = 'La coche se met seule quand tu passes devant.' } end
    montrer(id, GENRES[o.genre].nom, 'retour', b)
end

-- ---------------------------------------------------------------- les actions
local function gps(id, o) TriggerClientEvent('liste:gps', id, o.x + 0.0, o.y + 0.0, o.nom) end
AddEventHandler('mirage:app:action', function(id, quoi, action, valeur, champs)
    id = tonumber(id)
    local cle = quoi == APPLI and id and P:cle(id)
    if not cle then return end
    local o = type(valeur) == 'string' and TOUT[valeur] or nil
    if action == 'ouvrir' then vues[id] = nil return PAGES.accueil(id, cle)
    elseif action == 'genre' then return PAGES.genre(id, cle, valeur)
    elseif action == 'proches' then return PAGES.proches(id, cle)
    elseif action == 'chercher' then return PAGES.chercher(id, cle, type(champs) == 'table' and champs.mots)
    elseif action == 'retour' then
        local v = vues[id]
        if not v then return PAGES.accueil(id, cle) end
        return PAGES[v[1]](id, cle, v[2])
    end
    if not o then return end
    if action == 'aller' then -- une seule touche dans la liste : le trajet part, et la fiche s'ouvre
        if o.x and not carnet(cle)[o.id] then gps(id, o) end
    elseif action == 'gps' then if o.x then gps(id, o) end
    elseif action == 'cocher' then if not carnet(cle)[o.id] then carnet(cle)[o.id] = 'main' garder(cle) end
    elseif action == 'decocher' then if carnet(cle)[o.id] then carnet(cle)[o.id] = nil garder(cle) end
    else return end
    PAGES.fiche(id, cle, o)
end)

-- ---------------------------------------------------------------- la coche automatique, vue du serveur
local function trouver(id, cle, o)
    if carnet(cle)[o.id] then return end
    carnet(cle)[o.id] = 'vu'
    garder(cle)
    local n, total = compte(cle, o.genre)
    P:prevenir(id, APPLI, '✓ ' .. o.nom, ('%s : %d sur %d'):format(GENRES[o.genre].nom, n, total))
    if n == total then P:dire(id, ('Catégorie terminée : %s. Bravo !'):format(GENRES[o.genre].nom)) end
end
local function regarder(id)
    local cle, p = P:cle(id), P:ou(id)
    if not cle or not p then places[id] = nil return end
    local avant = places[id]
    places[id] = { x = p.x, y = p.y, cle = cle }
    -- Deux regards de suite, sans saut : une téléportation ou une arrivée en ville ne coche rien tout de suite.
    if not avant or avant.cle ~= cle or loin(avant, p) > SAUT then return end
    local cx, cy = math.floor(p.x) // CASE, math.floor(p.y) // CASE
    for i = cx - 1, cx + 1 do
        for j = cy - 1, cy + 1 do
            for _, o in ipairs(grille[i .. ':' .. j] or {}) do if loin(o, p) <= PRES then trouver(id, cle, o) end end
        end
    end
    local ok, ped = pcall(GetPlayerPed, id)
    if not ok or not ped or ped == 0 then return end
    local ok2, w = pcall(GetSelectedPedWeapon, ped)
    local a = ok2 and tonumber(w) and par_arme[math.floor(w) & 0xFFFFFFFF]
    if a then trouver(id, cle, a) end
    local ok3, v = pcall(GetVehiclePedIsIn, ped)
    if ok3 and v and v ~= 0 then
        local ok4, m = pcall(GetEntityModel, v)
        local auto = ok4 and math.type(m) == 'integer' and par_auto[('0x%016X'):format(m):upper()]
        if auto then trouver(id, cle, auto) end
    end
end
CreateThread(function()
    while true do
        Wait(1500)
        for n, i in ipairs(GetPlayers()) do
            if n % 5 == 0 then Wait(0) end
            regarder(tonumber(i))
        end
    end
end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    local p = places[id]
    vues[id], places[id] = nil, nil
    if p then faits[p.cle] = nil end -- tout est déjà gardé : on libère la mémoire
end)
AddEventHandler('mirage:perso', function(id) id = tonumber(id) vues[id], places[id] = nil, nil end)
AddEventHandler('mirage-perso:efface', function(id, n)
    local l = GetPlayerIdentifierByType(tonumber(id), 'license')
    n = tonumber(n)
    if not l or not n then return end
    local cle = n > 1 and l .. '#' .. n or l
    faits[cle] = nil
    SetResourceKvp('liste:' .. cle, '')
end)
local function inscrire() P:appli { cle = APPLI, nom = 'Liste', couleurs = '#6be0b0,#1f8f74', icone = 'M3 4h4v4H3zM9 5h12v2H9zM3 10h4v4H3zM9 11h12v2H9zM3 16h4v4H3zM9 17h12v2H9z' } end
AddEventHandler('onResourceStart', function(r) if r == 'mirage-online' then inscrire() end end)
inscrire()
