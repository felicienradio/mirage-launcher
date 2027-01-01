-- Animations. Le serveur vérifie (à pied, libre, cadence, distance, accord) puis dit au jeu du joueur quoi jouer.
-- Le jeu du joueur joue sur son propre personnage : VI:MP montre alors le scénario ou le clip aux autres.
local P = exports['mirage-online']
local avec, dernier, attend = {}, {}, {} -- joueur -> partenaire ; cadence ; demande en cours
local PRES = 3.0

local function trouver(liste, cle) for _, p in ipairs(liste) do if p.cle == cle then return p end end end
local function libre(id)
    if not DoesPlayerExist(id) or not P:cle(id) or P:empeche(id) then return false end
    local ped = GetPlayerPed(id)
    return ped and ped ~= 0 and (GetVehiclePedIsIn(ped, false) or 0) == 0
end
local function rompre(id, dire)
    local b = avec[id]
    avec[id] = nil
    if b and avec[b] == id then
        avec[b] = nil
        TriggerClientEvent('vie:anim', b, false)
    end
    if dire then TriggerClientEvent('vie:anim', id, false) end
end

local function proches(id)
    local ici, l = P:ou(id), {}
    if not ici then return l end
    for _, j in ipairs(GetPlayers()) do
        j = tonumber(j)
        local la = j ~= id and P:cle(j) and P:ou(j)
        if la and VIE.distance(ici, la) <= PRES then l[#l + 1] = j end
    end
    return l
end

local function page(id, quoi, note)
    local b, duo = {}, tostring(quoi or ''):match('^duo:(.+)$')
    local cat = trouver((function() local l = {} for i, c in ipairs(CATEGORIES) do l[i] = { cle = c[1], nom = c[2] } end return l end)(), quoi)
    if note then b[#b + 1] = { t = 'texte', texte = note } end
    b[#b + 1] = { t = 'bouton', texte = 'Arrêter', action = 'stop' }
    if cat then
        for _, p in ipairs(POSES) do if p.cat == cat.cle then b[#b + 1] = { t = 'ligne', titre = p.nom, sous = p.homme and 'Corps d’homme' or p.dame and 'Corps de femme' or nil, action = 'jouer', valeur = p.cle } end end
    elseif quoi == 'duo' then
        for _, d in ipairs(DUOS) do b[#b + 1] = { t = 'ligne', titre = d.nom, action = 'page', valeur = 'duo:' .. d.cle } end
    elseif duo and trouver(DUOS, duo) then
        local l = proches(id)
        b[#b + 1] = { t = 'titre', texte = 'Avec qui ?' }
        for _, j in ipairs(l) do b[#b + 1] = { t = 'ligne', titre = P:nom(j), action = 'inviter', valeur = duo .. ':' .. j } end
        if #l == 0 then b[#b + 1] = { t = 'vide', texte = 'Personne à moins de 3 mètres.' } end
        P:montrer(id, 'animations', { titre = trouver(DUOS, duo).nom, retour = 'duo', blocs = b })
        return
    else
        for _, c in ipairs(CATEGORIES) do b[#b + 1] = { t = 'ligne', titre = c[2], action = 'page', valeur = c[1] } end
        b[#b + 1] = { t = 'ligne', titre = 'À deux', sous = 'L’autre doit dire oui', action = 'page', valeur = 'duo' }
        b[#b + 1] = { t = 'texte', texte = 'Bouge ou appuie sur Espace pour arrêter.' }
    end
    P:montrer(id, 'animations', { titre = cat and cat.nom or quoi == 'duo' and 'À deux' or 'Animations', retour = (cat or quoi == 'duo') and 'ouvrir' or nil, blocs = b })
end

-- Cap du jeu (radians) pour regarder de a vers b.
local function cap(a, b) return math.atan(-(b.x - a.x), b.y - a.y) end

local function lancer_duo(a, b, d)
    if not libre(a) or not libre(b) then return false end
    local pa, pb = P:ou(a), P:ou(b)
    if not pa or not pb or VIE.distance(pa, pb) > PRES + 1 then return false end
    rompre(a) rompre(b)
    local n = VIE.plat(pa, pb)
    local ux, uy = 0.0, 1.0
    if n > 0.05 then ux, uy = (pb.x - pa.x) / n, (pb.y - pa.y) / n end
    local place = { x = pa.x + ux * d.ecart, y = pa.y + uy * d.ecart, z = pb.z }
    local ha = cap(pa, place)
    if not d.face then ha = ha + math.pi / 2 end -- côte à côte : tous deux regardent sur le côté de la ligne qui les joint
    avec[a], avec[b] = b, a
    TriggerClientEvent('vie:anim', a, { duo = d.cle, part = 'a', cap = ha })
    TriggerClientEvent('vie:anim', b, { duo = d.cle, part = 'b', cap = d.face and ha + math.pi or ha, place = place })
    return true
end

local function inviter(id, valeur)
    local cle, j = tostring(valeur):match('^(%l+%d*):(%d+)$')
    local d, b = trouver(DUOS, cle), tonumber(j)
    if not d or not b or b == id then return end
    if attend[id] and GetGameTimer() < attend[id] then return page(id, 'duo', 'Attends sa réponse.') end
    local pa, pb = P:ou(id), P:cle(b) and P:ou(b)
    if not libre(id) then return page(id, 'duo', 'Impossible maintenant.') end
    if not pa or not pb or VIE.distance(pa, pb) > PRES or not libre(b) then return page(id, 'duo', 'Cette personne est trop loin ou occupée.') end
    attend[id] = GetGameTimer() + 20000
    local ka, kb = P:cle(id), P:cle(b)
    local pose = P:demander(b, { titre = d.nom, texte = ('%s te le propose.'):format(P:nom(id)), oui = 'D’accord', non = 'Non', duree = 15 }, function(oui)
        attend[id] = nil
        if P:cle(id) ~= ka or P:cle(b) ~= kb then return end
        if not oui then return P:dire(id, ('%s n’a pas dit oui.'):format(P:nom(b))) end
        if not lancer_duo(id, b, d) then P:dire(id, 'Vous n’êtes plus assez près.') end
    end)
    if pose == false then attend[id] = nil return page(id, 'duo', 'Cette personne a déjà une question à l’écran.') end
    page(id, 'duo', 'Demande envoyée.')
end

local function appli() P:appli{ cle = 'animations', nom = 'Animations', couleurs = '#ff8fc7,#a13bd1', icone = 'M12 2a2.5 2.5 0 1 1 0 5 2.5 2.5 0 0 1 0-5zM5 8l5 1h4l5-3 1 2-5 3v4l2 7h-2l-3-6-3 6H7l2-7v-4L4 10z' } end
appli()
AddEventHandler('onResourceStart', function(r) if r == 'mirage-online' then SetTimeout(500, appli) end end)
AddEventHandler('mirage:app:action', function(id, cle, action, valeur)
    if cle ~= 'animations' then return end
    if action == 'ouvrir' then return page(id) end
    if action == 'duo' then return page(id, 'duo') end
    if action == 'page' then return page(id, valeur) end
    if action == 'stop' then rompre(id, true) return end
    if action == 'inviter' then return inviter(id, valeur) end
    if action ~= 'jouer' then return end
    local p = trouver(POSES, valeur)
    if not p then return end
    local t = GetGameTimer()
    if dernier[id] and t - dernier[id] < 800 then return end
    dernier[id] = t
    if not libre(id) then return page(id, p.cat, 'Impossible maintenant : il faut être à pied et libre.') end
    rompre(id)
    TriggerClientEvent('vie:anim', id, { pose = p.cle })
end)
-- Un des deux a bougé : l'autre s'arrête aussi.
RegisterNetEvent('vie:anim:fini', function() rompre(tonumber(source)) end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    if not id then return end
    rompre(id)
    dernier[id], attend[id] = nil, nil
end)
