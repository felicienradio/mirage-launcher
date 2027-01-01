-- Le téléphone : un numéro par personnage, des contacts, des messages gardés même si l'autre n'est pas là, de vrais
-- appels en voix, le virement et les appels d'urgence. L'écran est dans mirage-ui ; tout se vérifie ici.
local M, B = MIRAGE, BANQUE
local MESSAGES, FILS, CONTACTS, LONG = 40, 30, 60, 240
local SONNE = 25 -- secondes avant qu'un appel sans réponse s'arrête
local dernier, appels, occupe, urgences = {}, {}, {}, {}
local appel_n = 0

local function trop_vite(id, quoi, delai)
    local k, t = id .. quoi, GetGameTimer()
    if dernier[k] and t - dernier[k] < delai then return true end
    dernier[k] = t
    return false
end
local function lire(k)
    local ok, v = pcall(json.decode, GetResourceKvpString(k) or '')
    return ok and type(v) == 'table' and v or {}
end
local function garder(k, v) SetResourceKvp(k, json.encode(v)) end
local function propre(t, long)
    if type(t) ~= 'string' or #t > long * 4 then return nil end
    t = t:gsub('%c', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    local ok, fin = pcall(utf8.offset, t, long + 1)
    if not ok or t == '' or not utf8.len(t) then return nil end
    return fin and t:sub(1, fin - 1) or t
end
local function un_numero(n) return type(n) == 'string' and n:match('^55[5-7]%-%d%d%d%d$') and n or nil end
local function cle_du(num)
    local c = un_numero(num) and GetResourceKvpString('num:' .. num)
    return c and c ~= '' and c or nil
end
local function numero(cle)
    local n = GetResourceKvpString('tel:' .. cle)
    if un_numero(n) then return n end
    for _ = 1, 200 do
        n = ('%d-%04d'):format(math.random(555, 557), math.random(0, 9999))
        if not cle_du(n) then
            SetResourceKvp('num:' .. n, cle)
            SetResourceKvp('tel:' .. cle, n)
            return n
        end
    end
end
M.numero = numero
-- Le joueur en ville avec ce personnage, s'il y en a un.
local function qui(cle)
    for _, s in ipairs(GetPlayers()) do if M.comptes(s) == cle then return tonumber(s) end end
end
local function contacts(cle) return lire('contacts:' .. cle) end
local function nomme(cle, num)
    for _, c in ipairs(contacts(cle)) do if c.num == num then return c.nom end end
end

-- ---------------------------------------------------------------- ce que montre l'écran
local function fils(cle)
    local t = {}
    for num, f in pairs(lire('sms:' .. cle)) do t[#t + 1] = { num = num, non_lus = f.n or 0, l = f.l } end
    table.sort(t, function(a, b) return (a.l[#a.l] or { q = 0 }).q > (b.l[#b.l] or { q = 0 }).q end)
    return t
end
local function donner(id)
    local cle = M.comptes(id)
    if not cle then return end
    local en = {}
    for _, m in ipairs({ 'police', 'pompier' }) do en[m] = M.equipe and #M.equipe(m) or 0 end
    TriggerClientEvent('tel:donnees', id, { numero = numero(cle), contacts = contacts(cle), fils = fils(cle), appels = lire('appels:' .. cle), secours = en })
end
RegisterNetEvent('tel:demande', function()
    local id = tonumber(source)
    if not trop_vite(id, 'tel', 150) then donner(id) end
end)

-- ---------------------------------------------------------------- messages
local function ranger(cle, num, moi, texte, lieu)
    local t, k = lire('sms:' .. cle), 'sms:' .. cle
    local f = t[num] or { n = 0, l = {} }
    t[num] = f
    f.l[#f.l + 1] = { q = os.time(), moi = moi or nil, t = texte, lieu = lieu }
    while #f.l > MESSAGES do table.remove(f.l, 1) end
    if not moi then f.n = (f.n or 0) + 1 end
    local n, vieux = 0, nil
    for q, x in pairs(t) do
        n = n + 1
        if q ~= num and (not vieux or x.l[#x.l].q < t[vieux].l[#t[vieux].l].q) then vieux = q end
    end
    if n > FILS and vieux then t[vieux] = nil end
    garder(k, t)
end
local function prevenir(cle, num, texte)
    local la = qui(cle)
    if not la then return end
    donner(la)
    TriggerClientEvent('tel:notif', la, { quoi = 'messages', num = num, titre = nomme(cle, num) or num, texte = texte })
end
M.qui, M.propre = qui, propre
-- Un message envoyé par une personne à travers un autre écran (recrutement.lua).
function M.sms(de, vers, texte, p)
    local lieu = p and { x = math.floor(p.x), y = math.floor(p.y), z = math.floor(p.z) } or nil
    local a, b = numero(de), numero(vers)
    ranger(de, b, true, texte)
    ranger(vers, a, false, texte)
    if lieu then ranger(de, b, true, 'Le lieu', lieu) ranger(vers, a, false, 'Le lieu', lieu) end
    local la = qui(de)
    if la then donner(la) end
    prevenir(vers, a, texte)
end
RegisterNetEvent('tel:sms', function(num, texte, ma_place)
    local id = tonumber(source)
    local cle, vers = M.comptes(id), cle_du(num)
    if not cle or trop_vite(id, 'sms', 700) then return end
    texte = propre(texte, LONG)
    local lieu
    if ma_place == true then
        local p = M.ou(id)
        if not p then return end
        texte, lieu = 'Ma position', { x = math.floor(p.x), y = math.floor(p.y), z = math.floor(p.z) }
    end
    if not texte then return end
    if not vers then return M.dire(id, 'Ce numéro n’existe pas.') end
    local moi = numero(cle)
    if num == moi then return M.dire(id, 'C’est ton propre numéro.') end
    ranger(cle, num, true, texte, lieu)
    ranger(vers, moi, false, texte, lieu)
    donner(id)
    prevenir(vers, moi, texte)
end)
RegisterNetEvent('tel:lu', function(num)
    local cle = M.comptes(tonumber(source))
    if not cle or not un_numero(num) then return end
    local t = lire('sms:' .. cle)
    if t[num] and (t[num].n or 0) > 0 then t[num].n = 0 garder('sms:' .. cle, t) end
end)
RegisterNetEvent('tel:oublier', function(num)
    local id = tonumber(source)
    local cle = M.comptes(id)
    if not cle or not un_numero(num) then return end
    local t = lire('sms:' .. cle)
    t[num] = nil
    garder('sms:' .. cle, t)
    donner(id)
end)

-- ---------------------------------------------------------------- contacts
RegisterNetEvent('tel:contact', function(quoi, num, nom)
    local id = tonumber(source)
    local cle = M.comptes(id)
    if not cle or not un_numero(num) or trop_vite(id, 'contact', 300) then return end
    local t, i = contacts(cle), nil
    for k, c in ipairs(t) do if c.num == num then i = k end end
    if quoi == 'retirer' then
        if i then table.remove(t, i) end
    else
        nom = propre(nom, 30)
        if not nom then return end
        if not cle_du(num) then return M.dire(id, 'Ce numéro n’existe pas.') end
        if i then t[i].nom = nom elseif #t < CONTACTS then t[#t + 1] = { nom = nom, num = num } end
        table.sort(t, function(a, b) return a.nom:lower() < b.nom:lower() end)
    end
    garder('contacts:' .. cle, t)
    donner(id)
end)
-- Donner son numéro à quelqu'un tout près : il s'ajoute à ses contacts, s'il accepte.
RegisterNetEvent('tel:partager', function(vers)
    local id = tonumber(source)
    vers = tonumber(vers)
    if not vers or vers == id or not DoesPlayerExist(vers) or trop_vite(id, 'partager', 2000) then return end
    local a, b, ici, la = M.comptes(id), M.comptes(vers), M.ou(id), M.ou(vers)
    if not a or not b or not ici or not la or M.distance(ici, la) > 6 then return M.dire(id, 'Approche-toi de la personne.') end
    local ok = M.demander(vers, { titre = 'Nouveau contact', texte = ('%s te donne son numéro.'):format(M.nom(id)), oui = 'Garder', non = 'Refuser' }, function(oui)
        if not oui or not DoesPlayerExist(vers) or M.comptes(vers) ~= b then return end
        local t, n = contacts(b), numero(a)
        for _, c in ipairs(t) do if c.num == n then return end end
        if #t < CONTACTS then t[#t + 1] = { nom = M.nom(id), num = n } garder('contacts:' .. b, t) end
        donner(vers)
        if DoesPlayerExist(id) then M.dire(id, ('%s a gardé ton numéro.'):format(M.nom(vers))) end
    end)
    M.dire(id, ok and 'Numéro proposé.' or 'Cette personne répond déjà à une demande.')
end)

-- ---------------------------------------------------------------- appels en voix
local function noter(cle, num, sens)
    local t = lire('appels:' .. cle)
    table.insert(t, 1, { q = os.time(), num = num, sens = sens })
    while #t > 25 do table.remove(t) end
    garder('appels:' .. cle, t)
end
local function finir(n, raison)
    local a = appels[n]
    if not a then return end
    appels[n] = nil
    for _, id in ipairs({ a.de, a.vers }) do
        occupe[id] = nil
        TriggerClientEvent('tel:appel', id, { etat = 'fini', raison = raison })
    end
    noter(a.cle_de, a.num_vers, 'sortant')
    noter(a.cle_vers, a.num_de, a.debut and 'entrant' or 'manque')
    for _, id in ipairs({ a.de, a.vers }) do if DoesPlayerExist(id) then donner(id) end end
end
RegisterNetEvent('tel:appeler', function(num)
    local id = tonumber(source)
    local cle, c = M.comptes(id), cle_du(num)
    if not cle or occupe[id] or trop_vite(id, 'appeler', 1500) then return end
    if not c then return M.dire(id, 'Ce numéro n’existe pas.') end
    if c == cle then return M.dire(id, 'C’est ton propre numéro.') end
    local vers, moi = qui(c), numero(cle)
    if not vers or occupe[vers] then
        noter(cle, num, 'sortant')
        noter(c, moi, 'manque')
        TriggerClientEvent('tel:appel', id, { etat = 'fini', raison = vers and 'Occupé' or 'Pas joignable' })
        if vers then donner(vers) end
        return donner(id)
    end
    appel_n = appel_n + 1
    appels[appel_n] = { de = id, vers = vers, cle_de = cle, cle_vers = c, num_de = moi, num_vers = num, fin = os.time() + SONNE }
    occupe[id], occupe[vers] = appel_n, appel_n
    TriggerClientEvent('tel:appel', id, { etat = 'sonne', num = num, nom = nomme(cle, num) })
    TriggerClientEvent('tel:appel', vers, { etat = 'recu', num = moi, nom = nomme(c, moi) })
end)
RegisterNetEvent('tel:decrocher', function()
    local id = tonumber(source)
    local n = occupe[id]
    local a = n and appels[n]
    if not a or a.vers ~= id or a.debut then return end
    a.debut = os.time()
    TriggerClientEvent('tel:appel', a.de, { etat = 'parle', avec = a.vers, num = a.num_vers, nom = nomme(a.cle_de, a.num_vers) })
    TriggerClientEvent('tel:appel', a.vers, { etat = 'parle', avec = a.de, num = a.num_de, nom = nomme(a.cle_vers, a.num_de) })
end)
RegisterNetEvent('tel:raccrocher', function()
    local n = occupe[tonumber(source)]
    if n then finir(n, appels[n] and appels[n].debut and 'Appel terminé' or 'Appel refusé') end
end)
local function couper(id) if occupe[id] then finir(occupe[id], 'Appel coupé') end end
CreateThread(function()
    while true do
        Wait(1000)
        local finis = {}
        for n, a in pairs(appels) do if not a.debut and os.time() >= a.fin then finis[#finis + 1] = n end end
        for _, n in ipairs(finis) do finir(n, 'Pas de réponse') end
    end
end)

-- ---------------------------------------------------------------- banque à distance
RegisterNetEvent('tel:virement', function(num, n)
    local id = tonumber(source)
    local a, b = M.comptes(id), cle_du(num)
    n = tonumber(n)
    if not a or trop_vite(id, 'tel_virement', 1500) then return end
    if not n or n ~= n or n < 1 or n > 1e9 then return M.dire(id, 'Écris un montant.') end
    n = math.floor(n)
    if not b or b == a then return M.dire(id, 'Ce numéro n’existe pas.') end
    -- Un personnage effacé n'a plus de compte ouvert ; un personnage absent garde le sien.
    if not B.transferer('b:' .. a, 'b:' .. b, n, ('Virement de %s'):format(numero(a))) then return M.dire(id, ('Il n’y a que %s sur ton compte.'):format(M.dollars(B.banque(a)))) end
    M.dire_argent(id)
    M.dire(id, ('Virement envoyé : %s.'):format(M.dollars(n)))
    local la, moi = qui(b), numero(a)
    if la then
        M.dire_argent(la)
        TriggerClientEvent('tel:notif', la, { quoi = 'banque', titre = 'Banque', texte = ('%s t’a viré %s.'):format(nomme(b, moi) or moi, M.dollars(n)) })
    end
end)

-- ---------------------------------------------------------------- police, pompiers
RegisterNetEvent('tel:urgence', function(quoi, texte)
    local id = tonumber(source)
    if (quoi ~= 'police' and quoi ~= 'pompier') or not M.comptes(id) then return end
    if urgences[id] and os.time() - urgences[id] < 30 then return M.dire(id, 'Tu viens d’appeler : attends un peu.') end
    local p, l = M.ou(id), M.equipe and M.equipe(quoi) or {}
    if not p then return end
    if #l == 0 then return M.dire(id, quoi == 'police' and 'Aucun policier n’est en service.' or 'Aucun pompier n’est en service.') end
    urgences[id] = os.time()
    texte = propre(texte, 120) or 'Besoin d’aide'
    for _, x in ipairs(l) do TriggerClientEvent('metier:alerte', x, quoi == 'police' and 'Appel au 911' or 'Appel aux pompiers', ('%s : %s'):format(M.nom(id), texte), { x = p.x, y = p.y, z = p.z }) end
    M.dire(id, ('Appel reçu : %d en route avec ta position.'):format(#l))
end)

-- ---------------------------------------------------------------- départs et effacements
AddEventHandler('playerDropped', function()
    local id = tonumber(source)
    couper(id)
    urgences[id] = nil
    for _, q in ipairs({ 'tel', 'sms', 'contact', 'partager', 'appeler', 'tel_virement' }) do dernier[id .. q] = nil end
end)
AddEventHandler('mirage:perso', function(id)
    id = tonumber(id)
    couper(id)
    SetTimeout(1500, function() if DoesPlayerExist(id) then donner(id) end end)
end)
AddEventHandler('mirage-perso:efface', function(id, n)
    local l = GetPlayerIdentifierByType(tonumber(id), 'license')
    n = tonumber(n)
    if not l or not n then return end
    local cle = n > 1 and l .. '#' .. n or l
    local num = GetResourceKvpString('tel:' .. cle)
    if un_numero(num) then SetResourceKvp('num:' .. num, '') end
    for _, q in ipairs({ 'tel', 'sms', 'contacts', 'appels' }) do SetResourceKvp(q .. ':' .. cle, '') end
end)
