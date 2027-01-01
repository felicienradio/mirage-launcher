-- Ce qu'un personnage a le droit d'être, vérifié des deux côtés : le serveur ne garde rien d'autre.
EMPLACEMENTS = 3
HEROS = { m = '0xFBF1DAE41545B75D', f = '0x6B13B6B43F959856' }
FAMILLES = { 'heros', 'habitants', 'soiree', 'sport', 'plage', 'travail' }
-- Les réglages fins du corps, par les noms de VI:MP.
DETAILS = { 'neck_muscle', 'shoulder_muscle', 'chest_muscle', 'biceps', 'belly_fat', 'hip_width', 'butt_size', 'thigh_muscle', 'calf_muscle' }
-- Les rayons d'habits, dans l'ordre du menu. Barbes, maquillages, gants et sacs du catalogue ne tiennent sur aucun corps (VI:MP 0.3.9).
RAYONS = { 'cheveux', 'couleur', 'hauts', 'chemises', 'pulls', 'sweats', 'vestes', 'gilets', 'robes', 'combinaisons', 'pantalons', 'shorts', 'jupes', 'collants', 'chaussures',
    'chapeaux', 'lunettes', 'masques', 'colliers', 'montres', 'bracelets' }

local sexe_de, detail_ok, place_de = {}, {}, {}
for s, familles in pairs(MODELES) do for _, liste in pairs(familles) do for _, nom in ipairs(liste) do sexe_de[nom] = s end end end
for _, d in ipairs(DETAILS) do detail_ok[d] = true end
RAYON = {}
for _, r in ipairs(RAYONS) do
    RAYON[r] = { m = {}, f = {} }
    for id, qui, place in (HABITS[r] or ''):gmatch('(%x%x%x%x%x%x%x%x)([mfx])(%d+)') do
        place_de[id] = { r = r, qui = qui, place = tonumber(place) }
        if qui ~= 'f' then table.insert(RAYON[r].m, id) end
        if qui ~= 'm' then table.insert(RAYON[r].f, id) end
    end
end
HABITS = nil
function RAYON_DE(id) return place_de[id] and place_de[id].r end
function PLACE(id) return place_de[id] and place_de[id].place end

-- Ce qui s'enlève : le reste laisserait le corps nu.
OTER = { chapeaux = true, lunettes = true, masques = true, colliers = true, montres = true, bracelets = true }

function NEUF(sexe)
    return { sexe = sexe == 'f' and 'f' or 'm', modele = 'heros', taille = 100, gras = 0, muscle = 0, detail = {}, habits = {}, sans = {} }
end

local function entier(n, bas, haut) return type(n) == 'number' and n == math.floor(n) and n >= bas and n <= haut end
-- Rend une copie propre, ou nil si quelque chose n'est pas permis.
function PROFIL(p)
    if type(p) ~= 'table' or not HEROS[p.sexe] then return nil end
    if p.modele ~= 'heros' and sexe_de[p.modele] ~= p.sexe then return nil end
    if not entier(p.taille, 95, 115) or not entier(p.gras, -50, 50) or not entier(p.muscle, -50, 50) then return nil end
    local r = { sexe = p.sexe, modele = p.modele, taille = math.floor(p.taille), gras = math.floor(p.gras), muscle = math.floor(p.muscle), detail = {}, habits = {}, sans = {} }
    if type(p.detail or {}) ~= 'table' or type(p.habits or {}) ~= 'table' or type(p.sans or {}) ~= 'table' then return nil end
    for q, v in pairs(p.sans or {}) do
        if not OTER[q] or v ~= true then return nil end
        r.sans[q] = true
    end
    for d, v in pairs(p.detail or {}) do
        if not detail_ok[d] or not entier(v, -50, 50) then return nil end
        r.detail[d] = math.floor(v)
    end
    for rayon, id in pairs(p.habits or {}) do
        local h = place_de[id]
        if not h or h.r ~= rayon or (h.qui ~= 'x' and h.qui ~= p.sexe) then return nil end
        r.habits[rayon] = id
    end
    -- Le visage et la peau de base, tels que le jeu les a tirés : illisible pour nous, relu par le même jeu.
    if p.visage ~= nil then
        if type(p.visage) ~= 'string' or #p.visage > 256 or not p.visage:match('^v1:%x+:%x+:%x+$') then return nil end
        r.visage = p.visage
    end
    -- La tenue complète, telle que portée à l'enregistrement : 64 pièces au plus, huit chiffres hexadécimaux chacune.
    if p.tenue ~= nil then
        if type(p.tenue) ~= 'string' or #p.tenue > 512 or #p.tenue % 8 ~= 0 or not p.tenue:match('^%x+$') then return nil end
        r.tenue = p.tenue
    end
    return r
end

-- Deux à vingt-quatre lettres, espaces, traits d'union et apostrophes.
function NOM(n, max)
    if type(n) ~= 'string' or #n > 120 then return nil end
    n = n:gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')
    local long = utf8.len(n)
    if not long or long < 2 or long > (max or 24) then return nil end
    for _, c in utf8.codes(n) do
        local lettre = (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or (c >= 0xC0 and c <= 0x17F and c ~= 0xD7 and c ~= 0xF7)
        if not lettre and c ~= 32 and c ~= 45 and c ~= 39 and c ~= 0x2019 then return nil end
    end
    return n
end

-- La date de naissance : « AAAA-MM-JJ », une date qui existe, et un âge entre 18 et 90 ans. `auj` = { a, m, j }.
AGE_MIN, AGE_MAX = 18, 90
local JOURS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
function AGE(ne, auj)
    local a, m, j = tostring(ne):match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
    a, m, j = tonumber(a), tonumber(m), tonumber(j)
    if not a or m < 1 or m > 12 then return nil end
    local bissextile = a % 4 == 0 and (a % 100 ~= 0 or a % 400 == 0)
    if j < 1 or j > (m == 2 and bissextile and 29 or JOURS[m]) then return nil end
    return auj.a - a - ((auj.m < m or (auj.m == m and auj.j < j)) and 1 or 0)
end
-- « Nationalité … » : toujours au féminin. L'ordre est celui de l'écran.
NATIONS = { 'américaine', 'française', 'belge', 'suisse', 'canadienne', 'algérienne', 'allemande', 'anglaise', 'argentine', 'australienne', 'brésilienne', 'camerounaise', 'chinoise', 'colombienne', 'congolaise',
    'coréenne', 'cubaine', 'dominicaine', 'égyptienne', 'espagnole', 'grecque', 'haïtienne', 'indienne', 'irlandaise', 'italienne', 'ivoirienne', 'jamaïcaine', 'japonaise', 'libanaise', 'malienne', 'marocaine',
    'mexicaine', 'nigériane', 'polonaise', 'portoricaine', 'portugaise', 'roumaine', 'russe', 'sénégalaise', 'tunisienne', 'turque', 'ukrainienne', 'vénézuélienne', 'vietnamienne' }
local nation_ok = {}
for _, n in ipairs(NATIONS) do nation_ok[n] = true end
-- « sacha » devient « Sacha », « émile-jean » « Émile-Jean » ; « d’Arc » ne bouge pas.
function MAJUSCULES(t)
    local function haut(avant, c, suite)
        if suite:sub(1, 1) == "'" or suite:sub(1, 3) == '’' then return avant .. c .. suite end
        return avant .. (#c == 2 and c:sub(1, 1) .. string.char(c:byte(2) - 32) or c:upper()) .. suite
    end
    t = (' ' .. t):gsub('([ %-])(%l)([^ %-]*)', haut):gsub('([ %-])(\195[\160-\190])([^ %-]*)', haut)
    return t:sub(2)
end
-- Rend une identité propre, ou nil et la raison.
function IDENTITE(i, auj)
    if type(i) ~= 'table' then return nil, 'Remplis ton identité.' end
    local prenom, nom = NOM(i.prenom, 16), NOM(i.nom, 20)
    if not prenom then return nil, 'Un prénom de 2 à 16 lettres, sans chiffres.' end
    if not nom then return nil, 'Un nom de 2 à 20 lettres, sans chiffres.' end
    local age = type(i.ne) == 'string' and AGE(i.ne, auj)
    if not age then return nil, 'Cette date de naissance n’existe pas.' end
    if age < AGE_MIN or age > AGE_MAX then return nil, ('Ton personnage doit avoir entre %d et %d ans.'):format(AGE_MIN, AGE_MAX) end
    if not nation_ok[i.nation] then return nil, 'Choisis sa nationalité.' end
    -- Les parents : deux au plus, ou inconnus.
    local parents = {}
    for k = 1, 2 do
        local p = type(i.parents) == 'table' and i.parents[k]
        if p ~= nil and p ~= false and p ~= '' then
            p = NOM(p, 36)
            if not p then return nil, 'Le nom d’un parent : des lettres seulement, ou rien.' end
            parents[#parents + 1] = MAJUSCULES(p)
        end
    end
    return { prenom = MAJUSCULES(prenom), nom = MAJUSCULES(nom), ne = i.ne, nation = i.nation, parents = parents }
end
