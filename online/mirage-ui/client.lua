-- L'interface de Mirage, côté joueur : lit l'état du jeu, le donne à la page, et porte les choix du joueur au serveur.
local PORTEES = { 4.0, 15.0, 35.0 } -- chuchoter, normal, crier (mètres)
local DU_JEU = { voiture = true, voitures = true, perso = true, cone = true, barriere = true, ruban = true, ramasser = true, sirene = true } -- commandes que le jeu du joueur exécute lui-même
local ouvert = nil        -- 'chat', 'menu', 'pause'
local reglages = { portee = 2, compteur = true, horloge = true, chat = true, sons = true, langue = '' }
local donnees, course, point = {}, nil, nil
local muets, liste_ouverte, mort, pause_du_jeu = {}, false, false, nil

-- Une fonction que cette version du jeu ou de VI:MP n'a pas ne doit pas arrêter l'interface.
local function essai(nom, ...)
    local f = _G[nom]
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end
local function vrai(v) return v == true or v == 1 end
local function page(type, m)
    m = m or {}
    m.type = type
    SendNUIMessage(m)
end

-- ---------------------------------------------------------------- réglages gardés sur le PC du joueur
do
    local ok, garde = pcall(function() return json.decode(GetResourceKvpString('reglages') or '{}') end)
    if ok and type(garde) == 'table' then
        for cle, v in pairs(reglages) do
            if type(garde[cle]) == type(v) then reglages[cle] = garde[cle] end
        end
    end
    if not PORTEES[reglages.portee] then reglages.portee = 2 end
end

-- ---------------------------------------------------------------- ouvrir et fermer
local function fermer(dire)
    ouvert = nil
    SetNuiFocus(false, false)
    if dire then page('fermer') end
end
local function ouvrir(quoi, vue)
    if ouvert or mort or pause_du_jeu then return end
    ouvert = quoi
    SetNuiFocus(true, quoi ~= 'chat')
    if quoi == 'chat' then page('chat') else page('ouvrir', { quoi = quoi, vue = vue }) end
end

-- L'écran de chargement (mirage-perso) : rien de notre affichage par-dessus.
local voile_la = false
-- À pied, le jeu montre un moment sa propre carte (à l'arrivée, ou avec la flèche du bas) et rien ne l'en empêche : la nôtre la couvre.
local carte_jusqua = 0
local function couvrir_carte(ms) carte_jusqua = math.max(carte_jusqua, GetGameTimer() + ms) end
RegisterRawKeymap('mirage_minicarte', function() if not ouvert then couvrir_carte(15000) end end, function() end, 0x28)
AddEventHandler('mirage:voile', function(oui)
    if essai('GetResourceState', 'mirage-perso') ~= 'started' then voile_la = false return end -- pas de page, pas de voile : l'interface reste libre
    if oui then voile_la, pause_du_jeu = true, true page('cacher', { oui = true }) end
end)
AddEventHandler('onResourceStop', function(nom) if nom == 'mirage-perso' then voile_la = false end end)
AddEventHandler('mirage:voile_leve', function() voile_la = false couvrir_carte(60000) end)

-- mirage-perso prend tout l'écran pendant le choix du personnage.
AddEventHandler('mirage-ui:reserve', function(oui)
    if oui then
        if ouvert then fermer(true) end
        ouvert = 'perso'
        page('au_choix', { oui = true })
    elseif ouvert == 'perso' then
        page('au_choix', { oui = false })
        ouvert = nil
    end
    page('sans_hud', { oui = oui and true or false })
end)

-- ---------------------------------------------------------------- le téléphone et la carte de la ville
-- Téléphone en main, on peut encore marcher : la souris va à l'écran, le clavier reste au personnage sauf quand on écrit.
local tel_vers = {} -- ce que l'écran a le droit de demander au serveur
for _, q in ipairs({ 'demande', 'sms', 'lu', 'oublier', 'contact', 'partager', 'appeler', 'decrocher', 'raccrocher', 'virement', 'urgence' }) do tel_vers[q] = true end
local villes, but = {}, nil
function ranger_tel()
    if ouvert ~= 'tel' then return end
    fermer()
    page('tel', { oui = false })
end
-- Le personnage sort un vrai téléphone tant que le nôtre est à l'écran, sauf en voiture.
local function tenir_tel()
    CreateThread(function()
        if vrai(essai('IsPedInAnyVehicle', PlayerPedId(), false)) then return end
        local pris = false
        for _ = 1, 30 do
            if ouvert ~= 'tel' then break end
            local ok, etat = essai('SetVimpPhonePose', 0)
            if etat ~= 'loading' then pris = ok break end
            Wait(100)
        end
        while ouvert == 'tel' do Wait(100) end
        if pris then essai('SetVimpPhonePose', -1) end
    end)
end
local function sortir_tel()
    if ouvert == 'tel' then return ranger_tel() end
    if ouvert or mort or pause_du_jeu then return end
    ouvert = 'tel'
    SetNuiFocus(false, true)
    page('tel', { oui = true })
    tenir_tel()
    TriggerServerEvent('tel:demande')
    TriggerServerEvent('mirage:menu:demande')
    TriggerServerEvent('emploi:demande')
    TriggerServerEvent('mirage:app:demande')
end
RegisterCommand('mirage_tel', sortir_tel, false)
RegisterKeyMapping('mirage_tel', 'Téléphone', 'keyboard', 'UP')
RegisterNUICallback('tel_ranger', function(_, cb) ranger_tel() cb({}) end)
RegisterNUICallback('tel_sortir', function(_, cb) cb({}) if ouvert == 'menu' then fermer(true) end sortir_tel() end)
RegisterNUICallback('tel_ecrit', function(d, cb) if ouvert == 'tel' then SetNuiFocus(d.oui == true, true) end cb({}) end)
RegisterNUICallback('tel', function(d, cb)
    if tel_vers[d.quoi] then TriggerServerEvent('tel:' .. d.quoi, d.a, d.b, d.c) end
    cb({})
end)
-- Le travail : offres, candidatures, entretien, contrat (mirage-online/recrutement.lua).
local emploi_vers = {}
for _, q in ipairs({ 'demande', 'postuler', 'partir', 'ouvrir', 'convoquer', 'refuser', 'commencer', 'poser', 'noter', 'arreter', 'contrat', 'grade' }) do emploi_vers[q] = true end
RegisterNUICallback('emploi', function(d, cb)
    if emploi_vers[d.quoi] then TriggerServerEvent('emploi:' .. d.quoi, d.a, d.b) end
    cb({})
end)
-- Les applis des autres ressources (mirage-online/pont.lua) : la page n'envoie que des choix, le serveur vérifie.
RegisterNUICallback('app', function(d, cb)
    if type(d.cle) == 'string' and type(d.action) == 'string' then TriggerServerEvent('mirage:app', d.cle, d.action, d.valeur, d.champs) end
    cb({})
end)
RegisterNetEvent('mirage:app:liste', function(l) if type(l) == 'table' then page('tel_applis', { liste = l }) end end)
RegisterNetEvent('mirage:app:page', function(cle, p) if type(p) == 'table' then page('tel_page', { cle = cle, p = p }) end end)
RegisterNetEvent('emploi:donnees', function(d) if type(d) == 'table' then page('emploi_donnees', { d = d }) end end)
RegisterNetEvent('emploi:entretien', function(d) page('emploi_entretien', { d = d or false }) end)
for _, q in ipairs({ 'donnees', 'notif' }) do RegisterNetEvent('tel:' .. q, function(d) if type(d) == 'table' then page('tel_' .. q, { d = d }) end end) end

-- L'appel : les deux s'entendent où qu'ils soient ; les gens autour entendent encore celui qui parle près d'eux.
local avec, cibles = nil, {}
RegisterNetEvent('tel:appel', function(a)
    if type(a) ~= 'table' then return end
    if avec and a.etat ~= 'parle' then
        essai('MumbleSetVoiceTarget', 0)
        essai('MumbleClearVoiceTargetPlayers', 1)
        essai('MumbleSetVolumeOverrideByServerId', avec, muets[avec] and 0.0 or -1.0)
        avec, cibles = nil, {}
    end
    if a.etat == 'parle' then avec = tonumber(a.avec) essai('MumbleSetVolumeOverrideByServerId', avec, 1.0) end
    page('tel_appel', { d = a })
end)
CreateThread(function()
    while true do
        Wait(400)
        if avec then
            local neuves, moi = { [avec] = true }, PlayerId()
            local pos = essai('GetEntityCoords', PlayerPedId())
            for _, i in ipairs(GetActivePlayers()) do
                local p = i ~= moi and essai('GetEntityCoords', GetPlayerPed(i))
                if p and pos and math.sqrt((p.x - pos.x) ^ 2 + (p.y - pos.y) ^ 2) <= PORTEES[reglages.portee] then neuves[GetPlayerServerId(i)] = true end
            end
            for id in pairs(cibles) do if not neuves[id] then essai('MumbleRemoveVoiceTargetPlayerByServerId', 1, id) end end
            for id in pairs(neuves) do if not cibles[id] then essai('MumbleAddVoiceTargetPlayerByServerId', 1, id) end end
            cibles = neuves
            essai('MumbleSetVoiceTarget', 1)
        end
    end
end)

-- Les lieux de la ville, où l'on est, et le trajet choisi sur la carte.
RegisterNetEvent('mirage:points', function(l) villes = type(l) == 'table' and l or {} page('villes', { liste = villes }) end)
-- Les frontières viennent de mirage-monde ; sans elle, la carte n'en montre pas.
local function montrer_pays(l) page('pays', { liste = type(l) == 'table' and l or {} }) end
AddEventHandler('mirage-ui:pays', montrer_pays)
RegisterNUICallback('aller_a', function(d, cb)
    but = tonumber(d.x) and tonumber(d.y) and { x = d.x + 0.0, y = d.y + 0.0, z = (tonumber(d.z) or 3.0) + 0.0, nom = tostring(d.nom or 'Point choisi'):sub(1, 40) } or nil
    TriggerEvent('mirage:gps', but)
    cb({})
end)
-- Tous les trajets passent par ici : la carte, le téléphone, une mission, un dealer, une livraison.
RegisterNetEvent('mirage:gps', function(p)
    but = type(p) == 'table' and tonumber(p.x) and tonumber(p.y) and { x = p.x + 0.0, y = p.y + 0.0, z = (tonumber(p.z) or 3.0) + 0.0, nom = tostring(p.nom or 'Destination'):sub(1, 40) } or nil
    page('trajet', { but = but or false })
end)
local gens_le, en_auto = -9999, false
-- Ce qu'un métier ou une maison montre sur la carte : cle, puis { x, y, z, nom, maison } ou rien pour l'enlever.
AddEventHandler('mirage-ui:repere', function(cle, p) page('repere', { cle = tostring(cle), p = p and { x = p.x + 0.0, y = p.y + 0.0, z = (p.z or 3.0) + 0.0, nom = p.nom, maison = p.maison or false } or false }) end)
RegisterNetEvent('mirage-ui:gens', function(l) page('gens', { liste = type(l) == 'table' and l or {} }) end)
CreateThread(function()
    while true do
        local mini = en_auto or but ~= nil
        Wait((ouvert == 'tel' or ouvert == 'menu') and 300 or mini and 100 or 1000)
        local p = (ouvert == 'tel' or ouvert == 'menu' or mini) and essai('GetEntityCoords', PlayerPedId())
        if p then
            local t = GetGameTimer()
            if t - gens_le > 2000 then gens_le = t; TriggerServerEvent('mirage-ui:gens') end
        end
        if p then
            if but and math.sqrt((p.x - but.x) ^ 2 + (p.y - but.y) ^ 2) < 18 then
                page('note', { texte = 'Tu es arrivé : ' .. but.nom })
                TriggerEvent('mirage:gps', nil)
            end
            page('ici', { x = p.x, y = p.y, h = essai('GetEntityHeading', PlayerPedId()) or 0 })
        end
    end
end)

-- Les touches montrées sont celles de ce que le joueur a en main.
local en_main = false
local function manette(oui)
    if en_main ~= oui then en_main = oui; page('en_main', { manette = oui }) end
end

local VUE = { boutique = 'boutique', armurerie = 'boutique', vetements = 'boutique', concession = 'boutique', garage = 'garage', banque = 'banque', metiers = 'metiers', depot = 'livraison', police = 'service', eboueur = 'service', pompier = 'service', taxi = 'service' }
-- La touche d'action (E, ou la croix à droite) : ce que propose le métier, sinon le menu du lieu où l'on est.
local action = nil
-- Une question posée par le serveur (contrôle, facture, contrat) : E ou croix droite pour oui, X ou croix gauche pour non.
local question = nil
local function repondre(oui)
    if not question or ouvert or mort or pause_du_jeu then return false end
    TriggerServerEvent('mirage:reponse', question, oui)
    question = nil
    page('question', { q = false })
    return true
end
RegisterNetEvent('mirage-ui:question', function(q)
    question = type(q) == 'table' and q.n or nil
    page('question', { q = q or false })
end)
RegisterNetEvent('mirage-ui:carte', function(c) if type(c) == 'table' then page('carte', { c = c }) end end)
RegisterCommand('mirage_refuser', function() repondre(false) end, false)
RegisterKeyMapping('mirage_refuser', 'Refuser une demande', 'keyboard', 'X')
local function agir(oui)
    if oui and repondre(true) then return end
    if oui and (ouvert or mort or pause_du_jeu) then return end
    if oui and not action and point then return ouvrir('menu', VUE[point.type]) end
    TriggerEvent('mirage:action', oui)
end
AddEventHandler('mirage-ui:action', function(a) action = a; page('etat', { action = a or false }) end)
AddEventHandler('mirage-ui:mission', function(m) page('etat', { mission = m or false }) end)
AddEventHandler('mirage-ui:alerte', function(m) page('alerte', m) end)
RegisterCommand('+mirage_action', function() manette(false); agir(true) end, false)
RegisterCommand('-mirage_action', function() agir(false) end, false)
RegisterKeyMapping('+mirage_action', 'Action', 'keyboard', 'E')
RegisterCommand('mirage_menu', function() manette(false); ouvrir('menu', point and VUE[point.type] or nil) end, false)
RegisterCommand('mirage_carte', function() manette(false); ouvrir('menu', 'carte') end, false) -- à la place de la carte du jeu (vimp_big_map_key none)
RegisterCommand('mirage_chat', function() manette(false); ouvrir('chat') end, false)
RegisterCommand('+mirage_joueurs', function() liste_ouverte = true end, false)
RegisterCommand('-mirage_joueurs', function() liste_ouverte = false; page('joueurs') end, false)
RegisterKeyMapping('mirage_menu', 'Menu Mirage', 'keyboard', 'F1')
RegisterKeyMapping('mirage_carte', 'Carte', 'keyboard', 'M')
RegisterKeyMapping('mirage_chat', 'Écrire dans le chat', 'keyboard', 'RETURN')
RegisterKeyMapping('+mirage_joueurs', 'Liste des joueurs', 'keyboard', 'F3')

-- Échap : le menu pause de Mirage à la place de celui du jeu, qui s'ouvre depuis ses boutons.
-- Sa carte s'ouvre aussi par d'autres touches (V, la manette) : elle est refermée, et la nôtre la remplace.
local menu_voulu, refermee = nil, -9999 -- menu_voulu : un menu du jeu demandé par nos boutons, à laisser ouvert
CreateThread(function()
    while true do
        local t = GetGameTimer()
        if not vrai(essai('IsPauseMenuActive')) then
            essai('DisableControlAction', 0, 200, true)
            if menu_voulu and t > menu_voulu then menu_voulu = nil end
        elseif not menu_voulu and t - refermee > 700 then
            refermee = t
            essai('CloseAllUiapps')
            if not ouvert and not mort then ouvrir('menu', 'carte') end
        end
        Wait(0)
    end
end)
RegisterRawKeymap('mirage_pause', function()
    if ouvert == 'tel' then return ranger_tel() end
    if not vrai(essai('IsPauseMenuActive')) then manette(false); ouvrir('pause') end
end, function() end, 0x1B)

-- ---------------------------------------------------------------- la manette
-- Start : pause. Vue (Select) gardé : menu Mirage. Dans un menu : croix, A, B, LB et RB. Les sticks restent au personnage.
local BOUTONS = { { 0x1, 'haut', true }, { 0x2, 'bas', true }, { 0x4, 'gauche', true }, { 0x8, 'droite', true }, { 0x100, 'avant' }, { 0x200, 'apres' }, { 0x1000, 'valider' }, { 0x2000, 'retour' }, { 0x10, 'fermer' } }
local PRIS = 0x300F -- croix, A et B : ce que VI:MP retient au jeu quand on le lui demande
CreateThread(function()
    local avant, vue, suite, retenu = 0, nil, {}, false
    while true do
        local b = essai('GetGamepadButtons')
        local mains = type(b) == 'number' -- nil : pas de manette, ou le jeu n'est pas devant
        b = mains and math.floor(b) or 0
        local t, menu = GetGameTimer(), ouvert == 'tel' or ouvert == 'menu' or ouvert == 'pause' or ouvert == 'perso'
        local function bouton(q) if ouvert == 'perso' then TriggerEvent('mirage-ui:manette', q) elseif ouvert == 'tel' then page('tel_manette', { bouton = q }) else page('manette', { bouton = q }) end end
        local neuf = b & ~avant
        if neuf ~= 0 then manette(true) end
        if vrai(essai('IsPauseMenuActive')) then
            vue = nil
        elseif menu then
            vue = nil
            for i, q in ipairs(BOUTONS) do
                if neuf & q[1] ~= 0 then
                    suite[i] = t + 400
                    bouton(q[2])
                elseif q[3] and b & q[1] ~= 0 and suite[i] and t >= suite[i] then
                    suite[i] = t + 110
                    bouton(q[2])
                elseif b & q[1] == 0 then
                    suite[i] = nil
                end
            end
        elseif not ouvert then
            suite = {}
            if neuf & 0x8 ~= 0 then agir(true) elseif b & 0x8 == 0 and avant & 0x8 ~= 0 then agir(false) end
            if neuf & 0x4 ~= 0 then repondre(false) end
            if neuf & 0x1 ~= 0 then sortir_tel() end
            if neuf & 0x10 ~= 0 then ouvrir('pause') end
            if neuf & 0x20 ~= 0 then vue = t elseif b & 0x20 == 0 then vue = nil end
            if vue and t - vue >= 350 then vue = nil; ouvrir('menu', point and VUE[point.type] or nil) end
        end
        -- Le jeu ne reprend A, B et la croix qu'une fois relâchés : fermer un menu ne fait pas sauter le personnage.
        local retenir = mains and (menu or ouvert == 'menu' or ouvert == 'pause' or (retenu and b & PRIS ~= 0)) or false
        if retenir ~= retenu then retenu = retenir; essai('SetGameKeyboardBlocked', retenir) end
        avant = b
        Wait(0)
    end
end)

-- ---------------------------------------------------------------- ce que la page demande
RegisterNUICallback('fermer', function(_, cb) fermer(); cb({}) end)
RegisterNUICallback('menu', function(_, cb) TriggerServerEvent('mirage:menu:demande'); cb({}) end)

local function envoyer(texte)
    texte = tostring(texte or ''):sub(1, 200)
    local nom = texte:match('^/(%S+)')
    if nom and DU_JEU[nom:lower()] then return ExecuteCommand(texte:sub(2)) end
    TriggerServerEvent('mirage-ui:dire', texte)
end
RegisterNUICallback('dire', function(d, cb) envoyer(d.texte); cb({}) end)
RegisterNUICallback('commande', function(d, cb)
    envoyer(d.texte)
    SetTimeout(350, function() TriggerServerEvent('mirage:menu:demande') end)
    cb({})
end)
RegisterNUICallback('muet', function(d, cb)
    local id = tonumber(d.id)
    if id then
        muets[id] = d.muet and true or nil
        essai('MumbleSetVolumeOverrideByServerId', id, d.muet and 0.0 or -1.0)
    end
    cb({})
end)
RegisterNUICallback('reglage', function(d, cb)
    local cle, v = d.cle, d.valeur
    if cle == 'portee' then v = math.floor(tonumber(v) or 2) end
    if type(reglages[cle]) == type(v) and (cle ~= 'portee' or PORTEES[v]) then
        reglages[cle] = v
        SetResourceKvp('reglages', json.encode(reglages))
        if cle == 'portee' then essai('MumbleSetTalkerProximity', PORTEES[v]) end
        if cle == 'langue' then TriggerEvent('mirage:langue', v) end
    end
    cb({})
end)
RegisterNUICallback('jeu', function(d, cb)
    cb({})
    -- La touche qui a validé doit être relâchée avant que le menu du jeu ne s'ouvre.
    SetTimeout(250, function()
        if d.quoi == 'quitter' then return ExecuteCommand('quit') end
        local menus = { reglages = 'FE_MENU_VERSION_LANDING_MENU', touches = 'FE_MENU_VERSION_LANDING_KEYMAPPING_MENU' }
        if menus[d.quoi] then menu_voulu = GetGameTimer() + 3000 essai('ActivateFrontendMenu', GetHashKey(menus[d.quoi]), false, -1) end
    end)
end)

-- ---------------------------------------------------------------- ce que les serveurs disent
-- Le chat de FiveM : une ligne, ou { args = { auteur, texte } }. Ce que dit Mirage Online est une note, pas du chat.
local function ligne(m)
    if type(m) == 'string' then return page('ligne', { genre = 'systeme', texte = m }) end
    if type(m) ~= 'table' then return end
    local a = type(m.args) == 'table' and m.args or { m.text or m.message or '' }
    if #a >= 2 and a[1] == 'Mirage' then return page('note', { texte = tostring(a[2]) }) end
    if #a >= 2 then return page('ligne', { genre = 'dire', nom = tostring(a[1]), texte = tostring(a[2]) }) end
    page('ligne', { genre = 'systeme', texte = tostring(a[1] or '') })
end
RegisterNetEvent('chat:addMessage', ligne)
RegisterNetEvent('mirage-ui:ligne', function(m) if type(m) == 'table' then page('ligne', { genre = m.genre, nom = m.nom, texte = m.texte }) end end)
RegisterNetEvent('mirage-ui:mort', function(par) page('tueur', { par = par }) end)

local en_service = false
RegisterNetEvent('mirage:etat', function(e)
    if type(e) ~= 'table' then return end
    course, en_service = e.course, tostring(e.metier_nom):find('en service', 1, true) ~= nil
    page('etat', { argent = e.argent, liquide = e.liquide, banque = e.banque, metier = e.metier_nom, etoiles = e.etoiles or 0 })
end)
AddEventHandler('mirage:point', function(p)
    point = p
    page('etat', { point = p and { nom = p.nom, aide = ({ boutique = 'Faire ses courses', armurerie = 'Voir l’armurerie', vetements = 'Essayer des habits', concession = 'Voir les voitures', garage = 'Ouvrir le garage', banque = 'Aller au guichet', metiers = 'Voir les métiers', depot = 'Partir livrer' })[p.type] or (en_service and 'Menu du service' or 'Prendre son service') } or false })
end)

-- ---------------------------------------------------------------- joueurs
local function ici()
    local p = essai('GetEntityCoords', PlayerPedId())
    return p
end
local function metres(a, b)
    if not a or not b then return nil end
    return math.floor(math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2))
end
-- Le serveur donne les noms, les métiers et le ping ; le jeu ajoute la distance de ceux qui sont près, et qui parle.
local function joueurs()
    local pos, moi, par_id = ici(), GetPlayerServerId(PlayerId()), {}
    for _, i in ipairs(GetActivePlayers()) do par_id[GetPlayerServerId(i)] = i end
    local t = {}
    for _, j in ipairs(donnees.joueurs or {}) do
        local i = par_id[j.id]
        local ped = i and essai('GetPlayerPed', i)
        t[#t + 1] = {
            id = j.id, nom = j.nom, metier = j.metier, etoiles = j.etoiles, ping = j.ping, moi = j.id == moi, muet = muets[j.id] or false,
            m = j.id ~= moi and ped and ped ~= 0 and metres(pos, essai('GetEntityCoords', ped)) or nil,
            parle = i and vrai(essai('MumbleIsPlayerTalking', i)) or false,
        }
    end
    return t
end
local function donner()
    local d = {}
    for k, v in pairs(donnees) do d[k] = v end
    d.joueurs, d.reglages = joueurs(), reglages
    local pos = ici()
    d.course = course and { m = metres(pos, course) or 0, prime = course.prime } or false
    page('donnees', { donnees = d })
end
RegisterNetEvent('mirage:menu', function(d)
    if type(d) ~= 'table' then return end
    donnees = d
    donner()
end)
CreateThread(function()
    local demande = 0
    while true do
        if liste_ouverte and not ouvert then
            if GetGameTimer() - demande > 2000 then demande = GetGameTimer(); TriggerServerEvent('mirage:menu:demande') end
            page('joueurs', { liste = joueurs() })
            Wait(250)
        else
            Wait(80)
        end
    end
end)

-- ---------------------------------------------------------------- la voix
CreateThread(function()
    while true do
        essai('MumbleSetTalkerProximity', PORTEES[reglages.portee])
        Wait(2000)
    end
end)
local function voix()
    local s = essai('GetVimpVoiceState')
    if type(s) ~= 'table' then return false end
    return { parle = vrai(s.talking), son = vrai(s.talking) and s.micLevel or 0, muet = vrai(s.muted) or vrai(s.serverMuted), portee = reglages.portee, touche = s.mode == 'ptt' and s.key or false }
end
local function parleurs()
    local t, moi = {}, PlayerId()
    for _, p in ipairs(GetActivePlayers()) do
        if p ~= moi and vrai(essai('MumbleIsPlayerTalking', p)) then t[#t + 1] = GetPlayerName(p) or '?' end
    end
    table.sort(t)
    return t
end

-- ---------------------------------------------------------------- la météo : le temps qu'il fait vraiment dans le jeu
local TEMPS = {
    soleil = { 'am_highpressure', 'am_highpressure_cool', 'am_clear', 'am_clear_cool', 'am_sunny', 'highpressure', 'sunny' },
    eclaircies = { 'am_scattered_clouds', 'am_mixed', 'am_overcast_bright', 'am_overcast_light', 'am_convection' },
    nuages = { 'am_clouds', 'am_mixed_heavy', 'am_overcast', 'clouds', 'overcastdark' },
    brume = { 'am_haze', 'am_haze_cool', 'am_veryhaze', 'am_misty', 'am_patchymist', 'am_fog', 'am_veryfoggy', 'am_seafog', 'misty', 'fog', 'sandstorm' },
    pluie = { 'am_drizzle', 'am_shower', 'am_rain', 'drizzle', 'rain', 'shower' },
    averse = { 'am_heavyshowera', 'am_heavyshowerb', 'am_heavyrain' },
    orage = { 'am_thunder', 'am_thunder_lightning', 'am_thunder_storm', 'thunder', 'thunderstorm' },
    ouragan = { 'am_tropical_storm', 'am_hurricane', 'hurricane' },
}
local temps_de = {}
for nom, liste in pairs(TEMPS) do for _, m in ipairs(liste) do temps_de[GetHashKey(m) & 0xFFFFFFFF] = nom end end
local function meteo()
    local h = essai('GetNextWeatherTypeHashName') or 0
    local t = temps_de[h & 0xFFFFFFFF]
    if not t then t = temps_de[(essai('GetPrevWeatherTypeHashName') or 0) & 0xFFFFFFFF] end
    local pluie = essai('GetRainLevel') or 0
    if pluie > 0.55 and t ~= 'orage' and t ~= 'ouragan' then return 'averse' end
    if pluie > 0.08 and (not t or t == 'soleil' or t == 'eclaircies' or t == 'nuages') then return 'pluie' end
    return t or 'soleil'
end

-- ---------------------------------------------------------------- jauges, heure, voix : ce qui a changé seulement
local function part(v, max)
    if type(v) ~= 'number' then return nil end
    return math.floor(math.max(0, math.min(100, v * 100 / math.max(1, max))) + 0.5)
end
local avant = {}
-- Ce que le serveur garde : la faim et la soif du personnage, et l'essence du véhicule conduit (0 à 100, false : rien à montrer).
local besoins = { faim = false, soif = false, essence = false }
RegisterNetEvent('mirage:besoins', function(faim, soif) besoins.faim, besoins.soif = tonumber(faim) or false, tonumber(soif) or false end)
AddEventHandler('mirage:essence', function(part) part = tonumber(part) besoins.essence = part and math.ceil(part * 100) or false end)
local function si_change(m)
    local envoi, change = {}, false
    for cle, v in pairs(m) do
        local dit = json.encode({ v })
        if avant[cle] ~= dit then avant[cle], envoi[cle], change = dit, v, true end
    end
    -- L’heure part entière : sinon les minutes n’avanceraient pas à l’écran.
    if envoi.heure ~= nil or envoi.minute ~= nil or envoi.jour ~= nil then envoi.heure, envoi.minute, envoi.jour = m.heure, m.minute, m.jour end
    if change then page('etat', envoi) end
end
-- L'arme en main. L'affichage du jeu est coupé (setr vimp_game_hud off) : c'est le nôtre qui la montre, avec ses munitions.
local VIDE = 0x5595784F
local function arme_en_main()
    local ped = PlayerPedId()
    local _, w = essai('GetCurrentPedWeapon', ped, true)
    w = math.tointeger(w)
    if not w or w == 0 or w & 0xFFFFFFFF == VIDE then return false end
    local a = ARMES[w & 0xFFFFFFFF]
    if not a then return false end
    local n
    if a.dessin ~= 'lame' and a.dessin ~= 'main' then
        local t = essai('GetPedAmmoTypeFromWeapon', ped, w)
        n = t and t ~= 0 and math.tointeger(essai('GetPedAmmoByType', ped, t)) or nil
    end
    return { nom = a.nom, dessin = a.dessin, n = n }
end
CreateThread(function()
    local tour = 0
    while true do
        tour = tour + 1
        local m = { voix = voix() }
        if tour % 2 == 0 then m.arme = arme_en_main() end
        if tour % 3 == 0 then
            local ped = PlayerPedId()
            local max = essai('GetEntityMaxHealth', ped, false)
            m.sante = part(essai('GetEntityHealth', ped), type(max) == 'number' and max > 0 and max or 200) or false
            m.armure = part(essai('GetPedArmour', ped), 100) or false
            for cle, v in pairs(besoins) do m[cle] = v end
            en_auto = vrai(essai('IsPedInAnyVehicle', ped, false, false, false))
            m.carte_jeu = en_auto or but ~= nil or GetGameTimer() < carte_jusqua -- la mini-carte : en véhicule, et à pied quand un trajet est lancé
            m.parleurs = parleurs()
            m.course = course and { m = metres(ici(), course) or 0, prime = course.prime } or false
            local pause = vrai(essai('IsPauseMenuActive')) or vrai(essai('IsScreenFadedOut')) or vrai(essai('VimpIsLoadingScreenShown')) or voile_la
            if pause ~= pause_du_jeu then pause_du_jeu = pause; page('cacher', { oui = pause }) end
            local mourant = vrai(essai('IsEntityDead', ped))
            if mourant ~= mort then
                mort = mourant
                if mort and ouvert ~= 'perso' then ouvert = nil; SetNuiFocus(false, false) end
                page('mort', { oui = mort })
            end
        end
        if tour % 10 == 0 then
            m.heure, m.minute, m.jour = essai('GetClockHours') or false, essai('GetClockMinutes') or 0, essai('GetClockDayOfWeek') or 0
            m.meteo = meteo()
        end
        si_change(m)
        Wait(100)
    end
end)

-- ---------------------------------------------------------------- le compteur, pour qui conduit
local function conduit()
    local ped = PlayerPedId()
    if ped == 0 or mort or pause_du_jeu or not vrai(essai('IsPedInAnyVehicle', ped, false, false, false)) then return nil end
    local veh = essai('GetVehiclePedIsUsing', ped, false)
    if not veh or veh == 0 then return nil end
    -- Le jeu ne trouve pas toujours le conducteur sur son siège : seul un passager trouvé sur le sien ne conduit pas.
    for siege = 0, 6 do
        if essai('GetPedInVehicleSeat', veh, siege) == ped then return nil end
    end
    return veh
end
CreateThread(function()
    local montre, perdu, tour, dans, etat = false, 0, 0, nil, {}
    while true do
        local veh = conduit()
        if veh then
            montre, perdu = true, 0
            -- L'état ne bouge que sur un choc : relu deux fois par seconde. Dans ce jeu, moteur et carrosserie vont de 0 à 1.
            if tour % 8 == 0 or veh ~= dans then
                dans = veh
                etat.moteur, etat.caisse, etat.pneus = essai('GetVehicleEngineHealth', veh), essai('GetVehicleBodyHealth', veh), 0
                local roule = essai('IsVehicleDriveable', veh, false)
                etat.marche = roule == nil or vrai(roule)
                for r = 0, 5 do if vrai(essai('IsVehicleTyreBurst', veh, r, false)) then etat.pneus = etat.pneus + 1 end end
            end
            tour = tour + 1
            page('voiture', { voiture = { vitesse = essai('GetEntitySpeed', veh) or 0, max = essai('GetVehicleEstimatedMaxSpeed', veh), tours = essai('GetVehicleCurrentRpm', veh), rapport = math.tointeger(essai('GetVehicleCurrentGear', veh)),
                moteur = etat.moteur, caisse = etat.caisse, pneus = etat.pneus, marche = etat.marche } })
            Wait(66)
        else
            perdu = perdu + 1
            if montre and perdu > 8 then montre = false; page('voiture', { voiture = false }) end
            Wait(montre and 100 or 300)
        end
    end
end)

RegisterNUICallback('pret', function(_, cb)
    cb({})
    avant = {}
    page('donnees', { donnees = { reglages = reglages } })
    TriggerServerEvent('mirage:pret')
    TriggerEvent('mirage-ui:pays?')
end)
AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    if ouvert then SetNuiFocus(false, false) end
    if ouvert == 'tel' then essai('SetVimpPhonePose', -1) end
    essai('SetGameKeyboardBlocked', false)
end)

-- La langue : celle choisie dans les Réglages, sinon celle du launcher, sinon celle de Windows (../mirage-langue/html/langue.js).
local function langue() return reglages.langue ~= '' and reglages.langue or GetPlayerLanguage and GetPlayerLanguage() or '' end
RegisterNUICallback('langue', function(_, cb) cb({ langue = langue() }) end)
AddEventHandler('mirage:langue?', function() TriggerEvent('mirage:langue', reglages.langue) end)
AddEventHandler('mirage:langue', function() SendNUIMessage({ mirage_langue = langue() }) end)
TriggerEvent('mirage:langue', reglages.langue)
