-- Le personnage, côté joueur : l'écran de choix, la création avec aperçu, et la tenue de travail par-dessus.
-- La façon d'habiller et de retrouver un visage vient de vimp-appearance (VI:MP).
local ouvert, vue = false, 'choix'          -- 'choix' ou 'creation'
local liste, joue, emplacement = {}, nil, 1 -- les trois cases, celle avec qui on joue, celle qu'on regarde
local brouillon, porte = nil, nil           -- ce qu'on crée, et ce que le corps porte vraiment
local occupe, message = false, ''
local cabine = false -- au magasin de vêtements : combien de tenues gardées, ou false
local camera, angle, zoom = nil, 0.0, 'corps'
local tenue = nil

local function essai(nom, ...)
    local f = _G[nom]
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end
local function vrai(v) return v == true or v == 1 end
local function copie(t)
    if type(t) ~= 'table' then return t end
    local r = {}
    for k, v in pairs(t) do r[k] = copie(v) end
    return r
end

-- ---------------------------------------------------------------- le corps
local function cle_modele(nom)
    if nom:sub(1, 2) == '0x' then return math.tointeger(tonumber(nom)) end
    return GetModelKey(nom)
end
local function cle_de(p) return cle_modele(p.modele == 'heros' and HEROS[p.sexe] or p.modele) end
local function changer_corps(cle, force)
    if not cle or cle == 0 then return false end
    if not force and GetEntityModel(PlayerPedId()) == cle then return true end
    local fin = GetGameTimer() + 10000
    while not SetPlayerModel(PlayerId(), ('0x%016X'):format(cle)) do
        if GetGameTimer() > fin then return false end
        Wait(50)
    end
    Wait(50)
    while GetPlayerModelChangeState() == 1 and GetGameTimer() < fin do Wait(50) end
    Wait(300)
    return GetEntityModel(PlayerPedId()) == cle
end
local function silhouette(ped, p)
    if not SetPedBodyShape then return end
    local d = {}
    for _, q in ipairs({ 'belly_fat', 'chest_fat', 'hip_fat', 'thigh_fat', 'upper_arm_fat' }) do d[q] = p.gras / 100 end
    for _, q in ipairs({ 'chest_muscle', 'shoulder_muscle', 'biceps', 'thigh_muscle', 'belly_muscle' }) do d[q] = p.muscle / 100 end
    for q, v in pairs(p.detail or {}) do d[q] = (d[q] or 0) + v / 100 end
    for q, v in pairs(d) do d[q] = math.max(-0.5, math.min(0.5, v)) end
    essai('SetPedBodyShape', ped, d)
    essai('SetPedBodyScale', ped, p.taille / 100)
end
local function visage(texte)
    if not texte or not SetPlayerOutfitRefs then return end
    if not SetPlayerOutfitRefs(texte) then return end
    local fin = GetGameTimer() + 15000
    repeat Wait(100) until GetPlayerOutfitRefsState() ~= 1 or GetGameTimer() > fin
    Wait(350)
end
local function habiller(id)
    local n = tonumber(id, 16)
    for _ = 1, 15 do
        local ok, raison = SetPlayerOutfitPiece(n, 0, false)
        if ok then break end
        if raison ~= 'busy' then return false end
        Wait(150)
    end
    for _ = 1, 14 do
        Wait(150)
        for _, x in ipairs(essai('GetPlayerOutfitNow') or {}) do if x.hash == n then return true end end
    end
    return false
end
-- Enlève ce qui vient du rayon `r`, d'origine ou choisi.
local function deshabiller(r)
    for _ = 1, 4 do
        local trouve = false
        for _, x in ipairs(essai('GetPlayerOutfitNow') or {}) do
            if RAYON_DE(('%08X'):format(x.hash & 0xFFFFFFFF)) == r then
                trouve = true
                essai('SetPlayerOutfitPiece', x.hash, x.variant or 0, true)
                Wait(250)
            end
        end
        if not trouve then return end
    end
end
-- Tout ce que le corps porte, pièce par pièce : la tenue « d'origine » d'un héros change d'une partie à l'autre.
local function noter_tenue(p)
    local t = {}
    for _, x in ipairs(essai('GetPlayerOutfitNow') or {}) do t[#t + 1] = ('%08X'):format(x.hash & 0xFFFFFFFF) end
    table.sort(t)
    p.tenue = #t > 0 and #t <= 64 and table.concat(t) or nil
end
local function remettre_tenue(texte)
    if not SetPlayerOutfit or not texte then return false end
    local l = {}
    for id in texte:gmatch('%x%x%x%x%x%x%x%x') do l[#l + 1] = tonumber(id, 16) end
    for _ = 1, 20 do
        local ok, raison = SetPlayerOutfit(l)
        if ok then break end
        if raison ~= 'busy' then return false end
        Wait(150)
    end
    for _ = 1, 20 do
        Wait(150)
        local t = {}
        noter_tenue(t)
        if t.tenue == texte then return true end
    end
    return false
end
-- Tout remettre : le corps, son visage, sa silhouette, ses habits.
local function mettre(p, force)
    if not changer_corps(cle_de(p), force or not p.tenue) then return false end
    visage(p.visage)
    silhouette(PlayerPedId(), p)
    if remettre_tenue(p.tenue) then porte = copie(p) return true end
    for r in pairs(p.sans or {}) do deshabiller(r) end
    for _, r in ipairs(RAYONS) do if p.habits[r] then habiller(p.habits[r]) end end
    porte = copie(p)
    return true
end
local function noter_visage(p)
    local v = essai('GetPlayerOutfitRefs')
    if type(v) == 'string' and #v <= 256 then p.visage = v end
end

-- ---------------------------------------------------------------- la caméra
local CADRE = { corps = { 3.4, 0.0, 0.62 }, buste = { 1.7, 0.42, 0.32 }, visage = { 0.95, 0.5, 0.18 }, pieds = { 1.7, -0.62, 0.32 }, photo = { 0.95, 0.64, 0.0 } }
local function fermer_camera()
    if not camera then return end
    essai('RenderScriptCams', false, false, 0, true, false, 0)
    essai('DestroyCam', camera, false)
    camera = nil
end
local function ouvrir_camera()
    local h = essai('CreateCamera', GetHashKey('DEFAULT_SCRIPTED_CAMERA'), false)
    if not h or h == 0 then return end
    camera = h
    essai('SetCamFov', h, 38.0)
    essai('SetCamActive', h, true)
    essai('RenderScriptCams', true, false, 0, true, false, 0)
end
local d, haut, cote, tour = 3.4, 0.0, 0.62, 0.0
local camera_ou = nil
local function cadrer()
    local ped = PlayerPedId()
    local p = ped ~= 0 and essai('GetEntityCoords', ped)
    if not p or not camera then return end
    local c = CADRE[zoom]
    d, haut, cote, tour = d + (c[1] - d) * 0.14, haut + (c[2] - haut) * 0.14, cote + (c[3] - cote) * 0.14, tour + (angle - tour) * 0.16
    local a = GetEntityHeading(ped) + tour
    local x, y = p.x - d * math.sin(a), p.y + d * math.cos(a)
    -- On vise un peu à côté : le personnage est à droite de l'écran, le menu à gauche.
    local gx, gy = -math.cos(a) * cote, -math.sin(a) * cote
    camera_ou = vector3(x - gx, y - gy, p.z + haut + 0.1)
    essai('SetCamCoord', camera, camera_ou, false)
    essai('PointCamAtCoord', camera, vector3(p.x - gx, p.y - gy, p.z + haut))
end

-- Juste après un déplacement, le jeu garde parfois son ancienne caméra : on refait la nôtre jusqu'à ce qu'on la voie.
local camera_a = 0
local function surveiller_camera()
    if GetGameTimer() - camera_a < 700 then return end
    camera_a = GetGameTimer()
    local c, p = essai('GetFinalRenderedCamCoord'), camera_ou
    if not c or not p then return end
    if math.sqrt((c.x - p.x) ^ 2 + (c.y - p.y) ^ 2 + (c.z - p.z) ^ 2) > 1.0 then
        fermer_camera()
        Wait(50)
        ouvrir_camera()
    end
end

-- ---------------------------------------------------------------- l'écran
local function familles(s)
    local t = {}
    for _, f in ipairs(FAMILLES) do if f == 'heros' or #(MODELES[s][f] or {}) > 0 then t[#t + 1] = f end end
    return t
end
local function ou_modele(p)
    if p.modele == 'heros' then return 'heros', 1, 1 end
    for f, l in pairs(MODELES[p.sexe]) do for i, n in ipairs(l) do if n == p.modele then return f, i, #l end end end
    return 'heros', 1, 1
end
local function montrer()
    if not ouvert then return end
    local e = { type = 'montrer', vue = vue, liste = liste, joue = joue or false, n = emplacement, occupe = occupe, message = message, zoom = zoom, cabine = cabine }
    if brouillon then
        local f, i, sur = ou_modele(brouillon)
        local rayons = {}
        for _, r in ipairs(RAYONS) do
            local l = RAYON[r][brouillon.sexe]
            if #l > 0 then
                local k = 0
                for j, id in ipairs(l) do if id == brouillon.habits[r] then k = j end end
                rayons[#rayons + 1] = { cle = r, i = k, n = #l, oter = OTER[r] or false, sans = brouillon.sans[r] or false }
            end
        end
        e.p = { sexe = brouillon.sexe, famille = f, i = i, sur = sur, modele = brouillon.modele, taille = brouillon.taille, gras = brouillon.gras, muscle = brouillon.muscle, detail = brouillon.detail, rayons = rayons }
        e.details, e.nations = DETAILS, NATIONS
    end
    SendNUIMessage(e)
end
local function dire(t) message = t or '' montrer() end

-- Un seul travail à la fois ; le dernier demandé remplace celui qui attend.
local suivant = nil
local clic_jouer, rejouer -- « Jouer » cliqué pendant qu’un personnage se charge
local function faire(f)
    suivant = f
    if occupe then return end
    occupe = true
    montrer()
    CreateThread(function()
        while suivant do
            local g = suivant
            suivant = nil
            local ok, e = pcall(g)
            if not ok then print('mirage-perso : ' .. tostring(e)) message = 'Ça n’a pas marché. Réessaie.' end
        end
        occupe = false
        montrer()
        if clic_jouer then local n = clic_jouer clic_jouer = nil if n == emplacement then rejouer() end end
    end)
end
local function voir(p, force)
    p = copie(p)
    faire(function()
        Wait(180) -- plusieurs appuis de suite : seul le dernier modèle se charge
        if suivant then return end
        if not mettre(p, force) then message = 'Ce modèle n’est pas dans ta version du jeu : prends le suivant.' return end
        if brouillon and vue == 'creation' and not p.visage and brouillon.modele == p.modele then noter_visage(brouillon) end
    end)
end

local function fermer()
    if not ouvert then return end
    ouvert, brouillon, cabine = false, nil, false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'cacher' })
    TriggerEvent('mirage-ui:reserve', false)
    fermer_camera()
    local ped = PlayerPedId()
    essai('FreezeEntityPosition', ped, false)
    essai('SetEntityInvincible', ped, false)
end
local function ouvrir()
    if ouvert then return end
    ouvert, vue, message, angle, zoom = true, 'choix', '', 0.0, 'corps'
    emplacement = joue or 1
    if not joue then for n = EMPLACEMENTS, 1, -1 do if liste[n] then emplacement = n end end end
    TriggerEvent('mirage-ui:reserve', true)
    ouvrir_camera()
    SetNuiFocus(true, true)
    montrer()
    if liste[emplacement] and not joue then voir(liste[emplacement].profil) end
    CreateThread(function()
        while ouvert do
            local ped = PlayerPedId()
            if ped ~= 0 then
                essai('FreezeEntityPosition', ped, true)
                essai('SetEntityInvincible', ped, true)
                surveiller_camera()
                cadrer()
            end
            Wait(0)
        end
    end)
end

local function jouer(n)
    if not liste[n] then return end
    faire(function()
        if not porte or json.encode(porte) ~= json.encode(liste[n].profil) then mettre(liste[n].profil) end
        joue, tenue = n, nil
        TriggerServerEvent('perso:jouer', n)
        fermer()
    end)
end
local function creer(n, sexe)
    emplacement, vue, message, zoom = n, 'creation', '', 'corps'
    brouillon = liste[n] and copie(liste[n].profil) or NEUF(sexe or 'm')
    voir(brouillon)
    montrer()
end

local ACTES = {}
local seance_puis_jouer
local prise, essayee = false, {}
function ACTES.regarder(m)
    local n = tonumber(m.n)
    if vue ~= 'choix' or not n or n < 1 or n > EMPLACEMENTS then return end
    emplacement, message = n, ''
    if liste[n] and not (porte and json.encode(porte) == json.encode(liste[n].profil)) then voir(liste[n].profil) end
    montrer()
end
function ACTES.jouer()
    if vue ~= 'choix' then return end
    if occupe then clic_jouer = emplacement return end -- il charge encore : on entrera dès qu’il est prêt
    if liste[emplacement] and not liste[emplacement].carte then
        -- Un personnage d'avant les cartes : il lui manque seulement son identité.
        creer(emplacement)
        SendNUIMessage({ type = 'page', page = 4 })
        return dire('Il manque son identité : prénom, nom et date de naissance.')
    end
    -- Pas encore de photo sur sa carte : on la prend maintenant, une fois par connexion.
    if not liste[emplacement].photo and not essayee[emplacement] then
        local n = emplacement
        return seance_puis_jouer(n)
    end
    jouer(emplacement)
end
rejouer = ACTES.jouer
function ACTES.creer() if vue == 'choix' then creer(emplacement) end end
function ACTES.effacer() if vue == 'choix' and liste[emplacement] and emplacement ~= joue then TriggerServerEvent('perso:effacer', emplacement) end end
function ACTES.fermer() if vue == 'choix' and joue and not occupe then jouer(joue) end end
function ACTES.retour()
    if vue ~= 'creation' then return ACTES.fermer() end
    if cabine then vue, brouillon, porte = 'choix', nil, nil return jouer(joue) end
    vue, brouillon, message = 'choix', nil, ''
    if liste[emplacement] then voir(liste[emplacement].profil) else montrer() end
end
function ACTES.tenue(m) if cabine and not occupe then TriggerServerEvent('perso:tenue', tonumber(m.n)) end end
function ACTES.tourner(m) angle = angle + (tonumber(m.pas) or 0) * math.pi / 6 end
function ACTES.zoom(m) if CADRE[m.vers] then zoom = m.vers montrer() end end
function ACTES.sexe(m)
    if not brouillon or not HEROS[m.sexe] or m.sexe == brouillon.sexe then return end
    brouillon = NEUF(m.sexe)
    message = ''
    voir(brouillon) montrer()
end
local function prendre_modele(nom)
    brouillon.tenue = nil
    brouillon.modele, brouillon.visage, brouillon.habits, brouillon.sans, message = nom, nil, {}, {}, ''
    voir(brouillon) montrer()
end
function ACTES.famille(m)
    if not brouillon then return end
    local t, f = familles(brouillon.sexe), ou_modele(brouillon)
    for i, x in ipairs(t) do
        if x == f then
            local g = t[(i - 1 + (tonumber(m.pas) or 1)) % #t + 1]
            return prendre_modele(g == 'heros' and 'heros' or MODELES[brouillon.sexe][g][1])
        end
    end
end
function ACTES.modele(m)
    if not brouillon then return end
    local f, i, sur = ou_modele(brouillon)
    if f == 'heros' then return ACTES.famille(m) end
    prendre_modele(MODELES[brouillon.sexe][f][(i - 1 + (tonumber(m.pas) or 1)) % sur + 1])
end
function ACTES.hasard()
    if not brouillon then return end
    local t = MODELES[brouillon.sexe]
    local f = ({ 'habitants', 'habitants', 'soiree', 'sport', 'plage', 'travail' })[math.random(6)]
    prendre_modele(t[f][math.random(#t[f])])
end
-- Le même modèle a plusieurs têtes : le jeu en tire une autre quand il refait le corps.
function ACTES.tete()
    if not brouillon or brouillon.modele == 'heros' then return end
    brouillon.tenue, brouillon.visage, brouillon.habits, brouillon.sans, message = nil, nil, {}, {}, ''
    voir(brouillon, true) montrer()
end
function ACTES.corps(m)
    if not brouillon then return end
    local v = math.floor(tonumber(m.valeur) or 0)
    if m.cle == 'taille' then brouillon.taille = math.max(95, math.min(115, v))
    elseif m.cle == 'gras' or m.cle == 'muscle' then brouillon[m.cle] = math.max(-50, math.min(50, v))
    else
        local connu = false
        for _, x in ipairs(DETAILS) do if x == m.cle then connu = true end end
        if not connu then return end
        brouillon.detail[m.cle] = v ~= 0 and math.max(-50, math.min(50, v)) or nil
    end
    silhouette(PlayerPedId(), brouillon)
    montrer()
end
-- Tous les habits du catalogue ne vont pas à tous les corps : on avance jusqu'au premier qui tient.
function ACTES.habit(m)
    local p, r, pas = brouillon, m.rayon, (tonumber(m.pas) or 1) < 0 and -1 or 1
    if not p or not RAYON[r] or occupe then return end
    local l = RAYON[r][p.sexe]
    if #l == 0 then return end
    local i = 0
    for j, id in ipairs(l) do if id == p.habits[r] then i = j end end
    if i == 0 and pas < 0 then i = 1 end
    faire(function()
        for _ = 1, math.min(#l, 6) do
            i = (i - 1 + pas) % #l + 1
            if p ~= brouillon then return end
            if habiller(l[i]) then
                -- Ce qui occupait la même place vient d'être remplacé.
                for autre, id in pairs(p.habits) do if autre ~= r and PLACE(id) == PLACE(l[i]) then p.habits[autre] = nil end end
                p.habits[r], p.sans[r], message = l[i], nil, ''
                return
            end
        end
        message = 'Rien trouvé ici pour ce corps. Appuie encore pour chercher plus loin.'
    end)
end
function ACTES.oter(m)
    local p, r = brouillon, m.rayon
    if not p or occupe or not OTER[r] then return end
    faire(function()
        deshabiller(r)
        p.habits[r], p.sans[r] = nil, true
    end)
end
function ACTES.garder(m)
    if not brouillon or occupe then return end
    local a_carte = liste[emplacement] and liste[emplacement].carte
    if not a_carte then
        if not NOM(m.prenom, 16) then return dire('Un prénom de 2 à 16 lettres, sans chiffres.') end
        if not NOM(m.nom, 20) then return dire('Un nom de 2 à 20 lettres, sans chiffres.') end
    end
    if not brouillon.visage then noter_visage(brouillon) end
    noter_tenue(brouillon)
    TriggerServerEvent('perso:garder', emplacement, not a_carte and { prenom = m.prenom, nom = m.nom, ne = m.ne, nation = m.nation, parents = m.parents } or nil, brouillon)
end
-- La photo de la carte : le visage de face, sans les pages. La page la découpe en portrait, puis la carte est remise.
local carte_recue = nil
local function capturer(largeur)
    if not TakeVimpScreenshot then return nil end
    local image, fini = nil, false
    TakeVimpScreenshot({ width = largeur, quality = 0.85 }, function(i) image, fini = i, true end)
    for _ = 1, 40 do if fini then break end Wait(100) end
    return image
end
-- `apres` : ce qu'on fait une fois la carte en main. `muet` : rien à l'écran si la photo est impossible.
local function seance(n, apres, muet)
    faire(function()
        essayee[n] = true
        -- Le moteur ne sait pas toujours prendre l'image (jeu réduit puis rouvert) : on le vérifie avant de poser.
        local possible = capturer(64) ~= nil
        if possible or not muet then
            local vieux_angle = angle
            zoom, angle = 'photo', 0.0
            if possible then
                SendNUIMessage({ type = 'pose', texte = 'Regarde l’objectif' })
                Wait(1500)
                for i = 3, 1, -1 do SendNUIMessage({ type = 'pose', texte = tostring(i) }) Wait(650) end
                local image = capturer(960)
                if image and ouvert then SendNUIMessage({ type = 'photo', n = n, image = image }) Wait(900) end
            end
            carte_recue = nil
            TriggerServerEvent('perso:carte', n)
            for _ = 1, 40 do if carte_recue then break end Wait(100) end
            if carte_recue and ouvert then
                prise = false
                SendNUIMessage({ type = 'remise', carte = carte_recue })
                for _ = 1, 600 do if prise or not ouvert then break end Wait(100) end
            end
            SendNUIMessage({ type = 'fin_seance' })
            zoom, angle = 'corps', vieux_angle
        end
        if apres then apres() end
    end)
end
function ACTES.prise() prise = true end
RegisterNetEvent('perso:carte', function(c) if type(c) == 'table' then carte_recue = c end end)
RegisterNetEvent('perso:photo_ok', function(n) if liste[n] then liste[n].photo = true end end)
RegisterNUICallback('photo', function(m, cb)
    cb({})
    if type(m) == 'table' and type(m.image) == 'string' and #m.image <= 40000 then TriggerServerEvent('perso:photo', m.n, m.image) end
end)

RegisterNUICallback('acte', function(m, cb)
    cb({})
    if ouvert and type(m) == 'table' and ACTES[m.acte] then ACTES[m.acte](m) end
end)
AddEventHandler('mirage-ui:manette', function(b) if ouvert then SendNUIMessage({ type = 'manette', bouton = b }) end end)

-- ---------------------------------------------------------------- ce que dit le serveur
-- L'écran de chargement avec le M, le même pour tout Mirage : TriggerEvent('mirage:voile', true, 'texte') puis false.
-- Il ne se lève qu'une fois le décor arrivé. Le jeu ne sait pas dire quand ses textures sont là (ses compteurs disent
-- « tout est chargé » pendant que le sol est encore flou) : on compte le temps mesuré en jeu, allongé de ce que le PC
-- a perdu en images figées, puis on attend que plus rien de nouveau n'arrive autour. 'mirage:voile_leve' : c'est fini.
local LOIN, PRES, AU_PLUS = 8000, 3000, 25000
local voile_n, voile_de = 0, nil
local function objets()
    local l = essai('GetGamePool', 'CObject')
    return type(l) == 'table' and #l or 0
end
local function decor_pret(n, moins)
    local debut, perdu, vu, calme = GetGameTimer(), 0, objets(), GetGameTimer()
    while n == voile_n do
        local t = GetGameTimer()
        Wait(0)
        local image, passe = GetGameTimer() - t, GetGameTimer() - debut
        if image > 120 then perdu = perdu + image end
        if passe > AU_PLUS then return end
        if GetGameTimer() - calme > 1500 then
            local o = objets()
            local bouge = math.abs(o - vu) > math.max(4, vu * 0.05)
            vu, calme = o, GetGameTimer()
            if passe >= moins + perdu and not bouge and not occupe then return end
        end
    end
end
local function lever(n)
    if n ~= voile_n then return end
    voile_de = nil
    SendNUIMessage({ type = 'voile', oui = false })
    TriggerEvent('mirage:voile_leve')
end
AddEventHandler('mirage:voile', function(oui, texte)
    voile_n = voile_n + 1
    local n = voile_n
    if oui then
        voile_de = voile_de or essai('GetEntityCoords', PlayerPedId()) or false
        SendNUIMessage({ type = 'voile', oui = true, texte = texte })
        SetTimeout(45000, function() lever(n) end) -- jamais bloqué dessus
        return
    end
    CreateThread(function()
        local p = essai('GetEntityCoords', PlayerPedId())
        local loin = not (voile_de and p) or math.sqrt((p.x - voile_de.x) ^ 2 + (p.y - voile_de.y) ^ 2) > 250
        essai('FreezeEntityPosition', PlayerPedId(), true)
        decor_pret(n, loin and LOIN or PRES)
        if n == voile_n and not ouvert then essai('FreezeEntityPosition', PlayerPedId(), false) end
        lever(n)
    end)
end)
-- Aller quelque part : figé en l'air le temps que le sol se charge, puis posé dessus.
local function aller_a(l)
    local ped = PlayerPedId()
    local p = essai('GetEntityCoords', ped)
    if p and math.sqrt((p.x - l.x) ^ 2 + (p.y - l.y) ^ 2) < 25 then return end
    TriggerEvent('mirage:voile', true, 'Chargement de la ville')
    Wait(450)
    essai('FreezeEntityPosition', ped, true)
    essai('SetEntityCoords', ped, l.x + 0.0, l.y + 0.0, l.z + 1.0, false, false, false, true)
    local pose = false
    for _ = 1, 60 do
        Wait(150)
        local ok, t, h = pcall(GetGroundZFor_3dCoord, l.x + 0.0, l.y + 0.0, l.z + 3.0)
        if ok and vrai(t) and tonumber(h) and math.abs(h - l.z) < 6 then
            essai('SetEntityCoords', ped, l.x + 0.0, l.y + 0.0, h + 0.1, false, false, false, true)
            pose = true
            break
        end
    end
    if l.h then essai('SetEntityHeading', ped, l.h + 0.0) end
    Wait(pose and 700 or 200)
    if not ouvert then essai('FreezeEntityPosition', ped, false) end
    TriggerEvent('mirage:voile', false)
end
RegisterNetEvent('perso:lieu', function(l) if type(l) == 'table' then CreateThread(function() aller_a(l) end) end end)

RegisterNetEvent('perso:liste', function(l, n, garder_ouvert, decor)
    liste = {}
    for i = 1, EMPLACEMENTS do liste[i] = type(l) == 'table' and l[i] or false end
    if n and not joue then joue = n end
    -- Le voile posé à la fin de l'écran de chargement se lève ici, quel que soit le chemin.
    local function decouvrir() if voile_de ~= nil then TriggerEvent('mirage:voile', false) end end
    if garder_ouvert then return montrer() end
    -- Le serveur sait déjà avec qui l'on joue (le script a redémarré) : on remet le corps, sans écran.
    if n and liste[n] then if not tenue then faire(function() mettre(liste[n].profil) end) end return decouvrir() end
    -- Chaque joueur choisit son personnage dans un endroit à lui.
    if type(decor) == 'table' then CreateThread(function() aller_a(decor) ouvrir() decouvrir() end) else ouvrir() decouvrir() end
end)
RegisterNetEvent('perso:garde', function(ok, x, n)
    if not ouvert then return end
    if not ok then return dire(x) end
    for i = 1, EMPLACEMENTS do liste[i] = x[i] or false end
    if cabine then
        -- Payé : la tenue reste sur soi, et on ressort du magasin. Une ancienne tenue, elle, est à remettre.
        porte = brouillon and brouillon.tenue == liste[n].profil.tenue and copie(liste[n].profil) or nil
        brouillon, vue = nil, 'choix'
        return jouer(n)
    end
    porte = copie(liste[n].profil)
    brouillon, vue, message, emplacement, zoom = nil, 'choix', '', n, 'corps'
    montrer()
    seance(n)
end)

function seance_puis_jouer(n)
    if not liste[n] or essayee[n] then return end
    seance(n, function() jouer(n) end, true)
end

local function lu(cle)
    local ok, v = pcall(function() return LocalPlayer.state[cle] end)
    return ok and v or nil
end
RegisterNetEvent('perso:cabine', function(n)
    if ouvert or not joue or not liste[joue] or vrai(essai('IsPedInAnyVehicle', PlayerPedId(), false, false, false)) then return end
    ouvrir()
    cabine = tonumber(n) or 0
    porte = porte or copie(liste[joue].profil)
    emplacement, vue, brouillon = joue, 'creation', copie(liste[joue].profil)
    montrer()
    SendNUIMessage({ type = 'page', page = 3 })
end)
RegisterCommand('perso', function()
    local function non(t) TriggerEvent('chat:addMessage', { args = { 'Mirage', t } }) end
    if lu('service') then return non('Finis d’abord ton service pour changer de personnage.') end
    if lu('menotte') or lu('prison') then return non('Pas menotté, ni en prison.') end
    if vrai(essai('IsPedInAnyVehicle', PlayerPedId(), false, false, false)) then return non('Descends d’abord du véhicule.') end
    if vrai(essai('IsEntityDead', PlayerPedId())) then return end
    SetTimeout(300, ouvrir)
end, false)

-- ---------------------------------------------------------------- la tenue de travail
AddEventHandler('mirage-perso:tenue', function(modele)
    tenue = modele
    faire(function()
        if modele then
            changer_corps(cle_modele(modele))
            if joue and liste[joue] then silhouette(PlayerPedId(), liste[joue].profil) end
            porte = nil
        elseif joue and liste[joue] then
            mettre(liste[joue].profil)
        end
        TriggerEvent('mirage-perso:pret', tenue ~= nil)
    end)
end)

-- Après une mort, le jeu peut rendre le corps du héros : on remet le bon.
CreateThread(function()
    local faux = 0
    while true do
        Wait(1500)
        if joue and not ouvert and not occupe and liste[joue] and not vrai(essai('IsEntityDead', PlayerPedId())) and not vrai(essai('IsScreenFadedOut')) then
            local veut = tenue and cle_modele(tenue) or cle_de(liste[joue].profil)
            if PlayerPedId() ~= 0 and GetEntityModel(PlayerPedId()) ~= veut then faux = faux + 1 else faux = 0 end
            if faux >= 3 and not vrai(essai('IsPedInAnyVehicle', PlayerPedId(), false, false, false)) then
                faux = -10
                faire(function() if tenue then changer_corps(veut) else mettre(liste[joue].profil) end end)
            end
        end
    end
end)

-- La silhouette des autres : VI:MP partage leurs habits, pas leur corps.
CreateThread(function()
    local fait = {}
    while true do
        Wait(1500)
        local vus = {}
        for _, i in ipairs(GetActivePlayers()) do
            if i ~= PlayerId() then
                local id, ped = GetPlayerServerId(i), GetPlayerPed(i)
                local ok, c = pcall(function() return Player(id).state.corps end)
                if ok and type(c) == 'table' and ped ~= 0 then
                    local marque = ped .. json.encode(c)
                    if fait[id] ~= marque then pcall(silhouette, ped, c) end
                    vus[id] = marque
                end
            end
        end
        fait = vus
    end
end)

CreateThread(function()
    repeat Wait(250) until PlayerPedId() ~= 0 and vrai(IsScreenFadedIn()) and not vrai(GetIsLoadingScreenActive())
    Wait(4500) -- VI:MP place le joueur trois secondes après le chargement
    while not next(liste) do TriggerServerEvent('perso:demande') Wait(5000) end
end)
AddEventHandler('onResourceStop', function(nom)
    if nom == GetCurrentResourceName() and ouvert then fermer() end
end)

-- La langue du joueur est celle de son launcher ; html : ../mirage-langue/html/langue.js.
local langue -- choisie dans les Réglages (mirage-ui) ; sinon celle du launcher, sinon celle de Windows (langue.js)
RegisterNUICallback('langue', function(_, cb) cb({ langue = langue or GetPlayerLanguage and GetPlayerLanguage() or '' }) end)
AddEventHandler('mirage:langue', function(l) langue = l ~= '' and l or nil; SendNUIMessage({ mirage_langue = langue or GetPlayerLanguage and GetPlayerLanguage() or '' }) end)
TriggerEvent('mirage:langue?')
