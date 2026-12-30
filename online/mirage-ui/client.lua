-- L'interface de Mirage, côté joueur : lit l'état du jeu, le donne à la page, et porte les choix du joueur au serveur.
local PORTEES = { 4.0, 15.0, 35.0 } -- chuchoter, normal, crier (mètres)
local DU_JEU = { voiture = true, voitures = true } -- commandes que le jeu du joueur exécute lui-même
local ouvert = nil        -- 'chat', 'menu', 'pause'
local reglages = { portee = 2, compteur = true, horloge = true, chat = true }
local donnees, course, point = {}, nil, nil
local muets, liste_ouverte, mort, pause_du_jeu = {}, false, false, false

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

-- Les touches montrées sont celles de ce que le joueur a en main.
local en_main = false
local function manette(oui)
    if en_main ~= oui then en_main = oui; page('en_main', { manette = oui }) end
end

local VUE = { boutique = 'boutique', metiers = 'metiers', depot = 'livraison' }
RegisterCommand('mirage_menu', function() manette(false); ouvrir('menu', point and VUE[point.type] or nil) end, false)
RegisterCommand('mirage_chat', function() manette(false); ouvrir('chat') end, false)
RegisterCommand('+mirage_joueurs', function() liste_ouverte = true end, false)
RegisterCommand('-mirage_joueurs', function() liste_ouverte = false; page('joueurs') end, false)
RegisterKeyMapping('mirage_menu', 'Menu Mirage', 'keyboard', 'F1')
RegisterKeyMapping('mirage_chat', 'Écrire dans le chat', 'keyboard', 'RETURN')
RegisterKeyMapping('+mirage_joueurs', 'Liste des joueurs', 'keyboard', 'F3')

-- Échap : le menu pause de Mirage à la place de celui du jeu, qui s'ouvre depuis ses boutons.
CreateThread(function()
    while true do
        if not vrai(essai('IsPauseMenuActive')) then essai('DisableControlAction', 0, 200, true) end
        Wait(0)
    end
end)
RegisterRawKeymap('mirage_pause', function()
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
        local t, menu = GetGameTimer(), ouvert == 'menu' or ouvert == 'pause'
        local neuf = b & ~avant
        if neuf ~= 0 then manette(true) end
        if vrai(essai('IsPauseMenuActive')) then
            vue = nil
        elseif menu then
            vue = nil
            for i, q in ipairs(BOUTONS) do
                if neuf & q[1] ~= 0 then
                    suite[i] = t + 400
                    page('manette', { bouton = q[2] })
                elseif q[3] and b & q[1] ~= 0 and suite[i] and t >= suite[i] then
                    suite[i] = t + 110
                    page('manette', { bouton = q[2] })
                elseif b & q[1] == 0 then
                    suite[i] = nil
                end
            end
        elseif not ouvert then
            suite = {}
            if neuf & 0x10 ~= 0 then ouvrir('pause') end
            if neuf & 0x20 ~= 0 then vue = t elseif b & 0x20 == 0 then vue = nil end
            if vue and t - vue >= 350 then vue = nil; ouvrir('menu', point and VUE[point.type] or nil) end
        end
        -- Le jeu ne reprend A, B et la croix qu'une fois relâchés : fermer un menu ne fait pas sauter le personnage.
        local retenir = mains and (ouvert == 'menu' or ouvert == 'pause' or (retenu and b & PRIS ~= 0)) or false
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
    end
    cb({})
end)
RegisterNUICallback('jeu', function(d, cb)
    cb({})
    -- La touche qui a validé doit être relâchée avant que le menu du jeu ne s'ouvre.
    SetTimeout(250, function()
        if d.quoi == 'quitter' then return ExecuteCommand('quit') end
        local menus = { carte = 'FE_MENU_VERSION_MP_PAUSE', reglages = 'FE_MENU_VERSION_LANDING_MENU', touches = 'FE_MENU_VERSION_LANDING_KEYMAPPING_MENU' }
        if menus[d.quoi] then essai('ActivateFrontendMenu', GetHashKey(menus[d.quoi]), false, -1) end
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

RegisterNetEvent('mirage:etat', function(e)
    if type(e) ~= 'table' then return end
    course = e.course
    page('etat', { argent = e.argent, metier = e.metier_nom, etoiles = e.etoiles or 0 })
end)
AddEventHandler('mirage:point', function(p)
    point = p
    page('etat', { point = p and { nom = p.nom, aide = ({ boutique = 'Ouvrir la boutique', metiers = 'Voir les métiers', depot = 'Partir livrer' })[p.type] or 'Ouvrir le menu' } or false })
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
    return { parle = vrai(s.talking), son = vrai(s.talking) and s.micLevel or 0, muet = vrai(s.muted) or vrai(s.serverMuted), portee = reglages.portee }
end
local function parleurs()
    local t, moi = {}, PlayerId()
    for _, p in ipairs(GetActivePlayers()) do
        if p ~= moi and vrai(essai('MumbleIsPlayerTalking', p)) then t[#t + 1] = GetPlayerName(p) or '?' end
    end
    table.sort(t)
    return t
end

-- ---------------------------------------------------------------- jauges, heure, voix : ce qui a changé seulement
local function part(v, max)
    if type(v) ~= 'number' then return nil end
    return math.floor(math.max(0, math.min(100, v * 100 / math.max(1, max))) + 0.5)
end
local avant = {}
local function si_change(m)
    local envoi, change = {}, false
    for cle, v in pairs(m) do
        local dit = json.encode({ v })
        if avant[cle] ~= dit then avant[cle], envoi[cle], change = dit, v, true end
    end
    if change then page('etat', envoi) end
end
CreateThread(function()
    local tour = 0
    while true do
        tour = tour + 1
        local m = { voix = voix() }
        if tour % 3 == 0 then
            local ped = PlayerPedId()
            local max = essai('GetEntityMaxHealth', ped, false)
            m.sante = part(essai('GetEntityHealth', ped), type(max) == 'number' and max > 0 and max or 200) or false
            m.armure = part(essai('GetPedArmour', ped), 100) or false
            m.parleurs = parleurs()
            m.course = course and { m = metres(ici(), course) or 0, prime = course.prime } or false
            local pause = vrai(essai('IsPauseMenuActive')) or vrai(essai('IsScreenFadedOut'))
            if pause ~= pause_du_jeu then pause_du_jeu = pause; page('cacher', { oui = pause }) end
            local mourant = vrai(essai('IsEntityDead', ped))
            if mourant ~= mort then
                mort = mourant
                if mort then ouvert = nil; SetNuiFocus(false, false) end
                page('mort', { oui = mort })
            end
        end
        if tour % 10 == 0 then
            m.heure, m.minute, m.jour = essai('GetClockHours') or false, essai('GetClockMinutes') or 0, essai('GetClockDayOfWeek') or 0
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
    local montre, perdu = false, 0
    while true do
        local veh = conduit()
        if veh then
            montre, perdu = true, 0
            page('voiture', { voiture = { vitesse = essai('GetEntitySpeed', veh) or 0, max = essai('GetVehicleEstimatedMaxSpeed', veh), moteur = essai('GetVehicleEngineHealth', veh) } })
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
end)
AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    if ouvert then SetNuiFocus(false, false) end
    essai('SetGameKeyboardBlocked', false)
end)
