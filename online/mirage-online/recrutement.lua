-- L'embauche : offres, candidatures, entretien face à face, contrat à signer, grades, renvois et démissions.
-- Un métier sans patron embauche tout de suite, au premier grade : la ville ne reste jamais bloquée. Dès qu'un admin a
-- nommé un patron (/patron), on passe par lui ou par ses recruteurs. Les écrans n'ont que des numéros de téléphone.
local M, B = MIRAGE, BANQUE
local RECRUTEUR = 3   -- grade à partir duquel on fait passer les entretiens
local PRES = 10.0     -- mètres entre les deux personnes pendant l'entretien
local MAX_CANDIDATS, MAX_DEMANDES = 30, 3
local QUESTIONS = {
    commun = { 'Présente-toi : qui es-tu, et d’où viens-tu ?', 'Pourquoi ce métier ?', 'Quand es-tu en ville, et combien de temps ?' },
    police = { 'Quelqu’un fuit en voiture dans une rue pleine de monde. Que fais-tu ?', 'Un collègue garde l’argent d’une amende. Que fais-tu ?' },
    pompier = { 'Une maison brûle et quelqu’un est dedans. Par quoi commences-tu ?', 'Il y a deux blessés et une seule ambulance. Comment choisis-tu ?' },
    eboueur = { 'Ton camion bloque la rue et on klaxonne. Que fais-tu ?', 'Un collègue ne ramasse rien. Que lui dis-tu ?' },
    taxi = { 'Un client pressé te demande de griller les feux. Que fais-tu ?', 'Quelqu’un refuse de payer. Que fais-tu ?' },
    livreur = { 'Le client n’est pas là. Que fais-tu du colis ?', 'Tu es en retard : tu roules comment ?' },
}
local entretiens, dernier = {}, {} -- entretiens[recruteur] = { metier, num, cle, id, notes, posees }

local function lire(k)
    local ok, v = pcall(json.decode, GetResourceKvpString(k) or '')
    return ok and type(v) == 'table' and v or {}
end
local function garder(k, v) SetResourceKvp(k, json.encode(v)) end
local function trop_vite(id, quoi, delai)
    local k, t = id .. quoi, GetGameTimer()
    if dernier[k] and t - dernier[k] < delai then return true end
    dernier[k] = t
    return false
end
local function top(m) return #ECO.metiers[m].grades end
-- Les employés d'un métier : { [cle] = { nom, depuis } }. Le grade reste dans la banque, qui paie avec.
local function employes(m) return lire('employes:' .. m) end
local function metier_de(cle)
    local m = GetResourceKvpString('metier:' .. cle)
    return m and ECO.metiers[m] and m or nil
end
local function a_un_patron(m)
    for cle in pairs(employes(m)) do if metier_de(cle) == m and B.grade(cle, m) == top(m) then return true end end
    return false
end
-- Le métier et le grade de ce joueur s'il peut recruter, sinon rien.
local function recruteur(id)
    local cle = M.comptes(id)
    local m = cle and metier_de(cle)
    local g = m and B.grade(cle, m) or 0
    if m and g >= math.min(RECRUTEUR, top(m)) and employes(m)[cle] then return m, g, cle end
end
local function en_ville(cle) return M.qui(cle) end

local function donnees(id)
    local cle = M.comptes(id)
    if not cle then return end
    local mien, offres = metier_de(cle), {}
    for m, e in pairs(ECO.metiers) do
        local patron, c = a_un_patron(m), lire('candidats:' .. m)[cle]
        offres[#offres + 1] = {
            cle = m, nom = M.nom_metier(m), texte = M.texte_metier(m), salaire = e.grades[1][2], grade = e.grades[1][1], mien = mien == m,
            entretien = patron, ouvert = not patron or GetResourceKvpString('offre:' .. m) ~= 'non', demande = c and (c.convoque and 'convoque' or 'attente') or nil,
        }
    end
    table.sort(offres, function(a, b) return a.nom < b.nom end)
    local d = { offres = offres }
    if mien then d.moi = { cle = mien, nom = M.nom_metier(mien), grade = ECO.metiers[mien].grades[B.grade(cle, mien)][1], salaire = ECO.metiers[mien].grades[B.grade(cle, mien)][2] } end
    local m, g = recruteur(id)
    if m then
        local e = { metier = M.nom_metier(m), ouvert = GetResourceKvpString('offre:' .. m) ~= 'non', patron = g == top(m), candidats = {}, gens = {}, grades = {} }
        for i, x in ipairs(ECO.metiers[m].grades) do e.grades[i] = { nom = x[1], salaire = x[2] } end
        for c, x in pairs(lire('candidats:' .. m)) do e.candidats[#e.candidats + 1] = { num = M.numero(c), nom = x.nom, texte = x.texte, q = x.q, convoque = x.convoque, la = en_ville(c) ~= nil } end
        table.sort(e.candidats, function(a, b) return a.q < b.q end)
        for c, x in pairs(employes(m)) do
            if metier_de(c) == m then e.gens[#e.gens + 1] = { num = M.numero(c), nom = x.nom, grade = B.grade(c, m), la = en_ville(c) ~= nil, moi = c == cle or nil } end
        end
        table.sort(e.gens, function(a, b) return a.grade == b.grade and a.nom < b.nom or a.grade > b.grade end)
        d.equipe = e
    end
    TriggerClientEvent('emploi:donnees', id, d)
end
local function dire_a(cle, titre, texte)
    local id = en_ville(cle)
    if id then
        TriggerClientEvent('tel:notif', id, { quoi = 'emploi', titre = titre, texte = texte })
        donnees(id)
    end
end
RegisterNetEvent('emploi:demande', function()
    local id = tonumber(source)
    if not trop_vite(id, 'emploi', 200) then donnees(id) end
end)

-- Embauche, changement de grade et départ passent tous par ici.
local function quitter(cle)
    local m = metier_de(cle)
    if m then
        local e = employes(m)
        e[cle] = nil
        garder('employes:' .. m, e)
    end
end
local function embaucher(cle, m, g, nom)
    quitter(cle)
    B.nommer(cle, m, g)
    local e, id = employes(m), en_ville(cle)
    e[cle] = { nom = nom, depuis = os.time() }
    garder('employes:' .. m, e)
    if id then M.changer_metier(id, m) M.dire_argent(id) else SetResourceKvp('metier:' .. cle, m) end
    for autre in pairs(ECO.metiers) do
        local c = lire('candidats:' .. autre)
        if c[cle] then c[cle] = nil garder('candidats:' .. autre, c) end
    end
end
local function licencier(cle)
    quitter(cle)
    B.nommer(cle, 'civil', 1)
    local id = en_ville(cle)
    if id then
        if M.finir_service then M.finir_service(id) end
        M.changer_metier(id, 'civil')
        M.dire_argent(id)
    else
        SetResourceKvp('metier:' .. cle, 'civil')
    end
end
M.licencier = licencier

-- ---------------------------------------------------------------- côté candidat
-- Rend un texte à dire. Utilisé par le téléphone, par l'agence et par /metier.
local function postuler(id, m, texte)
    local cle = M.comptes(id)
    if not cle or not ECO.metiers[m] then return end
    if M.en_service and M.en_service(id) then return 'Finis d’abord ton service.' end
    if metier_de(cle) == m then return 'C’est déjà ton métier.' end
    if not a_un_patron(m) then
        if not M.a_un(id, 'metiers') and not M.a_un(id, m == 'livreur' and 'depot' or m) then return 'La ville embauche tout de suite pour ce métier : passe à une agence des métiers, ou directement sur place.' end
        embaucher(cle, m, 1, M.nom(id))
        return ('Contrat signé : tu es %s, %s par mois. %s'):format(ECO.metiers[m].grades[1][1], M.dollars(ECO.metiers[m].grades[1][2]), M.texte_metier(m))
    end
    if GetResourceKvpString('offre:' .. m) == 'non' then return 'Ce métier ne recrute pas en ce moment.' end
    local c, n, total = lire('candidats:' .. m), 0, 0
    if c[cle] then return 'Ta candidature est déjà partie : on te répondra au téléphone.' end
    for _ in pairs(c) do n = n + 1 end
    if n >= MAX_CANDIDATS then return 'Trop de candidatures en attente. Réessaie plus tard.' end
    for autre in pairs(ECO.metiers) do if lire('candidats:' .. autre)[cle] then total = total + 1 end end
    if total >= MAX_DEMANDES then return 'Tu as déjà trois candidatures en attente.' end
    c[cle] = { nom = M.nom(id), texte = M.propre(texte, 200) or 'Je suis motivé.', q = os.time() }
    garder('candidats:' .. m, c)
    for e in pairs(employes(m)) do if metier_de(e) == m and B.grade(e, m) >= math.min(RECRUTEUR, top(m)) then dire_a(e, 'Nouvelle candidature', ('%s veut devenir %s.'):format(M.nom(id), M.nom_metier(m))) end end
    return 'Candidature envoyée. On te donnera rendez-vous par message.'
end
M.postuler = postuler
RegisterNetEvent('emploi:postuler', function(m, texte)
    local id = tonumber(source)
    if type(m) ~= 'string' or trop_vite(id, 'postuler', 1000) then return end
    local r = postuler(id, m, texte)
    if r then M.dire(id, r) end
    donnees(id)
end)
RegisterNetEvent('emploi:partir', function()
    local id = tonumber(source)
    local cle = M.comptes(id)
    local m = cle and metier_de(cle)
    if not m or trop_vite(id, 'partir', 2000) then return end
    if M.en_service and M.en_service(id) then return M.dire(id, 'Finis d’abord ton service.') end
    licencier(cle)
    M.dire(id, 'Tu as démissionné. Tes heures déjà faites seront payées le 1er du mois.')
    donnees(id)
end)

-- ---------------------------------------------------------------- côté recruteur
local function par_numero(num)
    local c = type(num) == 'string' and num:match('^55[5-7]%-%d%d%d%d$') and GetResourceKvpString('num:' .. num)
    return c and c ~= '' and c or nil
end
RegisterNetEvent('emploi:ouvrir', function(oui)
    local id = tonumber(source)
    local m = recruteur(id)
    if not m or type(oui) ~= 'boolean' or trop_vite(id, 'ouvrir', 500) then return end
    SetResourceKvp('offre:' .. m, oui and 'oui' or 'non')
    donnees(id)
end)
RegisterNetEvent('emploi:convoquer', function(num)
    local id = tonumber(source)
    local m, _, moi = recruteur(id)
    local cle = par_numero(num)
    if not m or not cle or trop_vite(id, 'convoquer', 700) then return end
    local c = lire('candidats:' .. m)
    if not c[cle] then return end
    c[cle].convoque = os.time()
    garder('candidats:' .. m, c)
    local lieu
    for _, p in ipairs(M.points()) do if p.type == (m == 'livreur' and 'depot' or m) then lieu = p break end end
    M.sms(moi, cle, ('Ta candidature (%s) nous plaît. Viens passer ton entretien%s. Appelle-moi en arrivant.'):format(M.nom_metier(m), lieu and ' : ' .. lieu.nom or ''), lieu)
    dire_a(cle, 'Entretien d’embauche', 'Tu as un rendez-vous : regarde tes messages.')
    donnees(id)
end)
RegisterNetEvent('emploi:refuser', function(num)
    local id = tonumber(source)
    local m, _, moi = recruteur(id)
    local cle = par_numero(num)
    if not m or not cle or trop_vite(id, 'refuser', 500) then return end
    local c = lire('candidats:' .. m)
    if not c[cle] then return end
    c[cle] = nil
    garder('candidats:' .. m, c)
    if entretiens[id] and entretiens[id].cle == cle then entretiens[id] = nil end
    M.sms(moi, cle, ('Ta candidature (%s) n’est pas retenue cette fois. Bonne chance !'):format(M.nom_metier(m)))
    donnees(id)
end)

-- L'entretien : les deux au même endroit. Le recruteur pose les questions, l'autre les voit et répond de vive voix.
local function pres(a, b)
    local x, y = M.ou(a), M.ou(b)
    return x and y and M.distance(x, y) <= PRES
end
local function montrer(id)
    local e = entretiens[id]
    if not e then return TriggerClientEvent('emploi:entretien', id, false) end
    local q = {}
    for i, t in ipairs(e.questions) do q[i] = { t = t, note = e.notes[i] or 0, posee = e.posees[i] or nil } end
    TriggerClientEvent('emploi:entretien', id, { num = e.num, nom = e.nom, metier = M.nom_metier(e.metier), questions = q })
end
RegisterNetEvent('emploi:commencer', function(num)
    local id = tonumber(source)
    local m = recruteur(id)
    local cle = par_numero(num)
    local c = m and cle and lire('candidats:' .. m)[cle]
    if not c or trop_vite(id, 'commencer', 700) then return end
    local autre = en_ville(cle)
    if not autre or autre == id or not pres(id, autre) then return M.dire(id, 'La personne doit être tout près de toi.') end
    local q = {}
    for _, l in ipairs({ QUESTIONS.commun, QUESTIONS[m] or {} }) do for _, t in ipairs(l) do q[#q + 1] = t end end
    entretiens[id] = { metier = m, num = num, cle = cle, id = autre, nom = c.nom, questions = q, notes = {}, posees = {} }
    M.dire(autre, ('Ton entretien commence avec %s. Réponds de vive voix.'):format(M.nom(id)))
    montrer(id)
end)
RegisterNetEvent('emploi:poser', function(i)
    local id = tonumber(source)
    local e = entretiens[id]
    i = tonumber(i)
    if not e or not i or not e.questions[i] or trop_vite(id, 'poser', 400) then return end
    if not DoesPlayerExist(e.id) or M.comptes(e.id) ~= e.cle or not pres(id, e.id) then return M.dire(id, 'La personne s’est éloignée.') end
    e.posees[i] = true
    TriggerClientEvent('tel:notif', e.id, { quoi = 'emploi', titre = 'Entretien', texte = e.questions[i], long = true })
    montrer(id)
end)
RegisterNetEvent('emploi:noter', function(i, n)
    local e = entretiens[tonumber(source)]
    i, n = tonumber(i), tonumber(n)
    if not e or not i or not e.questions[i] or not n or n % 1 ~= 0 or n < 1 or n > 5 then return end
    e.notes[i] = n
    montrer(tonumber(source))
end)
RegisterNetEvent('emploi:arreter', function() entretiens[tonumber(source)] = nil montrer(tonumber(source)) end)
-- Le contrat : la personne le lit et le signe, ou non.
RegisterNetEvent('emploi:contrat', function(g)
    local id = tonumber(source)
    local m, mon_grade = recruteur(id)
    local e = entretiens[id]
    g = tonumber(g) or 1
    if not m or not e or e.metier ~= m or trop_vite(id, 'contrat', 1000) then return end
    if g % 1 ~= 0 or g < 1 or g >= mon_grade then return M.dire(id, 'Tu ne peux donner qu’un grade plus bas que le tien.') end
    if not DoesPlayerExist(e.id) or M.comptes(e.id) ~= e.cle or not pres(id, e.id) then return M.dire(id, 'La personne s’est éloignée.') end
    for i in ipairs(e.questions) do if not e.notes[i] then return M.dire(id, 'Note d’abord chaque réponse.') end end
    if M.en_service and M.en_service(e.id) then return M.dire(id, 'Cette personne est encore en service ailleurs.') end
    local d = ECO.metiers[m].grades[g]
    local pose = M.demander(e.id, {
        titre = 'Contrat de travail', oui = 'Signer', non = 'Refuser', duree = 60,
        texte = ('%s, %s par mois pour %d heures. Payé le 1er. Employeur : %s, avec %s.'):format(d[1], M.dollars(d[2]), ECO.heures_mois, M.nom_metier(m), M.nom(id)),
    }, function(oui)
        if entretiens[id] ~= e then return end
        if not oui then return M.dire(id, ('%s n’a pas signé.'):format(e.nom)) end
        -- Tout peut avoir changé pendant qu'on lisait : le recruteur renvoyé, la personne partie ou déjà embauchée.
        local m2, g2 = recruteur(id)
        if m2 ~= m or g >= g2 or M.comptes(e.id) ~= e.cle or not lire('candidats:' .. m)[e.cle] or (M.en_service and M.en_service(e.id)) then return M.dire(id, 'Le contrat n’est plus valable.') end
        entretiens[id] = nil
        embaucher(e.cle, m, g, M.nom(e.id))
        M.dire(id, ('%s a signé : bienvenue dans l’équipe.'):format(e.nom))
        M.dire(e.id, ('Contrat signé : tu es %s.'):format(d[1]))
        montrer(id)
        donnees(id)
        donnees(e.id)
    end)
    M.dire(id, pose and 'Contrat donné. On attend la signature.' or 'Cette personne répond déjà à autre chose.')
end)
-- Monter, descendre ou renvoyer quelqu'un de son équipe : toujours en dessous de soi. Seul le patron renvoie.
RegisterNetEvent('emploi:grade', function(num, g)
    local id = tonumber(source)
    local m, mon_grade, moi = recruteur(id)
    local cle = par_numero(num)
    g = tonumber(g)
    if not m or not cle or not g or trop_vite(id, 'grade', 400) then return end
    local e = employes(m)
    if cle == moi or not e[cle] or metier_de(cle) ~= m or B.grade(cle, m) >= mon_grade or g % 1 ~= 0 or g < 0 or g >= mon_grade then return M.dire(id, 'Tu ne peux changer que les grades plus bas que le tien.') end
    if g == 0 then
        if mon_grade < top(m) then return M.dire(id, 'Seul le patron peut renvoyer quelqu’un.') end
        licencier(cle)
        M.sms(moi, cle, 'Ton contrat est terminé. Tes heures déjà faites seront payées le 1er du mois.')
        dire_a(cle, 'Travail', 'Ton contrat est terminé.')
    else
        B.nommer(cle, m, g)
        dire_a(cle, 'Travail', ('Nouveau grade : %s, %s par mois.'):format(ECO.metiers[m].grades[g][1], M.dollars(ECO.metiers[m].grades[g][2])))
    end
    donnees(id)
end)

-- Un admin nomme le patron : /patron <numéro du joueur> <métier>
RegisterCommand('patron', function(src, args)
    if tonumber(src) ~= 0 and not M.admin(src) then return M.dire(src, 'Réservé aux admins du serveur.') end
    local id, m = tonumber(args[1]), (args[2] or ''):lower()
    local cle = id and DoesPlayerExist(id) and M.comptes(id)
    if not cle or not ECO.metiers[m] or (M.en_service and M.en_service(id)) then
        local t = 'Exemple : /patron 2 police (la personne doit être en ville et hors service).'
        if tonumber(src) == 0 then print(t) else M.dire(src, t) end
        return
    end
    embaucher(cle, m, top(m), M.nom(id))
    local t = ('%s dirige maintenant : %s.'):format(M.nom(id), M.nom_metier(m))
    if tonumber(src) == 0 then print(t) else M.dire(src, t) end
    M.dire(id, ('Tu diriges maintenant : %s. Ton équipe est dans ton téléphone, application Travail.'):format(M.nom_metier(m)))
    donnees(id)
end, false)

-- ---------------------------------------------------------------- départs et effacements
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    entretiens[id] = nil
    for k in pairs(dernier) do if k:match('^(%d+)') == tostring(id) then dernier[k] = nil end end
end)
AddEventHandler('mirage:perso', function(id)
    id = tonumber(id)
    entretiens[id] = nil
    SetTimeout(1600, function()
        if not DoesPlayerExist(id) then return end
        -- Qui avait déjà un métier avant l'arrivée des contrats entre dans l'équipe.
        local cle = M.comptes(id)
        local m = cle and metier_de(cle)
        if m then
            local e = employes(m)
            if not e[cle] then e[cle] = { nom = M.nom(id), depuis = os.time() } garder('employes:' .. m, e) end
        end
        donnees(id)
    end)
end)
AddEventHandler('mirage-perso:efface', function(id, n)
    local l = GetPlayerIdentifierByType(tonumber(id), 'license')
    n = tonumber(n)
    if not l or not n then return end
    local cle = n > 1 and l .. '#' .. n or l
    for m in pairs(ECO.metiers) do
        for _, q in ipairs({ 'candidats:', 'employes:' }) do
            local t = lire(q .. m)
            if t[cle] then t[cle] = nil garder(q .. m, t) end
        end
    end
end)
