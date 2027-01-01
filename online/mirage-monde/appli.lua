-- L'appli « Mon pays » : une page par sujet. Un clic ne porte qu'un petit choix ; chaque fonction revérifie tout.
local P = exports['mirage-online']
local pages, ou = {}, {}
local function declarer()
    P:appli{ cle = 'pays', nom = 'Mon pays', couleurs = '#7c5cff,#2b1a6b', icone = 'M5 21V4h1.5l1 1.5H19l-2.5 4 2.5 4H7V21z' }
end
declarer()
AddEventHandler('onResourceStart', function(r) if r == 'mirage-online' then SetTimeout(1000, declarer) end end)

local function titre(b, t) b[#b + 1] = { t = 'titre', texte = t } end
local function texte(b, t) b[#b + 1] = { t = 'texte', texte = t } end
local function vide(b, t) b[#b + 1] = { t = 'vide', texte = t } end
local function ligne(b, t, sous, fin, action, valeur) b[#b + 1] = { t = 'ligne', titre = t, sous = sous, fin = fin, action = action, valeur = valeur } end
local function bouton(b, t, action, valeur, genre) b[#b + 1] = { t = 'bouton', texte = t, action = action, valeur = valeur, genre = genre } end
local function heure(t) return os.date('!%H:%M', t + S.decalage(t) * 3600) end

function pages.accueil(id, cle, b)
    local g, la = S.gens(cle), S.pays_de(id)
    if not g.choisi then
        texte(b, 'Choisis ton pays. Le premier choix est gratuit.')
        return pages.choix(id, cle, b)
    end
    if la then
        local m = S.meteo(la)
        ligne(b, 'Tu es ici', PAYS[la].nom, m.degres .. ' °C', 'temps')
    end
    ligne(b, 'Papiers et visas', PAYS[g.pays].nom, nil, 'papiers')
    ligne(b, 'Travail', NOMS_METIERS[P:metier(id)] or 'Sans contrat', nil, 'travail')
    ligne(b, 'Pouvoir et lois', PAYS[g.pays].regime, nil, 'pouvoir')
    ligne(b, 'Avions', 'Billets et embarquement', nil, 'avions')
    if P:admin(id) then ligne(b, 'Admin', 'Nommer un dirigeant', nil, 'admin') end
end
function pages.choix(_, cle, b)
    local g = S.gens(cle)
    for _, p in ipairs(ORDRE_PAYS) do
        if not (g.choisi and g.pays == p) then ligne(b, PAYS[p].nom, PAYS[p].texte, g.choisi and P:dollars(MONDE.naturaliser.prix) or 'Choisir', 'devenir', p) end
    end
end
function pages.papiers(id, cle, b)
    local g = S.gens(cle)
    titre(b, 'Nationalité')
    ligne(b, PAYS[g.pays].habitant, PAYS[g.pays].nom)
    bouton(b, 'Changer de pays', 'choix')
    titre(b, 'Visas')
    for _, p in ipairs(ORDRE_PAYS) do
        if p ~= g.pays then
            local fin = (g.visas[p] or 0) - os.time()
            if not PAYS[p].visa then ligne(b, PAYS[p].nom, 'Entrée libre', 'Libre')
            elseif fin > 0 then ligne(b, PAYS[p].nom, 'Encore ' .. S.duree(fin), 'Bon')
            else ligne(b, PAYS[p].nom, 'Visa de ' .. S.duree(MONDE.visa), P:dollars(S.prix_visa(id, p)), 'visa', p) end
        end
    end
end
function pages.travail(id, cle, b)
    local m, d = P:metier(id), S.demande_de(cle)
    if NOMS_METIERS[m] then
        local p, v = S.affectation(cle, m)
        ligne(b, NOMS_METIERS[m], v or PAYS[p].nom)
        texte(b, 'Tu ne travailles que dans ce pays.')
        if d then
            ligne(b, 'Demande en cours', d.ville or PAYS[d.pays].nom)
            bouton(b, 'Annuler la demande', 'transfert_non', nil, 'rouge')
        else
            titre(b, 'Demander un transfert')
            for _, x in ipairs(ORDRE_PAYS) do
                if m == 'police' then
                    for _, ville in ipairs(PAYS[x].police and PAYS[x].villes or {}) do if ville ~= v then ligne(b, ville, PAYS[x].nom, nil, 'transfert', x .. '|' .. ville) end end
                elseif x ~= p then ligne(b, PAYS[x].nom, nil, nil, 'transfert', x) end
            end
        end
    else vide(b, 'Trouve d’abord un métier.') end
    local l = S.transferts_pour(cle)
    if #l > 0 then titre(b, 'On veut rejoindre ta ville') end
    for _, x in ipairs(l) do
        ligne(b, x.d.nom, x.d.ville)
        bouton(b, 'Accepter', 'repondre_oui', x.d.q .. '|' .. x.d.nom, 'vert')
        bouton(b, 'Refuser', 'repondre_non', x.d.q .. '|' .. x.d.nom, 'rouge')
    end
end
function pages.pouvoir(id, cle, b)
    local p = S.gens(cle).pays
    local e, x = S.etat(p), PAYS[p]
    texte(b, x.texte)
    if x.dirigeant then ligne(b, x.dirigeant, e.chef and e.chef.nom or 'Personne') end
    if x.regime == 'Royaume' then ligne(b, 'Premier ministre', e.premier and e.premier.nom or 'Personne') end
    if #e.assemblee > 0 then
        titre(b, 'Assemblée')
        for _, d in ipairs(e.assemblee) do ligne(b, d.nom) end
    end
    if x.dirigeant then ligne(b, 'Caisse du pays', nil, P:dollars(P:caisse(S.compte(p)))) end
    if #x.scrutins > 0 then ligne(b, 'Élections', ({ candidatures = 'Candidatures ouvertes', vote = 'Vote ouvert' })[S.phase(p)] or 'Pas en ce moment', nil, 'elections') end
    ligne(b, 'Lois', nil, nil, 'lois')
    if x.police then ligne(b, 'Police des villes', nil, nil, 'police') end
    if x.coup then ligne(b, 'Coup d’État', S.coup(p) and 'En cours' or nil, nil, 'coup') end
    if S.gouverne(cle, p) then
        titre(b, 'Verser aux services publics')
        for i, n in ipairs(MONDE.versement) do bouton(b, P:dollars(n), 'verser', i) end
    end
    if S.a_un_mandat(cle) then bouton(b, 'Quitter ma fonction', 'demission', nil, 'rouge') end
end
function pages.lois(_, cle, b)
    local p = S.gens(cle).pays
    local e, peut = S.etat(p), S.peut_proposer(cle, p)
    for _, l in ipairs(ORDRE_LOIS) do ligne(b, LOIS[l].nom, nil, S.dire_loi(l, S.loi(p, l)), peut and 'loi' or nil, peut and l or nil) end
    if #e.projets > 0 then titre(b, 'Projets') end
    local role = S.role(cle, p)
    for _, x in ipairs(e.projets) do
        local pour, contre = S.compter(p, x)
        ligne(b, LOIS[x.l].nom .. ' : ' .. S.dire_loi(x.l, x.v), 'Par ' .. x.nom, x.voix[cle] and 'Voté' or ('%d / %d'):format(pour, contre))
        if (role == 'depute' and not x.voix[cle]) or (role == 'chef' and PAYS[p].regime == 'Royaume') then
            bouton(b, 'Pour', 'loi_oui', x.n, 'vert')
            bouton(b, 'Contre', 'loi_non', x.n, 'rouge')
        end
    end
end
function pages.loi(_, cle, b, l)
    if not LOIS[l] then return vide(b, 'Loi inconnue.') end
    local v = S.loi(S.gens(cle).pays, l)
    for i, c in ipairs(LOIS[l].choix) do
        if c == v then ligne(b, S.dire_loi(l, c), nil, 'Actuel') else ligne(b, S.dire_loi(l, c), nil, 'Choisir', 'proposer', l .. '|' .. i) end
    end
end
function pages.elections(_, cle, b)
    local p = S.gens(cle).pays
    local e = S.etat(p)
    local ph, fin = S.phase(p)
    if ph == 'candidatures' then texte(b, 'Candidatures encore ' .. S.duree(fin - os.time()) .. '.')
    elseif ph == 'vote' then texte(b, 'Vote secret, encore ' .. S.duree(fin - os.time()) .. '.') end
    for _, s in ipairs(ph and ph ~= 'fini' and PAYS[p].scrutins or {}) do
        titre(b, s.nom)
        local fait = ph == 'vote' and S.a_vote(cle, p, s.cle)
        local l = S.candidats(p, s.cle)
        for i, c in ipairs(l) do ligne(b, c.nom, c.texte, ph == 'vote' and not fait and 'Voter' or nil, ph == 'vote' and not fait and 'voter' or nil, s.cle .. '|' .. i) end
        if #l == 0 then vide(b, 'Aucun candidat.') end
        if fait then texte(b, 'Tu as voté.') end
        if ph == 'candidatures' then bouton(b, 'Me présenter', 'candidat', s.cle, 'vert') end
    end
    if ph == 'candidatures' then
        b[#b + 1] = { t = 'champ', cle = 'programme', texte = 'Ton programme', max = 120 }
        bouton(b, 'Retirer ma candidature', 'candidat_non', nil, 'rouge')
    end
    if e.resultat and #e.resultat > 0 then
        titre(b, 'Dernier résultat')
        for _, r in ipairs(e.resultat) do ligne(b, r.nom, r.s, r.voix .. ' voix') end
    elseif not ph then vide(b, 'Pas d’élection en ce moment.') end
end
function pages.police(_, cle, b)
    local p = S.gens(cle).pays
    local peut = S.gouverne(cle, p)
    for _, v in ipairs(PAYS[p].villes) do
        local c = S.etat(p).police[v]
        ligne(b, v, c and 'Chef : ' .. c.nom or 'Pas de chef', nil, peut and 'police_ville' or nil, peut and v or nil)
    end
end
local function citoyens(p, f)
    local l = {}
    for _, j in ipairs(GetPlayers()) do
        j = tonumber(j)
        if P:cle(j) and S.nationalite(j) == p and (not f or f(j)) then l[#l + 1] = j end
    end
    table.sort(l)
    return l
end
function pages.police_ville(_, cle, b, v)
    local p = S.gens(cle).pays
    if not S.gouverne(cle, p) or not S.a_ville(p, v) then return vide(b, 'Tu n’as pas ce pouvoir.') end
    titre(b, 'Chef de la police : ' .. v)
    local l = citoyens(p, function(j) return P:metier(j) == 'police' end)
    for _, j in ipairs(l) do ligne(b, P:nom(j), nil, 'Nommer', 'police_oui', v .. '|' .. j) end
    if #l == 0 then vide(b, 'Aucun policier du pays en ville.') end
    if S.chef_de(p, v) then bouton(b, 'Retirer le chef', 'police_non', v, 'rouge') end
end
function pages.coup(_, cle, b)
    local p = S.gens(cle).pays
    if not PAYS[p].coup then return vide(b, 'Pas ici.') end
    local c, r = S.coup(p), MONDE.coup
    if c then
        texte(b, ('%s veut le pouvoir. Lieu : %s.'):format(c.nom, PAYS[p].coup.nom))
        b[#b + 1] = { t = 'jauge', titre = 'Coup d’État', valeur = math.floor(100 * c.tenu / r.tenir) }
        ligne(b, 'Sur place', 'Pour / contre', ('%d / %d'):format(c.n and c.n.coup or 0, c.n and c.n.ordre or 0))
        if not c.camps[cle] then
            bouton(b, 'Soutenir', 'camp_coup', nil, 'rouge')
            bouton(b, 'Défendre le pouvoir', 'camp_ordre', nil, 'vert')
        end
    else
        texte(b, ('Lieu : %s. Il faut %d personnes, plus que la défense, pendant %s. Prix : %s.'):format(PAYS[p].coup.nom, r.soutiens, S.duree(r.tenir), P:dollars(r.prix)))
        bouton(b, 'Lancer le coup d’État', 'coup_oui', nil, 'rouge')
    end
end
function pages.temps(_, _, b)
    texte(b, 'Il est ' .. heure(os.time()) .. ', comme en vrai.')
    for _, p in ipairs(ORDRE_PAYS) do
        local m = S.meteo(p)
        ligne(b, PAYS[p].nom, m.nom, m.degres .. ' °C')
    end
end
function pages.avions(id, cle, b)
    local v, x = S.billet(cle)
    if v then
        titre(b, 'Ton billet')
        ligne(b, AEROPORTS[v.a].nom, 'Départ de ' .. AEROPORTS[v.de].nom, heure(v.t))
        if x.abord then texte(b, 'Tu es à bord. Reste dans l’aéroport jusqu’au départ.')
        elseif v.t - os.time() > VOLS.embarquement then
            texte(b, 'Embarquement à ' .. heure(v.t - VOLS.embarquement) .. '.')
            bouton(b, 'Annuler le billet', 'billet_non', nil, 'rouge')
        else bouton(b, 'Embarquer', 'embarquer', nil, 'vert') end
        return
    end
    local de = S.pays_de(id)
    if not de then return vide(b, 'Aucun aéroport ici.') end
    texte(b, 'Départs de ' .. AEROPORTS[de].nom .. '.')
    for _, a in ipairs(ORDRE_PAYS) do
        if a ~= de then
            titre(b, PAYS[a].nom)
            for _, t in ipairs(S.departs(de, a, VOLS.affiches)) do ligne(b, heure(t), ('%d places'):format(S.places(de, a, t)), P:dollars(S.prix_vol(de, a)), 'billet', a .. '|' .. t) end
        end
    end
end
function pages.admin(id, _, b)
    if not P:admin(id) then return vide(b, 'Réservé aux admins.') end
    for _, p in ipairs(ORDRE_PAYS) do
        if PAYS[p].nomme then
            titre(b, PAYS[p].dirigeant .. ' ' .. PAYS[p].de)
            local l = citoyens(p)
            for _, j in ipairs(l) do ligne(b, P:nom(j), nil, 'Nommer', 'nommer', p .. '|' .. j) end
            if #l == 0 then vide(b, 'Aucun citoyen en ville.') end
        end
    end
end

local NOMS = { accueil = 'Mon pays', choix = 'Changer de pays', papiers = 'Papiers', travail = 'Travail', pouvoir = 'Pouvoir', lois = 'Lois', loi = 'Proposer une loi', elections = 'Élections', police = 'Police', police_ville = 'Police', coup = 'Coup d’État', temps = 'Météo', avions = 'Avions', admin = 'Admin' }
local RETOUR = { choix = 'papiers', lois = 'pouvoir', loi = 'lois', elections = 'pouvoir', police = 'pouvoir', police_ville = 'police', coup = 'pouvoir' }
local function montrer(id, page, v, message, vider)
    local cle = P:cle(id)
    if not cle then return end
    ou[id] = { page = page, v = v }
    local b = {}
    if message then texte(b, message) end
    pages[page](id, cle, b, v)
    P:montrer(id, 'pays', { titre = NOMS[page], retour = page ~= 'accueil' and (RETOUR[page] or 'accueil') or nil, vider = vider, blocs = b })
end
local function deux(v) return tostring(v or ''):match('^([^|]+)|(.+)$') end
-- Chaque action rend : réussi, message, puis la page à montrer (sinon la même).
local actions = {
    devenir = function(id, _, v) local ok, m = S.changer_pays(id, v) return ok, m, ok and 'accueil' or nil end,
    visa = function(id, _, v) return S.prendre_visa(id, v) end,
    transfert = function(id, _, v) local p, ville = deux(v) return S.demander_transfert(id, p or v, ville) end,
    transfert_non = function(_, cle) return true, S.annuler_transfert(cle) and 'Demande annulée.' or 'Rien à annuler.' end,
    repondre_oui = function(_, cle, v) local q, n = deux(v) return true, S.repondre_transfert(cle, tonumber(q), n, true) and 'Accepté.' or 'Demande introuvable.' end,
    repondre_non = function(_, cle, v) local q, n = deux(v) return true, S.repondre_transfert(cle, tonumber(q), n, false) and 'Refusé.' or 'Demande introuvable.' end,
    verser = function(id, _, v) return S.verser(id, v) end,
    demission = function(_, cle) return true, S.quitter_pouvoir(cle) and 'Tu as quitté ta fonction.' or 'Tu n’as pas de fonction.' end,
    proposer = function(id, _, v) local l, i = deux(v) local ok, m = S.proposer(id, l, i) return ok, m, 'lois' end,
    loi_oui = function(id, _, v) return S.voter_loi(id, v, true) end,
    loi_non = function(id, _, v) return S.voter_loi(id, v, false) end,
    voter = function(id, _, v) local s, i = deux(v) return S.voter(id, s, i) end,
    candidat = function(id, _, v, c) return S.candidater(id, v, c.programme) end,
    candidat_non = function(_, cle) return true, S.retirer_candidature(cle) and 'Candidature retirée.' or 'Trop tard.' end,
    police_oui = function(id, _, v) local ville, j = deux(v) local ok, m = S.nommer_police(id, ville, tonumber(j) or 0) return ok, m, 'police' end,
    police_non = function(id, _, v) local ok, m = S.nommer_police(id, v, false) return ok, m, 'police' end,
    coup_oui = function(id) return S.lancer_coup(id) end,
    camp_coup = function(id) return S.camp(id, 'coup') end,
    camp_ordre = function(id) return S.camp(id, 'ordre') end,
    billet = function(id, _, v) local a, t = deux(v) return S.acheter_billet(id, a, t) end,
    billet_non = function(id) return S.annuler_billet(id) end,
    embarquer = function(id) return S.embarquer(id) end,
    nommer = function(id, _, v) local p, j = deux(v) return S.nommer(id, p, tonumber(j) or 0) end,
}
AddEventHandler('mirage:app:action', function(id, appli, action, valeur, champs)
    if appli ~= 'pays' then return end
    id = tonumber(id)
    local cle = P:cle(id)
    if not cle then return end
    if action == 'ouvrir' then return montrer(id, 'accueil') end
    if pages[action] then -- le bouton Retour envoie aussi un nom de page
        return montrer(id, action, valeur)
    end
    local f = actions[action]
    if not f or S.trop_vite(id, 'action', 300) then return end
    local _, message, page = f(id, cle, valeur, type(champs) == 'table' and champs or {})
    local la = ou[id] or { page = 'accueil' }
    montrer(id, page or la.page, not page and la.v or nil, message, { 'programme' })
end)
S.quand('depart', function(id) ou[id] = nil end)
