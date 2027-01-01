-- Le pouvoir : dirigeants, élections, assemblée, lois, caisse, chefs de police et coup d'État.
local P = exports['mirage-online']
local etats = {}
-- { chef, premier = { cle, nom, depuis, vu }, assemblee = { … }, lois = {}, change = {}, projets = {}, police = { [ville] }, election }
local function etat(p)
    if not etats[p] then
        local e = S.lire('etat:' .. p) or {}
        for _, k in ipairs({ 'assemblee', 'lois', 'change', 'projets', 'police' }) do e[k] = e[k] or {} end
        etats[p] = e
    end
    return etats[p]
end
S.etat = etat
local function garder(p) S.garder('etat:' .. p, etat(p)) end
function S.annoncer(p, titre, texte) -- à tous les citoyens connectés
    for _, j in ipairs(GetPlayers()) do
        local id = tonumber(j)
        if S.nationalite(id) == p then P:prevenir(id, 'pays', titre, texte) end
    end
end
local function dans(liste, x) for _, v in ipairs(liste) do if v == x then return true end end return false end
local function personne(cle, nom) return { cle = cle, nom = nom, depuis = os.time(), vu = os.time() } end

-- ------------------------------------------------------------ les lois
function S.loi(p, l)
    if not PAYS[p] or not LOIS[l] then return nil end
    local v = etat(p).lois[l]
    if v ~= nil and dans(LOIS[l].choix, v) then return v end
    return PAYS[p].lois[l]
end
exports('loi', function(p, l) return S.loi(p, l) end)
exports('compte', function(p) return PAYS[p] and S.compte(p) or nil end)
function S.dire_loi(l, v) local d = LOIS[l] return d.noms and d.noms[v] or tostring(v) .. (d.unite or '') end
-- Une amende de base devient celle du pays où elle est donnée.
exports('amende', function(id, n)
    local p = S.pays_de(id)
    n = tonumber(n) or 0
    return p and math.floor(n * S.loi(p, 'amendes') / 100) or math.floor(n)
end)
function S.heure() return tonumber(os.date('!%H', os.time() + S.decalage() * 3600)) end
function S.couvre_feu(p)
    local a, b = tostring(S.loi(p, 'couvre_feu')):match('^(%d+)-(%d+)$')
    if not a then return false end
    local h = S.heure()
    a, b = tonumber(a), tonumber(b)
    if a < b then return h >= a and h < b end
    return h >= a or h < b
end
exports('couvre_feu', function(p) return PAYS[p] and S.couvre_feu(p) or false end)

local function appliquer(p, l, v, qui)
    local e = etat(p)
    e.lois[l], e.change[l] = v, os.time()
    S.annoncer(p, 'Nouvelle loi', ('%s : %s'):format(LOIS[l].nom, S.dire_loi(l, v)))
    e.derniere = { l = l, v = v, nom = qui, q = os.time() }
    garder(p)
end
-- Le rôle d'un personnage dans son pays : 'chef', 'premier', 'depute' ou rien.
function S.role(cle, p)
    if not PAYS[p] or S.gens(cle).pays ~= p then return nil end
    local e = etat(p)
    if e.chef and e.chef.cle == cle then return 'chef' end
    if e.premier and e.premier.cle == cle then return 'premier' end
    for _, d in ipairs(e.assemblee) do if d.cle == cle then return 'depute' end end
end
function S.a_un_mandat(cle)
    local p = S.gens(cle).pays
    if S.role(cle, p) then return true end
    for _, x in pairs(etat(p).police) do if x.cle == cle then return true end end
    local el = etat(p).election
    if el and el.candidats then for _, c in pairs(el.candidats) do if c[cle] then return true end end end
    return false
end
-- Dictature : le chef décide seul. République : l'assemblée vote. Royaume : le roi signe ce que propose le Premier ministre.
local function mode(p)
    local e = etat(p)
    if PAYS[p].regime == 'Dictature' then return 'decret' end
    if PAYS[p].regime == 'République' then return #e.assemblee > 0 and 'assemblee' or 'decret' end
    if PAYS[p].regime == 'Royaume' then return e.chef and 'signature' or 'decret' end
end
function S.peut_proposer(cle, p)
    local r, m = S.role(cle, p), mode(p)
    if not r or not m then return false end
    if m == 'assemblee' then return true end
    return r == 'chef' or r == 'premier'
end
local compteur = 0
function S.proposer(id, l, i)
    local cle = P:cle(id)
    local p = cle and S.gens(cle).pays
    local v = LOIS[l] and LOIS[l].choix[tonumber(i) or 0]
    if not p or v == nil then return false, 'Loi inconnue.' end
    if not S.peut_proposer(cle, p) then return false, 'Tu n’as pas ce pouvoir.' end
    if S.loi(p, l) == v then return false, 'C’est déjà la loi.' end
    local e = etat(p)
    local reste = (e.change[l] or 0) + MONDE.loi_pause - os.time()
    if reste > 0 then return false, ('Cette loi vient de changer. Encore %s.'):format(S.duree(reste)) end
    for _, x in ipairs(e.projets) do if x.l == l then return false, 'Un projet sur cette loi attend déjà.' end end
    local m, r = mode(p), S.role(cle, p)
    if m == 'decret' or (m == 'signature' and r == 'chef') then
        appliquer(p, l, v, P:nom(id))
        return true, 'Loi appliquée.'
    end
    compteur = compteur + 1
    local projet = { n = os.time() * 100 + compteur % 100, l = l, v = v, nom = P:nom(id), fin = os.time() + MONDE.loi_vote, voix = {} }
    table.insert(e.projets, projet)
    garder(p)
    if m == 'signature' then S.prevenir(e.chef.cle, 'Loi à signer', LOIS[l].nom) return true, 'Projet envoyé au roi.' end
    for _, d in ipairs(e.assemblee) do if d.cle ~= cle then S.prevenir(d.cle, 'Loi à voter', LOIS[l].nom) end end
    return true, 'Projet envoyé à l’assemblée.'
end
local function clore(p, x, oui)
    for i, y in ipairs(etat(p).projets) do if y == x then table.remove(etat(p).projets, i) break end end
    if oui then appliquer(p, x.l, x.v, x.nom) else garder(p) S.annoncer(p, 'Loi rejetée', LOIS[x.l].nom) end
end
local function compter(p, x) -- seulement les voix de ceux qui siègent encore
    local pour, contre = 0, 0
    for _, d in ipairs(etat(p).assemblee) do
        local v = x.voix[d.cle]
        if v == 'oui' then pour = pour + 1 elseif v == 'non' then contre = contre + 1 end
    end
    return pour, contre
end
S.compter = compter
function S.voter_loi(id, n, oui)
    local cle = P:cle(id)
    local p = cle and S.gens(cle).pays
    if not p then return false, 'Pays inconnu.' end
    local e, r = etat(p), S.role(cle, p)
    for _, x in ipairs(e.projets) do
        if x.n == n then
            local m = mode(p)
            if m == 'signature' then
                if r ~= 'chef' then return false, 'Seul le roi signe.' end
                clore(p, x, oui)
                return true, oui and 'Loi signée.' or 'Loi refusée.'
            end
            if r ~= 'depute' then return false, 'Seule l’assemblée vote.' end
            if x.voix[cle] then return false, 'Tu as déjà voté.' end
            x.voix[cle] = oui and 'oui' or 'non'
            garder(p)
            local pour, contre = compter(p, x)
            local moitie = #e.assemblee / 2
            if pour > moitie then clore(p, x, true) elseif contre >= moitie then clore(p, x, false) end
            return true, 'Vote enregistré.'
        end
    end
    return false, 'Ce projet n’existe plus.'
end

-- ------------------------------------------------------------ les élections
-- Le vote est secret : on garde qui a voté (sa licence), et à part combien de voix a chacun. Jamais les deux ensemble.
local function phase(p)
    local el = etat(p).election
    if not el then return nil end
    local t = os.time()
    if t < el.vote then return 'candidatures', el.vote elseif t < el.fin then return 'vote', el.fin end
    return 'fini', el.fin
end
S.phase = phase
function S.ouvrir_election(p)
    local e = etat(p)
    if #PAYS[p].scrutins == 0 or e.election and phase(p) ~= 'fini' then return false end
    local t = os.time()
    e.election = { debut = t, vote = t + MONDE.candidatures, fin = t + MONDE.candidatures + MONDE.vote, candidats = {}, voix = {}, votants = {} }
    for _, s in ipairs(PAYS[p].scrutins) do e.election.candidats[s.cle], e.election.voix[s.cle], e.election.votants[s.cle] = {}, {}, {} end
    garder(p)
    S.annoncer(p, 'Élections', 'Les candidatures sont ouvertes.')
    return true
end
local function scrutin(p, s) for _, x in ipairs(PAYS[p].scrutins) do if x.cle == s then return x end end end
local function resident(cle, p)
    local g = S.gens(cle)
    if g.pays ~= p then return false, 'Seuls les citoyens votent.' end
    local reste = (g.depuis or os.time()) + MONDE.residence - os.time()
    if reste > 0 then return false, ('Encore %s de résidence.'):format(S.duree(reste)) end
    return true
end
function S.candidater(id, s, texte)
    local cle = P:cle(id)
    local p = cle and S.gens(cle).pays
    if not p or not scrutin(p, s) then return false, 'Pas d’élection ici.' end
    if phase(p) ~= 'candidatures' then return false, 'Les candidatures sont fermées.' end
    local ok, non = resident(cle, p)
    if not ok then return false, non end
    local el = etat(p).election
    for _, c in pairs(el.candidats) do
        for autre in pairs(c) do if S.licence(autre) == S.licence(cle) then return false, 'Tu es déjà candidat.' end end
    end
    texte = tostring(texte or ''):gsub('%c', ' '):sub(1, 160)
    while #texte > 0 and not utf8.len(texte) do texte = texte:sub(1, -2) end -- pas de lettre accentuée coupée en deux
    el.candidats[s][cle] = { nom = P:nom(id), texte = texte ~= '' and texte or 'Votez pour moi.', q = os.time() }
    garder(p)
    return true, 'Tu es candidat.'
end
function S.retirer_candidature(cle)
    local p = S.gens(cle).pays
    local el = etat(p).election
    if not el or phase(p) ~= 'candidatures' then return false end
    for _, c in pairs(el.candidats) do c[cle] = nil end
    garder(p)
    return true
end
-- Les écrans n'envoient jamais une clé de personnage : seulement un rang dans cette liste, qui ne bouge plus pendant le vote.
function S.candidats(p, s)
    local el, l = etat(p).election, {}
    for cle, c in pairs(el and el.candidats[s] or {}) do l[#l + 1] = { cle = cle, nom = c.nom, texte = c.texte, q = c.q } end
    table.sort(l, function(a, b) return a.q == b.q and a.cle < b.cle or a.q < b.q end)
    return l
end
function S.a_vote(cle, p, s)
    local el = etat(p).election
    return el and el.votants[s] and el.votants[s][S.licence(cle)] and true or false
end
function S.voter(id, s, rang)
    local cle = P:cle(id)
    local p = cle and S.gens(cle).pays
    if not p or not scrutin(p, s) then return false, 'Pas d’élection ici.' end
    if phase(p) ~= 'vote' then return false, 'Le vote n’est pas ouvert.' end
    local ok, non = resident(cle, p)
    if not ok then return false, non end
    if S.a_vote(cle, p, s) then return false, 'Tu as déjà voté.' end
    local c = S.candidats(p, s)[math.tointeger(tonumber(rang) or 0) or 0]
    if not c then return false, 'Candidat inconnu.' end
    local el = etat(p).election
    el.votants[s][S.licence(cle)] = true
    el.voix[s][c.cle] = (el.voix[s][c.cle] or 0) + 1
    garder(p)
    return true, 'A voté. Ton choix reste secret.'
end
local function depouiller(p)
    local e = etat(p)
    local el, resultat = e.election, {}
    for _, s in ipairs(PAYS[p].scrutins) do
        local l = S.candidats(p, s.cle)
        for _, c in ipairs(l) do c.voix = el.voix[s.cle][c.cle] or 0 end
        table.sort(l, function(a, b) -- à égalité, le premier inscrit
            if a.voix ~= b.voix then return a.voix > b.voix end
            if a.q ~= b.q then return a.q < b.q end
            return a.cle < b.cle
        end)
        local elus = {}
        for _, c in ipairs(l) do
            if #elus < s.sieges and c.voix > 0 and S.gens(c.cle).pays == p then elus[#elus + 1] = personne(c.cle, c.nom) end
            resultat[#resultat + 1] = { s = s.nom, nom = c.nom, voix = c.voix }
        end
        if s.sieges > 1 then e[s.cle] = elus else e[s.cle] = elus[1] end
        for _, x in ipairs(elus) do S.prevenir(x.cle, 'Tu es élu !', s.nom) end
    end
    e.resultat, e.election, e.mandat = resultat, nil, os.time() + MONDE.mandat
    if #resultat == 0 then e.mandat = os.time() + MONDE.residence end -- personne ne s'est présenté : on réessaie demain
    e.projets = {}
    garder(p)
    S.annoncer(p, 'Résultat des élections', e.chef and not PAYS[p].nomme and (PAYS[p].dirigeant .. ' : ' .. e.chef.nom) or e.premier and ('Premier ministre : ' .. e.premier.nom) or 'Personne n’est élu.')
end

-- ------------------------------------------------------------ nominations par un admin, démission
function S.nommer(admin, p, id)
    if not P:admin(admin) then return false, 'Réservé aux admins.' end
    if not PAYS[p] or not PAYS[p].nomme then return false, 'Ce dirigeant ne se nomme pas.' end
    local cle = P:cle(id)
    if not cle or S.gens(cle).pays ~= p then return false, 'Il faut un citoyen du pays, en ville.' end
    if S.role(cle, p) == 'chef' then return false, 'C’est déjà le cas.' end
    local e = etat(p)
    if e.premier and e.premier.cle == cle then e.premier = nil end
    e.chef = personne(cle, P:nom(id))
    garder(p)
    S.annoncer(p, 'Nouveau ' .. PAYS[p].dirigeant:lower(), e.chef.nom)
    return true, 'C’est fait.'
end
function S.quitter_pouvoir(cle)
    local p, fait = S.gens(cle).pays, false
    local e = etat(p)
    for _, k in ipairs({ 'chef', 'premier' }) do if e[k] and e[k].cle == cle then e[k] = nil fait = true end end
    for i = #e.assemblee, 1, -1 do if e.assemblee[i].cle == cle then table.remove(e.assemblee, i) fait = true end end
    for v, x in pairs(e.police) do if x.cle == cle then e.police[v] = nil fait = true end end
    if S.retirer_candidature(cle) then fait = true end
    if fait then
        if not e.chef and not PAYS[p].nomme and not e.election then e.mandat = 0 end -- le président part : on revote
        garder(p)
    end
    return fait
end
S.quand('efface', S.quitter_pouvoir)

-- ------------------------------------------------------------ police par ville et caisse du pays
function S.gouverne(cle, p) -- qui tient la caisse et la police
    local r = S.role(cle, p)
    return r == 'chef' or (r == 'premier' and PAYS[p].regime == 'Royaume')
end
function S.chef_de(p, ville) local x = PAYS[p] and etat(p).police[ville] return x and x.cle or nil end
exports('chef_police', function(id) -- la ville que dirige ce joueur, ou nil
    local cle = P:cle(id)
    if not cle then return nil end
    local p = S.gens(cle).pays
    for v, x in pairs(etat(p).police) do if x.cle == cle then return v, p end end
end)
function S.nommer_police(id, ville, vers)
    local cle = P:cle(id)
    local p = cle and S.gens(cle).pays
    if not p or not S.gouverne(cle, p) then return false, 'Tu n’as pas ce pouvoir.' end
    if not PAYS[p].police or not S.a_ville(p, ville) then return false, 'Ville inconnue.' end
    local e = etat(p)
    if vers == false then e.police[ville] = nil garder(p) return true, 'Poste libre.' end
    local lui = P:cle(vers)
    if not lui or S.gens(lui).pays ~= p then return false, 'Il faut un citoyen du pays, en ville.' end
    if P:metier(vers) ~= 'police' then return false, 'Il faut un policier.' end
    if S.affectation(lui, 'police') ~= p then return false, 'Il n’est pas affecté dans ce pays.' end
    for v, x in pairs(e.police) do if x.cle == lui then e.police[v] = nil end end
    e.police[ville] = personne(lui, P:nom(vers))
    garder(p)
    local g = S.gens(lui)
    g.postes.police = { pays = p, ville = ville, q = os.time() }
    S.garder_gens(lui)
    P:prevenir(vers, 'pays', 'Chef de la police', ville)
    return true, ('%s dirige la police de %s.'):format(P:nom(vers), ville)
end
function S.verser(id, i)
    local cle = P:cle(id)
    local p, n = cle and S.gens(cle).pays, MONDE.versement[tonumber(i) or 0]
    if not p or not n or not S.gouverne(cle, p) then return false, 'Tu n’as pas ce pouvoir.' end
    if P:caisse(S.compte(p)) < n or not P:virer(S.compte(p), 'e:ville', n, 'Services publics : ' .. PAYS[p].nom) then return false, 'La caisse est trop vide.' end
    return true, ('%s versés aux services publics.'):format(P:dollars(n))
end

-- ------------------------------------------------------------ le coup d'État
-- Encadré : sur place, à plusieurs vraies personnes, contre un dirigeant prévenu et présent, et rarement.
local coups = {}
function S.coup(p) return coups[p] end
local function sur_place(p, cle)
    local id, c = P:qui(cle), PAYS[p].coup
    return id and not P:empeche(id) and S.pres(P:ou(id), c.x, c.y, MONDE.coup.rayon) or false
end
function S.lancer_coup(id)
    local cle = P:cle(id)
    local p, r = cle and S.gens(cle).pays, MONDE.coup
    if not p or not PAYS[p].coup then return false, 'Pas ici.' end
    local e = etat(p)
    if coups[p] then return false, 'Un coup d’État est déjà en cours.' end
    if not e.chef then return false, 'Il n’y a personne à renverser.' end
    if S.licence(e.chef.cle) == S.licence(cle) then return false, 'Tu es déjà au pouvoir.' end
    local ok, non = resident(cle, p)
    if not ok then return false, non end
    if os.time() - e.chef.depuis < r.mandat then return false, 'Le dictateur vient d’arriver. Attends demain.' end
    if os.time() - (e.coup or 0) < r.pause then return false, ('Encore %s avant une autre tentative.'):format(S.duree(e.coup + r.pause - os.time())) end
    if not P:qui(e.chef.cle) and os.time() - (e.chef.vu or 0) < r.absent then return false, 'Le dictateur n’est pas en ville : il faut l’affronter.' end
    if not sur_place(p, cle) then return false, 'Va à la ' .. PAYS[p].coup.nom .. '.' end
    if not P:payer(id, S.compte(p), r.prix, 'Coup d’État') then return false, ('Il te faut %s.'):format(P:dollars(r.prix)) end
    e.coup = os.time()
    garder(p)
    coups[p] = { meneur = cle, nom = P:nom(id), camps = { [cle] = 'coup', [e.chef.cle] = 'ordre' }, tenu = 0, debut = os.time(), q = os.time() }
    S.annoncer(p, 'Coup d’État !', ('%s, à la %s.'):format(P:nom(id), PAYS[p].coup.nom))
    return true, ('C’est parti. Il faut %d personnes sur place pendant %s.'):format(r.soutiens, S.duree(r.tenir))
end
function S.camp(id, camp)
    local cle = P:cle(id)
    local p = cle and S.gens(cle).pays
    local c = p and coups[p]
    if not c or (camp ~= 'coup' and camp ~= 'ordre') then return false, 'Rien en ce moment.' end
    if c.camps[cle] then return false, 'Tu as déjà choisi ton camp.' end
    c.camps[cle] = camp
    return true, camp == 'coup' and 'Tu soutiens le coup d’État. Reste sur place.' or 'Tu défends le pouvoir. Va sur place.'
end
local function finir_coup(p, c, gagne)
    coups[p] = nil
    local e, r = etat(p), MONDE.coup
    if gagne then
        local id = P:qui(c.meneur)
        local ancien = e.chef
        e.chef, e.police, e.projets = personne(c.meneur, c.nom), {}, {}
        garder(p)
        if ancien then S.prevenir(ancien.cle, 'Tu es renversé', c.nom .. ' prend le pouvoir.') end
        if id then P:dire(id, 'Le pouvoir est à toi.') end
        S.annoncer(p, 'Le régime est tombé', c.nom .. ' prend le pouvoir.')
    else
        local id = P:qui(c.meneur)
        if id then P:rechercher(id, r.etoiles) end
        S.annoncer(p, 'Coup d’État manqué', 'Le pouvoir tient bon.')
    end
end
local function suivre_coup(p, c, t)
    local r, n, vus = MONDE.coup, { coup = 0, ordre = 0 }, {}
    for cle, camp in pairs(c.camps) do
        local l = S.licence(cle)
        if not vus[l] and S.gens(cle).pays == p and sur_place(p, cle) then vus[l] = true n[camp] = n[camp] + 1 end
    end
    c.n = n
    local ecoule = math.max(0, math.min(5, t - c.q))
    c.q = t
    -- Le meneur doit y être, avec assez de monde, et plus de monde que la défense.
    if sur_place(p, c.meneur) and n.coup >= r.soutiens and n.coup > n.ordre then c.tenu = c.tenu + ecoule end
    if c.tenu >= r.tenir then return finir_coup(p, c, true) end
    if t - c.debut >= r.limite then finir_coup(p, c, false) end
end

-- ------------------------------------------------------------ le temps qui passe
local feu, dernier_tour = {}, 0
S.quand('seconde', function(t)
    for p, c in pairs(coups) do suivre_coup(p, c, t) break end
    if t - dernier_tour < 10 then return end
    dernier_tour = t
    for _, p in ipairs(ORDRE_PAYS) do
        local e = etat(p)
        if #PAYS[p].scrutins > 0 then
            if e.election then if phase(p) == 'fini' then depouiller(p) end
            elseif t >= (e.mandat or 0) then S.ouvrir_election(p) end
        end
        for i = #e.projets, 1, -1 do
            local x = e.projets[i]
            if t >= x.fin then
                local pour, contre = compter(p, x)
                clore(p, x, mode(p) == 'assemblee' and pour > contre)
            end
        end
        if e.chef and P:qui(e.chef.cle) and t - (e.chef.vu or 0) >= 3600 then e.chef.vu = t garder(p) end
        local f = S.couvre_feu(p)
        if f and feu[p] == false then
            for _, j in ipairs(GetPlayers()) do if S.pays_de(j) == p then P:prevenir(tonumber(j), 'pays', 'Couvre-feu', S.dire_loi('couvre_feu', S.loi(p, 'couvre_feu'))) end end
        end
        feu[p] = f
    end
end)
