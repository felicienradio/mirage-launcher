-- Chevaux de Kalaga. VI:MP ne partage pas un animal créé par un script : le serveur tient l'état de chaque cheval sorti
-- (où il est, qui le monte) et chaque jeu proche fabrique le sien à partir de là (client.lua).
local P = exports['mirage-online']
local COMPTE = 'e:chevaux'
local fiches = {}  -- clé du personnage -> ses chevaux { t = type, n = nom, s = souffle, q = heure du dernier souffle noté }
local dehors = {}  -- joueur -> { cle, a, ordre, la, de, pos, vus, ... } : un seul cheval sorti par joueur
local essais = {}  -- joueur -> { jeton, suite, fin } : le jeu du joueur essaie le modèle
local delais = {}  -- joueur -> { action -> heure }
local choix = {}   -- clé -> le dernier cheval sorti, pour la touche
local TYPE = {}
for _, t in ipairs(TYPES) do TYPE[t.cle] = t end

local function trop_tot(id, quoi, ms)
    local d, t = delais[id] or {}, GetGameTimer()
    delais[id] = d
    if d[quoi] and t < d[quoi] then return true end
    d[quoi] = t + ms
    return false
end
local function lire(cle)
    local ok, v = pcall(function() return json.decode(GetResourceKvpString(cle) or '') end)
    return ok and type(v) == 'table' and v or {}
end
local function liste(cle)
    if fiches[cle] then return fiches[cle] end
    local r = {}
    for _, a in ipairs(lire('chevaux:' .. cle)) do
        if type(a) == 'table' and TYPE[a.t] and type(a.n) == 'string' and #r < CHEVAUX.gardes then
            r[#r + 1] = { t = a.t, n = a.n, s = math.max(0, math.min(100, tonumber(a.s) or 100)), q = tonumber(a.q) or os.time() }
        end
    end
    fiches[cle] = r
    return r
end
local function garder(cle)
    local l = fiches[cle]
    if l then SetResourceKvp('chevaux:' .. cle, #l > 0 and json.encode(l) or '') end
end

-- ---------------------------------------------------------------- le modèle et la pose, réglés par un admin
local function modele_propre(s) return type(s) == 'string' and #s <= 64 and (s:match('^0x%x+$') or s:match('^%a[%w_]+$')) and s or nil end
local function clip_propre(s) return type(s) == 'string' and #s <= 160 and s:match('^[%w_@%-%.]+$') and s or nil end
local reglages = {}
do
    local r = lire('reglages')
    reglages.modele = modele_propre(r.modele) or modele_propre(A_TROUVER.modele)
    reglages.dico, reglages.clip = clip_propre(r.dico) or clip_propre(A_TROUVER.dico), clip_propre(r.clip) or clip_propre(A_TROUVER.clip)
end

-- Le jeu du joueur fabrique le cheval puis l'enlève, et dit si c'est réussi. Rien n'est payé avant.
local function essayer(id, modele, suite)
    if essais[id] then return false end
    local jeton = math.random(1, 2 ^ 30)
    essais[id] = { jeton = jeton, suite = suite, fin = GetGameTimer() + 12000 }
    TriggerClientEvent('chevaux:essai', id, jeton, modele)
    return true
end
RegisterNetEvent('chevaux:essai:fini', function(jeton, ok)
    local id = tonumber(source)
    local e = essais[id]
    if not e or e.jeton ~= jeton then return end
    essais[id] = nil
    e.suite(ok == true)
end)

-- ---------------------------------------------------------------- où ?
local function en_kalaga(id, p)
    if GetResourceState('mirage-monde') == 'started' then
        local ok, la = pcall(function()
            local X = exports['mirage-monde']
            return X:pays_de(id) or X:pays_a(p.x, p.y)
        end)
        if ok then return la == CHEVAUX.pays end
    end
    local n = CHEVAUX.nord
    return p.x > n.x1 and p.x < n.x2 and p.y > n.y
end
local function vehicule(id)
    local ped = GetPlayerPed(id)
    local v = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
    return v ~= 0
end
local function ranch(p)
    local mieux, d
    for _, r in ipairs(RANCHS) do
        local e = PLAT(p, r)
        if not d or e < d then mieux, d = r, e end
    end
    return mieux, d
end
-- Là où est le cheval, pour le serveur. Il suit son maître de près, ou attend à une place connue.
local function place(id, d)
    if d.ordre == 'monte' then return d.pos end
    if d.ordre == 'suivre' then return P:ou(id) end
    return d.la
end
local function a_portee(id, d)
    local p, c = P:ou(id), place(id, d)
    return p and c and d.ordre ~= 'vient' and PLAT(p, c) <= PORTEE_MONTER and math.abs(p.z - c.z) <= 5
end

-- ---------------------------------------------------------------- dire aux jeux proches, et à eux seuls
local function vue(id, d, pour)
    local v = { m = reglages.modele, ordre = d.ordre, la = d.la, de = d.de, pos = d.ordre == 'monte' and d.pos or nil }
    if pour == id then
        v.moi, v.galop, v.epuise = true, TYPE[d.a.t].galop, d.epuise or false
        v.dico, v.clip = reglages.dico, reglages.clip
    end
    return v
end
local function monde_de(id) return GetPlayerRoutingBucket and GetPlayerRoutingBucket(id) or 0 end
local function diffuser(id, tous)
    local d = dehors[id]
    local c, monde = place(id, d), monde_de(id)
    for _, j in ipairs(GetPlayers()) do
        j = tonumber(j)
        local p = P:ou(j)
        local voit = j == id or p and c and monde_de(j) == monde and PLAT(p, c) <= (d.vus[j] and VU.sort or VU.entre)
        if voit and (tous or not d.vus[j]) then
            d.vus[j] = true
            TriggerClientEvent('chevaux:etat', j, id, vue(id, d, j))
        elseif not voit and d.vus[j] then
            d.vus[j] = nil
            TriggerClientEvent('chevaux:etat', j, id, false)
        end
    end
end
local function ranger(id)
    local d = dehors[id]
    if not d then return end
    dehors[id] = nil
    d.a.q = os.time()
    garder(d.cle)
    for j in pairs(d.vus) do TriggerClientEvent('chevaux:etat', j, id, false) end
end
local function ordonner(id, ordre, plus)
    local d = dehors[id]
    d.ordre, d.la, d.de, d.arrive, d.pos, d.vu, d.fautes, d.faux = ordre, nil, nil, nil, nil, nil, 0, 0
    for k, v in pairs(plus or {}) do d[k] = v end
    diffuser(id, true)
end
local function descendre(id)
    local d = dehors[id]
    if d and d.ordre == 'monte' then ordonner(id, 'attendre', { la = d.pos }) end
end

-- ---------------------------------------------------------------- ce qu'on peut faire (rend un message si c'est refusé)
local function appeler(id, cle, a)
    local p, d = P:ou(id), dehors[id]
    if not reglages.modele then return 'Les chevaux ne sont pas encore prêts.' end
    if not p or P:empeche(id) or vehicule(id) then return 'Pas maintenant.' end
    if d and d.a == a and d.ordre == 'monte' then return 'Tu es déjà dessus.' end
    if not en_kalaga(id, p) then return 'Les chevaux restent en Kalaga.' end
    if trop_tot(id, 'appeler', 4000) then return 'Attends un peu.' end
    local depuis
    if d and d.a == a then
        local c = place(id, d)
        if c and PLAT(c, p) < 60 then depuis = c end
    elseif d then ranger(id) end
    if not dehors[id] then
        a.s = math.min(100, a.s + math.max(0, os.time() - a.q) * 2)
        dehors[id] = { cle = cle, a = a, vus = {} }
        for i, x in ipairs(liste(cle)) do if x == a then choix[cle] = i end end
    end
    if not depuis then
        local h = math.random() * 2 * math.pi
        depuis = { x = p.x + math.cos(h) * 30, y = p.y + math.sin(h) * 30, z = p.z }
    end
    ordonner(id, 'vient', { la = p, de = depuis, arrive = GetGameTimer() + math.ceil(PLAT(depuis, p) / TROT * 1000) })
end
local function monter(id, a)
    local d, p = dehors[id], P:ou(id)
    if not d or a and d.a ~= a then return 'Appelle-le d’abord.' end
    if d.ordre == 'monte' then return 'Tu es déjà dessus.' end
    if not p or P:empeche(id) or vehicule(id) then return 'Pas maintenant.' end
    if d.ordre == 'vient' then return 'Il arrive.' end
    if not a_portee(id, d) then return 'Il est trop loin.' end
    if not en_kalaga(id, p) then return 'Les chevaux restent en Kalaga.' end
    if trop_tot(id, 'monter', 1000) then return 'Attends un peu.' end
    local t, c = GetGameTimer(), place(id, d)
    ordonner(id, 'monte', { pos = { x = c.x, y = c.y, z = c.z, h = 0, a = 0, t = t }, vu = { x = p.x, y = p.y, z = p.z, t = t } })
end
local function attendre(id, a)
    local d, p = dehors[id], P:ou(id)
    if not d or a and d.a ~= a or not p then return 'Appelle-le d’abord.' end
    if d.ordre == 'monte' then descendre(id)
    elseif d.ordre ~= 'attendre' then ordonner(id, 'attendre', { la = d.ordre == 'vient' and d.la or p }) end
end
local function suivre(id, a)
    local d, p = dehors[id], P:ou(id)
    if not d or a and d.a ~= a then return 'Appelle-le d’abord.' end
    if d.ordre == 'monte' or vehicule(id) or P:empeche(id) then return 'Descends d’abord.' end
    if d.ordre == 'vient' then return 'Il arrive.' end
    if d.ordre == 'attendre' and (not p or PLAT(p, d.la) > 20) then return 'Il est trop loin.' end
    if d.ordre ~= 'suivre' then ordonner(id, 'suivre') end
end

-- La touche : descendre, ou monter s'il est là, ou l'appeler. « maitre » : à qui est le cheval que le joueur a devant lui.
RegisterNetEvent('chevaux:touche', function(maitre)
    local id = tonumber(source)
    local cle = P:cle(id)
    if not cle or trop_tot(id, 'touche', 400) then return end
    local d, m = dehors[id], nil
    if d and d.cle ~= cle then ranger(id) d = nil end
    if d and d.ordre == 'monte' then return descendre(id) end
    if maitre ~= nil and tonumber(maitre) ~= id then m = 'Ce cheval n’est pas à toi.'
    elseif d and a_portee(id, d) then m = monter(id)
    else
        local l = liste(cle)
        local a = d and d.a or l[choix[cle] or 1] or l[1]
        if not a then m = 'Tu n’as pas de cheval. Les ranchs de Kalaga en vendent.' else m = appeler(id, cle, a) end
    end
    if m then P:dire(id, m) end
end)
-- Le jeu du cavalier ne peut plus rester en selle : chute, cheval impossible à fabriquer…
RegisterNetEvent('chevaux:descendre', function() descendre(tonumber(source)) end)

-- ---------------------------------------------------------------- la course : vérifiée, puis montrée aux joueurs proches
local function limite(d, t)
    return (d.epuise and t > d.epuise and TROT or TYPE[d.a.t].galop) * TOLERANCE
end
local function chute(id)
    descendre(id)
    P:dire(id, 'Ton cheval s’est arrêté.')
end
RegisterNetEvent('chevaux:ici', function(x, y, z, h, allure)
    local id, t = tonumber(source), GetGameTimer()
    local d, p = dehors[id], P:ou(id)
    if not d or d.ordre ~= 'monte' or not p or P:cle(id) ~= d.cle or t - d.pos.t < 180 then return end
    if not (NOMBRE(x, 20000) and NOMBRE(y, 20000) and NOMBRE(z, 5000) and NOMBRE(h, 7) and (allure == 0 or allure == 1 or allure == 2 or allure == 3)) then return end
    local n, dt = { x = x, y = y, z = z, h = h, a = allure, t = t }, (t - d.pos.t) / 1000
    -- Près de là où le serveur voit le cavalier, et pas plus vite qu'un cheval.
    if PLAT(n, p) > 15 or math.abs(z - p.z) > 10 or PLAT(n, d.pos) > limite(d, t) * dt + 5 then
        d.faux = d.faux + 1
        if d.faux >= 5 then chute(id) end
        return
    end
    d.faux, d.pos = 0, n
    for j in pairs(d.vus) do if j ~= id then TriggerClientEvent('chevaux:pas', j, id, x, y, z, h, allure) end end
end)

local function surveiller(id, d, t)
    local p, v = P:ou(id), d.vu
    if not p then return end
    local dt = (t - v.t) / 1000
    if dt < 0.5 then return end
    local fait, permis = PLAT(p, v), limite(d, t) * dt
    d.vu = { x = p.x, y = p.y, z = p.z, t = t }
    if fait > permis + 15 or p.z - v.z > 25 then return chute(id) end -- un saut : il reste où il était
    d.fautes = fait > permis + 4 and d.fautes + 1 or 0
    if d.fautes >= 3 then return chute(id) end
    local a, avant = d.a, d.epuise ~= nil
    if fait / dt > TROT * 1.25 then a.s = math.max(0, a.s - 100 / TYPE[a.t].tient * dt) else a.s = math.min(100, a.s + 2 * dt) end
    if a.s <= 0 and not d.epuise then d.epuise = t + 4000 elseif a.s >= 25 then d.epuise = nil end
    if (d.epuise ~= nil) ~= avant then
        TriggerClientEvent('chevaux:souffle', id, d.epuise ~= nil)
        if d.epuise then P:dire(id, 'Ton cheval est essoufflé.') end
    end
end
local function tour(n)
    local t = GetGameTimer()
    for id, e in pairs(essais) do
        if t > e.fin then essais[id] = nil if DoesPlayerExist(id) then e.suite(false) end end
    end
    for id, d in pairs(dehors) do
        local p = DoesPlayerExist(id) and P:cle(id) == d.cle and P:ou(id)
        if not DoesPlayerExist(id) or P:cle(id) ~= d.cle then ranger(id)
        elseif p then
            d.hors = en_kalaga(id, p) and 0 or (d.hors or 0) + 1
            if d.hors >= 3 or d.la and PLAT(p, d.la) > 400 then
                ranger(id)
                P:prevenir(id, 'chevaux', d.a.n, d.hors >= 3 and 'Il reste en Kalaga : il est rentré.' or 'Tu es trop loin : il est rentré.')
            else
                if d.ordre == 'monte' then
                    if P:empeche(id) or vehicule(id) then descendre(id) else surveiller(id, d, t) end
                else
                    d.a.s = math.min(100, d.a.s + 2)
                    if d.epuise and d.a.s >= 25 then d.epuise = nil end
                    if d.ordre == 'vient' and t >= d.arrive then ordonner(id, 'attendre', { la = d.la })
                    elseif d.ordre == 'suivre' and (vehicule(id) or P:empeche(id)) then ordonner(id, 'attendre', { la = p }) end
                end
                diffuser(id)
                if n % 120 == 0 then d.a.q = os.time() garder(d.cle) end
            end
        end
    end
end
CreateThread(function()
    local n = 0
    while true do
        Wait(1000)
        n = n + 1
        local ok, e = pcall(tour, n)
        if not ok then print('chevaux : ' .. tostring(e)) end
    end
end)

-- ---------------------------------------------------------------- l'appli
-- Lettres (accents compris), chiffres, espace, tiret, apostrophe ; 1 à 16 signes.
local function nom_propre(s)
    if type(s) ~= 'string' then return end
    s = s:gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', ' ')
    local n = utf8.len(s)
    if not n or n < 1 or n > 16 or not s:gsub('’', ''):match('^[%w%s\'%-\128-\255]+$') then return end
    return s
end
local function reprise(a) return math.floor(TYPE[a.t].prix * CHEVAUX.revente) end
local function au_ranch(id)
    local p = P:ou(id)
    if not p or P:empeche(id) then return false end
    local _, d = ranch(p)
    return d <= RAYON_RANCH
end
local ORDRES = { vient = 'Il arrive', attendre = 'Il t’attend', suivre = 'Il te suit', monte = 'Tu es dessus' }
local function page(id, quoi, note)
    local cle = P:cle(id)
    if not cle then return end
    local l, b, d = liste(cle), {}, dehors[id]
    local function plus(x) b[#b + 1] = x end
    if note then plus{ t = 'texte', texte = note } end
    quoi = tostring(quoi or '')
    local i, n = tonumber(quoi:match('^type:(%d+)$') or 0), tonumber(quoi:match('^mien:(%d+)$') or 0)
    local titre, retour, champs = 'Chevaux', nil, { 'nom' }
    if quoi == 'ranch' then
        titre, retour = 'Acheter', 'ouvrir'
        if not reglages.modele then plus{ t = 'vide', texte = 'Les ranchs n’ont pas encore de chevaux.' }
        else for k, t in ipairs(TYPES) do plus{ t = 'ligne', titre = t.nom, sous = t.texte, fin = P:dollars(t.prix), action = 'page', valeur = 'type:' .. k } end end
        for k, r in ipairs(RANCHS) do plus{ t = 'ligne', titre = r.nom, sous = 'Montrer le trajet', action = 'gps', valeur = k } end
    elseif TYPES[i] then
        local t = TYPES[i]
        titre, retour = t.nom, 'ranch'
        plus{ t = 'texte', texte = ('%s Galop : %d km/h.'):format(t.texte, math.floor(t.galop * 3.6)) }
        plus{ t = 'champ', cle = 'nom', texte = 'Son nom', max = 16 }
        plus{ t = 'bouton', texte = 'Acheter : ' .. P:dollars(t.prix), action = 'acheter', valeur = i, genre = 'vert' }
    elseif l[n] then
        local a = l[n]
        local sorti = d and d.a == a
        titre, retour = a.n, 'ouvrir'
        plus{ t = 'texte', texte = TYPE[a.t].nom .. ' · ' .. (sorti and ORDRES[d.ordre] or 'À l’écurie') }
        local s = sorti and a.s or math.min(100, a.s + math.max(0, os.time() - a.q) * 2)
        plus{ t = 'jauge', titre = 'Souffle', valeur = math.floor(s + 0.5) }
        if sorti and d.ordre == 'monte' then plus{ t = 'bouton', texte = 'Descendre', action = 'descendre', valeur = n, genre = 'vert' }
        else
            if sorti then plus{ t = 'bouton', texte = 'Monter', action = 'monter', valeur = n, genre = 'vert' } end
            plus{ t = 'bouton', texte = 'Appeler', action = 'appeler', valeur = n, genre = not sorti and 'vert' or nil }
            if sorti then
                plus{ t = 'bouton', texte = 'Suis-moi', action = 'suivre', valeur = n }
                plus{ t = 'bouton', texte = 'Attends', action = 'attendre', valeur = n }
                plus{ t = 'bouton', texte = 'Rentre à l’écurie', action = 'rentrer', valeur = n }
            end
        end
        plus{ t = 'champ', cle = 'nom', texte = 'Nouveau nom', max = 16 }
        plus{ t = 'bouton', texte = 'Changer son nom', action = 'nommer', valeur = n }
        plus{ t = 'bouton', texte = 'Vendre au ranch : ' .. P:dollars(reprise(a)), action = 'vendre', valeur = n }
    elseif quoi == 'admin' and P:admin(id) then
        titre, retour, champs = 'Réglages', 'ouvrir', {}
        plus{ t = 'texte', texte = 'Modèle : ' .. (reglages.modele or 'aucun') }
        plus{ t = 'bouton', texte = 'Prendre l’animal le plus proche', action = 'relever' }
        plus{ t = 'champ', cle = 'modele', texte = 'Nom du modèle', max = 64 }
        plus{ t = 'bouton', texte = 'Essayer et garder', action = 'modele', genre = 'vert' }
        plus{ t = 'texte', texte = 'Pose : ' .. (reglages.clip or 'assis par terre') }
        plus{ t = 'champ', cle = 'dico', texte = 'Dictionnaire', max = 160 }
        plus{ t = 'champ', cle = 'clip', texte = 'Clip', max = 160 }
        plus{ t = 'bouton', texte = 'Garder la pose', action = 'pose' }
    else
        for k, a in ipairs(l) do plus{ t = 'ligne', titre = a.n, sous = TYPE[a.t].nom, fin = d and d.a == a and 'Dehors' or nil, action = 'page', valeur = 'mien:' .. k } end
        if #l == 0 then plus{ t = 'vide', texte = 'Tu n’as pas encore de cheval.' } end
        plus{ t = 'bouton', texte = 'Les ranchs', action = 'page', valeur = 'ranch', genre = 'vert' }
        plus{ t = 'texte', texte = 'Touche J : appeler, monter, descendre. Avancer, tourner, Maj pour galoper.' }
        if P:admin(id) then plus{ t = 'ligne', titre = 'Réglages (admin)', action = 'page', valeur = 'admin' } end
    end
    P:montrer(id, 'chevaux', { titre = titre, retour = retour, vider = champs, blocs = b })
end

local ACTES = {}
function ACTES.ouvrir(id) page(id) end
function ACTES.ranch(id) page(id, 'ranch') end
function ACTES.page(id, _, _, _, valeur) page(id, valeur) end
function ACTES.gps(id, _, _, _, valeur)
    local r = type(valeur) == 'number' and RANCHS[valeur]
    if not r then return end
    TriggerClientEvent('chevaux:gps', id, { x = r.x + 0.0, y = r.y + 0.0, z = 30.0, nom = r.nom })
    page(id, 'ranch', 'Le trajet est sur ta carte.')
end
function ACTES.acheter(id, cle, _, _, valeur, champs)
    local t = type(valeur) == 'number' and TYPES[valeur]
    if not t then return end
    local ici, nom, modele = 'type:' .. math.floor(valeur), nom_propre(champs.nom), reglages.modele
    local function refus()
        if not modele or modele ~= reglages.modele then return 'Les ranchs n’ont pas encore de chevaux.' end
        if #liste(cle) >= CHEVAUX.gardes then return ('Tu as déjà %d chevaux.'):format(CHEVAUX.gardes) end
        if not nom then return 'Donne-lui un nom de 1 à 16 lettres.' end
        if not au_ranch(id) then return 'Il faut être dans un ranch.' end
        if P:argent(id) < t.prix then return 'Tu n’as pas assez d’argent.' end
    end
    local non = refus()
    if non then return page(id, ici, non) end
    if not essayer(id, modele, function(ok)
        if P:cle(id) ~= cle then return end
        if not ok then return page(id, ici, 'Ton jeu ne trouve pas ce cheval. Rien n’a été payé.') end
        local encore = refus()
        if encore then return page(id, ici, encore) end
        if not P:payer(id, COMPTE, t.prix, 'Achat : ' .. t.nom) then return page(id, ici, 'Tu n’as pas assez d’argent.') end
        local l = liste(cle)
        l[#l + 1] = { t = t.cle, n = nom, s = 100, q = os.time() }
        garder(cle)
        page(id, 'mien:' .. #l, ('Voici %s !'):format(nom))
    end) then return page(id, ici, 'Un instant…') end
end
function ACTES.vendre(id, cle, l, a, valeur)
    local prix, ici = reprise(a), 'mien:' .. valeur
    local function refus()
        if not au_ranch(id) then return 'Il faut être dans un ranch.' end
        -- gagner() compléterait une caisse vide avec l'argent de l'État : on regarde avant.
        if (P:caisse(COMPTE) or 0) < prix then return 'Le ranch n’a pas assez d’argent en ce moment.' end
    end
    local non = refus()
    if non then return page(id, ici, non) end
    P:demander(id, { titre = ('Vendre %s ?'):format(a.n), texte = ('Le ranch te donne %s.'):format(P:dollars(prix)), oui = 'Vendre', non = 'Non' }, function(oui)
        if not oui or P:cle(id) ~= cle then return end
        local encore = refus()
        if encore then return page(id, ici, encore) end
        for i, x in ipairs(l) do
            if x == a then
                if not P:gagner(id, COMPTE, prix, 'Vente : ' .. a.n) then return page(id, ici, 'La vente n’a pas pu se faire.') end
                if dehors[id] and dehors[id].a == a then ranger(id) end
                table.remove(l, i)
                choix[cle] = nil
                garder(cle)
                return page(id, nil, 'Vendu.')
            end
        end
    end)
end
function ACTES.nommer(id, cle, _, a, valeur, champs)
    local nom = nom_propre(champs.nom)
    if not nom then return page(id, 'mien:' .. valeur, 'Un nom a 1 à 16 lettres.') end
    a.n = nom
    garder(cle)
    page(id, 'mien:' .. valeur)
end
function ACTES.appeler(id, cle, _, a, valeur) page(id, 'mien:' .. valeur, appeler(id, cle, a)) end
function ACTES.monter(id, _, _, a, valeur) page(id, 'mien:' .. valeur, monter(id, a)) end
function ACTES.suivre(id, _, _, a, valeur) page(id, 'mien:' .. valeur, suivre(id, a)) end
function ACTES.attendre(id, _, _, a, valeur) page(id, 'mien:' .. valeur, attendre(id, a)) end
function ACTES.descendre(id, _, _, a, valeur)
    if dehors[id] and dehors[id].a == a then descendre(id) end
    page(id, 'mien:' .. valeur)
end
function ACTES.rentrer(id, _, _, a, valeur)
    if dehors[id] and dehors[id].a == a then ranger(id) end
    page(id, 'mien:' .. valeur)
end
-- Réglages : chaque action revérifie que c'est un admin.
local function garder_reglages()
    SetResourceKvp('reglages', json.encode(reglages))
    for id in pairs(dehors) do diffuser(id, true) end
end
local function changer_modele(id, modele)
    if not essayer(id, modele, function(ok)
        if not P:admin(id) then return end
        if ok then reglages.modele = modele garder_reglages() end
        page(id, 'admin', ok and 'Le jeu l’a fabriqué : c’est gardé.' or 'Le jeu ne fabrique pas ce modèle. Rien n’a changé.')
    end) then page(id, 'admin', 'Un instant…') end
end
function ACTES.modele(id, _, _, _, _, champs)
    if not P:admin(id) then return end
    local m = modele_propre(champs.modele)
    if not m then return page(id, 'admin', 'Ce nom de modèle n’est pas bien écrit.') end
    changer_modele(id, m)
end
function ACTES.pose(id, _, _, _, _, champs)
    if not P:admin(id) then return end
    reglages.dico, reglages.clip = clip_propre(champs.dico), clip_propre(champs.clip)
    if not reglages.dico or not reglages.clip then reglages.dico, reglages.clip = nil, nil end
    garder_reglages()
    page(id, 'admin', reglages.clip and 'Pose gardée.' or 'Pose de repli.')
end
function ACTES.relever(id) if P:admin(id) then TriggerClientEvent('chevaux:relever', id) end end
RegisterNetEvent('chevaux:releve', function(modele)
    local id = tonumber(source)
    if not P:admin(id) or trop_tot(id, 'releve', 1000) then return end
    modele = modele_propre(modele)
    if not modele then return page(id, 'admin', 'Aucun animal à moins de 30 m.') end
    changer_modele(id, modele)
end)

local SANS_FICHE = { ouvrir = true, ranch = true, page = true, gps = true, acheter = true, modele = true, pose = true, relever = true }
AddEventHandler('mirage:app:action', function(id, app, action, valeur, champs)
    if app ~= 'chevaux' or not ACTES[action] then return end
    local cle = P:cle(id)
    if not cle then return end
    if dehors[id] and dehors[id].cle ~= cle then ranger(id) end
    local l = liste(cle)
    local a = type(valeur) == 'number' and l[valeur] or nil
    if a then valeur = math.floor(valeur) end
    if not SANS_FICHE[action] and not a then return page(id) end
    ACTES[action](id, cle, l, a, valeur, type(champs) == 'table' and champs or {})
end)

-- ---------------------------------------------------------------- arrivées, départs
-- Un jeu vient de charger la ressource : il a tout oublié. On lui redit ce qu'il a près de lui.
RegisterNetEvent('chevaux:pret', function()
    local id = tonumber(source)
    if trop_tot(id, 'pret', 3000) then return end
    for _, d in pairs(dehors) do d.vus[id] = nil end
    for j in pairs(dehors) do diffuser(j) end
end)
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    if not id then return end
    ranger(id)
    for _, d in pairs(dehors) do d.vus[id] = nil end
    essais[id], delais[id] = nil, nil
end)
AddEventHandler('mirage-perso:efface', function(id, n)
    local l = GetPlayerIdentifierByType(tonumber(id), 'license')
    n = tonumber(n)
    if not l or not n then return end
    local cle = n > 1 and l .. '#' .. n or l
    for j, d in pairs(dehors) do if d.cle == cle then ranger(j) end end
    fiches[cle], choix[cle] = nil, nil
    SetResourceKvp('chevaux:' .. cle, '')
end)
local function appli() P:appli{ cle = 'chevaux', nom = 'Chevaux', couleurs = '#e0a36b,#8a4f23', icone = 'M5 21c0-6 2-8 5-9L6 13l-3-3 6-6 2-2 1 3c5 1 8 5 8 10v6h-6c0-3-1-5-3-6 0 2-1 4-1 6z' } end
appli()
AddEventHandler('onResourceStart', function(r) if r == 'mirage-online' then SetTimeout(500, appli) end end)
AddEventHandler('onResourceStop', function(r)
    if r ~= GetCurrentResourceName() then return end
    for _, d in pairs(dehors) do d.a.q = os.time() garder(d.cle) end
end)
