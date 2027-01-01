-- Le taxi : des clients de la ville (PNJ) quand on est disponible, et de vrais joueurs qui appellent depuis leur téléphone.
-- Le compteur tourne ici, sur les positions que voit le serveur. Une course de joueur va du client à la compagnie ; le
-- chauffeur en touche sa part.
local M, B = MIRAGE, BANQUE
local COMPTE = 'e:taxi'
local PRISE, METRE, PART = 12, 0.09, 0.8       -- prise en charge, prix du mètre, part du chauffeur
local PRES, VITESSE = 14.0, 75.0               -- mètres pour monter ou descendre ; m/s au-delà : triche
local courses, demandes, dernier, prochain = {}, {}, {}, {}
-- courses[chauffeur] = { quoi = 'pnj'|'joueur', etape = 'cherche'|'prise'|'route', depart, but, client, m, vu, fin }

local function ms() return GetGameTimer() end
local function trop_vite(id, quoi, delai)
    local k, t = id .. quoi, ms()
    if dernier[k] and t - dernier[k] < delai then return true end
    dernier[k] = t
    return false
end
local function en_taxi(id) return M.en_service and M.en_service(id) == 'taxi' end
local function au_volant(id)
    local ok, v = pcall(GetVehiclePedIsIn, GetPlayerPed(id))
    return ok and v and v ~= 0
end
local function prix(m) return math.floor(PRISE + m * METRE) end
local function vue(id)
    local c = courses[id]
    TriggerClientEvent('taxi:course', id, c and {
        quoi = c.quoi, etape = c.etape, depart = c.depart, but = c.but or false, prix = c.quoi == 'joueur' and prix(c.m or 0) or c.prix or 0, client = c.nom or false,
    } or false)
end
local function lacher(id, texte)
    local c = courses[id]
    if not c then return end
    courses[id] = nil
    vue(id)
    if texte then M.dire(id, texte) end
    if c.client and DoesPlayerExist(c.client) then
        demandes[c.client] = nil
        M.dire(c.client, 'Ton taxi n’est plus en route.')
        TriggerClientEvent('taxi:client', c.client, false)
    end
end

-- ---------------------------------------------------------------- les clients de la ville
M.SUITE.taxi_client = function(id, lieux)
    local c = courses[id]
    if not en_taxi(id) or not c or c.etape ~= 'cherche' then return end
    if #lieux == 0 then prochain[id] = os.time() + 20 return end
    c.depart, c.etape, c.fin = lieux[math.random(#lieux)], 'prise', os.time() + 600
    M.dire(id, 'Un client t’attend. Le repère est sur ta carte.')
    vue(id)
end
M.SUITE.taxi_but = function(id, lieux)
    local c = courses[id]
    if not en_taxi(id) or not c or c.quoi ~= 'pnj' or c.etape ~= 'monte' then return end
    if #lieux == 0 then return lacher(id, 'Ce client a changé d’avis.') end
    c.but, c.etape, c.parti, c.fin = lieux[math.random(#lieux)], 'route', ms(), os.time() + 1200
    c.long = M.distance(c.depart, c.but)
    c.prix = prix(c.long * 1.3)
    vue(id)
end
local function chercher(id)
    if courses[id] then return end
    local p = M.ou(id)
    if not p then return end
    courses[id] = { quoi = 'pnj', etape = 'cherche', fin = os.time() + 40 }
    M.demander_lieux(id, 'taxi_client', p, 150, 700, 8)
end
RegisterNetEvent('taxi:monter', function()
    local id = tonumber(source)
    local c, p = courses[id], M.ou(id)
    if not c or c.quoi ~= 'pnj' or c.etape ~= 'prise' or not en_taxi(id) or trop_vite(id, 'monter', 1500) then return end
    if not p or M.distance(p, c.depart) > PRES + 6 or not au_volant(id) then return end
    c.etape = 'monte'
    M.demander_lieux(id, 'taxi_but', c.depart, 600, 2600, 8)
end)
RegisterNetEvent('taxi:arrive', function()
    local id = tonumber(source)
    local c, p = courses[id], M.ou(id)
    if not c or c.quoi ~= 'pnj' or c.etape ~= 'route' or not en_taxi(id) or trop_vite(id, 'arrive', 1500) then return end
    if not p or M.distance(p, c.but) > PRES + 6 or not au_volant(id) or (ms() - c.parti) / 1000 < c.long / VITESSE then return end
    local du = c.prix
    -- Un trajet sans traîner : le client laisse un pourboire.
    local secondes = (ms() - c.parti) / 1000
    if secondes < c.long / 11 then du = du + math.floor(du * 0.15) end
    courses[id] = nil
    B.transferer('monde', COMPTE, du, 'Course payée par un client')
    M.ajouter(id, math.floor(du * PART), 'Course de taxi', COMPTE)
    M.dire(id, ('Course terminée : %s au compteur, %s pour toi.'):format(M.dollars(du), M.dollars(math.floor(du * PART))))
    prochain[id] = os.time() + 12
    vue(id)
end)

-- ---------------------------------------------------------------- les vrais joueurs
local function page(id)
    local d, blocs = demandes[id], {}
    local n = 0
    for _, sid in ipairs(GetPlayers()) do if en_taxi(tonumber(sid)) and tonumber(sid) ~= id then n = n + 1 end end
    if d and d.chauffeur then
        local c = courses[d.chauffeur]
        blocs = { { t = 'titre', texte = 'Ton taxi arrive' }, { t = 'ligne', titre = M.nom(d.chauffeur), sous = c and c.etape == 'route' and 'Course en cours' or 'En route vers toi', fin = c and M.dollars(prix(c.m or 0)) or nil }, { t = 'bouton', texte = 'Annuler', action = 'annuler', genre = 'rouge' } }
    elseif d then
        blocs = { { t = 'titre', texte = 'On cherche un chauffeur…' }, { t = 'texte', texte = 'Reste où tu es : c’est là qu’il viendra.' }, { t = 'bouton', texte = 'Annuler', action = 'annuler', genre = 'rouge' } }
    else
        blocs = { { t = 'ligne', titre = 'Chauffeurs en service', fin = tostring(n) }, { t = 'ligne', titre = 'Prise en charge', fin = M.dollars(PRISE) }, { t = 'ligne', titre = 'Le kilomètre', fin = M.dollars(math.floor(METRE * 1000)) },
            n > 0 and { t = 'bouton', texte = 'Appeler un taxi', action = 'appeler' } or { t = 'vide', texte = 'Aucun chauffeur en ville pour l’instant. Le métier recrute : appli Travail.' } }
    end
    M.montrer_appli(id, 'taxi', { titre = 'Taxi', blocs = blocs })
end
local function oublier(client, texte)
    local d = demandes[client]
    demandes[client] = nil
    if d and d.chauffeur then
        courses[d.chauffeur] = nil
        vue(d.chauffeur)
        M.dire(d.chauffeur, texte or 'Le client a annulé.')
        prochain[d.chauffeur] = os.time() + 12
    end
    TriggerClientEvent('taxi:client', client, false)
end
local function proposer(client)
    local ici = M.ou(client)
    for _, sid in ipairs(GetPlayers()) do
        local ch = tonumber(sid)
        local c = courses[ch]
        -- Un chauffeur qui roule déjà avec quelqu'un n'est pas dérangé.
        if ch ~= client and en_taxi(ch) and ici and not (c and (c.quoi == 'joueur' or c.etape == 'route' or c.etape == 'monte')) then
            local p = M.ou(ch)
            M.demander(ch, { titre = 'Appel de taxi', texte = ('%s, à %d m'):format(M.nom(client), p and math.floor(M.distance(p, ici)) or 0), oui = 'J’y vais', non = 'Pas moi', duree = 25 }, function(oui)
                local d = demandes[client]
                if not oui or not en_taxi(ch) or not DoesPlayerExist(client) then return end
                if not d or d.chauffeur then return M.dire(ch, 'Un collègue est déjà parti.') end
                local ou = M.ou(client)
                if not ou or (courses[ch] and courses[ch].quoi == 'joueur') then return end
                d.chauffeur = ch
                courses[ch] = { quoi = 'joueur', etape = 'prise', client = client, nom = M.nom(client), depart = { x = ou.x, y = ou.y, z = ou.z }, m = 0, fin = os.time() + 900 }
                vue(ch)
                M.dire(client, ('%s arrive en taxi.'):format(M.nom(ch)))
                TriggerClientEvent('taxi:client', client, { nom = M.nom(ch) })
            end)
        end
    end
end
AddEventHandler('mirage:app:action', function(id, cle, action)
    if cle ~= 'taxi' then return end
    if action == 'appeler' and not demandes[id] and not trop_vite(id, 'appel', 8000) and not (M.empeche and M.empeche(id)) then
        demandes[id] = { fin = os.time() + 90 }
        proposer(id)
    elseif action == 'annuler' and demandes[id] then
        local c = demandes[id].chauffeur and courses[demandes[id].chauffeur]
        if c and (c.etape == 'route' or c.etape == 'note') then M.dire(id, 'La course a commencé : descends, puis règle ton chauffeur.') else oublier(id) end
    end
    page(id)
end)
-- Le chauffeur arrête le compteur ; le client accepte ou refuse la note.
RegisterNetEvent('taxi:note', function()
    local id = tonumber(source)
    local c = courses[id]
    if not c or c.quoi ~= 'joueur' or c.etape ~= 'route' or trop_vite(id, 'note', 4000) then return end
    local client, du = c.client, prix(c.m)
    c.etape = 'note'
    local pose = M.demander(client, { titre = 'Ta course de taxi', texte = ('%s au compteur'):format(M.dollars(du)), oui = 'Payer', non = 'Refuser', duree = 30 }, function(oui)
        if courses[id] ~= c then return end
        local cle = M.comptes(client)
        local paye = oui and cle and B.payer(cle, COMPTE, du, 'Course de taxi')
        courses[id], demandes[client] = nil, nil
        vue(id)
        TriggerClientEvent('taxi:client', client, false)
        prochain[id] = os.time() + 12
        if paye then
            M.dire_argent(client)
            M.ajouter(id, math.floor(du * PART), 'Course de taxi', COMPTE)
            M.dire(id, ('%s a payé : %s pour toi.'):format(M.nom(client), M.dollars(math.floor(du * PART))))
            M.dire(client, ('Course payée : %s.'):format(M.dollars(du)))
        else
            M.dire(id, ('%s n’a pas payé la course.'):format(M.nom(client)))
        end
    end)
    if not pose then c.etape = 'route' M.dire(id, 'Attends un instant : ton client a déjà une question à l’écran.') end
end)

-- Le menu montre s'il attend un client ou en conduit un.
function M.taxi_libre(id) return prochain[id] ~= nil or courses[id] ~= nil end
RegisterCommand('taxi', function(src, args)
    local id = tonumber(src)
    if id == 0 or trop_vite(id, 'cmd', 1500) then return end
    if not en_taxi(id) then return M.dire(id, 'Prends d’abord ton service à la compagnie de taxis. Pour en appeler un : téléphone, appli Taxi.') end
    if args[1] == 'stop' then prochain[id] = nil return lacher(id, 'Tu ne prends plus de client. /taxi pour recommencer.') end
    if courses[id] then return M.dire(id, 'Tu as déjà une course. /taxi stop pour l’arrêter.') end
    prochain[id] = 0
    M.dire(id, 'Tu es disponible : on te cherche un client.')
end, false)

local function tour()
    local t = os.time()
    for client, d in pairs(demandes) do
        if not DoesPlayerExist(client) then oublier(client) elseif not d.chauffeur and t > d.fin then
            demandes[client] = nil
            M.dire(client, 'Aucun taxi n’est libre pour l’instant.')
        end
    end
    for _, sid in ipairs(GetPlayers()) do
        local id = tonumber(sid)
        local c = courses[id]
        if not en_taxi(id) then
            prochain[id] = nil
            if c then lacher(id, 'Course arrêtée : tu n’es plus en service.') end
        elseif c and t > c.fin then
            lacher(id, 'Le client est parti.')
            prochain[id] = t + 15
        elseif c and c.quoi == 'joueur' and c.etape ~= 'note' then
            local p, q = M.ou(id), M.ou(c.client)
            local ensemble = p and q and M.distance(p, q) < 6 and au_volant(id) and au_volant(c.client)
            if c.etape == 'prise' and ensemble then
                c.etape, c.vu, c.fin = 'route', p, t + 3600
                vue(id)
            elseif c.etape == 'prise' and q and M.distance(q, c.depart) > 25 then
                c.depart = { x = q.x, y = q.y, z = q.z }
                vue(id)
            elseif c.etape == 'route' and ensemble then
                local d = M.distance(p, c.vu)
                if d <= VITESSE * 2 then c.m = c.m + d end
                c.vu = p
                vue(id)
            elseif c.etape == 'route' and p then
                c.vu = p
            end
        elseif not c and prochain[id] and t >= prochain[id] and au_volant(id) then
            chercher(id)
        end
    end
end
M.taxi_tour = tour -- pour le banc
CreateThread(function() while true do Wait(1000) local ok, e = pcall(tour) if not ok then print('taxi : ' .. tostring(e)) end end end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    lacher(id)
    if demandes[id] then oublier(id, 'Le client a quitté la ville.') end
    prochain[id] = nil
end)
M.declarer_appli{ cle = 'taxi', nom = 'Taxi', couleurs = '#ffd34d,#d98a1f', icone = 'M9 3h6v2.500h2.200l2 5.300 1.800 1.700V19h-3v-2H6v2H3v-6.500l1.800-1.700 2-5.300H9zM8.300 7.700 7.200 11h9.600l-1.100-3.300zM6.500 13a1.200 1.200 0 1 0 0 2.400 1.200 1.200 0 0 0 0-2.400zm11 0a1.200 1.200 0 1 0 0 2.400 1.200 1.200 0 0 0 0-2.400z' }
