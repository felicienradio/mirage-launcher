-- On n'exerce un métier que dans le pays de son affectation. Une demande de transfert part de l'appli ; dans la police,
-- le chef de la ville répond, et sans chef elle est acceptée après quelques minutes.
local P = exports['mirage-online']
local demandes = S.lire('transferts') or {} -- [cle] = { metier, pays, ville, q, nom }
local function garder() S.garder('transferts', next(demandes) and demandes or nil) end

function S.affectation(cle, m)
    local g = S.gens(cle)
    local a = g.postes[m]
    if a and PAYS[a.pays] then return a.pays, a.ville, a.q end
    return MONDE.depart, nil, 0 -- embauché avant l'arrivée des pays : les premiers lieux de travail sont là
end
local suivre_metier
function S.peut_exercer(id, m)
    local cle = P:cle(id)
    if cle then suivre_metier(id, cle) end -- embauché à l'instant : l'affectation doit déjà être connue
    m = m or P:metier(id)
    if not cle then return false, 'Pas de personnage.' end
    if not NOMS_METIERS[m] then return true end
    local pays, la = S.affectation(cle, m), S.pays_de(id)
    if m == 'police' and not PAYS[pays].police then return false, ('Il n’y a pas de police %s.'):format(PAYS[pays].a) end
    if la and la ~= pays then return false, ('Tu es %s %s, pas ici. Demande un transfert dans l’appli Mon pays.'):format(NOMS_METIERS[m]:lower(), PAYS[pays].a) end
    return true
end
exports('peut_exercer', function(id, m) return S.peut_exercer(tonumber(id), m) end)
exports('affectation', function(id, m) local c = P:cle(id) if c then return S.affectation(c, m or P:metier(id)) end end)
-- Pas de mission hors de son pays, sauf si elle est spéciale.
exports('mission_permise', function(id, speciale)
    local n, la = S.nationalite(id), S.pays_de(id)
    if speciale or not n or not la or n == la then return true end
    return false, ('Pas de mission à l’étranger. Rentre %s.'):format(PAYS[n].a)
end)

-- La frontière passée, le service s'arrête.
S.quand('passage', function(id, cle, avant)
    if avant and P:en_service(id) then
        local ok, texte = S.peut_exercer(id)
        if not ok then
            S.essai('finir_service', id)
            P:dire(id, 'Fin de service. ' .. texte)
        end
    end
end)

local function a_ville(pays, ville) for _, v in ipairs(PAYS[pays].villes) do if v == ville then return true end end return false end
S.a_ville = a_ville
local function accorder(cle)
    local d = demandes[cle]
    if not d then return end
    demandes[cle] = nil
    garder()
    local id = P:qui(cle)
    local g = S.gens(cle)
    g.postes[d.metier] = { pays = d.pays, ville = d.ville, q = os.time() }
    S.garder_gens(cle)
    if id then
        if P:en_service(id) and not S.peut_exercer(id) then S.essai('finir_service', id) end
        P:prevenir(id, 'pays', 'Transfert accepté', ('%s, %s'):format(NOMS_METIERS[d.metier], d.ville or PAYS[d.pays].nom))
    end
end
function S.demande_de(cle) return demandes[cle] end
function S.demander_transfert(id, pays, ville)
    local cle, m = P:cle(id), P:metier(id)
    if not cle or not PAYS[pays] then return false, 'Pays inconnu.' end
    if not NOMS_METIERS[m] then return false, 'Il te faut d’abord un métier.' end
    if P:en_service(id) then return false, 'Finis d’abord ton service.' end
    if demandes[cle] then return false, 'Une demande est déjà partie.' end
    if m == 'police' then
        if not PAYS[pays].police then return false, 'Il n’y a pas de police là-bas.' end
        if not a_ville(pays, ville) then return false, 'Choisis une ville.' end
    else ville = nil end
    local p, v, q = S.affectation(cle, m)
    if p == pays and v == ville then return false, 'Tu y es déjà.' end
    if not S.en_regle(cle, pays) then return false, 'Il te faut d’abord un visa pour ce pays.' end
    local reste = (q or 0) + MONDE.retransfert - os.time()
    if reste > 0 then return false, ('Encore %s avant un autre transfert.'):format(S.duree(reste)) end
    demandes[cle] = { metier = m, pays = pays, ville = ville, q = os.time(), nom = P:nom(id) }
    garder()
    local chef = ville and S.chef_de(pays, ville)
    if chef then S.prevenir(chef, 'Demande de transfert', ('%s veut venir à %s.'):format(P:nom(id), ville)) return true, 'Demande envoyée au chef de la police.' end
    return true, ('Demande envoyée. Réponse dans %s.'):format(S.duree(MONDE.transfert))
end
function S.annuler_transfert(cle) if demandes[cle] then demandes[cle] = nil garder() return true end end
-- Ce que ce chef doit traiter.
function S.transferts_pour(cle)
    local l = {}
    for c, d in pairs(demandes) do if d.ville and S.chef_de(d.pays, d.ville) == cle and c ~= cle then l[#l + 1] = { cle = c, d = d } end end
    table.sort(l, function(a, b) return a.d.q == b.d.q and a.cle < b.cle or a.d.q < b.d.q end)
    return l
end
function S.repondre_transfert(chef, q, nom, oui)
    for _, x in ipairs(S.transferts_pour(chef)) do
        if x.d.q == q and x.d.nom == nom then
            if oui then accorder(x.cle) else
                demandes[x.cle] = nil
                garder()
                S.prevenir(x.cle, 'Transfert refusé', x.d.ville)
            end
            return true
        end
    end
    return false
end
S.quand('seconde', function(t)
    for cle, d in pairs(demandes) do
        if t - d.q >= MONDE.transfert and not (d.ville and S.chef_de(d.pays, d.ville)) then accorder(cle) break end
        if t - d.q >= 7 * 86400 then demandes[cle] = nil garder() break end -- un chef qui ne répond jamais
    end
end)
S.quand('efface', function(cle) S.annuler_transfert(cle) end)
-- Embauché quelque part, on est affecté là ; en partant, on perd son affectation.
local vus = {}
S.quand('arrivee', function(id) vus[id] = nil end)
S.quand('depart', function(id) vus[id] = nil end)
function suivre_metier(id, cle)
    local la = S.pays_de(id)
    if not la then return end
    local m, avant = P:metier(id), vus[id]
    vus[id] = m
    if not avant or avant == m then return end
    local g = S.gens(cle)
    g.postes[avant] = nil
    if NOMS_METIERS[m] then g.postes[m] = { pays = la, q = 0 } end
    if demandes[cle] and demandes[cle].metier ~= m then S.annuler_transfert(cle) end
    S.garder_gens(cle)
end
S.quand('seconde', function()
    for _, j in ipairs(GetPlayers()) do
        local id = tonumber(j)
        local cle = P:cle(id)
        if cle then suivre_metier(id, cle) end
    end
end)
-- Pour la paie : le taux d'impôt (0 à 1) et le compte du pays où ce personnage exerce.
exports('impot_de', function(cle, m)
    local p = S.affectation(tostring(cle), m)
    return S.loi(p, 'impot') / 100, S.compte(p)
end)
