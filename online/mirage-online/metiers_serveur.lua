-- Policier, éboueur, pompier. Le serveur décide de tout : qui est en service, ce qui brûle, ce qui est ramassé, qui est
-- menotté, et qui est payé. Le jeu du joueur propose des lieux et dit ce qu'il fait ; le serveur vérifie les distances.
local M = MIRAGE
local service, dehors, tournees, porte, menotte, escorte, prison, appels, dernier = {}, {}, {}, {}, {}, {}, {}, {}, {}
local feux, feu_n, feu_prochain, attend = {}, 0, 0, {}
local amende_a, cles = {}, {}

local function ms() return GetGameTimer() end
local function trop_vite(id, quoi, delai)
    local k = id .. quoi
    if dernier[k] and ms() - dernier[k] < delai then return true end
    dernier[k] = ms()
    return false
end
local function en_service(id, quoi) return service[id] == quoi and DoesPlayerExist(id) end
local function equipe(quoi)
    local t = {}
    for id, q in pairs(service) do if q == quoi and DoesPlayerExist(id) then t[#t + 1] = id end end
    table.sort(t)
    return t
end
local function a_cote(id, p, m)
    local ici = M.ou(id)
    return ici and p and M.distance(ici, p) <= m or false
end
local function lieu_veh(net)
    if not net or net == 0 then return nil end
    local ok, p = pcall(GetEntityCoords, net)
    if ok and p and (p.x ~= 0 or p.y ~= 0) then return p end
end
local function etat_public(id, cle, v)
    pcall(function() Player(id).state:set(cle, v, true) end)
end
-- Le lieu de service le plus proche (un admin peut en poser plusieurs), et s'il est à moins de `m` mètres.
local function au_lieu(id, quoi, m)
    local ici = M.ou(id)
    if not ici then return nil end
    local mieux, d = nil, m or 30
    for _, p in ipairs(M.points()) do
        if p.type == quoi and M.distance(p, ici) <= d then mieux, d = p, M.distance(p, ici) end
    end
    return mieux
end
local function garage(p, quoi)
    local s = SERVICES[quoi]
    if M.distance(p, s) < 5 then return s.garage end
    return { x = p.x, y = p.y, z = p.z, cap = 0.0, route = true }
end
local function ranger(id)
    if attend[id] and attend[id].quoi == 'vehicule' then attend[id] = nil end
    if DoesPlayerExist(id) then TriggerClientEvent('metier:effacer', id) end
    if dehors[id] then pcall(DeleteEntity, dehors[id]) dehors[id] = nil end
end
-- Un véhicule détruit libère son numéro, qui peut resservir : on l'oublie tout de suite.
AddEventHandler('entityRemoved', function(net)
    net = tonumber(net)
    for id, n in pairs(dehors) do if n == net then dehors[id] = nil end end
end)

-- ---------------------------------------------------------------- service, véhicules
local function dire_service(id)
    local q = service[id]
    TriggerClientEvent('metier:service', id, q or false)
    etat_public(id, 'service', q or false)
    if q then TriggerEvent('mirage:service', id) end
end
local function quitter_tournee(id)
    local t = tournees[id]
    tournees[id], porte[id] = nil, nil
    if not t then return end
    for i, x in ipairs(t.equipe) do if x == id then table.remove(t.equipe, i) break end end
    TriggerClientEvent('ordures:etat', id, false)
end
local function fin_service(id, muet)
    if not service[id] then return end
    quitter_tournee(id)
    ranger(id)
    appels[id] = nil
    service[id] = nil
    dire_service(id)
    if not muet then M.dire(id, 'Fin de service. À bientôt !') end
end
RegisterCommand('service', function(src, args)
    local id = tonumber(src)
    if trop_vite(id, 'service', 1500) then return end
    if service[id] then return fin_service(id) end
    if menotte[id] or prison[id] then return M.dire(id, 'Pas maintenant : tu es menotté ou en prison.') end
    local q = (args[1] or M.metier(id)):lower()
    local s = SERVICES[q]
    if not s then return M.dire(id, 'Exemple : /service police. Métiers à service : police, eboueur, pompier, taxi.') end
    if not au_lieu(id, q, 30) then return M.dire(id, ('Va au lieu de travail pour prendre ton service : %s, sur la carte.'):format(s.lieu)) end
    if M.metier(id) ~= q then
        -- Sans patron, on est embauché sur place ; avec un patron, la candidature part et il faudra un entretien.
        local r = M.postuler(id, q)
        if r then M.dire(id, r) end
        if M.metier(id) ~= q then return end
    end
    local permis, pourquoi = M.monde('peut_exercer', id, q)
    if permis == false then return M.dire(id, pourquoi) end
    service[id] = q
    dire_service(id)
    if q == 'pompier' then for n, f in pairs(feux) do TriggerClientEvent('feu:etat', id, n, f.vue) end end
    M.dire(id, ('Tu es en service : %s. Le menu F1, onglet Service, fait tout.'):format(s.nom))
end, false)

RegisterCommand('vehicule', function(src, args)
    local id = tonumber(src)
    local q = service[id]
    if not q then return M.dire(id, 'Prends d’abord ton service.') end
    if trop_vite(id, 'vehicule', 3000) then return end
    local p = au_lieu(id, q, 45)
    if not p then return M.dire(id, ('Les véhicules sont au garage : %s.'):format(SERVICES[q].lieu)) end
    local v = SERVICES[q].vehicules[tonumber(args[1]) or 1]
    if not v then return M.dire(id, 'Ce véhicule n’existe pas.') end
    ranger(id)
    attend[id] = { quoi = 'vehicule', modele = v.modele }
    TriggerClientEvent('metier:creer', id, v, garage(p, q))
end, false)
RegisterCommand('ranger', function(src)
    local id = tonumber(src)
    if not dehors[id] and not (attend[id] and attend[id].quoi == 'vehicule') then return M.dire(id, 'Tu n’as pas de véhicule de service dehors.') end
    ranger(id)
    M.dire(id, 'Véhicule rangé.')
end, false)
RegisterNetEvent('metier:cree', function(net)
    local id = tonumber(source)
    net = tonumber(net)
    local a = attend[id]
    if not a or a.quoi ~= 'vehicule' or a.verif or not net or net <= 0 or net ~= math.floor(net) then return end
    net, a.verif = math.floor(net), true
    CreateThread(function()
        for _ = 1, 20 do
            if attend[id] ~= a then return end
            -- Le bon modèle, et bien à ce joueur : sinon un jeu modifié pourrait faire ranger la voiture d'un autre.
            local ok, e, t, m, chef = pcall(function() return DoesEntityExist(net), GetEntityType(net), GetEntityModel(net), NetworkGetEntityOwner(net) end)
            if ok and e and t == 2 and m and ('0x%016X'):format(m):upper() == a.modele:upper() and chef == id then
                for _, n in pairs(dehors) do if n == net then attend[id] = nil return end end
                attend[id], dehors[id] = nil, net
                return
            end
            Wait(400)
        end
        a.verif = nil
        print(('metier:cree : véhicule %s non reconnu'):format(net))
    end)
end)

-- ---------------------------------------------------------------- lieux proposés par le jeu d'un joueur (bords de route)
-- Le serveur ne connaît pas les routes : il en demande, et ne garde que des points à une distance raisonnable.
local function demander_lieux(id, quoi, centre, min, max, combien)
    attend[id .. quoi] = { centre = centre, min = min, max = max, combien = combien, jusqu = ms() + 20000 }
    TriggerClientEvent('metier:lieux?', id, quoi, { x = centre.x, y = centre.y, z = centre.z }, min, max, combien)
end
M.demander_lieux = demander_lieux
M.empeche = function(id) return menotte[id] or prison[id] or false end
local SUITE = { livraison = function(id, lieux) M.course(id, lieux) end }
M.SUITE = SUITE -- missions.lua y ajoute les siennes
RegisterNetEvent('metier:lieux', function(quoi, liste)
    local id = tonumber(source)
    local a = attend[id .. tostring(quoi)]
    if not a or ms() > a.jusqu or type(liste) ~= 'table' or not SUITE[quoi] then return end
    attend[id .. quoi] = nil
    local bons = {}
    for i = 1, math.min(#liste, 40) do
        local p = liste[i]
        if type(p) == 'table' and tonumber(p.x) and tonumber(p.y) and tonumber(p.z) then
            local d = M.distance(p, a.centre)
            local libre = d >= a.min * 0.8 and d <= a.max * 1.2
            for _, b in ipairs(bons) do if M.distance(b, p) < 50 then libre = false end end
            if libre then bons[#bons + 1] = { x = p.x + 0.0, y = p.y + 0.0, z = p.z + 0.0 } end
        end
        if #bons >= a.combien then break end
    end
    SUITE[quoi](id, bons)
end)

-- ---------------------------------------------------------------- éboueur
local function vue_tournee(t)
    local a = t.arrets[t.i]
    return { i = t.i, n = #t.arrets, arret = a and { x = a.x, y = a.y, z = a.z, sacs = a.sacs } or false, veh = dehors[t.chef] or 0, sacs = t.sacs, equipe = #t.equipe }
end
local function dire_tournee(t)
    for _, id in ipairs(t.equipe) do
        local v = vue_tournee(t)
        v.porte = porte[id] and true or false
        TriggerClientEvent('ordures:etat', id, v)
    end
end
RegisterCommand('tournee', function(src)
    local id = tonumber(src)
    if not en_service(id, 'eboueur') then return M.dire(id, 'Prends d’abord ton service au dépôt de la propreté.') end
    if tournees[id] then quitter_tournee(id) return M.dire(id, 'Tournée arrêtée.') end
    if not dehors[id] then return M.dire(id, 'Sors d’abord ton camion-benne, et monte dedans.') end
    if trop_vite(id, 'tournee', 4000) then return end
    local s = au_lieu(id, 'eboueur', 80)
    if not s then return M.dire(id, 'La tournée part du dépôt.') end
    demander_lieux(id, 'tournee', s, 120, 700, 6)
end, false)
SUITE.tournee = function(id, lieux)
    if not en_service(id, 'eboueur') or tournees[id] then return end
    if #lieux < 2 then return M.dire(id, 'Aucune rue trouvée. Réessaie dans un instant.') end
    -- Le plus proche d'abord, puis le plus proche du précédent.
    local reste, ordre, ici = lieux, {}, M.ou(id) or lieux[1]
    while #reste > 0 do
        local k, d = 1, 1e9
        for i, p in ipairs(reste) do if M.distance(p, ici) < d then k, d = i, M.distance(p, ici) end end
        ici = table.remove(reste, k)
        ici.sacs = math.random(2, 4)
        ordre[#ordre + 1] = ici
    end
    local t = { chef = id, equipe = { id }, arrets = ordre, i = 1, sacs = 0 }
    tournees[id] = t
    dire_tournee(t)
    M.dire(id, ('Tournée de %d arrêts. Suis le repère, ramasse les sacs et jette-les dans la benne.'):format(#ordre))
end
RegisterCommand('rejoindre', function(src)
    local id = tonumber(src)
    if not en_service(id, 'eboueur') then return M.dire(id, 'Prends d’abord ton service au dépôt de la propreté.') end
    if tournees[id] then return M.dire(id, 'Tu es déjà dans une tournée.') end
    for chef, t in pairs(tournees) do
        if chef == t.chef and #t.equipe < 4 and (a_cote(id, lieu_veh(dehors[chef]), 20) or a_cote(id, M.ou(chef), 20)) then
            t.equipe[#t.equipe + 1] = id
            tournees[id] = t
            dire_tournee(t)
            for _, x in ipairs(t.equipe) do M.dire(x, ('%s rejoint la tournée.'):format(M.nom(id))) end
            return
        end
    end
    M.dire(id, 'Aucune tournée à moins de 20 m. Approche-toi du camion d’un collègue.')
end, false)
RegisterNetEvent('ordures:prendre', function()
    local id = tonumber(source)
    local t = tournees[id]
    local a = t and t.arrets[t.i]
    if not a or porte[id] or a.sacs < 1 or not a_cote(id, a, 9) or trop_vite(id, 'sac', 700) then return end
    a.sacs = a.sacs - 1
    porte[id] = true
    dire_tournee(t)
end)
RegisterNetEvent('ordures:jeter', function()
    local id = tonumber(source)
    local t = tournees[id]
    if not t or not porte[id] or trop_vite(id, 'sac', 700) then return end
    if not a_cote(id, lieu_veh(dehors[t.chef]), 11) then return end
    porte[id] = nil
    t.sacs = t.sacs + 1
    M.ajouter(id, TARIF.sac, 'Sac ramassé', 'e:ville')
    local a = t.arrets[t.i]
    if a and a.sacs == 0 then
        local reste = false
        for _, x in ipairs(t.equipe) do if porte[x] then reste = true end end
        if not reste then
            t.i = t.i + 1
            for _, x in ipairs(t.equipe) do
                M.dire(x, t.arrets[t.i] and ('Arrêt terminé. Encore %d.'):format(#t.arrets - t.i + 1) or 'Tournée finie ! Ramène le camion au dépôt pour toucher la prime.')
            end
        end
    end
    dire_tournee(t)
end)
RegisterNetEvent('ordures:vider', function()
    local id = tonumber(source)
    local t = tournees[id]
    if not t or t.arrets[t.i] or trop_vite(id, 'vider', 2000) then return end
    local s = au_lieu(id, 'eboueur', 60)
    if not s or not (lieu_veh(dehors[t.chef]) and M.distance(lieu_veh(dehors[t.chef]), s) < 60) then return end
    local prime = TARIF.arret * #t.arrets
    for _, x in ipairs({ table.unpack(t.equipe) }) do
        M.ajouter(x, prime, 'Prime de tournée', 'e:ville')
        M.dire(x, ('Benne vidée : %d sacs. Prime de tournée : +%s.'):format(t.sacs, M.dollars(prime)))
        quitter_tournee(x)
    end
end)

-- ---------------------------------------------------------------- pompier
local function vue_feu(f)
    local v = { x = f.x, y = f.y, z = f.z, foyers = {} }
    for i, y in ipairs(f.foyers) do v.foyers[i] = { x = y.x, y = y.y, vie = math.ceil(y.vie) } end
    return v
end
local function allumer(lieu, qui)
    feu_n = feu_n + 1
    local f = { x = lieu.x, y = lieu.y, z = lieu.z, foyers = {}, parts = {}, debut = ms() }
    local combien = math.min(9, 4 + 2 * #equipe('pompier'))
    for i = 1, combien do
        local a, r = i * 2.4, i == 1 and 0 or 1.2 + 0.45 * i
        f.foyers[i] = { x = lieu.x + math.cos(a) * r, y = lieu.y + math.sin(a) * r, vie = 100, touche = 0 }
    end
    f.vue = vue_feu(f)
    feux[feu_n] = f
    TriggerClientEvent('feu:etat', -1, feu_n, f.vue)
    for _, id in ipairs(equipe('pompier')) do
        TriggerClientEvent('metier:alerte', id, 'Incendie signalé', 'Prends le camion et suis le repère rouge.', { x = f.x, y = f.y, z = f.z })
    end
    return feu_n
end
SUITE.feu = function(id, lieux)
    if en_service(id, 'pompier') and lieux[1] and not next(feux) then allumer(lieux[math.random(#lieux)], id) end
end
-- Une lance porte à 22 m ; il faut un camion de pompiers à moins de 70 m (l'eau vient de lui).
local function camion_pres(id)
    for x, net in pairs(dehors) do
        if service[x] == 'pompier' and a_cote(id, lieu_veh(net), 70) then return true end
    end
    return false
end
RegisterNetEvent('feu:eau', function(n, i)
    local id = tonumber(source)
    local f = feux[tonumber(n) or 0]
    local y = f and f.foyers[tonumber(i) or 0]
    if not y or y.vie <= 0 or not en_service(id, 'pompier') or trop_vite(id, 'eau', 180) then return end
    if not a_cote(id, y, 24) or not camion_pres(id) then return end
    y.vie, y.touche = math.max(0, y.vie - 5), ms()
    f.parts[id] = (f.parts[id] or 0) + 5
    if y.vie == 0 then
        M.ajouter(id, TARIF.foyer, 'Foyer éteint', 'e:ville')
        f.vue = vue_feu(f)
    end
    local reste = 0
    for _, z in ipairs(f.foyers) do if z.vie > 0 then reste = reste + 1 end end
    -- Seulement à ceux qui le voient : les pompiers en service et les gens à moins de 300 m.
    for _, j in ipairs(GetPlayers()) do
        j = tonumber(j)
        if service[j] == 'pompier' or a_cote(j, y, 300) then TriggerClientEvent('feu:foyer', j, tonumber(n), tonumber(i), math.ceil(y.vie)) end
    end
    if reste == 0 then
        local total = 0
        for _, p in pairs(f.parts) do total = total + p end
        for x, p in pairs(f.parts) do
            if DoesPlayerExist(x) then
                local g = 150 + math.floor(TARIF.feu * p / total)
                M.ajouter(x, g, 'Incendie éteint', 'e:ville')
                M.dire(x, ('Incendie éteint, bravo ! Prime : +%s.'):format(M.dollars(g)))
            end
        end
        feux[tonumber(n)] = nil
        feu_prochain = ms() + 60000
        TriggerClientEvent('feu:etat', -1, tonumber(n), false)
    end
end)

-- ---------------------------------------------------------------- policier
local function cible_de(src, args, m)
    local id, c = tonumber(src), tonumber(args[1])
    if not en_service(id, 'police') then M.dire(id, 'Réservé aux policiers en service.') return end
    if not c or c == id and not M.essai or not DoesPlayerExist(c) then M.dire(id, 'Ce joueur n’est pas là.') return end
    if not a_cote(id, M.ou(c), m or 5) then M.dire(id, 'Approche-toi : il est trop loin.') return end
    return id, math.floor(c)
end
local function liberer(c)
    menotte[c], escorte[c] = nil, nil
    etat_public(c, 'menotte', false)
    TriggerClientEvent('police:etat', c, { menotte = false })
end
RegisterCommand('menotter', function(src, args)
    local id, c = cible_de(src, args)
    if not id or trop_vite(id, 'menotter', 800) then return end
    if menotte[c] then
        liberer(c)
        M.dire(id, ('%s est libre de ses mouvements.'):format(M.nom(c)))
        return M.dire(c, 'On t’a retiré les menottes.')
    end
    menotte[c], cles[c] = id, M.cle(c)
    etat_public(c, 'menotte', true)
    TriggerClientEvent('police:etat', c, { menotte = true })
    M.dire(id, ('%s est menotté.'):format(M.nom(c)))
    M.dire(c, ('Le policier %s te passe les menottes.'):format(M.nom(id)))
end, false)
RegisterCommand('controler', function(src, args)
    local id, c = cible_de(src, args)
    if not id or trop_vite(id, 'controler', 4000) then return end
    local function voir() TriggerEvent('mirage-perso:montrer', c, id, { etoiles = M.etoiles(c), menotte = menotte[c] and true or false }) end
    if menotte[c] then M.dire(c, 'Le policier lit ta carte d’identité.') return voir() end
    local ok = M.demander(c, { titre = 'Contrôle de police', texte = 'Un policier te demande ta carte d’identité.', oui = 'Montrer', non = 'Refuser' }, function(oui)
        if not en_service(id, 'police') or not DoesPlayerExist(c) then return end
        if oui and not a_cote(id, M.ou(c), 10) then return M.dire(id, 'La personne s’est éloignée.') end
        if oui then M.dire(c, 'Tu montres ta carte au policier.') return voir() end
        M.dire(id, oui == false and 'La personne refuse de montrer sa carte.' or 'La personne n’a pas répondu.')
    end)
    M.dire(id, ok and 'Tu demandes la carte d’identité.' or 'Cette personne répond déjà à une demande.')
end, false)
RegisterCommand('escorter', function(src, args)
    local id, c = cible_de(src, args, 6)
    if not id then return end
    if not menotte[c] then return M.dire(id, 'Menotte-le d’abord.') end
    escorte[c] = not escorte[c] and id or nil
    TriggerClientEvent('police:etat', c, { menotte = true, escorte = escorte[c] or false })
end, false)
RegisterCommand('embarquer', function(src, args)
    local id, c = cible_de(src, args, 8)
    if not id then return end
    if not menotte[c] then return M.dire(id, 'Menotte-le d’abord.') end
    if not a_cote(c, lieu_veh(dehors[id]), 12) then return M.dire(id, 'Ton véhicule de service est trop loin.') end
    escorte[c] = nil
    TriggerClientEvent('police:etat', c, { menotte = true, voiture = dehors[id] })
end, false)
RegisterCommand('sortir', function(src, args)
    local id, c = cible_de(src, args, 12)
    if not id then return end
    if menotte[c] then TriggerClientEvent('police:etat', c, { menotte = true, sortir = true }) end
end, false)
RegisterCommand('amende', function(src, args)
    local id, c = cible_de(src, args, 10)
    if not id then return end
    local n = math.floor(tonumber(args[2]) or 0)
    if n < 50 or n > 2000 then return M.dire(id, 'Une amende va de 50 à 2 000 $.') end
    if amende_a[c] and ms() - amende_a[c] < 60000 then return M.dire(id, 'Il vient d’en avoir une. Attends une minute.') end
    amende_a[c] = ms()
    n = math.min(M.monde('amende', c, n) or n, M.argent(c))
    local caisse = M.monde('compte', M.monde('pays_de', c)) or 'e:ville'
    if n > 0 and not M.ajouter(c, -n, 'Amende', caisse) then return end
    local part = math.floor(n * TARIF.part_amende)
    if part > 0 then M.ajouter(id, part, 'Part d’amende', caisse) end
    M.dire(c, ('Amende de %s, donnée par %s.'):format(M.dollars(n), M.nom(id)))
    M.dire(id, ('Amende de %s à %s. Ta part : %s.'):format(M.dollars(n), M.nom(c), M.dollars(part)))
end, false)
local function enfermer(c, secondes, retour)
    prison[c] = os.time() + secondes
    menotte[c], escorte[c] = nil, nil
    etat_public(c, 'menotte', false)
    etat_public(c, 'prison', true)
    if service[c] then fin_service(c, true) end
    SetResourceKvp('prison:' .. M.cle(c), tostring(prison[c]))
    if M.noter_casier and not retour then M.noter_casier(c, ('Prison, %d min'):format(math.floor(secondes / 60))) end
    TriggerClientEvent('police:etat', c, { menotte = false, prison = secondes })
end
RegisterCommand('prison', function(src, args)
    local id, c = cible_de(src, args, 12)
    if not id then return end
    if not menotte[c] then return M.dire(id, 'Menotte-le d’abord.') end
    if not au_lieu(id, 'police', 45) then return M.dire(id, 'Amène-le au commissariat.') end
    local min = math.max(1, math.min(10, math.floor(tonumber(args[2]) or 2)))
    local e = M.etoiles(c)
    M.effacer_etoiles(c)
    enfermer(c, min * 60)
    local g = TARIF.prison + e * TARIF.etoile
    M.ajouter(id, g, 'Mise en prison', 'e:ville')
    M.dire(id, ('%s est en prison pour %d min. +%s.'):format(M.nom(c), min, M.dollars(g)))
    M.dire(c, ('Tu es en prison pour %d min.'):format(min))
end, false)
RegisterCommand('renforts', function(src)
    local id = tonumber(src)
    if not service[id] or trop_vite(id, 'renforts', 15000) then return end
    local p = M.ou(id)
    for _, x in ipairs(equipe(service[id])) do
        if x ~= id and p then TriggerClientEvent('metier:alerte', x, 'Demande de renforts', M.nom(id) .. ' a besoin d’aide.', { x = p.x, y = p.y, z = p.z }) end
    end
    M.dire(id, 'Renforts demandés.')
end, false)

-- Les appels : un suspect du jeu à retrouver, menotter et ramener.
local APPELS = { 'Vol à l’arraché', 'Vandalisme', 'Bagarre', 'Vol de voiture', 'Suspect recherché' }
SUITE.appel = function(id, lieux)
    if not en_service(id, 'police') or appels[id] or not lieux[1] then return end
    local p = lieux[math.random(#lieux)]
    local a = { x = p.x, y = p.y, z = p.z, nom = APPELS[math.random(#APPELS)], debut = ms(), etape = 'aller' }
    appels[id] = a
    TriggerClientEvent('police:appel', id, a)
    TriggerClientEvent('metier:alerte', id, a.nom, 'Retrouve le suspect : repère rouge sur la carte.', p)
end
RegisterNetEvent('police:appel:pris', function()
    local id = tonumber(source)
    local a = appels[id]
    if a and a.etape == 'aller' and a.vu then
        a.etape = 'ramener'
        M.dire(id, 'Suspect menotté. Embarque-le et ramène-le au commissariat.')
    end
end)
RegisterNetEvent('police:appel:fini', function()
    local id = tonumber(source)
    local a = appels[id]
    if not a or a.etape ~= 'ramener' or not au_lieu(id, 'police', 40) or ms() - a.debut < 20000 then return end
    appels[id] = nil
    dernier[id .. 'appel'] = ms()
    M.ajouter(id, TARIF.appel, 'Appel traité', 'e:ville')
    TriggerClientEvent('police:appel', id, false)
    M.dire(id, ('%s : suspect remis au commissariat. +%s.'):format(a.nom, M.dollars(TARIF.appel)))
end)
RegisterNetEvent('police:appel:perdu', function()
    local id = tonumber(source)
    if not appels[id] then return end
    appels[id] = nil
    dernier[id .. 'appel'] = ms()
    TriggerClientEvent('police:appel', id, false)
    M.dire(id, 'Le suspect s’est échappé. Un autre appel va arriver.')
end)
RegisterCommand('appel', function(src)
    local id = tonumber(src)
    if not en_service(id, 'police') then return M.dire(id, 'Réservé aux policiers en service.') end
    if appels[id] then
        appels[id] = nil
        dernier[id .. 'appel'] = ms()
        TriggerClientEvent('police:appel', id, false)
        return M.dire(id, 'Appel abandonné.')
    end
    if trop_vite(id, 'appel', 8000) then return M.dire(id, 'La radio cherche. Un instant.') end
    demander_lieux(id, 'appel', M.ou(id) or SERVICES.police, 150, 700, 6)
end, false)

-- ---------------------------------------------------------------- ce que le menu montre, et la vie de tous les jours
function M.service_menu(id)
    local lieux = {}
    for q in pairs(SERVICES) do lieux[q] = au_lieu(id, q, 30) and true or false end
    local q = service[id]
    local t = {}
    for cle, s in pairs(SERVICES) do t[#t + 1] = { cle = cle, nom = s.nom, lieu = s.lieu, texte = s.texte, ici = lieux[cle], en = #equipe(cle) } end
    table.sort(t, function(a, b) return a.nom < b.nom end)
    local v = {}
    if q then for i, x in ipairs(SERVICES[q].vehicules) do v[i] = x.nom end end
    local pris = {}
    for c in pairs(menotte) do pris[#pris + 1] = c end
    return {
        liste = t, quoi = q or false, nom = q and SERVICES[q].nom, garage = q and au_lieu(id, q, 45) and true or false, vehicules = v,
        dehors = dehors[id] and true or false, libre = M.taxi_libre and M.taxi_libre(id) or false, tournee = tournees[id] and { i = tournees[id].i, n = #tournees[id].arrets, sacs = tournees[id].sacs } or false,
        appel = appels[id] and appels[id].nom or false, feux = next(feux) and true or false, menottes = pris, prison = prison[id] and prison[id] - os.time() or false,
    }
end
function M.en_service(id) return service[id] end
function M.finir_service(id) fin_service(id) end
M.equipe = equipe
function M.bloque(id) return menotte[id] or prison[id] end

RegisterNetEvent('metier:pret', function()
    local id = tonumber(source)
    dire_service(id)
    for n, f in pairs(feux) do TriggerClientEvent('feu:etat', id, n, vue_feu(f)) end
    local fin = tonumber(GetResourceKvpString('prison:' .. M.cle(id)) or nil)
    if fin and fin > os.time() then enfermer(id, fin - os.time(), true) end
end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    for c, o in pairs(escorte) do if o == id then escorte[c] = nil TriggerClientEvent('police:etat', c, { menotte = true, escorte = false }) end end
    -- Partir menotté ne sert à rien : deux minutes de prison au retour.
    if menotte[id] and not prison[id] then SetResourceKvp('prison:' .. (cles[id] or M.cle(id)), tostring(os.time() + 120)) end
    if service[id] then
        local t = tournees[id]
        if t and t.chef == id then for _, x in ipairs({ table.unpack(t.equipe) }) do quitter_tournee(x) if x ~= id then M.dire(x, 'Le chef d’équipe est parti : tournée arrêtée.') end end end
        quitter_tournee(id)
        ranger(id)
    end
    service[id], menotte[id], escorte[id], prison[id], appels[id], amende_a[id], porte[id], attend[id] = nil, nil, nil, nil, nil, nil, nil, nil
end)
AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    for id in pairs(dehors) do ranger(id) end
end)

CreateThread(function()
    local tour = 0
    while true do
        Wait(1000)
        tour = tour + 1
        for c, fin in pairs(prison) do
            if os.time() >= fin then
                prison[c] = nil
                etat_public(c, 'prison', false)
                SetResourceKvp('prison:' .. M.cle(c), '0')
                TriggerClientEvent('police:etat', c, { menotte = false, libre = true })
                M.dire(c, 'Tu es libre. Tiens-toi à carreau !')
            end
        end
        for id, a in pairs(appels) do
            if not a.vu and a_cote(id, a, 60) then a.vu = true end
            if ms() - a.debut > 900000 then appels[id] = nil TriggerClientEvent('police:appel', id, false) end
        end
        if tour % 5 == 0 then
            for n, f in pairs(feux) do
                for i, y in ipairs(f.foyers) do
                    -- Un foyer qu'on n'arrose plus reprend.
                    if y.vie > 0 and y.vie < 100 and ms() - y.touche > 12000 then
                        y.vie = math.min(100, y.vie + 10)
                        TriggerClientEvent('feu:foyer', -1, n, i, math.ceil(y.vie))
                    end
                end
                f.vue = vue_feu(f)
                if ms() - f.debut > 1200000 then feux[n] = nil TriggerClientEvent('feu:etat', -1, n, false) end
            end
            local p = equipe('pompier')
            if #p > 0 and not next(feux) and ms() > feu_prochain then
                feu_prochain = ms() + 25000
                demander_lieux(p[math.random(#p)], 'feu', SERVICES.pompier, 150, 700, 6)
            end
            for _, id in ipairs(equipe('police')) do
                if not appels[id] and not (dernier[id .. 'appel'] and ms() - dernier[id .. 'appel'] < 75000) then
                    dernier[id .. 'appel'] = ms()
                    demander_lieux(id, 'appel', M.ou(id) or SERVICES.police, 150, 700, 6)
                end
            end
        end
    end
end)
