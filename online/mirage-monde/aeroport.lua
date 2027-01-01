-- Les avions de ligne : billets, papiers, embarquement, départ à l'heure, arrivée. Personne ne pilote.
local P = exports['mirage-online']
local CAISSE = 'e:aeroport'
local vols = S.lire('vols') or {}      -- [« vice>mariana@heure »] = { t, de, a, gens = { [cle] = { prix, abord } } }
local rendre = S.lire('a_rendre') or {} -- [cle] = dollars dus à quelqu'un qui n'est pas en ville
local en_vol = {}                       -- [joueur] = { cle, a, prix, fin }
local function garder() S.garder('vols', next(vols) and vols or nil) S.garder('a_rendre', next(rendre) and rendre or nil) end

local rang = {}
for i, p in ipairs(ORDRE_PAYS) do rang[p] = i - 1 end
-- Les départs tombent toujours aux mêmes minutes, sans rien garder.
function S.departs(de, a, n)
    local pas = VOLS.toutes // 4
    local dec, t, l = ((rang[a] - rang[de]) % 4) * pas, os.time(), {}
    local x = (t - dec) // VOLS.toutes * VOLS.toutes + dec
    while #l < n do if x > t then l[#l + 1] = x end x = x + VOLS.toutes end
    return l
end
local function vol_id(de, a, t) return ('%s>%s@%d'):format(de, a, t) end
function S.prix_vol(de, a)
    local x, y = AEROPORTS[de], AEROPORTS[a]
    local km = math.sqrt((x.x - y.x) ^ 2 + (x.y - y.y) ^ 2) / 1000
    return math.floor((VOLS.prix + km * VOLS.par_km) / 10 + 0.5) * 10
end
function S.places(de, a, t)
    local v, n = vols[vol_id(de, a, t)], 0
    if v then for _ in pairs(v.gens) do n = n + 1 end end
    return VOLS.places - n
end
function S.billet(cle)
    for k, v in pairs(vols) do if v.gens[cle] then return v, v.gens[cle], k end end
end
-- Rembourser prend toujours dans la caisse de l'aéroport : l'argent n'est jamais créé.
local function rembourser(cle, n, motif)
    local id = P:qui(cle)
    if id and P:caisse(CAISSE) >= n and P:gagner(id, CAISSE, n, motif) then
        P:prevenir(id, 'pays', 'Billet remboursé', P:dollars(n))
    else rendre[cle] = (rendre[cle] or 0) + n end
end
function S.acheter_billet(id, a, t)
    local cle, de = P:cle(id), S.pays_de(id)
    t = math.tointeger(tonumber(t) or 0)
    if not cle or not AEROPORTS[a] or not de or a == de or not t then return false, 'Vol inconnu.' end
    local bon = false
    for _, x in ipairs(S.departs(de, a, VOLS.affiches)) do bon = bon or x == t end
    if not bon then return false, 'Ce vol n’est plus en vente.' end
    if S.billet(cle) then return false, 'Tu as déjà un billet.' end
    if en_vol[id] then return false, 'Tu es en vol.' end
    if S.places(de, a, t) <= 0 then return false, 'Ce vol est complet.' end
    if not S.en_regle(cle, a) then return false, ('Il te faut un visa pour %s.'):format(PAYS[a].le) end
    local n, k = S.prix_vol(de, a), vol_id(de, a, t)
    if not P:payer(id, CAISSE, n, 'Billet : ' .. AEROPORTS[a].nom) then return false, ('Il te faut %s.'):format(P:dollars(n)) end
    vols[k] = vols[k] or { t = t, de = de, a = a, gens = {} }
    vols[k].gens[cle] = { prix = n }
    garder()
    return true, ('Billet pris. Sois à %s avant le départ.'):format(AEROPORTS[de].nom)
end
function S.annuler_billet(id)
    local cle = P:cle(id)
    local v, b, k = S.billet(cle)
    if not v then return false, 'Pas de billet.' end
    if b.abord or os.time() >= v.t - VOLS.embarquement then return false, 'L’embarquement a commencé.' end
    v.gens[cle] = nil
    if not next(v.gens) then vols[k] = nil end
    rembourser(cle, b.prix, 'Billet annulé')
    garder()
    return true, 'Billet annulé.'
end
local function pret(id, cle, v) -- peut-il monter, et rester à bord jusqu'au départ ?
    local ae = AEROPORTS[v.de]
    if not S.pres(P:ou(id), ae.x, ae.y, VOLS.rayon) then return false, ('Va à l’aéroport : %s.'):format(ae.nom) end
    if P:empeche(id) then return false, 'Pas maintenant.' end
    if P:en_service(id) then return false, 'Finis d’abord ton service.' end
    if P:etoiles(id) > 0 then return false, 'La police te cherche : embarquement refusé.' end
    local ok, auto = pcall(GetVehiclePedIsIn, GetPlayerPed(id), false)
    if ok and auto and auto ~= 0 then return false, 'Descends de ton véhicule.' end
    if not S.en_regle(cle, v.a) then return false, ('Papiers refusés : il te faut un visa pour %s.'):format(PAYS[v.a].le) end
    return true
end
function S.embarquer(id)
    local cle = P:cle(id)
    local v, b = S.billet(cle)
    if not v then return false, 'Pas de billet.' end
    if b.abord then return false, 'Tu es déjà à bord.' end
    local reste = v.t - os.time()
    if reste > VOLS.embarquement then return false, ('Embarquement dans %s.'):format(S.duree(reste - VOLS.embarquement)) end
    if reste <= 0 then return false, 'L’avion est parti.' end
    local ok, non = pret(id, cle, v)
    if not ok then return false, non end
    b.abord = true
    garder()
    TriggerClientEvent('monde:embarque', id, { de = AEROPORTS[v.de].nom, a = AEROPORTS[v.a].nom, pays = PAYS[v.a].nom, reste = reste, nom = P:nom(id) })
    return true, 'Bon voyage ! Reste dans l’aéroport jusqu’au départ.'
end
local function partir(k, v)
    vols[k] = nil -- d'abord : une panne au mauvais moment ne fait pas partir deux fois
    garder()
    for cle, b in pairs(v.gens) do
        local id = P:qui(cle)
        local ok, non = false, 'Tu as manqué ton avion.'
        if id and b.abord then ok, non = pret(id, cle, v) end
        local part = math.floor(b.prix * VOLS.part_pays / 100)
        if ok then
            local ae = AEROPORTS[v.a]
            en_vol[id] = { cle = cle, a = v.a, prix = b.prix, part = part, de = v.de, fin = os.time() + VOLS.duree + 45 }
            S.laisser(id, VOLS.duree + 60)
            TriggerClientEvent('monde:vol', id, { x = ae.x, y = ae.y, z = ae.z, a = ae.nom, pays = PAYS[v.a].nom, duree = VOLS.duree })
        else
            if part > 0 then P:virer(CAISSE, S.compte(v.de), part, 'Taxe d’aéroport') end
            if id then
                TriggerClientEvent('monde:embarque', id, false)
                P:dire(id, non .. ' Le billet est perdu.')
            end
        end
    end
end
-- Le serveur était arrêté à l'heure du départ : le vol est annulé, on rend l'argent.
do
    local t = os.time()
    for k, v in pairs(vols) do
        if v.t <= t then
            for cle, b in pairs(v.gens) do rendre[cle] = (rendre[cle] or 0) + b.prix end
            vols[k] = nil
        end
    end
    garder()
end
S.quand('seconde', function(t)
    local prets = {}
    for k, v in pairs(vols) do if t >= v.t then prets[#prets + 1] = k end end
    for _, k in ipairs(prets) do partir(k, vols[k]) end
    for id, x in pairs(en_vol) do
        local ae, p = AEROPORTS[x.a], P:ou(id)
        -- Le jeu le pose sur la route la plus proche : on accepte 400 m.
        if S.pres(p, ae.x, ae.y, 400) then
            en_vol[id] = nil
            if x.part > 0 then P:virer(CAISSE, S.compte(x.de), x.part, 'Taxe d’aéroport') end
        elseif t >= x.fin then -- il n'est jamais arrivé : billet rendu, papiers de vol repris
            en_vol[id] = nil
            S.laisser(id, 0)
            rembourser(x.cle, x.prix, 'Vol annulé')
            garder()
        end
    end
end)
S.quand('depart', function(id)
    local x = en_vol[id]
    en_vol[id] = nil
    if x then rendre[x.cle] = (rendre[x.cle] or 0) + x.prix garder() end
end)
S.quand('arrivee', function(_, cle)
    local n = rendre[cle]
    if not n then return end
    rendre[cle] = nil
    rembourser(cle, n, 'Vol annulé')
    garder()
end)
S.quand('efface', function(cle)
    rendre[cle] = nil
    local v, _, k = S.billet(cle)
    if v then v.gens[cle] = nil if not next(v.gens) then vols[k] = nil end end
    garder()
end)
