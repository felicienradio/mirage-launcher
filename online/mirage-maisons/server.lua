-- Les maisons : qui possède quoi, les prélèvements, les clés, le coffre, le garage. Le serveur décide tout.
-- L'argent passe par le grand livre de mirage-online : « e:immobilier » (l'agence) et « e:coffre_<maison> ».
local P = exports['mirage-online']
local APPLI, AGENCE = 'maisons', 'e:immobilier'
local JOUR = 86400
local MAX = 3                                   -- maisons par personnage
local ACOMPTE, FRAIS, FOIS = 0.20, 0.10, 10     -- en plusieurs fois : 20 % tout de suite, 10 % de frais, 10 prélèvements
local TAXE, REVENTE, SAISIE = 0.10, 0.70, 0.50  -- pour la ville ; rendu à la revente ; rendu si l'agence reprend la maison
local AVERTIR = 3                               -- au troisième impayé, l'agence reprend
local VISITE, SOMMEIL, CLES = 180, 300, 5       -- secondes, secondes, clés par maison
local COFFRE_ARGENT = 5000000
local GENRES = {
    -- rayon : jusqu'où on est « dedans », en mètres ; coffre : en grammes
    motel = { nom = 'Motel', rayon = 8, coffre = 40000 }, hotel = { nom = 'Hôtel', rayon = 10, coffre = 50000 },
    apartment = { nom = 'Appartement', rayon = 12, coffre = 60000 }, cabin = { nom = 'Chalet', rayon = 13, coffre = 80000 },
    cottage = { nom = 'Petite maison', rayon = 13, coffre = 80000 }, house = { nom = 'Maison', rayon = 16, coffre = 120000 },
    mansion = { nom = 'Villa', rayon = 32, coffre = 300000 },
}
local AUTOUR = 25                               -- « sur place » : le rayon, plus ceci
local par_id, etats, sel, visites, sortie, dernier, connus, nuits = {}, {}, {}, {}, {}, {}, {}, {}
for _, m in ipairs(MAISONS) do par_id[m.id] = m end

-- ---------------------------------------------------------------- ce qui se garde
local function lire(cle)
    local ok, v = pcall(json.decode, GetResourceKvpString(cle) or 'null')
    return ok and type(v) == 'table' and v or nil
end
-- p : le personnage propriétaire ; paye, reste, part, du, avert : l'achat ; cles : { { c, n } } ; ouvert ; coffre
local function etat(m)
    if not etats[m.id] then
        local e = lire('maison:' .. m.id) or {}
        e.cles, e.coffre = type(e.cles) == 'table' and e.cles or {}, type(e.coffre) == 'table' and e.coffre or {}
        etats[m.id] = e
    end
    return etats[m.id]
end
local function garder(m) SetResourceKvp('maison:' .. m.id, etat(m).p and json.encode(etat(m)) or '') end
local function coffre_de(m) return 'e:coffre_' .. m.id end

-- ---------------------------------------------------------------- petits outils
local function dire(id, t) P:dire(id, t) end
local function trop_vite(id, quoi, delai)
    local k, t = id .. ':' .. quoi, GetGameTimer()
    if dernier[k] and t - dernier[k] < delai then return true end
    dernier[k] = t
    return false
end
local function entier(x, haut)
    local n = tonumber(x)
    return n and n == math.floor(n) and n >= 1 and n <= haut and math.floor(n) or nil
end
local function loin(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
local function distance(id, m) local p = P:ou(id) return p and loin(p, m) or 1e9, p end
-- Le jeu dit dans quelle maison il est vraiment (son numéro d’intérieur) ; la distance reste vérifiée ici. Sans nouvelle de lui, la distance seule.
local rapport, a_redire, PAGES = {}, {}, {}
RegisterNetEvent('maisons:dedans', function(x)
    local id = tonumber(source)
    rapport[id] = type(x) == 'string' and x or false
    -- Il vient d'entrer ou de sortir par l'appli : sa page change de boutons.
    local r = a_redire[id]
    a_redire[id] = nil
    if r and GetGameTimer() < r.jusqu then PAGES.maison(id, r.m) end
end)
AddEventHandler('playerDropped', function() rapport[tonumber(source)], a_redire[tonumber(source)] = nil, nil end)
local function dedans(id, m)
    local d, p = distance(id, m)
    if rapport[id] ~= nil and rapport[id] ~= m.id then return false end
    return d <= GENRES[m.genre].rayon + (rapport[id] and 8 or 0) and math.abs(p.z - m.z) < (m.genre == 'mansion' and 12 or 7)
end
-- Par où ressortir : là où il est entré, sinon devant la maison (il s'est reconnecté chez lui).
local function issue(id, m)
    local s = sortie[id]
    if s and s.m == m then return s end
    return m.dedans and not m.dedans.n and m or nil
end
local function sur_place(id, m) return distance(id, m) <= GENRES[m.genre].rayon + AUTOUR end
local function droit(id, m)
    local cle, e = P:cle(id), etat(m)
    if not cle or not e.p then return nil end
    if e.p == cle then return 'proprio' end
    for _, c in ipairs(e.cles) do if c.c == cle then return 'cle' end end
end
local function possede(cle)
    local l = {}
    for _, m in ipairs(MAISONS) do if etat(m).p == cle then l[#l + 1] = m end end
    return l
end
local function en_visite(id, m) return visites[id] ~= nil and visites[id].m == m end
local function bloque(id) return P:empeche(id) or (P:etoiles(id) or 0) > 0 end
-- Un export du pont qui n'existe peut-être pas encore : rend nil dans ce cas, et le bouton reste caché.
local function pont(nom, ...)
    local a = table.pack(...)
    local ok, r = pcall(function() return P[nom](P, table.unpack(a, 1, a.n)) end)
    if ok then return r end
end

-- Ce que chaque joueur doit savoir : à vendre, à moi, j'ai la clé, prise ; et si la porte s'ouvre pour lui.
local function envoyer(id)
    local l = {}
    for _, m in ipairs(MAISONS) do
        local e, d = etat(m), droit(id, m)
        l[m.id] = { s = not e.p and 'vente' or d or 'pris', o = d ~= nil or (e.p ~= nil and e.ouvert == true) or en_visite(id, m), v = e.ouvert ~= true }
    end
    TriggerClientEvent('maisons:etat', id, l)
end
local function envoyer_tous() for _, i in ipairs(GetPlayers()) do envoyer(tonumber(i)) end end
local function dehors(id, m, texte)
    local s = sortie[id]
    if s and s.m == m then
        if dedans(id, m) then TriggerClientEvent('maisons:aller', id, s.x, s.y, s.z) end
        sortie[id] = nil
    end
    if texte then dire(id, texte) end
end
local function fin_visites(m, sauf)
    for id, v in pairs(visites) do
        if v.m == m then
            visites[id] = nil
            if id ~= sauf then dehors(id, m, 'Visite terminée : la maison vient d’être vendue.') end
        end
    end
end

-- ---------------------------------------------------------------- quand une maison change de mains
-- Le contenu du coffre n'est jamais perdu : il attend le personnage dans sa « consigne ».
local function consigne(cle) return lire('consigne:' .. cle) or {} end
local function vers_consigne(m, cle)
    local e, c = etat(m), consigne(cle)
    for o, a in pairs(e.coffre) do c[o] = { n = (c[o] and c[o].n or 0) + a.n, nom = a.nom, poids = a.poids } end
    e.coffre = {}
    SetResourceKvp('consigne:' .. cle, next(c) and json.encode(c) or '')
    local n = P:caisse(coffre_de(m)) or 0
    if n > 0 then P:virer(coffre_de(m), 'e:consigne_' .. cle, n, 'Coffre vidé') end
end
local function liberer(m)
    local e = etat(m)
    if e.p and GetResourceKvpString('chez:' .. e.p) == m.id then SetResourceKvp('chez:' .. e.p, '') end
    for _, c in ipairs(e.cles) do if GetResourceKvpString('chez:' .. c.c) == m.id then SetResourceKvp('chez:' .. c.c, '') end end
    etats[m.id] = { cles = {}, coffre = {} }
    garder(m)
end
-- L'agence ne rend que ce qu'elle a : le pont compléterait une caisse trop vide.
local function rendre(id, m, part, motif)
    local n = math.min(math.floor((etat(m).paye or 0) * part), P:caisse(AGENCE) or 0)
    if n <= 0 then return 0 end
    return P:gagner(id, AGENCE, n, motif) and n or nil
end
local function saisir(id, m)
    local cle = etat(m).p
    local n = rendre(id, m, SAISIE, 'Maison reprise : ' .. m.nom) or 0
    vers_consigne(m, cle)
    liberer(m)
    P:prevenir(id, APPLI, 'Maison reprise', m.nom)
    dire(id, ('L’agence a repris : %s. %s te sont rendus. Le contenu du coffre t’attend dans l’appli Maisons.'):format(m.nom, P:dollars(n)))
    envoyer_tous()
end
local function encaisser(id, n, motif)
    if not P:payer(id, AGENCE, n, motif) then return false end
    local t = math.floor(n * TAXE)
    if t > 0 then P:virer(AGENCE, 'e:ville', t, 'Taxe sur les maisons') end
    return true
end
local function echeance(id, m, tout)
    local e = etat(m)
    local n = tout and e.reste or math.min(e.part, e.reste)
    if not encaisser(id, n, 'Maison : ' .. m.nom) then return nil end
    e.reste, e.paye, e.avert, e.du = e.reste - n, e.paye + n, 0, os.time() + JOUR
    if e.reste <= 0 then e.reste, e.part, e.du = 0, 0, 0 end
    garder(m)
    return n
end
-- Une fois par jour réel, et seulement quand le propriétaire est en ville : une absence ne fait pas de dette.
local function prelever(id)
    local cle = P:cle(id)
    if not cle then return end
    for _, m in ipairs(possede(cle)) do
        local e = etat(m)
        if (e.reste or 0) > 0 and os.time() >= (e.du or 0) then
            local n = echeance(id, m)
            if n then
                P:prevenir(id, APPLI, 'Prélèvement', ('%s, %s'):format(P:dollars(n), m.nom))
                if e.reste == 0 then dire(id, ('%s est payée. Elle est entièrement à toi !'):format(m.nom)) end
            else
                e.avert = (e.avert or 0) + 1
                if e.avert >= AVERTIR then
                    saisir(id, m)
                else
                    e.du = os.time() + JOUR
                    garder(m)
                    P:prevenir(id, APPLI, 'Impayé', m.nom)
                    dire(id, ('Impayé pour %s : %s. Avertissement %d. Au %de impayé, l’agence reprend la maison. Paie dans l’appli Maisons.'):format(m.nom, P:dollars(math.min(e.part, e.reste)), e.avert, AVERTIR))
                end
            end
        end
    end
end

-- ---------------------------------------------------------------- les pages du téléphone
local function virgule(t) return (t:gsub('%.', ',')) end
local function metres(d) return d >= 1000 and virgule(('%.1f km'):format(d / 1000)) or ('%.0f m'):format(d) end
local function kilos(g) return virgule(('%.1f kg'):format(g / 1000)) end
local function credit(m)
    local total, acompte = math.floor(m.prix * (1 + FRAIS)), math.floor(m.prix * ACOMPTE)
    return acompte, math.ceil((total - acompte) / FOIS), total - acompte
end
local function poids(l) local g = 0 for _, a in pairs(l) do g = g + a.n * (a.poids or 0) end return g end
local function trie(l)
    local t = {}
    for o, a in pairs(l) do t[#t + 1] = { cle = o, nom = a.nom, n = a.n } end
    table.sort(t, function(a, b) return a.nom < b.nom end)
    return t
end
local function montrer(id, titre, retour, b, vider) P:montrer(id, APPLI, { titre = titre, retour = retour, vider = vider, blocs = b }) end
local function a_vendre(id, m)
    return { t = 'ligne', titre = m.nom, sous = GENRES[m.genre].nom .. ' · ' .. metres((distance(id, m))) .. (PLACES[m.id] and ' · garage' or ''), fin = P:dollars(m.prix), action = 'voir', valeur = m.id }
end
function PAGES.accueil(id)
    local cle, b = P:cle(id), {}
    local function add(x) b[#b + 1] = x end
    add { t = 'titre', texte = 'Chez toi' }
    for _, m in ipairs(MAISONS) do
        local d, e = droit(id, m), etat(m)
        if d then
            local sous = d == 'cle' and 'Tu as la clé' or (e.reste or 0) > 0 and 'Reste ' .. P:dollars(e.reste) or 'À toi'
            add { t = 'ligne', titre = m.nom, sous = sous, fin = metres((distance(id, m))), action = 'voir', valeur = m.id }
        end
    end
    if #b == 1 then add { t = 'vide', texte = 'Tu n’as pas encore de maison.' } end
    if next(consigne(cle)) or (P:caisse('e:consigne_' .. cle) or 0) > 0 then add { t = 'ligne', titre = 'Consigne', sous = 'Tes affaires t’attendent', action = 'consigne' } end
    local libres = {}
    for _, m in ipairs(MAISONS) do if not etat(m).p then libres[#libres + 1] = { m = m, d = (distance(id, m)) } end end
    table.sort(libres, function(x, y) return x.d < y.d end)
    add { t = 'titre', texte = 'À vendre, près d’ici' }
    for i = 1, math.min(4, #libres) do add(a_vendre(id, libres[i].m)) end
    if #libres == 0 then add { t = 'vide', texte = 'Tout est vendu.' }
    else add { t = 'bouton', texte = ('Toutes les maisons (%d)'):format(#libres), action = 'toutes' } end
    montrer(id, 'Maisons', nil, b)
end
function PAGES.toutes(id)
    local b = {}
    for _, m in ipairs(MAISONS) do if not etat(m).p then b[#b + 1] = a_vendre(id, m) end end
    if #b == 0 then b[1] = { t = 'vide', texte = 'Tout est vendu.' } end
    montrer(id, 'À vendre', 'ouvrir', b)
end
function PAGES.maison(id, m)
    local e, d, b = etat(m), droit(id, m), {}
    local function add(x) b[#b + 1] = x end
    local function bouton(texte, action, genre) add { t = 'bouton', texte = texte, action = action, valeur = m.id, genre = genre } end
    local pres, ici = sur_place(id, m), dedans(id, m)
    local places = PLACES[m.id] and #PLACES[m.id] or 0
    add { t = 'ligne', titre = GENRES[m.genre].nom, sous = metres((distance(id, m))) .. (places > 0 and (' · garage, %d place%s'):format(places, places > 1 and 's' or '') or ''), fin = not e.p and P:dollars(m.prix) or nil }
    bouton('Y aller (GPS)', 'gps')
    if not e.p then
        if not pres then add { t = 'texte', texte = 'Va sur place pour visiter ou acheter.' }
        else
            if not en_visite(id, m) then bouton('Visiter', 'visiter') elseif not ici then bouton('Entrer', 'entrer') elseif issue(id, m) then bouton('Sortir', 'sortir') end
            local a, part = credit(m)
            bouton('Acheter ' .. P:dollars(m.prix), 'acheter', 'vert')
            bouton('En plusieurs fois', 'credit')
            add { t = 'texte', texte = ('%s tout de suite, puis %d fois %s, un par jour.'):format(P:dollars(a), FOIS, P:dollars(part)) }
        end
    elseif not d then
        add { t = 'vide', texte = 'Quelqu’un habite déjà ici.' }
    else
        if pres then
            bouton(e.ouvert and 'Verrouiller la porte' or 'Déverrouiller la porte', 'verrou')
            if ici then
                if issue(id, m) then bouton('Sortir', 'sortir') end
                bouton('Dormir', 'dormir')
                bouton('Se changer', 'habits')
                if d == 'proprio' then bouton('Coffre', 'coffre') end
            else bouton('Entrer', 'entrer') end
            if places > 0 and pont('autos', id) then bouton('Garage', 'garage') end
        else add { t = 'texte', texte = 'Va sur place pour ouvrir, dormir ou te servir du coffre.' } end
        bouton(GetResourceKvpString('chez:' .. P:cle(id)) == m.id and 'Ne plus réapparaître ici' or 'Réapparaître ici', 'chez')
        if d == 'proprio' then
            bouton(('Clés (%d)'):format(#e.cles), 'cles')
            if (e.reste or 0) > 0 then
                add { t = 'titre', texte = 'Paiement' }
                add { t = 'jauge', titre = 'Déjà payé', valeur = math.floor(100 * e.paye / (e.paye + e.reste)) }
                add { t = 'texte', texte = ('Prochain : %s, le %s.%s'):format(P:dollars(math.min(e.part, e.reste)), os.date('%d/%m à %H h', e.du), (e.avert or 0) > 0 and (' Avertissement %d.'):format(e.avert) or '') }
                bouton('Payer une fois maintenant', 'avance', 'vert')
                bouton('Tout payer : ' .. P:dollars(e.reste), 'solder')
            end
            bouton('Revendre', 'vendre', 'rouge')
        end
    end
    montrer(id, m.nom, 'ouvrir', b)
end
local function confirmer(id, m, texte, oui, action, genre)
    montrer(id, m.nom, 'fiche', { { t = 'texte', texte = texte }, { t = 'bouton', texte = oui, action = action, valeur = m.id, genre = genre }, { t = 'bouton', texte = 'Annuler', action = 'voir', valeur = m.id } })
end
function PAGES.cles(id, m)
    local e, b = etat(m), { { t = 'texte', texte = 'Une clé donne la porte, le lit, les habits et le garage. Le coffre reste à toi seul.' } }
    for i, c in ipairs(e.cles) do b[#b + 1] = { t = 'ligne', titre = c.n, sous = 'A une clé', fin = 'Reprendre', action = 'reprendre', valeur = i .. ':' .. #e.cles } end
    b[#b + 1] = { t = 'titre', texte = 'Donner une clé' }
    local ici, avant = P:ou(id), #b
    for _, j in ipairs(GetPlayers()) do
        j = tonumber(j)
        local p = P:ou(j)
        if j ~= id and P:cle(j) and p and ici and loin(p, ici) <= 10 and not droit(j, m) then b[#b + 1] = { t = 'ligne', titre = P:nom(j), sous = 'À côté de toi', fin = 'Donner', action = 'donner', valeur = j } end
    end
    if #b == avant then b[#b + 1] = { t = 'vide', texte = 'Personne à côté de toi.' } end
    montrer(id, 'Clés', 'fiche', b)
end
function PAGES.coffre(id, m)
    local e, b = etat(m), {}
    local function add(x) b[#b + 1] = x end
    add { t = 'ligne', titre = 'Argent au coffre', fin = P:dollars(P:caisse(coffre_de(m)) or 0) }
    add { t = 'champ', cle = 'somme', texte = 'Somme', chiffres = true, max = 7 }
    add { t = 'bouton', texte = 'Mettre', action = 'argent_mettre', valeur = m.id, genre = 'vert' }
    add { t = 'bouton', texte = 'Reprendre', action = 'argent_prendre', valeur = m.id }
    local sac = pont('objets', id)
    if type(sac) == 'table' then
        local max = GENRES[m.genre].coffre
        add { t = 'titre', texte = 'Objets' }
        add { t = 'jauge', titre = kilos(poids(e.coffre)) .. ' sur ' .. kilos(max), valeur = math.floor(100 * poids(e.coffre) / max) }
        add { t = 'champ', cle = 'combien', texte = 'Combien ? (1)', chiffres = true, max = 3 }
        for _, a in ipairs(trie(e.coffre)) do add { t = 'ligne', titre = a.nom, sous = 'Dans le coffre : ' .. a.n, fin = 'Prendre', action = 'objet_prendre', valeur = a.cle } end
        for _, a in ipairs(sac) do add { t = 'ligne', titre = a.nom, sous = 'Dans ton sac : ' .. a.n, fin = 'Mettre', action = 'objet_mettre', valeur = a.cle } end
    end
    montrer(id, 'Coffre', 'fiche', b, { 'somme', 'combien' })
end
function PAGES.garage(id, m)
    local b, SOUS = {}, { garage = 'au garage', dehors = 'dehors', fourriere = 'à la fourrière' }
    for _, a in ipairs(pont('autos', id) or {}) do
        local acte = a.etat == 'dehors' and 'auto_ranger' or a.etat == 'garage' and 'auto_sortir' or nil
        b[#b + 1] = { t = 'ligne', titre = a.nom, sous = a.plaque .. ' · ' .. (SOUS[a.etat] or ''), fin = acte == 'auto_ranger' and 'Ranger' or acte and 'Sortir' or nil, action = acte, valeur = a.plaque }
    end
    if #b == 0 then b[1] = { t = 'vide', texte = 'Tu n’as pas de voiture. Elles s’achètent chez le concessionnaire.' } end
    montrer(id, 'Garage', 'fiche', b)
end
function PAGES.consigne(id)
    local cle, b = P:cle(id), {}
    local n, peut = P:caisse('e:consigne_' .. cle) or 0, pont('objets', id) ~= nil
    if n > 0 then b[1] = { t = 'ligne', titre = 'Argent', sous = 'Toucher pour reprendre', fin = P:dollars(n), action = 'consigne_argent' } end
    for _, a in ipairs(trie(consigne(cle))) do b[#b + 1] = { t = 'ligne', titre = a.nom, sous = 'Il y en a ' .. a.n, fin = peut and 'Prendre' or nil, action = peut and 'consigne_objet' or nil, valeur = a.cle } end
    if #b == 0 then b[1] = { t = 'vide', texte = 'La consigne est vide.' } end
    montrer(id, 'Consigne', 'ouvrir', b)
end

-- ---------------------------------------------------------------- les actions
local ACTES = {} -- (id, m, valeur, champs)
local LIBRE = { ouvrir = PAGES.accueil, toutes = PAGES.toutes, consigne = PAGES.consigne } -- sans maison
function ACTES.voir(id, m) PAGES.maison(id, m) end
ACTES.fiche = ACTES.voir
function ACTES.gps(id, m) TriggerClientEvent('maisons:gps', id, m.id) dire(id, 'Trajet vers ' .. m.nom .. '.') end

local function visiter(id, m)
    if etat(m).p then return dire(id, 'Cette maison n’est plus à vendre.') end
    if bloque(id) then return dire(id, 'Pas maintenant.') end
    if not sur_place(id, m) then return dire(id, 'Va d’abord sur place.') end
    if visites[id] then local v = visites[id].m visites[id] = nil dehors(id, v) end
    if not dedans(id, m) then local p = P:ou(id) sortie[id] = { m = m, x = p.x, y = p.y, z = p.z } end
    visites[id] = { m = m, fin = os.time() + VISITE }
    envoyer(id)
    P:prevenir(id, APPLI, m.nom, 'Visite de 3 minutes')
    dire(id, 'La porte est ouverte pour toi pendant 3 minutes. Si elle coince : appli Maisons, « Entrer ».')
end
function ACTES.visiter(id, m) visiter(id, m) PAGES.maison(id, m) end
function ACTES.entrer(id, m)
    if not droit(id, m) and not en_visite(id, m) then return end
    if bloque(id) then return dire(id, 'Pas maintenant.') end
    if not sur_place(id, m) then return dire(id, 'Va d’abord sur place.') end
    if dedans(id, m) then return PAGES.maison(id, m) end
    local v = GetVehiclePedIsIn(GetPlayerPed(id))
    if v and v ~= 0 then return dire(id, 'Descends d’abord du véhicule.') end
    local p = P:ou(id)
    sortie[id] = { m = m, x = p.x, y = p.y, z = p.z }
    local i = m.dedans or m
    a_redire[id] = { m = m, jusqu = GetGameTimer() + 15000 }
    TriggerClientEvent('maisons:aller', id, i.x, i.y, i.z)
end
function ACTES.sortir(id, m)
    local s = issue(id, m)
    if not s or not dedans(id, m) then return dire(id, 'Passe par la porte.') end
    if P:empeche(id) then return dire(id, 'Pas maintenant.') end
    a_redire[id] = { m = m, jusqu = GetGameTimer() + 15000 }
    TriggerClientEvent('maisons:aller', id, s.x, s.y, s.z)
end

local function achat_possible(id, m)
    if etat(m).p then dire(id, 'Trop tard : cette maison est déjà prise.') return false end
    if P:empeche(id) then dire(id, 'Pas maintenant.') return false end
    if not sur_place(id, m) then dire(id, 'Va sur place pour acheter.') return false end
    if #possede(P:cle(id)) >= MAX then dire(id, ('Tu as déjà %d maisons : c’est le maximum.'):format(MAX)) return false end
    return true
end
function ACTES.acheter(id, m)
    if not achat_possible(id, m) then return PAGES.maison(id, m) end
    confirmer(id, m, ('Acheter %s pour %s ?'):format(m.nom, P:dollars(m.prix)), 'Oui, acheter', 'acheter_oui', 'vert')
end
function ACTES.credit(id, m)
    if not achat_possible(id, m) then return PAGES.maison(id, m) end
    local a, part, reste = credit(m)
    confirmer(id, m, ('%s maintenant, puis %s en %d fois : %s par jour où tu joues. Au %de impayé, l’agence reprend la maison et rend la moitié.'):format(P:dollars(a), P:dollars(reste), FOIS, P:dollars(part), AVERTIR), 'Oui, acheter', 'credit_oui', 'vert')
end
local function acquerir(id, m, n, reste, part)
    if not achat_possible(id, m) then return PAGES.maison(id, m) end
    local manque = n - (P:argent(id) or 0)
    if manque > 0 then dire(id, ('Il te manque %s.'):format(P:dollars(manque))) return PAGES.maison(id, m) end
    -- La maison est réservée avant de payer : deux acheteurs ne peuvent pas passer ensemble.
    etats[m.id] = { p = P:cle(id), paye = n, reste = reste, part = part, du = reste > 0 and os.time() + JOUR or 0, avert = 0, cles = {}, coffre = {}, ouvert = false }
    if not encaisser(id, n, 'Achat : ' .. m.nom) then
        etats[m.id] = { cles = {}, coffre = {} }
        dire(id, 'Le paiement n’est pas passé.')
        return PAGES.maison(id, m)
    end
    garder(m)
    fin_visites(m, id)
    dire(id, ('%s est à toi. Bienvenue chez toi !'):format(m.nom))
    envoyer_tous()
    PAGES.maison(id, m)
end
function ACTES.acheter_oui(id, m) acquerir(id, m, m.prix, 0, 0) end
function ACTES.credit_oui(id, m) local a, part, reste = credit(m) acquerir(id, m, a, reste, part) end

-- À partir d'ici, il faut être chez soi ou avoir la clé.
local function chez_moi(id, m, proprio, ici)
    local d = droit(id, m)
    if not d or (proprio and d ~= 'proprio') then return false end
    if ici == 'dedans' and not dedans(id, m) then dire(id, 'Il faut être à l’intérieur.') return false end
    if ici == 'pres' and not sur_place(id, m) then dire(id, 'Il faut être sur place.') return false end
    return true
end
local function payer_part(id, m, tout)
    if not chez_moi(id, m, true) or (etat(m).reste or 0) <= 0 then return end
    local n = echeance(id, m, tout)
    dire(id, n and ('Payé : %s.'):format(P:dollars(n)) or 'Tu n’as pas assez d’argent.')
    PAGES.maison(id, m)
end
function ACTES.avance(id, m) payer_part(id, m, false) end
function ACTES.solder(id, m) payer_part(id, m, true) end
function ACTES.vendre(id, m)
    if not chez_moi(id, m, true) then return end
    confirmer(id, m, ('L’agence te rend %s, soit 70 %% de ce que tu as payé. Vide d’abord le coffre.'):format(P:dollars(math.floor(etat(m).paye * REVENTE))), 'Oui, revendre', 'vendre_oui', 'rouge')
end
function ACTES.vendre_oui(id, m)
    if not chez_moi(id, m, true) then return end
    if next(etat(m).coffre) or (P:caisse(coffre_de(m)) or 0) > 0 then dire(id, 'Vide d’abord le coffre.') return PAGES.maison(id, m) end
    local n = rendre(id, m, REVENTE, 'Revente : ' .. m.nom)
    if not n then return dire(id, 'La vente n’est pas passée. Réessaie.') end
    liberer(m)
    dire(id, ('%s est revendue : %s sur ton compte.'):format(m.nom, P:dollars(n)))
    envoyer_tous()
    PAGES.accueil(id)
end
function ACTES.cles(id, m) if chez_moi(id, m, true) then PAGES.cles(id, m) end end
function ACTES.donner(id, m, v)
    local vers, e = entier(v, 65535), etat(m)
    if not chez_moi(id, m, true) or not vers or vers == id or not DoesPlayerExist(vers) then return end
    local a, b, c = P:ou(id), P:ou(vers), P:cle(vers)
    if not c or not a or not b or loin(a, b) > 10 then dire(id, 'Approche-toi de la personne.') return PAGES.cles(id, m) end
    if droit(vers, m) then return PAGES.cles(id, m) end
    if #e.cles >= CLES then return dire(id, ('%d clés au plus. Reprends-en une.'):format(CLES)) end
    table.insert(e.cles, { c = c, n = P:nom(vers) })
    garder(m)
    dire(id, ('%s a maintenant une clé.'):format(P:nom(vers)))
    dire(vers, ('%s te donne une clé : %s.'):format(P:nom(id), m.nom))
    P:prevenir(vers, APPLI, 'Une clé pour toi', m.nom)
    envoyer(vers)
    PAGES.cles(id, m)
end
-- La valeur est « rang:combien » : jamais l'identifiant d'un autre joueur, et une page périmée ne retire pas la mauvaise clé.
function ACTES.reprendre(id, m, v)
    if not chez_moi(id, m, true) then return end
    local e = etat(m)
    local i, n = tostring(v):match('^(%d+):(%d+)$')
    i = tonumber(n) == #e.cles and tonumber(i) or 0
    local c = e.cles[i]
    if c then
        table.remove(e.cles, i)
        garder(m)
        if GetResourceKvpString('chez:' .. c.c) == m.id then SetResourceKvp('chez:' .. c.c, '') end
        local j = tonumber(P:qui(c.c))
        if j then dire(j, ('Ta clé ne marche plus : %s.'):format(m.nom)) envoyer(j) end
        dire(id, 'Clé reprise.')
    end
    PAGES.cles(id, m)
end
local function verrou(id, m)
    if not chez_moi(id, m, false, 'pres') or trop_vite(id, 'verrou', 800) then return end
    local e = etat(m)
    e.ouvert = not e.ouvert
    garder(m)
    dire(id, e.ouvert and 'Porte déverrouillée : tout le monde peut entrer.' or 'Porte verrouillée.')
    envoyer_tous()
end
function ACTES.verrou(id, m) verrou(id, m) PAGES.maison(id, m) end
function ACTES.dormir(id, m)
    if not chez_moi(id, m, false, 'dedans') then return end
    if bloque(id) then return dire(id, 'Tu ne peux pas dormir maintenant.') end
    local cle, t = P:cle(id), os.time()
    if nuits[cle] and t - nuits[cle] < SOMMEIL then return dire(id, 'Tu n’as plus sommeil. Reviens dans quelques minutes.') end
    nuits[cle] = t
    TriggerClientEvent('maisons:dormir', id)
    dire(id, 'Tu dors un peu. Toute ta santé revient.')
end
function ACTES.habits(id, m)
    if not chez_moi(id, m, false, 'dedans') or P:empeche(id) then return end
    if P:en_service(id) then return dire(id, 'Termine d’abord ton service.') end
    TriggerEvent('mirage-perso:cabine', id)
end
function ACTES.chez(id, m)
    if not chez_moi(id, m) then return end
    local k = 'chez:' .. P:cle(id)
    local deja = GetResourceKvpString(k) == m.id
    SetResourceKvp(k, deja and '' or m.id)
    dire(id, deja and 'Tu réapparaîtras là où tu étais.' or ('Tu réapparaîtras ici : %s.'):format(m.nom))
    PAGES.maison(id, m)
end

function ACTES.coffre(id, m) if chez_moi(id, m, true, 'dedans') then PAGES.coffre(id, m) end end
function ACTES.argent_mettre(id, m, _, c)
    if not chez_moi(id, m, true, 'dedans') then return end
    local n, la = entier(c.somme, COFFRE_ARGENT), P:caisse(coffre_de(m)) or 0
    if not n then dire(id, 'Écris une somme.')
    elseif la + n > COFFRE_ARGENT then dire(id, ('Le coffre contient %s au plus.'):format(P:dollars(COFFRE_ARGENT)))
    elseif P:payer(id, coffre_de(m), n, 'Dans le coffre') then dire(id, ('Au coffre : %s.'):format(P:dollars(n)))
    else dire(id, 'Tu n’as pas autant d’argent.') end
    PAGES.coffre(id, m)
end
function ACTES.argent_prendre(id, m, _, c)
    if not chez_moi(id, m, true, 'dedans') then return end
    local n = entier(c.somme, COFFRE_ARGENT)
    if not n then dire(id, 'Écris une somme.')
    elseif (P:caisse(coffre_de(m)) or 0) < n then dire(id, 'Il n’y a pas autant dans le coffre.')
    elseif P:gagner(id, coffre_de(m), n, 'Repris du coffre') then dire(id, ('Repris : %s, sur ton compte.'):format(P:dollars(n))) end
    PAGES.coffre(id, m)
end
local function bouger(l, o, a, n)
    local reste = (l[o] and l[o].n or 0) + n
    l[o] = reste > 0 and { n = reste, nom = a.nom, poids = a.poids } or nil
end
local function combien(c) if c.combien == nil or c.combien == '' then return 1 end return entier(c.combien, 999) end
function ACTES.objet_mettre(id, m, o, c)
    if not chez_moi(id, m, true, 'dedans') then return end
    local n, l, a = combien(c), etat(m).coffre, nil
    for _, x in ipairs(pont('objets', id) or {}) do if x.cle == o then a = x end end
    if a and n then
        if a.n < n then dire(id, 'Tu n’en as pas autant.')
        elseif poids(l) + n * (a.poids or 0) > GENRES[m.genre].coffre then dire(id, 'Le coffre serait trop plein.')
        elseif pont('objet_retirer', id, o, n) then bouger(l, o, a, n) garder(m) end
    end
    PAGES.coffre(id, m)
end
function ACTES.objet_prendre(id, m, o, c)
    if not chez_moi(id, m, true, 'dedans') or type(o) ~= 'string' then return end
    local n, l = combien(c), etat(m).coffre
    local a = l[o]
    if a and n then
        if a.n < n then dire(id, 'Il n’y en a pas autant.')
        else
            bouger(l, o, a, -n) garder(m) -- retiré d'abord : une coupure ne le double jamais
            if not pont('objet_ajouter', id, o, n) then bouger(l, o, a, n) garder(m) dire(id, 'Ton sac est plein.') end
        end
    end
    PAGES.coffre(id, m)
end
function LIBRE.consigne_argent(id)
    local de = 'e:consigne_' .. P:cle(id)
    local n = math.min(P:caisse(de) or 0, COFFRE_ARGENT)
    if n > 0 and P:gagner(id, de, n, 'Consigne') then dire(id, ('Repris : %s.'):format(P:dollars(n))) end
    PAGES.consigne(id)
end
function LIBRE.consigne_objet(id, o)
    local cle = P:cle(id)
    local c = consigne(cle)
    local a = type(o) == 'string' and c[o]
    if a then
        local function noter() SetResourceKvp('consigne:' .. cle, next(c) and json.encode(c) or '') end
        -- Tout d'un coup si le sac le permet, sinon un seul.
        local pris = false
        for _, n in ipairs(a.n > 1 and { a.n, 1 } or { 1 }) do
            if not pris then
                bouger(c, o, a, -n) noter()
                pris = pont('objet_ajouter', id, o, n)
                if not pris then bouger(c, o, a, n) noter() end
            end
        end
        if not pris then dire(id, 'Ton sac est plein.') end
    end
    PAGES.consigne(id)
end

function ACTES.garage(id, m) if PLACES[m.id] and chez_moi(id, m, false, 'pres') then PAGES.garage(id, m) end end
local function place_libre(m)
    for _, p in ipairs(PLACES[m.id]) do
        local ok, l = pcall(GetEntitiesInRadius, p[1], p[2], p[3], 2.5, 2)
        if not ok or type(l) ~= 'table' or #l == 0 then return { x = p[1], y = p[2], z = p[3], cap = p[4] } end
    end
end
-- Ses propres voitures seulement : le pont cherche la plaque dans le garage de ce joueur, et dit lui-même ce qui manque.
local function auto(id, m, plaque, acte)
    if not PLACES[m.id] or not chez_moi(id, m, false, 'pres') or type(plaque) ~= 'string' or bloque(id) or trop_vite(id, 'auto', 1500) then return end
    local ou = acte == 'auto_sortir' and place_libre(m) or nil
    if acte == 'auto_sortir' and not ou then return dire(id, 'Toutes les places sont prises.') end
    pont(acte, id, plaque, ou)
    PAGES.garage(id, m)
end
function ACTES.auto_sortir(id, m, v) auto(id, m, v, 'auto_sortir') end
function ACTES.auto_ranger(id, m, v) auto(id, m, v, 'auto_ranger') end

-- Pour ceux-ci la valeur n'est pas une maison : c'est la dernière fiche ouverte qui compte.
local SUR_FICHE = { donner = true, reprendre = true, objet_mettre = true, objet_prendre = true, auto_sortir = true, auto_ranger = true, fiche = true }
AddEventHandler('mirage:app:action', function(id, cle, action, valeur, champs)
    id = tonumber(id)
    if cle ~= APPLI or not id or not P:cle(id) then return end
    if LIBRE[action] then return LIBRE[action](id, valeur) end
    if not ACTES[action] then return end
    local m
    if SUR_FICHE[action] then m = sel[id] elseif type(valeur) == 'string' then m = par_id[valeur] end
    if not m then return PAGES.accueil(id) end
    sel[id] = m
    ACTES[action](id, m, valeur, type(champs) == 'table' and champs or {})
end)

-- ---------------------------------------------------------------- sur place, la touche E
RegisterNetEvent('maisons:agir', function(x)
    local id = tonumber(source)
    local m = type(x) == 'string' and par_id[x]
    if not m or not P:cle(id) or trop_vite(id, 'agir', 1000) or not sur_place(id, m) then return end
    if droit(id, m) then return verrou(id, m) end
    if etat(m).p then return dire(id, 'Quelqu’un habite déjà ici.') end
    if en_visite(id, m) then return dire(id, 'Pour l’acheter : téléphone, appli Maisons.') end
    P:demander(id, { titre = m.nom, texte = ('À vendre : %s. Tu veux la visiter ?'):format(P:dollars(m.prix)), oui = 'Visiter', non = 'Non merci' }, function(oui) if oui and P:cle(id) then visiter(id, m) end end)
end)
RegisterNetEvent('maisons:pret', function()
    local id = tonumber(source)
    if not trop_vite(id, 'pret', 2000) then envoyer(id) end
end)

-- ---------------------------------------------------------------- réapparaître chez soi
local function chez(cle)
    local m = par_id[GetResourceKvpString('chez:' .. cle) or '']
    if not m then return nil end
    if etat(m).p == cle then return m end
    for _, c in ipairs(etat(m).cles) do if c.c == cle then return m end end
end
AddEventHandler('mirage:perso', function(id)
    id = tonumber(id)
    local cle = P:cle(id)
    if not cle then return end
    visites[id], sel[id], sortie[id] = nil, nil, nil
    envoyer(id)
    -- Seulement à l'arrivée ou au changement de personnage, jamais quand une ressource redémarre.
    local avant = connus[id]
    connus[id] = cle
    if avant == cle or avant == true then return end
    local m = chez(cle)
    if m and not P:empeche(id) then TriggerClientEvent('maisons:aller', id, (m.dedans or m).x, (m.dedans or m).y, (m.dedans or m).z, true) end
end)
AddEventHandler('playerRevived', function(id)
    id = tonumber(id)
    local cle = id and P:cle(id)
    local m = cle and chez(cle)
    if not m or bloque(id) or dedans(id, m) then return end
    P:demander(id, { titre = 'Rentrer chez toi ?', texte = m.nom, oui = 'Rentrer', non = 'Rester ici' }, function(oui)
        if oui and P:cle(id) == cle and chez(cle) == m and not bloque(id) then TriggerClientEvent('maisons:aller', id, (m.dedans or m).x, (m.dedans or m).y, (m.dedans or m).z) end
    end)
end)

-- ---------------------------------------------------------------- le temps qui passe, les départs
CreateThread(function()
    local n = 0
    while true do
        Wait(2000)
        for id, v in pairs(visites) do
            if os.time() >= v.fin then
                visites[id] = nil
                envoyer(id)
                dehors(id, v.m, 'La visite est finie. Pour acheter : appli Maisons.')
            end
        end
        n = n + 1
        if n % 15 == 0 then for _, i in ipairs(GetPlayers()) do prelever(tonumber(i)) end end
    end
end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    visites[id], sel[id], sortie[id], connus[id] = nil, nil, nil, nil
    for _, q in ipairs({ 'verrou', 'auto', 'agir', 'pret' }) do dernier[id .. ':' .. q] = nil end
end)
-- Un personnage effacé : ses maisons reviennent à l'agence, ses clés aussi, et le contenu disparaît avec lui.
AddEventHandler('mirage-perso:efface', function(id, n)
    local l = GetPlayerIdentifierByType(tonumber(id), 'license')
    n = tonumber(n)
    if not l or not n then return end
    local cle = n > 1 and l .. '#' .. n or l
    for _, m in ipairs(MAISONS) do
        local e = etat(m)
        if e.p == cle then
            vers_consigne(m, cle)
            liberer(m)
        else
            for i = #e.cles, 1, -1 do if e.cles[i].c == cle then table.remove(e.cles, i) garder(m) end end
        end
    end
    local reste = P:caisse('e:consigne_' .. cle) or 0
    if reste > 0 then P:virer('e:consigne_' .. cle, 'monde', reste, 'Compte fermé') end
    SetResourceKvp('consigne:' .. cle, '')
    SetResourceKvp('chez:' .. cle, '')
    envoyer_tous()
end)
local function inscrire() P:appli { cle = APPLI, nom = 'Maisons', couleurs = '#ffb36b,#d9672a', icone = 'M12 3l9 8h-3v9H6v-9H3z' } end
AddEventHandler('onResourceStart', function(r) if r == 'mirage-online' then inscrire() end end)
for _, i in ipairs(GetPlayers()) do connus[tonumber(i)] = true end -- déjà en ville : on ne les déplace pas
inscrire()
