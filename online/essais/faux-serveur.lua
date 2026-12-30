-- Un faux serveur VI:MP et deux joueurs : le vrai code des deux ressources, le jeu en faux.
local temps, kvp = 1000, {}
os.time = function() return 5000 + temps // 1000 end
local joueurs = { [1] = { nom = 'Camille', x = -2275, y = -5936 }, [2] = { nom = 'Nour', x = -2283, y = -5936 } }
local recu, nui = {}, {}
json = {}
local function enc(v) local t = type(v) if t == 'table' then local p, seq = {}, #v > 0 for k, x in pairs(v) do p[#p + 1] = seq and enc(x) or ('%q:%s'):format(tostring(k), enc(x)) end table.sort(p) return (seq and '[' or '{') .. table.concat(p, ',') .. (seq and ']' or '}') end return t == 'string' and ('%q'):format(v) or tostring(v) end
json.encode = enc; json.decode = function() return nil end
local function monde(cote)
  local e = setmetatable({ evts = {}, cmds = {}, fils = {}, retard = {}, nuis = {} }, { __index = _G })
  e._G = e
  e.AddEventHandler = function(n, f) e.evts[n] = e.evts[n] or {}; table.insert(e.evts[n], f) end
  e.RegisterNetEvent = function(n, f) if f then e.AddEventHandler(n, f) end end
  e.RegisterCommand = function(n, f) e.cmds[n] = f end
  e.CreateThread = function(f) e.fils[#e.fils + 1] = coroutine.create(f) end
  e.Wait = function() coroutine.yield() end
  e.SetTimeout = function(_, f) e.retard[#e.retard + 1] = f end
  e.GetGameTimer = function() return temps end
  e.GetResourceKvpString = function(k) return kvp[cote .. k] end
  e.SetResourceKvp = function(k, v) kvp[cote .. k] = v end
  e.GetCurrentResourceName = function() return 'mirage' end
  e.print = function() end
  e.source = 0
  return e
end
local S, C = monde('s'), { monde('c1'), monde('c2') }
local function lancer(e, n, src, ...) e.source = src; for _, f in ipairs(e.evts[n] or {}) do f(...) end end
S.GetPlayers = function() local t = {} for i in pairs(joueurs) do t[#t + 1] = tostring(i) end return t end
S.GetPlayerName = function(i) return (joueurs[tonumber(i)] or {}).nom end
S.GetPlayerPed = function(i) return tonumber(i) end
S.GetEntityCoords = function(p) local j = joueurs[p]; return { x = j.x, y = j.y, z = 3 } end
S.DoesPlayerExist = function(i) return joueurs[tonumber(i)] ~= nil end
S.GetPlayerIdentifierByType = function(i) return 'l' .. i end
S.GetPlayerPing = function() return 20 end
S.GetConvar = function(_, d) return d end; S.GetConvarInt = function() return 32 end
S.GetVehiclePedIsIn = function() return 0 end; S.GetEntitySpeed = function() return 0 end
S.TriggerEvent = function(n, ...) lancer(S, n, 0, ...) end; S.WasEventCanceled = function() return false end
S.TriggerClientEvent = function(n, vers, ...) for i, c in ipairs(C) do if vers == -1 or tonumber(vers) == i then recu[#recu + 1] = { i, n, ... }; lancer(c, n, 65535, ...) end end end
S.ExecutePlayerCommand = function(id, l) local a = {} for m in l:sub(2):gmatch('%S+') do a[#a + 1] = m end local f = S.cmds[table.remove(a, 1)] if not f then return false end f(id, a, l) return true end
for i, c in ipairs(C) do
  nui[i] = {}
  c.PlayerId = function() return i end; c.PlayerPedId = function() return i end; c.GetPlayerPed = function(p) return p end
  c.GetPlayerServerId = function(p) return p end; c.GetActivePlayers = function() return { 1, 2 } end; c.GetPlayerName = S.GetPlayerName
  c.GetEntityCoords = S.GetEntityCoords; c.GetEntityHealth = function() return c.vie or 160 end; c.GetEntityMaxHealth = function() return 200 end
  c.IsEntityDead = function() return c.vie == 0 end
  c.GetGamepadButtons = function() return c.pad end; c.SetGameKeyboardBlocked = function(o) c.bloque = o end; c.IsPauseMenuActive = function() return c.pausejeu end
  c.GetClockHours = function() return 16 end; c.GetClockMinutes = function() return 5 end; c.GetClockDayOfWeek = function() return 3 end
  c.GetVimpVoiceState = function() return { talking = true, micLevel = .1 } end
  c.IsPedInAnyVehicle = function() return c.auto end; c.GetVehiclePedIsUsing = function() return 9 end; c.GetEntitySpeed = function() return 20 end
  c.GetEntityHeading = function() return 0 end; c.CreateVehicle = function() c.cree = true return 5 end; c.SetPedArmour = function() c.gilet = true end
  c.SetNuiFocus = function(k) c.focus = k end; c.SendNUIMessage = function(m) nui[i][#nui[i] + 1] = m end
  c.RegisterNUICallback = function(n, f) c.nuis[n] = f end; c.RegisterKeyMapping = function() end; c.RegisterRawKeymap = function(n, f) c.cmds[n] = f end
  c.TriggerServerEvent = function(n, ...) lancer(S, n, i, ...) end; c.TriggerEvent = function(n, ...) lancer(c, n, 0, ...) end
  c.ExecuteCommand = function(l) c.fait = l end; c.GetHashKey = function(s) return s end; c.ActivateFrontendMenu = function(m) c.menu = m end
end
local function charger(e, f) assert(loadfile(f, 't', e))() end
charger(S, 'mirage-online/server.lua'); charger(S, 'mirage-ui/server.lua')
for _, c in ipairs(C) do charger(c, 'mirage-online/client.lua'); charger(c, 'mirage-ui/client.lua') end
local function tours(n) for _ = 1, n do temps = temps + 250
  for _, e in ipairs({ S, C[1], C[2] }) do local r = e.retard; e.retard = {}; for _, f in ipairs(r) do f() end
    for i = #e.fils, 1, -1 do local ok, err = coroutine.resume(e.fils[i]); if not ok then error(debug.traceback(e.fils[i], err)) end if coroutine.status(e.fils[i]) == 'dead' then table.remove(e.fils, i) end end end end end
local function dernier(i, type) for k = #nui[i], 1, -1 do if nui[i][k].type == type then return nui[i][k] end end end
local n = 0
local function voir(quoi, v) n = n + 1; if not v then error('ECHEC : ' .. quoi, 2) end; print('ok   ' .. quoi) end
local function clic(i, nom, d) local rep; C[i].nuis[nom](d or {}, function(r) rep = r end); assert(rep, nom) end
for i in pairs(joueurs) do lancer(S, 'playerJoining', i) end
clic(1, 'pret'); clic(2, 'pret'); tours(12)
local function compte(i) local v for _, m in ipairs(nui[i]) do if m.type == 'etat' and m.argent then v = m.argent end end return v end
voir('compte de départ affiché', compte(1) == 2500)
local function etat(cle) local v for _, m in ipairs(nui[1]) do if m.type == 'etat' and m[cle] ~= nil then v = m[cle] end end return v end
voir('santé à 80 %, armure inconnue cachée', etat('sante') == 80 and etat('armure') == false)
voir('heure et voix', etat('heure') == 16 and etat('voix').parle == true)
voir('à la boutique : l’invite F1', etat('point') and etat('point').nom == 'Boutique du départ')
C[1].cmds.mirage_menu(); voir('F1 ouvre la boutique', dernier(1, 'ouvrir').vue == 'boutique' and C[1].focus)
clic(1, 'menu'); local d = dernier(1, 'donnees').donnees
voir('5 articles du moins cher au plus cher, 3 métiers, 2 joueurs', #d.articles == 5 and d.articles[1].prix == 150 and d.articles[5].prix == 1200 and #d.metiers == 3 and #d.joueurs == 2)
voir('pas admin', d.admin == false)
clic(1, 'commande', { texte = '/acheter gilet' }); tours(5); voir('gilet acheté : 2100 $', C[1].gilet and compte(1) == 2100)
clic(1, 'commande', { texte = '/acheter montagne' }); tours(5); clic(1, 'commande', { texte = '/acheter montagne' }); tours(5)
voir('trop cher la deuxième fois : 900 $', compte(1) == 900)
clic(1, 'commande', { texte = '/donner 2 300' }); tours(5); voir('don de 300 $', compte(1) == 600 and compte(2) == 2800)
clic(1, 'commande', { texte = '/donner 2 -300' }); tours(5); voir('don négatif refusé', compte(1) == 600 and compte(2) == 2800)
clic(1, 'commande', { texte = '/poser boutique' }); tours(3); voir('poser un point refusé sans être admin', tostring(dernier(1, 'note').texte):find('Réservé'))
clic(1, 'fermer'); voir('le jeu reprend les touches', C[1].focus == false)
joueurs[1].x = -1000; tours(6); voir('loin : plus d’invite', etat('point') == false)
clic(1, 'commande', { texte = '/acheter soin' }); tours(5); voir('achat loin d’une boutique refusé', compte(1) == 600)
C[1].cmds.mirage_chat(); voir('Entrée ouvre le chat', dernier(1, 'chat')); clic(1, 'fermer')
tours(30)
clic(1, 'dire', { texte = '  salut <b>toi</b>  ' }); voir('le message arrive à l’autre', dernier(2, 'ligne').texte == 'salut <b>toi</b>' and dernier(2, 'ligne').nom == 'Camille')
clic(1, 'dire', { texte = ('é'):rep(100) }); voir('long message accentué', dernier(2, 'ligne').texte == ('é'):rep(100))
tours(30); clic(1, 'dire', { texte = '/nimporte' }); voir('commande inconnue dite', dernier(1, 'ligne').texte:find('inconnue'))
for _ = 1, 9 do clic(2, 'dire', { texte = 'spam' }) end; voir('trop de messages : freiné', dernier(2, 'ligne').texte:find('Doucement'))
clic(1, 'commande', { texte = '/voiture buggy' }); voir('/voiture reste côté jeu', C[1].fait == 'voiture buggy')
C[1].cmds.mirage_pause(); voir('Échap ouvre la pause', dernier(1, 'ouvrir').quoi == 'pause'); clic(1, 'fermer'); clic(1, 'jeu', { quoi = 'touches' }); tours(1); voir('touches du jeu', C[1].menu:find('KEYMAPPING'))
-- La manette : un tour = 250 ms
local function pad(i, b, n) C[i].pad = b; tours(n or 1) end
pad(1, 0); pad(1, 0x10); voir('Start ouvre la pause, le jeu ne reçoit plus A ni B', dernier(1, 'ouvrir').quoi == 'pause' and C[1].focus and C[1].bloque and dernier(1, 'en_main').manette)
pad(1, 0); pad(1, 0x2); voir('croix bas', dernier(1, 'manette').bouton == 'bas')
do local k = #nui[1]; pad(1, 0x2, 4); local v = 0; for x = k + 1, #nui[1] do if nui[1][x].type == 'manette' then v = v + 1 end end; voir('croix gardée : répète', v >= 2) end
pad(1, 0); pad(1, 0x1000); voir('A valide', dernier(1, 'manette').bouton == 'valider')
clic(1, 'fermer'); tours(2); voir('A encore appuyé : toujours retenu', C[1].bloque == true); pad(1, 0); voir('A relâché : rendu au jeu', C[1].bloque == false)
do local k = #nui[1]; pad(1, 0x20); pad(1, 0); voir('Vue tapé : rien', not (function() for x = k + 1, #nui[1] do if nui[1][x].type == 'ouvrir' then return true end end end)()) end
pad(1, 0x20, 4); voir('Vue gardé : menu Mirage', dernier(1, 'ouvrir').quoi == 'menu' and C[1].focus); pad(1, 0); pad(1, 0x200); voir('RB : onglet suivant', dernier(1, 'manette').bouton == 'apres'); clic(1, 'fermer'); pad(1, 0)
C[1].pausejeu = true; tours(4); pad(1, 0x10); voir('menu du jeu ouvert : Start reste au jeu', C[1].focus == false); C[1].pausejeu = false; tours(4); voir('et le nôtre ne s’ouvre pas derrière', C[1].focus == false)
C[1].pad = nil; tours(2)
C[1].auto = true;
 tours(8); voir('compteur', dernier(1, 'voiture').voiture.vitesse == 20); C[1].auto = false; tours(14); voir('compteur caché', dernier(1, 'voiture').voiture == false)
C[1].vie = 0; tours(6); lancer(S, 'playerDied', 1, 1, 2, 5); voir('écran de mort avec le nom', dernier(1, 'mort').oui and dernier(1, 'tueur').par == 'Nour'); tours(5)
voir('Nour est recherché', S.cmds.recherches and (function() clic(2, 'menu') return dernier(2, 'donnees').donnees.joueurs[2].etoiles == 1 end)())
C[1].vie = 160; tours(6); voir('retour en jeu', dernier(1, 'mort').oui == false)
lancer(S, 'playerDropped', 2, 'timed out'); voir('départ annoncé', dernier(1, 'ligne').texte:find('perdu la connexion'))
print(n .. ' vérifications passées')
