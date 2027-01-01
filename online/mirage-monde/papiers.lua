-- Nationalité, visas, contrôle aux postes et dans les ports, passages irréguliers, douane.
local P = exports['mirage-online']
local passages, moyens, sanctions, transit, arretes = {}, {}, {}, {}, {}

-- A-t-il le droit d'être dans ce pays ? Rend aussi pourquoi.
function S.en_regle(cle, pays)
    local g, p = S.gens(cle), PAYS[pays]
    if not p or not p.controle or not p.visa then return true, 'libre' end
    if g.pays == pays then return true, 'citoyen' end
    if (g.visas[pays] or 0) > os.time() then return true, 'visa' end
    return false
end
exports('en_regle', function(id, pays)
    local cle = P:cle(id)
    return cle and S.en_regle(cle, pays or S.pays_de(id) or '') and true or false
end)
-- Un passage que le serveur a voulu (avion, prison) : pas de contrôle à l'arrivée.
function S.laisser(id, secondes) transit[id] = os.time() + (secondes or 60) end
exports('laisser_passer', function(id, secondes) S.laisser(tonumber(id), math.min(600, tonumber(secondes) or 60)) end)

local function irregulier(id, pays) local x = passages[id] return x and x.pays == pays and x.sanction or false end
function S.prix_visa(id, pays)
    local n = S.loi(pays, 'visa')
    return irregulier(id, pays) and n * MONDE.amende_visa or n
end
function S.prendre_visa(id, pays)
    local cle, p = P:cle(id), PAYS[pays]
    if not cle or not p then return false, 'Pays inconnu.' end
    if not p.visa then return false, 'Ce pays ne demande pas de visa.' end
    local g = S.gens(cle)
    if g.pays == pays then return false, 'C’est ton pays : pas besoin de visa.' end
    if (g.visas[pays] or 0) - os.time() > 86400 then return false, 'Ton visa est encore bon.' end
    local n = S.prix_visa(id, pays)
    if n > 0 and not P:payer(id, S.compte(pays), n, 'Visa : ' .. p.nom) then return false, ('Il te faut %s.'):format(P:dollars(n)) end
    g.visas[pays] = os.time() + MONDE.visa
    if g.irr == pays then g.irr = nil end
    S.garder_gens(cle)
    if passages[id] and passages[id].pays == pays then passages[id].fin = nil passages[id].sanction = nil end
    return true, ('Visa pour %s : %s.'):format(p.le, S.duree(MONDE.visa))
end
-- Le premier choix est gratuit ; ensuite, on paie et on attend.
function S.changer_pays(id, pays)
    local cle, p = P:cle(id), PAYS[pays]
    if not cle or not p then return false, 'Pays inconnu.' end
    local g, r = S.gens(cle), MONDE.naturaliser
    if g.pays == pays and g.choisi then return false, 'C’est déjà ton pays.' end
    if S.a_un_mandat and S.a_un_mandat(cle) then return false, 'Quitte d’abord ta fonction.' end
    if g.choisi then
        local reste = g.choisi + r.attente - os.time()
        if reste > 0 then return false, ('Encore %s avant de changer de pays.'):format(S.duree(reste)) end
        if not P:payer(id, S.compte(pays), r.prix, 'Naturalisation : ' .. p.nom) then return false, ('Il te faut %s.'):format(P:dollars(r.prix)) end
    end
    if g.pays ~= pays then g.depuis = os.time() end
    g.pays, g.choisi = pays, os.time()
    if g.irr == pays then g.irr = nil end
    S.garder_gens(cle)
    if passages[id] and passages[id].pays == pays then passages[id].fin = nil passages[id].sanction = nil end
    return true, ('Tu es maintenant citoyen %s.'):format(p.de)
end

-- ------------------------------------------------------------ postes et ports
function S.poste_pres(p, m)
    for _, x in ipairs(POSTES) do if S.pres(p, x.x, x.y, m or MONDE.poste) then return x end end
end
-- La douane demande le sac au pont (voir BRANCHEMENTS.md). Sans lui, elle ne fait rien.
local function douane(id, pays)
    if S.essai('en_service', id) then return end -- l'arme de service ne se déclare pas
    local sac = S.essai('sac', id)
    if type(sac) ~= 'table' then return end
    local regle, valeur, pris = S.loi(pays, 'armes'), 0, 0
    for _, o in ipairs(sac) do
        local n, prix = math.floor(tonumber(o.n) or 0), tonumber(o.prix) or 0
        if o.arme and n > 0 then
            if regle == 'interdites' then
                if S.essai('retirer', id, o.cle, n) then pris = pris + n end
            elseif regle == 'permis' then valeur = valeur + n * prix end
        end
    end
    if pris > 0 then return P:dire(id, ('Douane %s : les armes sont interdites ici. %d objet(s) saisi(s).'):format(PAYS[pays].de, pris)) end
    local n = math.floor(valeur * MONDE.douane / 100)
    if n > 0 then
        if P:payer(id, S.compte(pays), n, 'Douane : ' .. PAYS[pays].nom) then P:dire(id, ('Douane : %s pour les armes de ton sac.'):format(P:dollars(n)))
        else P:dire(id, 'Douane : tu n’as pas de quoi payer. L’agent te laisse passer cette fois.') end
    end
end
local function controler(id, cle, x, poste)
    if x.demande then return end
    x.demande = true
    if S.en_regle(cle, x.pays) then
        x.vu, x.fin = true, nil
        P:dire(id, ('%s : papiers en règle.'):format(poste.nom))
        return douane(id, x.pays)
    end
    local n = S.prix_visa(id, x.pays)
    P:demander(id, { titre = poste.nom, texte = ('Il te faut un visa pour %s : %s, valable %s.'):format(PAYS[x.pays].le, P:dollars(n), S.duree(MONDE.visa)), oui = 'Payer', non = 'Refuser', duree = 30 }, function(oui)
        -- Le temps de répondre, il a pu partir ou changer de personnage.
        if passages[id] ~= x or P:cle(id) ~= cle then return end
        if not oui then return P:dire(id, 'Sans visa, fais demi-tour.') end
        if not S.poste_pres(P:ou(id), MONDE.poste * 1.5) then return P:dire(id, 'Tu es trop loin du poste.') end
        local ok, texte = S.prendre_visa(id, x.pays)
        P:dire(id, texte)
        if ok then x.vu = true douane(id, x.pays) end
    end)
end

-- Le jeu dit s'il est en bateau. Un menteur n'y gagne que trois minutes de sursis.
RegisterNetEvent('monde:moyen', function(m)
    local id = tonumber(source)
    if not S.trop_vite(id, 'moyen', 500) then moyens[id] = m == 'mer' and 'mer' or 'terre' end
end)
S.quand('passage', function(id, cle, avant, apres, p)
    passages[id] = nil
    local g, t = S.gens(cle), os.time()

    if g.irr and g.irr ~= apres then g.irr = nil S.garder_gens(cle) end
    if not PAYS[apres].controle then return end
    local x = { pays = apres, q = t }
    passages[id] = x
    if P:empeche(id) or (arretes[id] or 0) > t or (transit[id] or 0) > t then x.vu = true return end
    -- Il arrive en ville : l'endroit où il réapparaît n'est pas un passage de frontière. Sauf s'il était déjà là sans papiers.
    if not avant and g.irr ~= apres then x.vu = true return end
    if S.en_regle(cle, apres) then return end
    local sursis = MONDE.sursis[moyens[id] or 'terre']
    x.fin, g.irr = t + sursis, apres
    S.garder_gens(cle)
    if S.poste_pres(p) then return end -- le poste va lui parler
    P:prevenir(id, 'pays', 'Passage sans papiers', ('Tu as %s pour prendre un visa ou repartir.'):format(S.duree(sursis)))
end)
S.quand('seconde', function(t)
    for _, j in ipairs(GetPlayers()) do
        local id = tonumber(j)
        local ok, empeche = pcall(function() return P:empeche(id) end)
        if ok and empeche then arretes[id] = t + 90 end -- prison, hôpital : on ne choisit pas où l'on se réveille
    end
    for id, x in pairs(passages) do
        local cle, p = P:cle(id), P:ou(id)
        if cle and p then
            if not x.vu and S.pays_de(id) == x.pays then
                local poste = S.poste_pres(p)
                if poste then controler(id, cle, x, poste) end
            end
            if x.fin and S.en_regle(cle, x.pays) then x.fin = nil end
            if x.fin and t >= x.fin then
                x.fin, x.sanction = nil, true
                local k = cle .. x.pays
                if not sanctions[k] or t - sanctions[k] >= MONDE.encore then
                    sanctions[k] = t
                    P:rechercher(id, MONDE.recherche)
                    P:dire(id, ('Passage irrégulier : la police %s te cherche.'):format(PAYS[x.pays].de))
                end
            end
        end
    end
end)
S.quand('depart', function(id) passages[id], moyens[id], transit[id], arretes[id] = nil, nil, nil, nil end)

function S.papiers(id)
    local cle = P:cle(id)
    if not cle then return end
    local g, v = S.gens(cle), {}
    for _, p in ipairs(ORDRE_PAYS) do if (g.visas[p] or 0) > os.time() then v[#v + 1] = { pays = p, nom = PAYS[p].nom, fin = g.visas[p] } end end
    return { pays = g.pays, nom = PAYS[g.pays].nom, habitant = PAYS[g.pays].habitant, visas = v }
end
exports('papiers', function(id) return S.papiers(tonumber(id)) end) -- pour la carte d'identité
