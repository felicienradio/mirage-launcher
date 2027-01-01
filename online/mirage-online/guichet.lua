-- La banque et les factures : ce que les joueurs demandent. Les mouvements se font dans banque.lua.
local M, B = MIRAGE, BANQUE
local dernier, factures = {}, {}
local function trop_vite(id, quoi, delai)
    local k, t = id .. quoi, GetGameTimer()
    if dernier[k] and t - dernier[k] < delai then return true end
    dernier[k] = t
    return false
end
local function montant(x)
    local n = tonumber(x)
    if not n or n ~= n or n < 1 or n > 1e9 then return nil end
    return math.floor(n)
end
local function pres_de(a, b, d)
    a, b = M.ou(a), M.ou(b)
    return a and b and M.distance(a, b) <= d
end

RegisterCommand('banque', function(src, args)
    local id = tonumber(src)
    local cle = id ~= 0 and M.comptes(id)
    if not cle or trop_vite(id, 'banque', 400) then return end
    if not M.a_un(id, 'banque') then return M.dire(id, 'Il faut être à une banque ou à un distributeur.') end
    local quoi, n = (args[1] or ''):lower(), montant(args[2])
    if args[2] == 'tout' then n = quoi == 'depot' and B.liquide(cle) or B.banque(cle) end
    if (quoi ~= 'depot' and quoi ~= 'retrait') or not n or n < 1 then return M.dire(id, 'Exemples : /banque depot 500 · /banque retrait 200 · /banque depot tout') end
    local l, b = 'l:' .. cle, 'b:' .. cle
    local ok = quoi == 'depot' and B.transferer(l, b, n, 'Dépôt') or quoi == 'retrait' and B.transferer(b, l, n, 'Retrait')
    if not ok then return M.dire(id, quoi == 'depot' and ('Tu n’as que %s sur toi.'):format(M.dollars(B.liquide(cle))) or ('Il n’y a que %s sur ton compte.'):format(M.dollars(B.banque(cle)))) end
    M.dire_argent(id)
    M.dire(id, ('%s de %s. En banque : %s.'):format(quoi == 'depot' and 'Dépôt' or 'Retrait', M.dollars(n), M.dollars(B.banque(cle))))
end, false)

RegisterCommand('virement', function(src, args)
    local id, vers, n = tonumber(src), tonumber(args[1]), montant(args[2])
    if id == 0 or trop_vite(id, 'virement', 1000) then return end
    if not vers or vers == id or not n or not DoesPlayerExist(vers) then return M.dire(id, 'Exemple : /virement 2 500 (le numéro du joueur, puis le montant).') end
    if not M.a_un(id, 'banque') then return M.dire(id, 'Il faut être à une banque ou à un distributeur.') end
    local a, b = M.comptes(id), M.comptes(vers)
    if not a or not b then return end
    if not B.transferer('b:' .. a, 'b:' .. b, n, ('Virement de %s à %s'):format(M.nom(id), M.nom(vers))) then return M.dire(id, ('Il n’y a que %s sur ton compte.'):format(M.dollars(B.banque(a)))) end
    M.dire_argent(id) M.dire_argent(vers)
    M.dire(id, ('Virement de %s à %s.'):format(M.dollars(n), M.nom(vers)))
    M.dire(vers, ('%s t’a viré %s.'):format(M.nom(id), M.dollars(n)))
end, false)

-- Une facture se paie seulement si l'autre l'accepte. En service, l'argent va à l'entreprise.
RegisterCommand('facture', function(src, args)
    local id, vers, n = tonumber(src), tonumber(args[1]), montant(args[2])
    if id == 0 or trop_vite(id, 'facture', 3000) then return end
    if not vers or vers == id or not n or n > ECO.facture_max or not DoesPlayerExist(vers) then return M.dire(id, ('Exemple : /facture 2 300 Réparation. %s au plus.'):format(M.dollars(ECO.facture_max))) end
    if not pres_de(id, vers, 10) then return M.dire(id, 'Approche-toi : 10 m au plus.') end
    local motif = table.concat(args, ' ', 3):gsub('%c', ' '):sub(1, 60)
    if motif == '' then motif = 'Service rendu' end
    local metier = M.en_service(id) and ECO.metiers[M.metier(id)]
    local a, b = M.comptes(id), M.comptes(vers)
    if not a or not b then return end
    local caisse = metier and 'e:' .. metier.compte or 'b:' .. a
    local ok = M.demander(vers, { titre = ('Facture de %s'):format(M.dollars(n)), texte = ('%s : %s'):format(M.nom(id), motif), oui = 'Payer', non = 'Refuser', duree = 30 }, function(oui)
        -- L'un des deux a pu changer de personnage ou partir entre-temps.
        if not DoesPlayerExist(vers) or M.comptes(vers) ~= b then return end
        local la = DoesPlayerExist(id) and M.comptes(id) == a
        if not oui then if la then M.dire(id, oui == false and 'Ta facture est refusée.' or 'Pas de réponse à ta facture.') end return end
        if not B.payer(b, caisse, n, motif) then
            M.dire(vers, 'Tu n’as pas assez d’argent.')
            return la and M.dire(id, 'La personne n’a pas assez d’argent.')
        end
        M.dire_argent(vers)
        M.dire(vers, ('Facture payée : %s.'):format(M.dollars(n)))
        if la then M.dire_argent(id) M.dire(id, ('%s a payé : %s%s.'):format(M.nom(vers), M.dollars(n), metier and (' pour ' .. ECO.comptes[metier.compte]) or '')) end
    end)
    M.dire(id, ok and 'Facture envoyée.' or 'Cette personne répond déjà à une demande.')
end, false)

-- Ce que montre l'onglet Banque.
function M.compte_menu(id)
    local cle = M.comptes(id)
    if not cle then return nil end
    local t, m = {}, M.metier(id)
    for i, l in ipairs(B.releve('b:' .. cle)) do if i > 12 then break end t[i] = { q = os.date('%d/%m %H:%M', l.q), n = l.n, motif = l.motif } end
    local g = B.grade(cle, m)
    local fiche = B.fiches(cle)[1]
    return { releve = t, fiche = fiche, prevu = B.prevu(cle), grade = B.nom_grade(m, g), salaire = ECO.metiers[m] and ECO.metiers[m].grades[g][2] or 0, heures = ECO.heures_mois }
end
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    for _, q in ipairs({ 'banque', 'virement', 'facture' }) do dernier[id .. q] = nil end
end)
-- Depuis la console du serveur seulement : mirage_argent <numéro du joueur> <montant>. Noté dans le journal.
RegisterCommand('mirage_argent', function(src, args)
    if tonumber(src) ~= 0 then return end
    local id, n = tonumber(args[1]), montant(args[2])
    local cle = id and DoesPlayerExist(id) and M.comptes(id)
    if not cle or not n then return print('mirage_argent <numéro du joueur> <montant>') end
    B.transferer('monde', 'b:' .. cle, n, 'Versement du serveur')
    M.dire_argent(id)
    print(('mirage_argent : %s versés à %s.'):format(M.dollars(n), M.nom(id)))
end, true)
