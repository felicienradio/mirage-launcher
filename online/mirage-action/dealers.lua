-- Les dealers : quatre bandes, un produit chacune. On achète à l'une, on revend aux autres ou à un passant.
-- L'argent de la rue tient dans un seul compte : si la caisse est vide, plus personne n'achète. Le stock est gardé ici.
local P, R = A.P, ACTION.rue
local BANDE, sacs, stocks, passants = {}, {}, {}, {}
for i, b in ipairs(BANDES) do BANDE[b.cle], b.i = b, i end

local function sac(cle)
    if not sacs[cle] then
        local s, l = {}, A.lire('sac:' .. cle) or {}
        for g in pairs(BANDE) do s[g] = A.entier(l[g], 1, R.sac) end
        sacs[cle] = s
    end
    return sacs[cle]
end
local function porte(cle)
    local n = 0
    for _, x in pairs(sac(cle)) do n = n + x end
    return n
end
local function bouger(cle, g, n)
    local s = sac(cle)
    s[g] = (s[g] or 0) + n
    if s[g] <= 0 then s[g] = nil end
    A.garder('sac:' .. cle, s)
end
-- Ce que la bande a encore à vendre. Une partie revient chaque heure.
local function stock(g)
    local s, t = stocks[g], os.time()
    if not s then
        local l = A.lire('stock:' .. g) or {}
        s = { n = A.entier(l.n, 0, R.stock) or R.stock, q = tonumber(l.q) or t }
        stocks[g] = s
    end
    local h = math.max(0, (t - s.q) // 3600)
    if h > 0 then s.n, s.q = math.min(R.stock, s.n + h * R.reassort), s.q + h * 3600 end
    return s
end
local function sortir(g, n)
    local s = stock(g)
    s.n = s.n - n
    A.garder('stock:' .. g, s)
end

-- Le coin du moment : le même pour tous, et le même après un redémarrage.
local places = A.lire('places') or {}
local function coin(b)
    local i = (os.time() // R.tourne + b.i) % #b.lieux + 1
    local l, e = b.lieux[i], places[b.cle .. i]
    if type(e) == 'table' and tonumber(e.x) and tonumber(e.y) and tonumber(e.z) then
        return { nom = l.nom, x = e.x, y = e.y, z = e.z, exact = true }, i
    end
    return { nom = l.nom, x = l.x, y = l.y, z = l.z, exact = l.z ~= nil }, i
end
local function tableau()
    local l = {}
    for _, b in ipairs(BANDES) do
        local c = coin(b)
        l[b.cle] = { nom = b.nom, modele = b.modele, x = c.x + 0.0, y = c.y + 0.0, z = c.z, exact = c.exact }
    end
    return l
end
local function pres(id, b)
    local p, c = P:ou(id), coin(b)
    if not p then return false end
    if c.exact then return ACTION.distance(p, c) <= R.exact end
    return ACTION.plat(p, c) <= R.portee
end

local function police_a(p, d)
    for _, j in ipairs(A.policiers()) do
        local q = P:ou(j)
        if q and ACTION.plat(p, q) <= d then return true end
    end
    return false
end
-- Quelqu'un a-t-il vu ? Une étoile, et la police en service reçoit l'endroit.
local function risquer(id, part)
    local p = P:ou(id)
    if not p then return end
    if police_a(p, R.oeil) then part = part + R.risque_police end
    if math.random(100) > part then return end
    P:rechercher(id, 1)
    P:dire(id, 'Quelqu’un t’a vu et a appelé la police !')
    for _, j in ipairs(A.policiers()) do
        TriggerClientEvent('metier:alerte', j, 'Vente suspecte', 'Un témoin a vu un échange.', { x = p.x, y = p.y, z = p.z })
    end
end

local function refus(id)
    return A.non(id) or A.policier(id) and 'Pas en service de police.' or not A.a_pied(id) and 'Descends d’abord.' or nil
end
local function chez(id, b)
    if not pres(id, b) then return 'Le dealer n’est pas ici.' end
    if police_a(P:ou(id), R.peur) then return 'La police est trop près : personne ne vend.' end
end
local function acheter(id, g, n)
    local b, cle = BANDE[g], P:cle(id)
    local non = refus(id) or chez(id, b)
    if non then return non end
    if porte(cle) + n > R.sac then return ('Tu portes déjà %d doses sur %d.'):format(porte(cle), R.sac) end
    if stock(g).n < n then return 'Il n’en a plus assez. Reviens plus tard.' end
    if not P:payer(id, R.compte, n * b.prix, 'Achat dans la rue') then return 'Tu n’as pas assez d’argent.' end
    sortir(g, n)
    bouger(cle, g, n)
    risquer(id, R.risque)
    return ('Acheté : %d × %s.'):format(n, b.produit)
end
-- L'argent sort de la caisse de la rue, jamais d'ailleurs. Si le paiement échoue, le produit revient.
local function encaisser(id, cle, g, n, prix)
    if (P:caisse(R.compte) or 0) < prix then return false end
    bouger(cle, g, -n)
    if P:gagner(id, R.compte, prix, 'Vente dans la rue') then return true end
    bouger(cle, g, n)
    return false
end
local function vendre(id, chez_qui, g)
    local b, cle = BANDE[chez_qui], P:cle(id)
    local non = refus(id) or chez(id, b)
    if non then return non end
    if g == chez_qui then return 'Il ne rachète pas son propre produit.' end
    local un = math.floor(BANDE[g].prix * R.rachat)
    local n = math.min(sac(cle)[g] or 0, (P:caisse(R.compte) or 0) // un)
    if (sac(cle)[g] or 0) == 0 then return 'Tu n’en as pas.' end
    if n < 1 or not encaisser(id, cle, g, n, n * un) then return 'Il n’a plus d’argent. Reviens plus tard.' end
    risquer(id, R.risque)
    return ('Vendu : %d × %s pour %s.'):format(n, BANDE[g].produit, P:dollars(n * un))
end
local function passant(id, g)
    local cle, p = P:cle(id), P:ou(id)
    local non = refus(id)
    if non then return non end
    if not sac(cle)[g] then return 'Tu n’en as pas.' end
    local d = passants[cle]
    if d and ACTION.plat(d, p) < R.pas then return 'Change de coin de rue.' end
    if d and os.time() < d.fin then return ('Attends encore %s.'):format(A.duree(d.fin - os.time())) end
    passants[cle] = { x = p.x, y = p.y, fin = os.time() + R.pause_passant }
    local prix = math.floor(BANDE[g].prix * R.passant)
    local oui = math.random(100) <= R.oui and encaisser(id, cle, g, 1, prix)
    risquer(id, R.risque_passant)
    return oui and ('Vendu : %s.'):format(P:dollars(prix)) or 'Ce passant n’en veut pas.'
end
-- Un policier en service fouille la personne recherchée ou arrêtée juste à côté. Les produits sont détruits.
local function fouiller(id)
    if not A.policier(id) then return 'Réservé à la police en service.' end
    local non = A.non(id)
    if non then return non end
    local moi, cible, d = P:ou(id), nil, 3.5
    for _, j in ipairs(A.joueurs()) do
        local p = j ~= id and P:ou(j)
        if p and ACTION.distance(moi, p) <= d and (P:empeche(j) or P:etoiles(j) > 0) then cible, d = j, ACTION.distance(moi, p) end
    end
    if not cible then return 'Personne à fouiller ici.' end
    local cle = P:cle(cible)
    local n = porte(cle)
    sacs[cle] = {}
    A.garder('sac:' .. cle, sacs[cle])
    P:dire(cible, 'La police t’a fouillé.')
    return n > 0 and ('Saisi : %d doses.'):format(n) or 'Rien trouvé.'
end

-- ---------------------------------------------------------------- l'appli
local function page(id, message)
    local cle, blocs = P:cle(id), {}
    local function b(x) blocs[#blocs + 1] = x end
    if message then b{ t = 'texte', texte = message } end
    if A.policier(id) then
        b{ t = 'titre', texte = 'Police' }
        b{ t = 'bouton', texte = 'Fouiller la personne', action = 'fouiller' }
    end
    for _, x in ipairs(BANDES) do
        if pres(id, x) then
            b{ t = 'titre', texte = x.nom }
            b{ t = 'ligne', titre = x.produit, sous = ('Il lui en reste %d'):format(stock(x.cle).n), fin = P:dollars(x.prix) }
            b{ t = 'bouton', texte = 'Acheter 1', action = 'acheter', valeur = x.cle .. ':1', genre = 'vert' }
            b{ t = 'bouton', texte = 'Acheter 5', action = 'acheter', valeur = x.cle .. ':5', genre = 'vert' }
            for _, y in ipairs(BANDES) do
                if y ~= x and sac(cle)[y.cle] then
                    b{ t = 'ligne', titre = 'Vendre : ' .. y.produit, sous = 'Tout ce que tu as', fin = P:dollars(math.floor(y.prix * R.rachat)), action = 'vendre', valeur = x.cle .. ':' .. y.cle }
                end
            end
            if P:admin(id) then b{ t = 'ligne', titre = 'Placer ce dealer ici', sous = 'Admin', action = 'placer', valeur = x.cle } end
        end
    end
    b{ t = 'titre', texte = ('Sur toi : %d sur %d'):format(porte(cle), R.sac) }
    for _, x in ipairs(BANDES) do
        local n = sac(cle)[x.cle]
        if n then b{ t = 'ligne', titre = x.produit, sous = 'Proposer à un passant', fin = '× ' .. n, action = 'passant', valeur = x.cle } end
    end
    if porte(cle) == 0 then b{ t = 'vide', texte = 'Rien.' } else b{ t = 'bouton', texte = 'Tout jeter', action = 'jeter', genre = 'rouge' } end
    b{ t = 'titre', texte = 'Où ils traînent' }
    for _, x in ipairs(BANDES) do b{ t = 'ligne', titre = x.nom, sous = coin(x).nom, fin = 'GPS', action = 'gps', valeur = x.cle } end
    b{ t = 'texte', texte = 'Chaque bande rachète les produits des autres. La police peut te voir.' }
    P:montrer(id, 'rue', { titre = 'La rue', blocs = blocs })
end
A.appli({ cle = 'rue', nom = 'La rue', couleurs = '#ff8a5c,#8a2f5e', icone = 'M4 3h7v18H4zM13 8h7v13h-7zM6 6h3v2H6zm0 4h3v2H6zm0 4h3v2H6zm9-3h3v2h-3zm0 4h3v2h-3z' }, function(id, action, valeur)
    if action == 'ouvrir' then return page(id) end
    if A.trop_tot(id, 'rue', 400) then return end
    local a, c = tostring(valeur):match('^(%l+):?(%w*)$')
    if action == 'fouiller' then return page(id, fouiller(id)) end
    if action == 'jeter' then
        local cle = P:cle(id)
        sacs[cle] = {}
        A.garder('sac:' .. cle, sacs[cle])
        return page(id, 'Tu as tout jeté.')
    end
    if not BANDE[a] then return end
    if action == 'acheter' then
        local n = c == '1' and 1 or c == '5' and 5
        if n then page(id, acheter(id, a, n)) end
    elseif action == 'vendre' then
        if BANDE[c] then page(id, vendre(id, a, c)) end
    elseif action == 'passant' then page(id, passant(id, a))
    elseif action == 'gps' then A.gps(id, coin(BANDE[a]))
    elseif action == 'placer' and P:admin(id) and pres(id, BANDE[a]) then
        local p, _, i = P:ou(id), coin(BANDE[a])
        places[a .. i] = { x = p.x, y = p.y, z = p.z }
        A.garder('places', places)
        TriggerClientEvent('action:dealers', -1, tableau())
        page(id, 'Il sera ici, exactement.')
    end
end)

RegisterNetEvent('action:dealers:demande', function()
    local id = tonumber(source)
    if id and not A.trop_tot(id, 'dealers', 5000) then TriggerClientEvent('action:dealers', id, tableau()) end
end)
local tour, apport = os.time() // R.tourne, tonumber(GetResourceKvpString('apport') or nil) or 0
A.secondes[#A.secondes + 1] = function(t)
    if t // R.tourne ~= tour then
        tour = t // R.tourne
        TriggerClientEvent('action:dealers', -1, tableau())
    end
    if t - apport >= 86400 then
        apport = t
        SetResourceKvp('apport', tostring(t))
        local reste, rue = P:caisse(R.source) or 0, P:caisse(R.compte) or 0
        local n = math.floor(math.min(R.apport, reste - R.garde, R.plafond - rue))
        if n > 0 then P:virer(R.source, R.compte, n, 'Clients de la rue') end
    end
end
