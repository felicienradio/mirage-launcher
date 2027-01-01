-- Tempête, tornade, séisme : une alerte sur le téléphone, deux minutes pour s'abriter, puis l'événement.
-- Le serveur tient l'heure, le trajet de la tornade et les dégâts. Aucun ne tue. Un seul événement à la fois par pays.
local P, E = A.P, ACTION.evenements
local cours, vus = {}, {} -- zone -> événement ; joueur -> dernier état envoyé
local plus = A.lire('abris') or {} -- abris ajoutés par les admins, à leur place exacte

local function abri_de(p)
    local mieux, d
    for _, l in ipairs({ ABRIS, plus }) do
        for _, a in ipairs(l) do
            local e = ACTION.plat(p, a)
            if not d or e < d then mieux, d = a, e end
        end
    end
    return mieux, d
end
local function abrite(p)
    for _, a in ipairs(ABRIS) do if ACTION.plat(p, a) <= E.abri then return true end end
    for _, a in ipairs(plus) do if ACTION.distance(p, a) <= E.abri_exact then return true end end
    return false
end
-- La zone d'un joueur : son pays, ou toute la carte sans mirage-monde.
local function zone(id) if A.avec_monde() then return A.monde('pays_de', id) end return 'partout' end
local function nom_zone(z) return A.monde('nom_pays', z) or 'la ville' end

-- Le ciel. mirage-monde règle le temps de chaque pays ; sans elle, on change celui du serveur, puis on le rend.
local function ciel(e, id, secondes)
    if e.z ~= 'partout' then return A.monde('imposer_meteo', e.z, id, secondes) end
    e.convar = e.convar or GetConvar('vimp_weather', 'none')
    SetConvar('vimp_weather', id)
end
local function rendre_ciel(e)
    if not GENRES[e.genre].meteo then return end
    if e.z ~= 'partout' then
        if e.avant then A.monde('imposer_meteo', e.z, e.avant, 60) end
    elseif e.convar then SetConvar('vimp_weather', e.convar) end
end

local function place(e, t) -- où est la tornade
    local s = math.max(0, (t - e.t0) / 1000)
    return { x = e.x + e.dx * s, y = e.y + e.dy * s }
end
local function etat(e)
    local t = GetGameTimer()
    local r = { genre = e.genre, nom = GENRES[e.genre].nom, phase = e.phase, reste = math.max(0, e.fin - os.time()), numero = e.numero }
    if e.x then r.x, r.y, r.dx, r.dy, r.ecoule = e.x, e.y, e.dx, e.dy, e.t0 and t - e.t0 or nil end
    return r
end
local function envoyer(id, e)
    vus[id] = e and e.numero .. e.phase or nil
    TriggerClientEvent('action:evenement', id, e and etat(e) or false)
end
local function dans(z)
    local l = {}
    for _, id in ipairs(A.joueurs()) do if zone(id) == z then l[#l + 1] = id end end
    return l
end
local function prevenir(id, e)
    local p = P:ou(id)
    local a = p and abri_de(p)
    local quand = e.phase == 'alerte' and ('Dans %s.'):format(A.duree(e.fin - os.time())) or 'En ce moment.'
    P:prevenir(id, 'alertes', 'Alerte : ' .. GENRES[e.genre].nom:lower(), ('%s %s%s'):format(quand, GENRES[e.genre].conseil, a and ' Abri : ' .. a.nom .. '.' or ''))
end

local numero = 0
local function finir(z)
    local e = cours[z]
    if not e then return end
    cours[z] = nil
    rendre_ciel(e)
    for id in pairs(vus) do
        if zone(id) == z then
            envoyer(id, nil)
            P:prevenir(id, 'alertes', 'Fin de l’alerte', ('%s : c’est fini.'):format(GENRES[e.genre].nom))
        end
    end
end
local function lancer(genre, z)
    local G = GENRES[genre]
    if not G or not z then return false, 'Impossible ici.' end
    if cours[z] then return false, 'Il y a déjà un événement ici.' end
    numero = numero + 1
    local e = { genre = genre, z = z, phase = 'alerte', fin = os.time() + E.alerte, numero = numero }
    if G.meteo then
        local m = z ~= 'partout' and A.monde('meteo', z)
        e.avant = m and m.id
        ciel(e, 'am_overcast', E.alerte + 30)
    end
    cours[z] = e
    for _, id in ipairs(dans(z)) do envoyer(id, e) prevenir(id, e) end
    return true, ('%s dans %s : %s.'):format(G.nom, A.duree(E.alerte), nom_zone(z))
end
local function commencer(e)
    local G = GENRES[e.genre]
    e.phase, e.fin = 'actif', os.time() + G.duree
    if G.meteo then ciel(e, G.meteo, G.duree + 30) end
    if G.vitesse then
        -- Elle part de loin et passe près d'un joueur, avec un peu d'écart.
        local l = dans(e.z)
        local p = l[1] and P:ou(l[math.random(#l)])
        if not p then return finir(e.z) end
        local a, ecart = math.random(360) * math.pi / 180, math.random(-50, 50)
        local c, s = math.cos(a), math.sin(a)
        e.x, e.y = p.x - c * G.depart - s * ecart, p.y - s * G.depart + c * ecart
        e.dx, e.dy, e.t0 = c * G.vitesse, s * G.vitesse, GetGameTimer()
    end
    e.coup = os.time() + (G.foudre or 3)
end

local function blesser(id, G, genre) TriggerClientEvent('action:degats', id, G.degats, genre) end
-- Vu en jeu : l'éclair du jeu est une vraie explosion, mortelle à l'endroit touché. Il tombe donc à 30 m au moins de tout le monde.
local function impact(p, l)
    for _ = 1, 12 do
        local a, d = math.random(360) * math.pi / 180, math.random(35, 50)
        local ici, libre = { x = p.x + math.cos(a) * d, y = p.y + math.sin(a) * d }, true
        for _, j in ipairs(l) do local q = P:ou(j) if q and ACTION.plat(q, ici) < 30 then libre = false end end
        if libre then return ici end
    end
end
local function expose(id)
    local p = P:ou(id)
    return p and A.vivant(id) and A.a_pied(id) and not abrite(p) and p or nil
end
local function agir(e, t)
    local G = GENRES[e.genre]
    if t < e.coup then return end
    local l = dans(e.z)
    if e.genre == 'tempete' then
        e.coup = t + G.foudre
        local dehors = {}
        for _, id in ipairs(l) do if expose(id) then dehors[#dehors + 1] = id end end
        if #dehors > 0 and math.random(100) <= G.chance then
            local id = dehors[math.random(#dehors)]
            local p = P:ou(id)
            local ici = impact(p, l)
            if ici then for _, j in ipairs(l) do TriggerClientEvent('action:foudre', j, ici.x + 0.0, ici.y + 0.0, p.z + 0.0) end end
            blesser(id, G, e.genre)
        end
    elseif e.genre == 'tornade' then
        e.coup = t + 3
        local c = place(e, GetGameTimer())
        for _, id in ipairs(l) do
            local p = P:ou(id)
            if p and A.vivant(id) and not abrite(p) and ACTION.plat(p, c) <= G.rayon then blesser(id, G, e.genre) end
        end
    else
        e.coup = t + G.secousse + math.random(G.pause[1], G.pause[2])
        for _, id in ipairs(l) do
            TriggerClientEvent('action:secousse', id, G.secousse)
            if expose(id) then blesser(id, G, e.genre) end
        end
    end
end

-- ---------------------------------------------------------------- tout seul, de temps en temps
local prochain = tonumber(GetResourceKvpString('prochain') or nil)
local function remettre(t)
    prochain = t + math.random(E.min, E.max)
    SetResourceKvp('prochain', tostring(prochain))
end
local function hasard()
    local l = A.joueurs()
    if #l == 0 then return end
    local z, total = zone(l[math.random(#l)]), 0
    for _, g in ipairs(ORDRE_GENRES) do total = total + GENRES[g].poids end
    local x = math.random(total)
    for _, g in ipairs(ORDRE_GENRES) do
        x = x - GENRES[g].poids
        if x <= 0 then return lancer(g, z) end
    end
end
A.secondes[#A.secondes + 1] = function(t)
    if E.auto then
        if not prochain or prochain > t + E.max then remettre(t) elseif t >= prochain then remettre(t) hasard() end
    end
    for z, e in pairs(cours) do
        if t >= e.fin then if e.phase == 'alerte' then commencer(e) else finir(z) end end
        if cours[z] and e.phase == 'actif' then agir(e, t) end
    end
    -- Chacun voit l'événement de son pays, même s'il arrive au milieu ou passe la frontière.
    for _, id in ipairs(A.joueurs()) do
        local e = cours[zone(id) or '']
        local v = e and e.numero .. e.phase or nil
        if vus[id] ~= v then
            local nouveau = e and not tostring(vus[id]):find('^' .. e.numero .. '%l')
            envoyer(id, e)
            if nouveau then prevenir(id, e) end
        end
    end
end
A.partis[#A.partis + 1] = function(id) vus[id] = nil end
AddEventHandler('onResourceStop', function(r)
    if r == GetCurrentResourceName() then for _, e in pairs(cours) do pcall(rendre_ciel, e) end end
end)
RegisterNetEvent('action:evenement:demande', function()
    local id = tonumber(source)
    if id and not A.trop_tot(id, 'evenement', 5000) then vus[id] = nil end -- renvoyé à la seconde suivante
end)
-- Console du serveur ou admin : /evenement tempete mariana, /evenement stop mariana
RegisterCommand('evenement', function(src, args)
    local id = tonumber(src) or 0
    if id ~= 0 and not P:admin(id) then return end
    local z = args[2] or (id ~= 0 and zone(id)) or 'partout'
    if A.avec_monde() and not A.monde('nom_pays', z) or not A.avec_monde() and z ~= 'partout' then z = nil end
    local texte
    if args[1] == 'stop' then if z then finir(z) end texte = 'Événement arrêté.' else local _, m = lancer(args[1], z) texte = m end
    if id ~= 0 then P:dire(id, texte) else print(texte) end
end, false) -- le droit est vérifié au début

-- ---------------------------------------------------------------- l'appli
local function page(id, message)
    local p, z, blocs = P:ou(id), zone(id), {}
    local e = z and cours[z]
    local function b(x) blocs[#blocs + 1] = x end
    if message then b{ t = 'texte', texte = message } end
    if e then
        b{ t = 'titre', texte = GENRES[e.genre].nom }
        b{ t = 'texte', texte = (e.phase == 'alerte' and 'Arrive dans %s. ' or 'En cours, encore %s. '):format(A.duree(e.fin - os.time())) .. GENRES[e.genre].conseil }
    else
        b{ t = 'vide', texte = 'Aucune alerte en ce moment.' }
    end
    b{ t = 'titre', texte = 'Abri le plus proche' }
    if p then
        local a, d = abri_de(p)
        if abrite(p) then b{ t = 'texte', texte = 'Tu es à l’abri ici.' } end
        b{ t = 'ligne', titre = a.nom, sous = d < 1000 and ('%d m'):format(math.floor(d)) or ('%.1f km'):format(d / 1000), fin = 'GPS', action = 'abri' }
    end
    b{ t = 'titre', texte = 'La mer' }
    b{ t = 'texte', texte = A.mer_texte() }
    if P:admin(id) then
        b{ t = 'titre', texte = 'Admin : ' .. (z and nom_zone(z) or 'aucun pays') }
        if e then b{ t = 'bouton', texte = 'Arrêter', action = 'arreter', genre = 'rouge' }
        else for _, g in ipairs(ORDRE_GENRES) do b{ t = 'bouton', texte = GENRES[g].nom, action = 'lancer', valeur = g } end end
        b{ t = 'bouton', texte = A.mer_ce_soir() and 'Éteindre la mer' or 'Allumer la mer', action = 'mer' }
        b{ t = 'champ', cle = 'nom', texte = 'Nom de l’abri', max = 30 }
        b{ t = 'bouton', texte = 'Ajouter un abri ici', action = 'ajouter' }
        for i, a in ipairs(plus) do b{ t = 'ligne', titre = a.nom, sous = 'Abri ajouté', fin = 'Enlever', action = 'enlever', valeur = i } end
    end
    P:montrer(id, 'alertes', { titre = 'Alertes', vider = { 'nom' }, blocs = blocs })
end
A.appli({ cle = 'alertes', nom = 'Alertes', couleurs = '#ffd35c,#d9622a', icone = 'M12 2l11 20H1zM11 9h2v6h-2zm0 8h2v2h-2z' }, function(id, action, valeur, champs)
    if action == 'ouvrir' then return page(id) end
    if A.trop_tot(id, 'alertes', 400) then return end
    local p = P:ou(id)
    if action == 'abri' then if p then A.gps(id, (abri_de(p))) end return end
    if not P:admin(id) then return end
    if action == 'lancer' then
        local _, m = lancer(valeur, zone(id))
        page(id, m)
    elseif action == 'arreter' then finir(zone(id)) page(id, 'Arrêté.')
    elseif action == 'mer' then A.mer_changer() page(id)
    elseif action == 'ajouter' and p and #plus < 40 then
        plus[#plus + 1] = { nom = A.texte(champs.nom, 30) or 'Abri', x = p.x, y = p.y, z = p.z }
        A.garder('abris', plus)
        page(id, 'Abri ajouté.')
    elseif action == 'enlever' and plus[valeur] then
        table.remove(plus, valeur)
        A.garder('abris', plus)
        page(id, 'Abri enlevé.')
    end
end)
