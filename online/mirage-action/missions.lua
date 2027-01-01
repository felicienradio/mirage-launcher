-- Les missions des admins. Un admin les écrit depuis son téléphone, en se plaçant aux bons endroits ; les joueurs les font
-- à plusieurs. Le serveur suit chaque étape. La récompense est mise de côté au départ : gagnée, partagée, sinon rendue.
local P, M = A.P, ACTION.missions
local missions = {} -- { id, nom, prime, compte, ouverte, etapes = { { t, x, y, z, n, texte, cx, cy, cz } } }
local parties, de, numero = {}, {}, 0 -- en cours ; joueur -> sa partie

local function lieu(e) return tonumber(e.x) and tonumber(e.y) and tonumber(e.z) and true or false end
for _, m in ipairs(A.lire('missions') or {}) do
    local ok = type(m) == 'table' and A.entier(m.id, 1, 1e9) and A.texte(m.nom, 30) and type(m.etapes) == 'table'
    for _, e in ipairs(ok and m.etapes or {}) do
        ok = ok and type(e) == 'table' and ETAPES[e.t] and lieu(e) and (e.t ~= 'livrer' or lieu({ x = e.cx, y = e.cy, z = e.cz }))
        if ok then e.n = A.entier(e.n, 1, M.tenir[2]) or (e.t == 'tuer' or e.t == 'survivre') and 1 or nil end
    end
    if ok then
        m.id = math.floor(m.id)
        m.prime = A.entier(m.prime, 0, M.prime) or 0
        m.compte = m.compte == M.payeurs[2][1] and m.compte or M.payeurs[1][1]
        missions[#missions + 1] = m
    end
end
local function garder() A.garder('missions', missions) end
local function mission(n) for i, m in ipairs(missions) do if m.id == n then return m, i end end end

-- ---------------------------------------------------------------- l'argent mis de côté
-- Chaque somme promise est notée. Après un arrêt brutal, ce qui restait promis retourne à qui l'avait donné.
local reserves = {}
local function noter() A.garder('reserves', reserves) end
local function reserver(compte, n)
    if n == 0 then return {} end
    if (P:caisse(compte) or 0) < n or not P:virer(compte, M.compte, n, 'Récompense de mission') then return nil end
    local r = { compte = compte, n = n }
    reserves[#reserves + 1] = r
    noter()
    return r
end
local function rendre(r)
    if not r.n then return end
    local ok = r.n == 0
    if not ok and (P:caisse(M.compte) or 0) >= r.n then ok = P:virer(M.compte, r.compte, r.n, 'Récompense non donnée') end
    if not ok then return end
    for i, x in ipairs(reserves) do if x == r then table.remove(reserves, i) break end end
    noter()
end
for _, r in ipairs(A.lire('reserves') or {}) do
    if type(r) == 'table' and type(r.compte) == 'string' and A.entier(r.n, 1, M.prime) then reserves[#reserves + 1] = { compte = r.compte, n = math.floor(r.n) } end
end
for i = #reserves, 1, -1 do rendre(reserves[i]) end
local function partager(partie, gens)
    local r = partie.reserve
    local part = r.n and #gens > 0 and r.n // #gens or 0
    if part == 0 then return 0 end
    for _, id in ipairs(gens) do
        if (P:caisse(M.compte) or 0) >= part and P:gagner(id, M.compte, part, 'Mission : ' .. partie.m.nom) then
            r.n = r.n - part
            noter()
        end
    end
    return part
end

-- ---------------------------------------------------------------- une partie
local function gens(partie)
    local l = {}
    for id in pairs(partie.gens) do l[#l + 1] = id end
    table.sort(l)
    return l
end
local function etat(partie)
    local e = partie.m.etapes[partie.i]
    return {
        titre = partie.m.nom, i = partie.i, total = #partie.m.etapes, prime = partie.prime, morts = partie.morts,
        etape = { t = e.t, x = e.x + 0.0, y = e.y + 0.0, z = e.z + 0.0, n = e.n, texte = e.texte or ETAPES[e.t] },
        porteur = partie.porteur, colis = partie.colis, tenu = partie.tenu,
    }
end
local function montrer_jeu(partie) for id in pairs(partie.gens) do TriggerClientEvent('action:mission', id, etat(partie)) end end
local function but(partie)
    local e = partie.m.etapes[partie.i]
    return e.t == 'livrer' and not partie.porteur and partie.colis or e
end
local function guider(partie)
    local b = but(partie)
    for id in pairs(partie.gens) do A.gps(id, { x = b.x, y = b.y, z = b.z, nom = partie.m.nom }) end
end
local function etape(partie, i)
    local e = partie.m.etapes[i]
    partie.i, partie.debut, partie.arrive, partie.morts, partie.ko = i, GetGameTimer(), nil, {}, {}
    partie.porteur, partie.tenu = nil, e.t == 'survivre' and 0 or nil
    partie.colis = e.t == 'livrer' and { x = e.cx, y = e.cy, z = e.cz } or nil
    for id, g in pairs(partie.gens) do g.la = P:ou(id) or g.la end
    montrer_jeu(partie)
    guider(partie)
end
local function sortir(id)
    local partie = parties[de[id]]
    de[id] = nil
    if not partie then return end
    partie.gens[id] = nil
    TriggerClientEvent('action:mission', id, false)
    return partie
end
local function finir(partie, texte)
    for _, id in ipairs(gens(partie)) do
        sortir(id)
        if texte then P:dire(id, texte) end
    end
    parties[partie.n] = nil
    rendre(partie.reserve or {})
end
local function quitter(id, texte)
    local partie = parties[de[id]]
    if not partie then return end
    local p = partie.gens[id].vu
    sortir(id)
    if texte and P:cle(id) then P:dire(id, texte) end
    if not next(partie.gens) then return finir(partie) end
    if partie.chef == id then partie.chef = gens(partie)[1] end
    if partie.etat ~= 'jeu' then return end
    if partie.porteur == id then -- le colis tombe là où il était
        partie.porteur, partie.colis = nil, p or partie.colis
        guider(partie)
    end
    montrer_jeu(partie)
end
local function reussir(partie)
    local e, la = partie.m.etapes[#partie.m.etapes], {}
    for _, id in ipairs(gens(partie)) do
        local p = P:ou(id)
        if p and A.vivant(id) and ACTION.plat(p, e) <= M.presence then la[#la + 1] = id end
    end
    local part = partager(partie, la)
    for _, id in ipairs(la) do
        local faits = A.lire('faits:' .. P:cle(id)) or {}
        faits['m' .. partie.m.id] = os.time()
        A.garder('faits:' .. P:cle(id), faits)
        P:prevenir(id, 'defis', partie.m.nom, part > 0 and ('Réussi : %s pour toi.'):format(P:dollars(part)) or 'Réussi !')
    end
    finir(partie, 'Mission terminée.')
end
local function suivante(partie)
    if partie.i >= #partie.m.etapes then return reussir(partie) end
    etape(partie, partie.i + 1)
end

-- Arriver plus vite qu'un avion n'est pas un trajet.
local function trajet_vrai(partie, id, p)
    local g = partie.gens[id]
    return not g.la or ACTION.plat(g.la, p) <= M.vitesse * ((GetGameTimer() - partie.debut) / 1000 + 1)
end
local function suivre(partie)
    local e = partie.m.etapes[partie.i]
    local pres = {}
    for _, id in ipairs(gens(partie)) do
        local p = P:ou(id)
        if p then
            partie.gens[id].vu = p
            local la = e.t == 'livrer' and partie.colis or e
            if partie.porteur ~= id and trajet_vrai(partie, id, p) then
                local d = ACTION.distance(p, la)
                if e.t == 'aller' and d <= M.zone then return suivante(partie) end
                if e.t == 'livrer' and not partie.porteur and d <= M.prendre and A.a_pied(id) then
                    partie.porteur, partie.colis = id, nil
                    partie.debut = GetGameTimer()
                    for j, g in pairs(partie.gens) do g.la = P:ou(j) or g.la end
                    montrer_jeu(partie)
                    guider(partie)
                    return
                end
                if e.t == 'tuer' and d <= M.combat and not partie.arrive then partie.arrive = GetGameTimer() end
                if e.t == 'survivre' and d <= M.tenir_rayon then pres[#pres + 1] = id end
            elseif partie.porteur == id and trajet_vrai(partie, id, p) and ACTION.distance(p, e) <= M.zone then
                return suivante(partie)
            end
        end
    end
    if e.t == 'survivre' and #pres > 0 then
        partie.tenu = partie.tenu + 1
        if partie.tenu >= e.n then return suivante(partie) end
        montrer_jeu(partie)
    end
end
A.secondes[#A.secondes + 1] = function(t)
    local l = {}
    for _, partie in pairs(parties) do l[#l + 1] = partie end
    for _, partie in ipairs(l) do
        for _, id in ipairs(gens(partie)) do
            if P:cle(id) ~= partie.gens[id].cle then quitter(id)
            elseif P:empeche(id) or P:en_service(id) then quitter(id, 'Tu ne peux plus faire cette mission.')
            elseif partie.etat == 'jeu' and not A.vivant(id) then quitter(id, 'Tu es à terre : mission perdue.') end
        end
        if parties[partie.n] then
            if t >= partie.fin then finir(partie, partie.etat == 'jeu' and 'Trop tard : mission ratée.' or 'L’équipe a attendu trop longtemps.')
            elseif partie.etat == 'jeu' then suivre(partie) end
        end
    end
end
AddEventHandler('playerDied', function(id)
    id = tonumber(id)
    if id and de[id] and parties[de[id]].etat == 'jeu' then quitter(id, 'Tu es à terre : mission perdue.') end
end)
A.partis[#A.partis + 1] = function(id) quitter(id) end

-- Un ennemi au sol. Chaque jeu a les siens : le premier qui le dit compte pour toute l'équipe, à un rythme possible.
RegisterNetEvent('action:mission:ko', function(n, i)
    local id, t = tonumber(source), GetGameTimer()
    local partie = id and parties[de[id]]
    if not partie or partie.etat ~= 'jeu' or partie.i ~= n then return end
    local e, p = partie.m.etapes[partie.i], P:ou(id)
    if e.t ~= 'tuer' or math.type(i) ~= 'integer' or i < 1 or i > e.n or partie.morts[i] then return end
    if not p or ACTION.plat(p, e) > M.combat + 20 or not A.vivant(id) then return end
    if not partie.arrive or t - partie.arrive < 2000 or partie.ko[id] and t - partie.ko[id] < M.ko then return end
    partie.ko[id], partie.morts[i] = t, true
    for k = 1, e.n do if not partie.morts[k] then return montrer_jeu(partie) end end
    suivante(partie)
end)
RegisterNetEvent('action:mission:demande', function()
    local id = tonumber(source)
    local partie = id and parties[de[id]]
    if partie and partie.etat == 'jeu' and not A.trop_tot(id, 'mission', 3000) then TriggerClientEvent('action:mission', id, etat(partie)) end
end)

-- ---------------------------------------------------------------- former une équipe
local function refus(id, m)
    local non = A.non(id) or de[id] and 'Tu as déjà une mission.' or P:en_service(id) and 'Finis d’abord ton service.'
    if non then return non end
    local permis, pourquoi = A.monde('mission_permise', id)
    if permis == false then return pourquoi or 'Pas de mission ici.' end
    local q = tonumber((A.lire('faits:' .. P:cle(id)) or {})['m' .. m.id])
    if q and os.time() - q < M.pause then return ('Déjà faite. Reviens dans %s.'):format(A.duree(M.pause - os.time() + q)) end
end
local function entrer(partie, id) partie.gens[id], de[id] = { cle = P:cle(id) }, partie.n end
local function creer(id, m)
    if not m or not m.ouverte then return 'Cette mission n’existe plus.' end
    local non = refus(id, m)
    if non then return non end
    numero = numero + 1
    local copie = { id = m.id, nom = m.nom, compte = m.compte, prime = m.prime, etapes = {} }
    for i, e in ipairs(m.etapes) do local c = {} for k, v in pairs(e) do c[k] = v end copie.etapes[i] = c end
    local partie = { n = numero, m = copie, etat = 'attente', chef = id, gens = {}, fin = os.time() + M.attente, prime = m.prime }
    parties[numero] = partie
    entrer(partie, id)
end
local function rejoindre(id, partie)
    if not partie or partie.etat ~= 'attente' then return 'Cette équipe est déjà partie.' end
    if #gens(partie) >= M.equipe then return 'L’équipe est complète.' end
    local non = refus(id, partie.m)
    if non then return non end
    entrer(partie, id)
    for j in pairs(partie.gens) do if j ~= id then P:dire(j, P:nom(id) .. ' rejoint l’équipe.') end end
end
local function partir(id)
    local partie = parties[de[id]]
    if not partie or partie.etat ~= 'attente' or partie.chef ~= id then return end
    local r = reserver(partie.m.compte, partie.prime)
    if not r then return 'La caisse ne peut pas payer la récompense. Reviens plus tard.' end
    partie.reserve, partie.etat, partie.fin = r, 'jeu', os.time() + M.duree
    etape(partie, 1)
end

-- ---------------------------------------------------------------- l'appli des joueurs
local function page(id, message)
    local blocs, partie = {}, parties[de[id]]
    local function b(x) blocs[#blocs + 1] = x end
    if message then b{ t = 'texte', texte = message } end
    if partie then
        b{ t = 'titre', texte = partie.m.nom }
        if partie.etat == 'jeu' then
            local e = partie.m.etapes[partie.i]
            b{ t = 'ligne', titre = e.texte or ETAPES[e.t], sous = ('Étape %d sur %d'):format(partie.i, #partie.m.etapes), fin = 'GPS', action = 'gps' }
        end
        for _, j in ipairs(gens(partie)) do b{ t = 'ligne', titre = P:nom(j), sous = j == partie.chef and 'Chef d’équipe' or 'Équipier' } end
        if partie.etat == 'attente' then
            if partie.chef == id then b{ t = 'bouton', texte = 'Partir', action = 'partir', genre = 'vert' } else b{ t = 'texte', texte = 'Le chef va lancer la mission.' } end
        end
        b{ t = 'bouton', texte = 'Quitter', action = 'quitter', genre = 'rouge' }
    else
        local n = 0
        b{ t = 'titre', texte = 'Équipes qui attendent' }
        for _, x in pairs(parties) do
            if x.etat == 'attente' then
                n = n + 1
                b{ t = 'ligne', titre = x.m.nom, sous = ('%s, %d sur %d'):format(P:nom(x.chef), #gens(x), M.equipe), fin = 'Rejoindre', action = 'rejoindre', valeur = x.n }
            end
        end
        if n == 0 then b{ t = 'vide', texte = 'Aucune.' } end
        b{ t = 'titre', texte = 'Missions' }
        n = 0
        for _, m in ipairs(missions) do
            if m.ouverte then
                n = n + 1
                b{ t = 'ligne', titre = m.nom, sous = #m.etapes > 1 and #m.etapes .. ' étapes, à partager' or '1 étape, à partager', fin = P:dollars(m.prime), action = 'creer', valeur = m.id }
            end
        end
        if n == 0 then b{ t = 'vide', texte = 'Pas encore de mission.' } end
    end
    if P:admin(id) then b{ t = 'bouton', texte = 'Écrire des missions', action = 'gerer' } end
    P:montrer(id, 'defis', { titre = 'Missions', blocs = blocs })
end

-- ---------------------------------------------------------------- l'appli des admins
-- Une erreur garde ce qui est déjà écrit dans les champs.
local function rate(t) return t and (t:find('^Écris') or t:find('^Trop') or t:find('^Attends')) end
local function page_liste(id, message)
    local blocs = {}
    if message then blocs[1] = { t = 'texte', texte = message } end
    for _, m in ipairs(missions) do blocs[#blocs + 1] = { t = 'ligne', titre = m.nom, sous = m.ouverte and 'Ouverte' or 'Fermée', fin = P:dollars(m.prime), action = 'modifier', valeur = m.id } end
    blocs[#blocs + 1] = { t = 'titre', texte = 'Nouvelle mission' }
    blocs[#blocs + 1] = { t = 'champ', cle = 'nom', texte = 'Nom', max = 30 }
    blocs[#blocs + 1] = { t = 'champ', cle = 'prime', texte = ('Récompense (%d $ au plus)'):format(M.prime), chiffres = true, max = 4 }
    blocs[#blocs + 1] = { t = 'bouton', texte = 'Créer', action = 'nouvelle', genre = 'vert' }
    P:montrer(id, 'defis', { titre = 'Écrire', retour = 'ouvrir', vider = not rate(message) and { 'nom', 'prime', 'nombre', 'texte' } or nil, blocs = blocs })
end
local function page_mission(id, m, message)
    local blocs = {}
    local function b(x) blocs[#blocs + 1] = x end
    if message then b{ t = 'texte', texte = message } end
    for i, e in ipairs(m.etapes) do
        local plus = e.t == 'tuer' and (' : %d ennemis'):format(e.n) or e.t == 'survivre' and (' : %d s'):format(e.n) or ''
        b{ t = 'ligne', titre = ('%d. %s%s'):format(i, ETAPES[e.t], plus), sous = e.texte or '', fin = 'Enlever', action = 'enlever', valeur = ('%d:%d'):format(m.id, i) }
    end
    if #m.etapes == 0 then b{ t = 'vide', texte = 'Aucune étape.' } end
    if not m.ouverte then
        b{ t = 'titre', texte = 'Ajouter, là où tu es' }
        b{ t = 'champ', cle = 'texte', texte = 'Consigne (facultatif)', max = 60 }
        b{ t = 'champ', cle = 'nombre', texte = 'Ennemis, ou secondes à tenir', chiffres = true, max = 3 }
        b{ t = 'bouton', texte = 'Aller ici', action = 'ajouter', valeur = 'aller:' .. m.id }
        b{ t = 'bouton', texte = m.colis and 'Colis posé : le changer' or 'Poser le colis ici', action = 'ajouter', valeur = 'colis:' .. m.id }
        if m.colis then b{ t = 'bouton', texte = 'Livrer ici', action = 'ajouter', valeur = 'livrer:' .. m.id } end
        b{ t = 'bouton', texte = 'Combattre ici', action = 'ajouter', valeur = 'tuer:' .. m.id }
        b{ t = 'bouton', texte = 'Tenir ici', action = 'ajouter', valeur = 'survivre:' .. m.id }
        for _, c in ipairs(M.payeurs) do if c[1] == m.compte then b{ t = 'ligne', titre = 'Payé par : ' .. c[2], sous = 'En caisse : ' .. P:dollars(P:caisse(c[1]) or 0), fin = 'Changer', action = 'payeur', valeur = m.id } end end
        b{ t = 'bouton', texte = 'Supprimer', action = 'supprimer', valeur = m.id, genre = 'rouge' }
    end
    b{ t = 'bouton', texte = m.ouverte and 'Fermer aux joueurs' or 'Ouvrir aux joueurs', action = 'basculer', valeur = m.id, genre = 'vert' }
    P:montrer(id, 'defis', { titre = m.nom, retour = 'gerer', vider = not rate(message) and { 'nombre', 'texte' } or nil, blocs = blocs })
end
local function ajouter(id, m, t, champs)
    local p = P:ou(id)
    if not p then return 'Attends un instant.' end
    if t == 'colis' then m.colis = { x = p.x, y = p.y, z = p.z } garder() return 'Colis posé. Va maintenant au lieu de livraison.' end
    if #m.etapes >= M.etapes then return ('%d étapes au plus.'):format(M.etapes) end
    local e = { t = t, x = p.x, y = p.y, z = p.z, texte = A.texte(champs.texte, 60) }
    if t == 'tuer' then
        e.n = A.entier(champs.nombre, 1, M.ennemis)
        if not e.n then return ('Écris un nombre d’ennemis, de 1 à %d.'):format(M.ennemis) end
    elseif t == 'survivre' then
        e.n = A.entier(champs.nombre, M.tenir[1], M.tenir[2])
        if not e.n then return ('Écris un temps, de %d à %d secondes.'):format(M.tenir[1], M.tenir[2]) end
    elseif t == 'livrer' then
        if not m.colis then return 'Pose d’abord le colis.' end
        if ACTION.plat(m.colis, p) < 30 then return 'Trop près du colis.' end
        e.cx, e.cy, e.cz, m.colis = m.colis.x, m.colis.y, m.colis.z, nil
    end
    m.etapes[#m.etapes + 1] = e
    garder()
    return 'Étape ajoutée.'
end
local ADMIN = {
    gerer = function(id) page_liste(id) end,
    nouvelle = function(id, _, champs)
        local nom, prime = A.texte(champs.nom, 30), A.entier(champs.prime, 0, M.prime)
        if not nom or not prime then return page_liste(id, ('Écris un nom et une récompense de 0 à %d $.'):format(M.prime)) end
        if #missions >= M.max then return page_liste(id, 'Trop de missions : supprimes-en une.') end
        local n = 0
        for _, m in ipairs(missions) do n = math.max(n, m.id) end
        n = math.max(n, tonumber(GetResourceKvpString('numero') or nil) or 0) + 1 -- un numéro ne sert jamais deux fois
        SetResourceKvp('numero', tostring(n))
        missions[#missions + 1] = { id = n, nom = nom, prime = prime, compte = M.payeurs[1][1], ouverte = false, etapes = {} }
        garder()
        page_mission(id, missions[#missions])
    end,
    modifier = function(id, valeur) local m = mission(valeur) if m then page_mission(id, m) end end,
    ajouter = function(id, valeur, champs)
        local t, n = tostring(valeur):match('^(%l+):(%d+)$')
        local m = mission(tonumber(n))
        if m and not m.ouverte and (ETAPES[t] or t == 'colis') then page_mission(id, m, ajouter(id, m, t, champs)) end
    end,
    enlever = function(id, valeur)
        local n, i = tostring(valeur):match('^(%d+):(%d+)$')
        local m = mission(tonumber(n))
        if not m or not m.etapes[tonumber(i)] then return end
        if m.ouverte then return page_mission(id, m, 'Ferme d’abord la mission.') end
        table.remove(m.etapes, tonumber(i))
        garder()
        page_mission(id, m)
    end,
    payeur = function(id, valeur)
        local m = mission(valeur)
        if not m or m.ouverte then return end
        m.compte = m.compte == M.payeurs[1][1] and M.payeurs[2][1] or M.payeurs[1][1]
        garder()
        page_mission(id, m)
    end,
    basculer = function(id, valeur)
        local m = mission(valeur)
        if not m then return end
        if #m.etapes == 0 then return page_mission(id, m, 'Ajoute d’abord une étape.') end
        m.ouverte = not m.ouverte
        garder()
        page_mission(id, m)
    end,
    supprimer = function(id, valeur)
        local m, i = mission(valeur)
        if not m or m.ouverte then return end
        table.remove(missions, i)
        garder()
        page_liste(id, 'Mission supprimée.')
    end,
}
A.appli({ cle = 'defis', nom = 'Missions', couleurs = '#8f7bff,#c13f8c', icone = 'M5 2h2v20H5zM8 3h12l-3 4.500 3 4.500H8z' }, function(id, action, valeur, champs)
    if action == 'ouvrir' then return page(id) end
    if A.trop_tot(id, 'defis', 400) then return end
    if ADMIN[action] then
        if P:admin(id) then ADMIN[action](id, valeur, champs) end
        return
    end
    local partie = parties[de[id]]
    if action == 'creer' then page(id, creer(id, (mission(valeur))))
    elseif action == 'rejoindre' then page(id, rejoindre(id, parties[valeur]))
    elseif action == 'partir' then page(id, partir(id))
    elseif action == 'quitter' then quitter(id, 'Mission abandonnée.') page(id)
    elseif action == 'gps' and partie and partie.etat == 'jeu' then
        local b = but(partie)
        A.gps(id, { x = b.x, y = b.y, z = b.z, nom = partie.m.nom })
    end
end)
AddEventHandler('onResourceStop', function(r)
    if r ~= GetCurrentResourceName() then return end
    local l = {}
    for _, partie in pairs(parties) do l[#l + 1] = partie end
    for _, partie in ipairs(l) do pcall(finir, partie, 'La mission s’arrête : le serveur change quelque chose.') end
end)
