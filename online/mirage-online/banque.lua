-- Le grand livre : l'argent ne fait que passer d'un compte à un autre. Un compte est « l:<personnage> » (liquide),
-- « b:<personnage> » (banque), « e:<entreprise> », ou « monde » (l'extérieur : clients, fournisseurs, État).
-- « monde » descend sous zéro ; aucun autre compte ne le peut. La somme de tous les comptes fait donc toujours zéro.
local soldes, releves, numero = {}, {}, tonumber(GetResourceKvpString('journal:n') or nil) or 0
local RELEVE, JOURNAL = 40, 5000

local function lire(cle)
    local ok, v = pcall(json.decode, GetResourceKvpString(cle) or 'null')
    return ok and type(v) == 'table' and v or nil
end
local function solde(c)
    if soldes[c] == nil then soldes[c] = math.floor(tonumber(GetResourceKvpString('solde:' .. c) or nil) or 0) end
    return soldes[c]
end
local function poser(c, n)
    soldes[c] = n
    SetResourceKvp('solde:' .. c, tostring(n))
end
local function noter(c, n, motif)
    if c == 'monde' then return end
    releves[c] = releves[c] or lire('releve:' .. c) or {}
    table.insert(releves[c], 1, { q = os.time(), n = n, motif = motif, reste = solde(c) })
    while #releves[c] > RELEVE do table.remove(releves[c]) end
    SetResourceKvp('releve:' .. c, json.encode(releves[c]))
end
-- Le seul endroit du serveur où de l'argent bouge. Rend false si le compte n'a pas assez, sans rien toucher.
local function transferer(de, vers, n, motif)
    n = tonumber(n)
    if not n or n ~= n or n == math.huge then return false end
    n = math.floor(n)
    if n <= 0 or de == vers or (de ~= 'monde' and solde(de) < n) then return false end
    poser(de, solde(de) - n)
    poser(vers, solde(vers) + n)
    noter(de, -n, motif)
    noter(vers, n, motif)
    numero = numero + 1
    SetResourceKvp('journal:n', tostring(numero))
    SetResourceKvp('journal:' .. numero, json.encode({ q = os.time(), de = de, vers = vers, n = n, motif = motif }))
    if numero > JOURNAL then SetResourceKvp('journal:' .. (numero - JOURNAL), '') end
    return true
end

-- Les caisses, à la toute première ouverture.
for nom, n in pairs(ECO.caisse) do
    if not GetResourceKvpString('solde:e:' .. nom) then transferer('monde', 'e:' .. nom, n, 'Ouverture de la caisse') end
end

-- Un personnage arrive : ses comptes existent, et ceux d'avant la banque sont repris au dollar près.
local function ouvrir(cle)
    if (GetResourceKvpString('solde:b:' .. cle) or '') ~= '' then return end
    local ancien = tonumber(GetResourceKvpString('argent:' .. cle) or nil)
    poser('b:' .. cle, 0)
    poser('l:' .. cle, 0)
    if ancien then
        transferer('monde', 'b:' .. cle, ancien, 'Reprise de ton ancien compte')
    else
        -- Effacer puis recréer un personnage ne fabrique pas d'argent : pendant 7 jours, il ne retrouve que ce qu'il avait.
        local f = lire('ferme:' .. cle)
        local reste = f and os.time() - f.q < 7 * 86400 and f.n or 1e9
        local b = math.min(ECO.depart.banque, reste)
        transferer('monde', 'b:' .. cle, b, 'Ouverture du compte')
        transferer('monde', 'l:' .. cle, math.min(ECO.depart.liquide, reste - b), 'Premier argent liquide')
    end
end
local function liquide(cle) return solde('l:' .. cle) end
local function banque(cle) return solde('b:' .. cle) end
-- Payer : le liquide d'abord, la carte pour le reste. Tout ou rien.
local function payer(cle, vers, n, motif)
    n = math.floor(tonumber(n) or 0)
    if n <= 0 or liquide(cle) + banque(cle) < n then return false end
    local l = math.min(n, liquide(cle))
    if l > 0 then transferer('l:' .. cle, vers, l, motif) end
    if n > l then transferer('b:' .. cle, vers, n - l, motif) end
    return true
end
-- Un achat : la taxe à la ville, le reste à l'entreprise.
local function acheter(cle, entreprise, n, motif)
    if not payer(cle, 'e:' .. entreprise, n, motif) then return false end
    local taxe = math.floor(n * ECO.taxe)
    if entreprise ~= 'ville' and taxe > 0 then transferer('e:' .. entreprise, 'e:ville', taxe, 'Taxe sur les ventes') end
    if entreprise == 'commerce' then transferer('e:commerce', 'monde', math.floor(n * ECO.achat_stock), 'Fournisseurs') end
    return true
end

-- ---------------------------------------------------------------- les heures et la paie du 1er du mois
local function mois(t) return os.date('%Y-%m', t or os.time()) end
local function heures(cle) return lire('heures:' .. cle) or {} end
local function garder_heures(cle, h) SetResourceKvp('heures:' .. cle, json.encode(h)) end
local function grade(cle, metier)
    local m = ECO.metiers[metier]
    local g = lire('grade:' .. cle)
    local n = m and g and g.metier == metier and tonumber(g.n) or 1
    return m and math.max(1, math.min(#m.grades, n)) or 0
end
-- Une minute de plus. Le salaire est celui du grade au moment où l'on travaille.
local function compter(cle, metier)
    local h, a = heures(cle), mois()
    h[a] = h[a] or { la = 0, postes = {} }
    if ECO.metiers[metier] then
        local p = metier .. ':' .. grade(cle, metier)
        h[a].postes[p] = (h[a].postes[p] or 0) + 1
    else
        h[a].la = (h[a].la or 0) + 1
    end
    garder_heures(cle, h)
end
local function calculer(m)
    local lignes, brut, minutes = {}, 0, 0
    local noms = {}
    for p in pairs(m.postes or {}) do noms[#noms + 1] = p end
    table.sort(noms)
    for _, p in ipairs(noms) do
        local metier, g = p:match('^(%a+):(%d+)$')
        local d = ECO.metiers[metier] and ECO.metiers[metier].grades[tonumber(g)]
        if d then
            local faites = math.min(m.postes[p], math.max(0, ECO.heures_max * 60 - minutes))
            minutes = minutes + faites
            local gain = math.floor(d[2] * faites / (ECO.heures_mois * 60))
            if gain > 0 then lignes[#lignes + 1] = { nom = d[1], metier = metier, minutes = faites, n = gain, compte = ECO.metiers[metier].compte } end
            brut = brut + gain
        end
    end
    if brut == 0 and (m.la or 0) >= ECO.aide_minutes then
        lignes[1] = { nom = 'Aide de la ville', minutes = m.la, n = ECO.aide, compte = 'ville', aide = true }
        brut = ECO.aide
    end
    return lignes, brut, minutes
end
-- Le taux d'impôt d'une ligne de paie, et la caisse qui le reçoit : ceux du pays où le métier s'exerce, sinon la ville.
local function impot(cle, l)
    if l.aide then return 0, 'e:ville' end
    local taux, tresor = MIRAGE.monde('impot_de', cle, l.metier)
    return taux or ECO.impot, tresor or 'e:ville'
end
local function retenue(cle, lignes)
    local n = 0
    for _, l in ipairs(lignes) do n = n + math.floor(l.n * (impot(cle, l))) end
    return n
end
-- Verse les mois finis qui ne le sont pas encore. Rend les nouvelles fiches de paie.
local function verser(cle)
    local h, a, faits, fiches = heures(cle), mois(), {}, {}
    for m in pairs(h) do if m < a then faits[#faits + 1] = m end end
    if #faits == 0 then return fiches end
    table.sort(faits)
    local gardees = lire('fiches:' .. cle) or {}
    for _, m in ipairs(faits) do
        local lignes, brut = calculer(h[m])
        -- Le mois est effacé avant d'être payé : une coupure au mauvais moment ne le paie jamais deux fois.
        h[m] = nil
        garder_heures(cle, h)
        if brut > 0 then
            local impots, net = 0, 0
            for _, l in ipairs(lignes) do
                local caisse = 'e:' .. l.compte
                -- Une caisse vide ne bloque personne : l'État avance ce qui manque, et cela se voit dans son relevé.
                if solde(caisse) < l.n then transferer('monde', caisse, l.n - solde(caisse), 'Avance de l’État') end
                local taux, tresor = impot(cle, l)
                local retenu = math.floor(l.n * taux)
                transferer(caisse, 'b:' .. cle, l.n - retenu, 'Salaire ' .. m)
                if retenu > 0 and caisse ~= tresor then transferer(caisse, tresor, retenu, 'Impôt sur les salaires') end
                impots, net = impots + retenu, net + l.n - retenu
                l.compte = ECO.comptes[l.compte] or l.compte
            end
            local f = { mois = m, le = os.date('%Y-%m-%d'), lignes = lignes, brut = brut, impot = impots, net = net }
            table.insert(gardees, 1, f)
            fiches[#fiches + 1] = f
        end
    end
    while #gardees > 12 do table.remove(gardees) end
    SetResourceKvp('fiches:' .. cle, json.encode(gardees))
    return fiches
end
-- Le 1er du mois, une seule fois : la caisse de la ville est complétée si elle est presque vide.
local function dotation()
    local a = mois()
    if GetResourceKvpString('dotation') == a then return end
    SetResourceKvp('dotation', a)
    if solde('e:ville') < ECO.minimum_ville then transferer('monde', 'e:ville', ECO.minimum_ville - solde('e:ville'), 'Dotation de l’État') end
end

-- Un personnage effacé : son argent quitte la ville, et tout recommence à zéro à cette place.
local function fermer(cle)
    SetResourceKvp('ferme:' .. cle, json.encode({ q = os.time(), n = liquide(cle) + banque(cle) }))
    for _, c in ipairs({ 'l:' .. cle, 'b:' .. cle }) do
        if solde(c) > 0 then transferer(c, 'monde', solde(c), 'Compte fermé') end
        soldes[c], releves[c] = nil, nil
        SetResourceKvp('solde:' .. c, '')
        SetResourceKvp('releve:' .. c, '')
    end
    for _, q in ipairs({ 'argent', 'heures', 'fiches', 'grade' }) do SetResourceKvp(q .. ':' .. cle, '') end
end

BANQUE = {
    fermer = fermer,
    solde = solde, transferer = transferer, ouvrir = ouvrir, liquide = liquide, banque = banque, payer = payer, acheter = acheter,
    compter = compter, verser = verser, dotation = dotation, grade = grade, mois = mois,
    releve = function(c) return releves[c] or lire('releve:' .. c) or {} end,
    fiches = function(cle) return lire('fiches:' .. cle) or {} end,
    prevu = function(cle) local lignes, brut, minutes = calculer(heures(cle)[mois()] or {}) return { brut = brut, minutes = minutes, net = brut - retenue(cle, lignes) } end,
    nommer = function(cle, metier, n) SetResourceKvp('grade:' .. cle, json.encode({ metier = metier, n = n })) end,
    nom_grade = function(metier, n) local m = ECO.metiers[metier] return m and m.grades[n] and m.grades[n][1] or nil end,
}
