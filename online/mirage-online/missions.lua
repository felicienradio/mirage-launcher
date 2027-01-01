-- Les missions : la valise (tout le monde contre tout le monde), le braquage d'une supérette, le duel à mains nues et la
-- bagarre de bar. Le serveur suit chacune d'un bout à l'autre ; les jeux ne font que montrer.
local M, B = MIRAGE, BANQUE
local PRIME = { valise = 2500, valise_seul = 400, bagarre = 300 }
local ATTENTE = { valise = 900, braquage = 900, superette = 1800, bagarre = 240, duel = 30 } -- secondes
local BRAQUAGE = 60       -- secondes à tenir devant la caisse
local arme = {}           -- ce que chacun a en main, dit par le serveur VI:MP lui-même
local valise, braquages, duels, bagarres, dernier, calme = nil, {}, {}, {}, {}, {}

local function s() return os.time() end
local function reste(cle, duree) return math.max(0, (dernier[cle] or -1e9) + duree - s()) end
local function vivant(id)
    local ok, v = pcall(GetEntityHealth, GetPlayerPed(id))
    return not ok or type(v) ~= 'number' or v > 0
end
local function minutes(n) return n > 60 and ('%d min'):format(math.ceil(n / 60)) or ('%d s'):format(n) end
-- Libre pour une mission : ni en service, ni en prison, ni déjà pris ailleurs.
local function occupe(id)
    if M.en_service and M.en_service(id) then return 'Finis d’abord ton service.' end
    if M.empeche(id) then return 'Pas maintenant.' end
    local permis, pourquoi = M.monde('mission_permise', id)
    if permis == false then return pourquoi end
    if duels[id] or braquages[id] or bagarres[id] then return 'Tu es déjà occupé.' end
end
AddEventHandler('playerWeaponChanged', function(id, h)
    h = tostring(h or '')
    arme[tonumber(id)] = h:match('^0x0+$') == nil and h ~= '' and h or nil
end)

-- ---------------------------------------------------------------- la valise
local function dire_valise()
    if not valise then return TriggerClientEvent('mission:valise', -1, false) end
    for id in pairs(valise.qui) do
        TriggerClientEvent('mission:valise', id, { x = valise.x, y = valise.y, z = valise.z, porteur = valise.porteur or false, nom = valise.porteur and M.nom(valise.porteur) or nil, but = valise.but, prime = valise.prime })
    end
end
local function fin_valise(texte)
    if not valise then return end
    for id in pairs(valise.qui) do
        TriggerClientEvent('mission:valise', id, false)
        M.dire(id, texte)
    end
    valise = nil
end
local function inscrits()
    local n = 0
    for _ in pairs(valise and valise.qui or {}) do n = n + 1 end
    return n
end
local function participer(id)
    if not valise or valise.qui[id] then return end
    local non = occupe(id)
    if non then return M.dire(id, non) end
    valise.qui[id] = true
    -- Seul, il n'y a personne à battre : la prime est petite. Elle est grande dès qu'on est deux.
    valise.prime = inscrits() > 1 and PRIME.valise or PRIME.valise_seul
    dire_valise()
    M.dire(id, 'Trouve la valise, prends-la et porte-la jusqu’au bateau. Les autres te voient sur la carte !')
end
M.SUITE.valise = function(id, lieux)
    if valise then return end
    local depart = lieux[1]
    local but, d = nil, 250
    for _, p in ipairs(lieux) do if depart and M.distance(p, depart) > d then but, d = p, M.distance(p, depart) end end
    if not but then return M.dire(id, 'Pas d’endroit trouvé par ici. Réessaie un peu plus loin.') end
    dernier.valise = s()
    valise = { x = depart.x, y = depart.y, z = depart.z, but = but, qui = {}, fin = s() + 900, prime = PRIME.valise_seul }
    participer(id)
    for _, j in ipairs(GetPlayers()) do
        j = tonumber(j)
        if j ~= id and M.comptes(j) and not occupe(j) then
            M.demander(j, { titre = 'Une valise d’argent est en ville', texte = ('%s la cherche déjà. %s pour qui la livre. On a le droit de se battre.'):format(M.nom(id), M.dollars(PRIME.valise)), oui = 'J’y vais', non = 'Non', duree = 25 }, function(oui) if oui then participer(j) end end)
        end
    end
end
RegisterCommand('valise', function(src)
    local id = tonumber(src)
    if valise then return participer(id) end
    local non = occupe(id)
    if non then return M.dire(id, non) end
    if reste('valise', ATTENTE.valise) > 0 then return M.dire(id, ('La prochaine valise arrive dans %s.'):format(minutes(reste('valise', ATTENTE.valise)))) end
    local p = M.ou(id)
    if p then M.demander_lieux(id, 'valise', p, 200, 900, 8) end
end, false)
RegisterNetEvent('mission:valise:prendre', function()
    local id = tonumber(source)
    if not valise or valise.porteur or not valise.qui[id] or occupe(id) or not vivant(id) then return end
    local p = M.ou(id)
    if not p or M.distance(p, valise) > 5 then return end
    valise.porteur = id
    for j in pairs(valise.qui) do M.dire(j, j == id and 'Tu as la valise : fonce au repère !' or ('%s a la valise !'):format(M.nom(id))) end
    dire_valise()
end)
local function lacher(id)
    if not valise or valise.porteur ~= id then return end
    valise.porteur = nil
    for j in pairs(valise.qui) do M.dire(j, 'La valise est tombée !') end
    dire_valise()
end
local function suivre_valise(t)
    if s() > valise.fin then return fin_valise('Trop tard : la valise est partie.') end
    local id = valise.porteur
    if not id then return end
    if not vivant(id) or (M.en_service and M.en_service(id)) or M.empeche(id) then return lacher(id) end
    local p = M.ou(id)
    if not p then return end
    valise.x, valise.y, valise.z = p.x, p.y, p.z
    if M.distance(p, valise.but) <= 12 then
        local n = valise.prime
        M.ajouter(id, n, 'Valise livrée')
        return fin_valise(('%s a livré la valise : %s.'):format(M.nom(id), M.dollars(n)))
    end
    if t % 3 == 0 then dire_valise() end
end

-- ---------------------------------------------------------------- le braquage d'une supérette
local function superette(id)
    local ici = M.ou(id)
    for i, p in ipairs(M.points()) do if ici and p.type == 'boutique' and M.distance(p, ici) <= 10 then return p, i end end
end
local function fin_braquage(id, texte)
    braquages[id] = nil
    TriggerClientEvent('mission:braquage', id, false)
    if texte then M.dire(id, texte) end
end
RegisterCommand('braquer', function(src)
    local id = tonumber(src)
    local non = occupe(id)
    if non then return M.dire(id, non) end
    if M.metier(id) == 'police' then return M.dire(id, 'Un policier ne braque pas.') end
    local p = superette(id)
    if not p then return M.dire(id, 'Il faut être devant la caisse d’une supérette.') end
    if not arme[id] then return M.dire(id, 'Sans arme en main, on te rit au nez.') end
    local la = ('caisse:%.0f,%.0f'):format(p.x, p.y)
    if reste(la, ATTENTE.superette) > 0 then return M.dire(id, 'La caisse est vide : elle vient d’être braquée.') end
    if reste('b' .. M.comptes(id), ATTENTE.braquage) > 0 then return M.dire(id, ('Fais-toi oublier encore %s.'):format(minutes(reste('b' .. M.comptes(id), ATTENTE.braquage)))) end
    dernier[la], dernier['b' .. M.comptes(id)] = s(), s()
    local police = M.equipe('police')
    braquages[id] = { x = p.x, y = p.y, z = p.z, fin = s() + BRAQUAGE, police = #police > 0 }
    M.rechercher(id, 2)
    for _, x in ipairs(police) do TriggerClientEvent('metier:alerte', x, 'Braquage en cours', p.nom .. ' : une personne armée.', { x = p.x, y = p.y, z = p.z }) end
    TriggerClientEvent('mission:braquage', id, { reste = BRAQUAGE, x = p.x, y = p.y, z = p.z })
    M.dire(id, ('Tiens %d secondes devant la caisse. La police est prévenue.'):format(BRAQUAGE))
end, false)
local function suivre_braquage(id, b)
    local p = M.ou(id)
    if not vivant(id) or M.empeche(id) then return fin_braquage(id, 'Braquage raté.') end
    if not p or M.distance(p, b) > 12 then return fin_braquage(id, 'Tu t’es éloigné : braquage raté.') end
    if not arme[id] then return fin_braquage(id, 'Tu as rangé ton arme : braquage raté.') end
    if s() < b.fin then return end
    -- Sans policier en ville, il n'y a pas de risque : la caisse est presque vide. On ne prend que ce que le commerce a.
    local n = math.min(math.random(700, 1300) // (b.police and 1 or 3), B.solde('e:commerce'))
    fin_braquage(id)
    if n > 0 and B.transferer('e:commerce', 'l:' .. M.comptes(id), n, 'Caisse braquée') then
        M.dire_argent(id)
        M.dire(id, ('%s en liquide. File, on te cherche !'):format(M.dollars(n)))
    else
        M.dire(id, 'La caisse était vide.')
    end
end

-- ---------------------------------------------------------------- le duel à mains nues
local function fin_duel(d, perdant, texte)
    if d.fini then return end
    d.fini = true
    local gagnant = perdant and (perdant == d.a and d.b or d.a)
    duels[d.a], duels[d.b] = nil, nil
    for _, id in ipairs({ d.a, d.b }) do calme[id] = s() + 6 TriggerClientEvent('mission:duel', id, false) end
    if perdant and d.mise > 0 then
        local cp, cg = d.cles[perdant], d.cles[gagnant]
        local n = math.min(d.mise, B.liquide(cp))
        if n > 0 then B.transferer('l:' .. cp, 'l:' .. cg, n, 'Duel') end
        for _, id in ipairs({ d.a, d.b }) do if DoesPlayerExist(id) then M.dire_argent(id) end end
    end
    for _, id in ipairs({ d.a, d.b }) do
        if DoesPlayerExist(id) then M.dire(id, texte or (id == gagnant and ('Tu gagnes le duel%s !'):format(d.mise > 0 and ' et ' .. M.dollars(d.mise) or '') or 'Tu as perdu le duel.')) end
    end
end
RegisterCommand('duel', function(src, args)
    local a, b = tonumber(src), tonumber(args[1])
    local mise = math.floor(tonumber(args[2]) or 0)
    if not b or b == a or not DoesPlayerExist(b) or mise ~= mise or mise < 0 or mise > 100000 then return M.dire(a, 'Exemple : /duel 2 500 (le numéro du joueur, puis la mise).') end
    if reste('d' .. a, ATTENTE.duel) > 0 then return M.dire(a, 'Souffle un peu avant un autre duel.') end
    local non = occupe(a) or (occupe(b) and 'Cette personne est occupée.')
    if non then return M.dire(a, non) end
    local ca, cb, pa, pb = M.comptes(a), M.comptes(b), M.ou(a), M.ou(b)
    if not ca or not cb or not pa or not pb or M.distance(pa, pb) > 10 then return M.dire(a, 'Approche-toi de la personne.') end
    if B.liquide(ca) < mise then return M.dire(a, 'Tu n’as pas cette mise sur toi.') end
    dernier['d' .. a] = s()
    local pose = M.demander(b, { titre = ('%s te défie à mains nues'):format(M.nom(a)), texte = mise > 0 and ('Mise : %s chacun, en liquide. Le premier au sol perd.'):format(M.dollars(mise)) or 'Sans mise. Le premier au sol perd.', oui = 'Me battre', non = 'Refuser', duree = 20 }, function(oui)
        if not oui then return M.dire(a, 'Duel refusé.') end
        if not DoesPlayerExist(a) or occupe(a) or occupe(b) or M.comptes(a) ~= ca or M.comptes(b) ~= cb then return end
        if B.liquide(ca) < mise or B.liquide(cb) < mise then
            for _, id in ipairs({ a, b }) do M.dire(id, 'L’un de vous n’a plus la mise sur soi.') end
            return
        end
        local d = { a = a, b = b, mise = mise, cles = { [a] = ca, [b] = cb }, debut = s() + 4, fin = s() + 184 }
        duels[a], duels[b] = d, d
        TriggerClientEvent('mission:duel', a, { contre = M.nom(b), dans = 4 })
        TriggerClientEvent('mission:duel', b, { contre = M.nom(a), dans = 4 })
    end)
    M.dire(a, pose and 'Défi lancé.' or 'Cette personne répond déjà à autre chose.')
end, false)
local function suivre_duel(d)
    if s() > d.fin then return fin_duel(d, nil, 'Égalité : personne n’est tombé.') end
    local pa, pb = M.ou(d.a), M.ou(d.b)
    if not pa or not pb then return end
    if not d.x then d.x, d.y = (pa.x + pb.x) / 2, (pa.y + pb.y) / 2 end
    -- Fuir, c'est perdre.
    if M.distance(pa, d) > 35 then return fin_duel(d, d.a) end
    if M.distance(pb, d) > 35 then return fin_duel(d, d.b) end
end
-- Pendant un duel : seulement l'autre, seulement les poings, et personne ne s'en mêle.
AddEventHandler('weaponDamageEvent', function(tireur, coup)
    tireur = tonumber(tireur)
    local vises = type(coup) == 'table' and (coup.hitGlobalIds or { coup.hitGlobalId }) or {}
    local d = duels[tireur]
    for _, v in ipairs(vises) do
        v = tonumber(v)
        local e = duels[v]
        if d or e then
            if d ~= e or arme[tireur] or s() < (d or e).debut then
                CancelEvent()
                if d and arme[tireur] and reste('arme' .. tireur, 5) == 0 then dernier['arme' .. tireur] = s() M.dire(tireur, 'À mains nues ! Range ton arme.') end
                return
            end
        end
    end
end)
-- Appelé avant les conséquences d'une mort (server.lua) : dans un duel ou pour la valise, ni vol, ni étoile.
function M.mort_de_jeu(victime, tueur)
    local d = duels[victime]
    if d then
        fin_duel(d, victime)
        return true
    end
    if (calme[victime] or 0) > s() and (calme[tueur] or 0) > s() then return true end
    return valise and valise.qui[victime] and valise.qui[tueur] and true or false
end
AddEventHandler('playerDied', function(victime)
    victime = tonumber(victime)
    lacher(victime)
    if duels[victime] then fin_duel(duels[victime], victime) end
    if braquages[victime] then fin_braquage(victime, 'Braquage raté.') end
end)

-- ---------------------------------------------------------------- la bagarre de bar : trois costauds du jeu à mettre au sol
M.SUITE.bagarre = function(id, lieux)
    if bagarres[id] or occupe(id) or not lieux[1] then return end
    dernier['r' .. M.comptes(id)] = s()
    local p = lieux[math.random(#lieux)]
    bagarres[id] = { x = p.x, y = p.y, z = p.z, fin = s() + 600 }
    TriggerClientEvent('mission:bagarre', id, bagarres[id])
    M.dire(id, 'Trois costauds embêtent les clients. Va leur parler… à ta façon.')
end
RegisterCommand('bagarre', function(src)
    local id = tonumber(src)
    if bagarres[id] then
        bagarres[id] = nil
        TriggerClientEvent('mission:bagarre', id, false)
        return M.dire(id, 'Mission abandonnée.')
    end
    local non = occupe(id)
    if non then return M.dire(id, non) end
    if reste('r' .. M.comptes(id), ATTENTE.bagarre) > 0 then return M.dire(id, ('Rien pour l’instant. Reviens dans %s.'):format(minutes(reste('r' .. M.comptes(id), ATTENTE.bagarre)))) end
    local p = M.ou(id)
    if p then M.demander_lieux(id, 'bagarre', p, 150, 600, 6) end
end, false)
RegisterNetEvent('mission:bagarre:fini', function()
    local id = tonumber(source)
    local b = bagarres[id]
    local p = b and M.ou(id)
    -- Il faut y être resté : trois hommes ne tombent pas en deux secondes.
    if not p or M.distance(p, b) > 80 or not b.la or s() - b.la < 12 or not vivant(id) then return end
    bagarres[id] = nil
    TriggerClientEvent('mission:bagarre', id, false)
    M.ajouter(id, PRIME.bagarre, 'Videur d’un soir', 'e:commerce')
    M.dire(id, ('Le patron du bar te remercie : +%s.'):format(M.dollars(PRIME.bagarre)))
end)
local function suivre_bagarre(id, b)
    local p = M.ou(id)
    if s() > b.fin or not vivant(id) or (M.en_service and M.en_service(id)) or M.empeche(id) then
        bagarres[id] = nil
        TriggerClientEvent('mission:bagarre', id, false)
        return M.dire(id, 'Mission ratée.')
    end
    if p and not b.la and M.distance(p, b) < 45 then b.la = s() end
end

CreateThread(function()
    local t = 0
    while true do
        Wait(1000)
        t = t + 1
        if valise then suivre_valise(t) end
        for _, id in ipairs(GetPlayers()) do
            id = tonumber(id)
            if braquages[id] then suivre_braquage(id, braquages[id]) end
            if bagarres[id] then suivre_bagarre(id, bagarres[id]) end
            local d = duels[id]
            if d and d.a == id then suivre_duel(d) end
        end
    end
end)

function M.missions_menu(id)
    local cle = M.comptes(id)
    return {
        valise = valise and { prime = valise.prime, qui = inscrits(), dedans = valise.qui[id] or false } or false, attente_valise = minutes(reste('valise', ATTENTE.valise)), valise_prete = reste('valise', ATTENTE.valise) == 0,
        caisse = superette(id) and true or false, arme = arme[id] and true or false, braquage = braquages[id] and true or false,
        bagarre = bagarres[id] and true or false, bagarre_prete = cle and reste('r' .. cle, ATTENTE.bagarre) == 0, prime = PRIME,
    }
end
local function partir(id)
    lacher(id)
    if valise then valise.qui[id] = nil if inscrits() == 0 then valise = nil end end
    if duels[id] then fin_duel(duels[id], id) end
    braquages[id], bagarres[id], calme[id] = nil, nil, nil
end
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    partir(id)
    arme[id] = nil
end)
AddEventHandler('mirage:perso', function(id) partir(tonumber(id)) end)
