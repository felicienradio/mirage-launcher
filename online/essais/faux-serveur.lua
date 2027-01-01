-- Un faux serveur VI:MP et deux joueurs : le vrai code des deux ressources, le jeu en faux.
local temps, kvp = 1000, {}
os.time = function() return 1796900000 + temps // 1000 end
local joueurs = { [1] = { nom = 'Camille', x = -2275, y = -5936 }, [2] = { nom = 'Nour', x = -2283, y = -5936 } }
local recu, nui = {}, {}
json = {}
local function enc(v) local t = type(v) if t == 'table' then local p, seq = {}, #v > 0 if seq then for i = 1, #v do p[i] = enc(v[i]) end else for k, x in pairs(v) do p[#p + 1] = ('%q:%s'):format(tostring(k), enc(x)) end table.sort(p) end return (seq and '[' or '{') .. table.concat(p, ',') .. (seq and ']' or '}') end return t == 'string' and ('%q'):format(v) or tostring(v) end
json.encode = enc
json.decode = function(s) if s == nil or s == '' then return nil end return assert(load('return ' .. s:gsub('%[', '{'):gsub('%]', '}'):gsub('("[^"]*"):', '[%1]='):gsub('null', 'nil')))() end
-- Une fonction du jeu que ce banc n'imite pas ne fait rien.
local rien = function() end
local etats = {}
local function etat_de(id)
  id = tonumber(id); etats[id] = etats[id] or {}
  local t = etats[id]
  return { state = setmetatable({ set = function(_, k, v) t[k] = v or nil end }, { __index = t }) }
end
local function hache(s) local h = 0 for i = 1, #s do h = (h * 31 + s:lower():byte(i)) & 0xFFFFFFFF end return h end
local function monde(cote)
  local e = setmetatable({ evts = {}, cmds = {}, fils = {}, retard = {}, nuis = {} }, { __index = function(_, k) local v = _G[k]; if v == nil and type(k) == 'string' and k:match('^%u%l+%u') then return rien end return v end })
  e.Player = etat_de; e.GetHashKey = hache; e.vector3 = function(x, y, z) return { x = x, y = y, z = z } end
  e.Citizen = { PointerValueVector = rien, PointerValueFloat = rien, ResultAsInteger = rien, InvokeNative = rien }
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
local autos = {} -- les véhicules sortis : numéro réseau, et où ils sont
S.GetEntityCoords = function(p) local j = joueurs[p] or autos[p]; if not j then error('pas d’entité') end return { x = j.x, y = j.y, z = j.z or 3 } end
S.DeleteEntity = function(n) autos[n] = nil end
S.GetEntityType = function(n) return autos[n] and 2 or 1 end; S.DoesEntityExist = function(n) return autos[n] ~= nil end; S.GetEntityModel = function(n) return autos[n] and autos[n].modele end
S.NetworkGetEntityOwner = function(n) return autos[n] and (autos[n].chef or 1) or -1 end
S.GetResourceState = function() return 'started' end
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
  c.ExecuteCommand = function(l) c.fait = l end; c.ActivateFrontendMenu = function(m) c.menu = m end
  c.LocalPlayer = etat_de(i)
  c.NetworkGetNetworkIdFromEntity = function(v) return v end
  c.DoesEntityExist = S.DoesEntityExist; c.GetEntityModel = S.GetEntityModel; c.DeleteEntity = S.DeleteEntity
  c.GetClosestVehicleNodeWithHeading = function(p) return true, { x = p.x, y = p.y, z = 3 }, 0 end
end
local function charger(e, f) assert(loadfile(f, 't', e))() end
local decalage = 0 -- pour changer de mois sans attendre
S.os = { time = function(t) return t and os.time(t) or os.time() + decalage end, date = function(f, t) return os.date(f, t or os.time() + decalage) end }
for _, e in ipairs({ S, C[1], C[2] }) do charger(e, 'mirage-online/economie.lua'); charger(e, 'mirage-online/objets.lua'); charger(e, 'mirage-online/metiers.lua'); for _, f in ipairs({ 'modeles', 'habits', 'regles' }) do charger(e, 'mirage-perso/' .. f .. '.lua') end end
S.exports = setmetatable({}, { __call = function(t, n, f) t['mirage-online'] = t['mirage-online'] or {}; t['mirage-online'][n] = function(_, ...) return f(...) end end })
charger(S, 'mirage-online/lieux_ville.lua'); for _, p in ipairs(S.VILLE) do assert(p.type and p.nom and p.x and p.y and p.z) end; S.VILLE = { { type = 'boutique', nom = 'Supérette du départ', x = -2274.9, y = -5936.5, z = 2.9 }, { type = 'metiers', nom = 'Agence des métiers', x = -2292.9, y = -5936.5, z = 2.9 }, { type = 'depot', nom = 'Dépôt du départ', x = -2283.9, y = -5927.5, z = 2.9 }, { type = 'banque', nom = 'Banque du départ', x = -2283.9, y = -5945.5, z = 2.9 }, { type = 'garage', nom = 'Garage du départ', x = -2292.9, y = -5945.5, z = 2.9 } } charger(S, 'mirage-online/banque.lua'); charger(S, 'mirage-online/server.lua'); charger(S, 'mirage-online/metiers_serveur.lua'); charger(S, 'mirage-online/guichet.lua'); charger(S, 'mirage-online/boutiques.lua'); charger(S, 'mirage-online/besoins.lua'); charger(S, 'mirage-online/telephone.lua') charger(S, 'mirage-online/recrutement.lua') charger(S, 'mirage-online/missions.lua'); charger(S, 'mirage-ui/server.lua'); charger(S, 'mirage-perso/lieux.lua'); charger(S, 'mirage-perso/server.lua')
for _, c in ipairs(C) do charger(c, 'mirage-online/client.lua'); charger(c, 'mirage-online/arme_client.lua'); charger(c, 'mirage-online/metiers_client.lua') charger(c, 'mirage-online/missions_client.lua'); charger(c, 'mirage-online/boutiques_client.lua'); charger(c, 'mirage-ui/client.lua') end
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
-- Rien ne se crée, rien ne se perd : tous les comptes ensemble font zéro, et seul « monde » est négatif.
local function livre() local t = 0 for k, v in pairs(kvp) do local c = k:match('^ssolde:(.+)$') if c then v = tonumber(v) or 0; t = t + v; if c ~= 'monde' and v < 0 then error('compte négatif : ' .. c) end end end return t == 0 end
voir('compte de départ affiché', compte(1) == 2500)
local function etat(cle) local v for _, m in ipairs(nui[1]) do if m.type == 'etat' and m[cle] ~= nil then v = m[cle] end end return v end
voir('santé à 80 %, armure inconnue cachée', etat('sante') == 80 and etat('armure') == false)
voir('heure et voix', etat('heure') == 16 and etat('voix').parle == true)
voir('à la boutique : l’invite F1', etat('point') and etat('point').nom == 'Supérette du départ')
C[1].cmds.mirage_menu(); voir('F1 ouvre la boutique', dernier(1, 'ouvrir').vue == 'boutique' and C[1].focus)
clic(1, 'menu'); local d = dernier(1, 'donnees').donnees
voir('articles, voitures, 6 métiers, 2 joueurs', #d.articles >= 14 and #d.voitures == 9 and d.voitures[1].prix < d.voitures[9].prix and #d.metiers == 6 and #d.joueurs == 2)
voir('pas admin', d.admin == false)
clic(1, 'commande', { texte = '/acheter gilet' }); tours(5); voir('gilet acheté, dans le sac : 2100 $', not C[1].gilet and compte(1) == 2100)
clic(1, 'commande', { texte = '/utiliser gilet' }); tours(5); voir('gilet mis', C[1].gilet); C[1].gilet = nil; clic(1, 'commande', { texte = '/utiliser gilet' }); tours(5); voir('un gilet ne sert qu’une fois', not C[1].gilet)
clic(1, 'commande', { texte = '/acheter soin 8' }); tours(5); clic(1, 'commande', { texte = '/acheter soin 8' }); tours(5)
voir('trop cher la deuxième fois : 900 $', compte(1) == 900)
clic(1, 'commande', { texte = '/donner 2 300' }); tours(5); voir('sans liquide, pas de don', compte(1) == 900)
do local c = S.MIRAGE.comptes(1); S.BANQUE.transferer('b:' .. c, 'l:' .. c, 300, 'x') end; local vieux2 = { joueurs[2].x, joueurs[2].y }; joueurs[2].x, joueurs[2].y = joueurs[1].x + 2, joueurs[1].y
clic(1, 'commande', { texte = '/donner 2 300' }); tours(5); voir('don de 300 $', compte(1) == 600 and compte(2) == 2800); joueurs[2].x, joueurs[2].y = vieux2[1], vieux2[2]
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
-- gens sur la carte : pas de nom pour un joueur, tout pour un admin
do
  local avant, x = S.exports, joueurs[2].x
  local function gens() temps = temps + 2000; lancer(S, 'mirage-ui:gens', 1); return dernier(1, 'gens').liste end
  S.exports = { ['mirage-online'] = { admin = function() return false end } }
  joueurs[2].x = joueurs[1].x + 40; local l = gens(); voir('carte : quelqu’un tout près, sans nom', #l == 1 and l[1].nom == nil)
  joueurs[2].x = joueurs[1].x + 900; voir('carte : trop loin, rien n’est envoyé', #gens() == 0)
  S.exports['mirage-online'].admin = function() return true end; l = gens(); voir('carte : un admin voit tout le monde, avec les noms', #l == 1 and l[1].nom == 'Nour')
  S.exports, joueurs[2].x = avant, x
end
C[1].cmds.mirage_carte(); voir('M ouvre notre carte', dernier(1, 'ouvrir').vue == 'carte'); clic(1, 'fermer')
do
  local fermees, native, avant = 0, true, C[1].IsPauseMenuActive
  C[1].IsPauseMenuActive = function() return native end; C[1].CloseAllUiapps = function() fermees = fermees + 1; native = false end
  temps = temps + 5000; tours(2); voir('la carte du jeu est refermée, la nôtre s’ouvre', fermees == 1 and dernier(1, 'ouvrir').vue == 'carte'); clic(1, 'fermer')
  C[1].IsPauseMenuActive, C[1].CloseAllUiapps = avant, nil; tours(2)
end
C[1].cmds.mirage_pause(); voir('Échap ouvre la pause', dernier(1, 'ouvrir').quoi == 'pause'); clic(1, 'fermer'); clic(1, 'jeu', { quoi = 'touches' }); tours(1); voir('touches du jeu', C[1].menu == hache('FE_MENU_VERSION_LANDING_KEYMAPPING_MENU'))
-- La manette : un tour = 250 ms
local function pad(i, b, n) C[i].pad = b; tours(n or 1) end
pad(1, 0); pad(1, 0x10); voir('Start ouvre la pause, le jeu ne reçoit plus A ni B', dernier(1, 'ouvrir').quoi == 'pause' and C[1].focus and C[1].bloque and dernier(1, 'en_main').manette)
pad(1, 0); pad(1, 0x2); voir('croix bas', dernier(1, 'manette').bouton == 'bas')
do local k = #nui[1]; pad(1, 0x2, 4); local v = 0; for x = k + 1, #nui[1] do if nui[1][x].type == 'manette' then v = v + 1 end end; voir('croix gardée : répète', v >= 2) end
pad(1, 0); pad(1, 0x1000); voir('A valide', dernier(1, 'manette').bouton == 'valider')
clic(1, 'fermer'); tours(2); voir('A encore appuyé : toujours retenu', C[1].bloque == true); pad(1, 0); voir('A relâché : rendu au jeu', C[1].bloque == false)
do local k = #nui[1]; pad(1, 0x20); pad(1, 0); voir('Vue tapé : rien', not (function() for x = k + 1, #nui[1] do if nui[1][x].type == 'ouvrir' then return true end end end)()) end
pad(1, 0x20, 4); voir('Vue gardé : menu Mirage', dernier(1, 'ouvrir').quoi == 'menu' and C[1].focus); pad(1, 0); pad(1, 0x200); voir('RB : onglet suivant', dernier(1, 'manette').bouton == 'apres'); clic(1, 'fermer'); pad(1, 0)
clic(1, 'jeu', { quoi = 'reglages' }); C[1].pausejeu = true; tours(4); pad(1, 0x10); voir('menu du jeu ouvert : Start reste au jeu', C[1].focus == false); C[1].pausejeu = false; tours(4); voir('et le nôtre ne s’ouvre pas derrière', C[1].focus == false)
C[1].pad = nil; tours(2)
C[1].auto = true;
 tours(8); voir('compteur', dernier(1, 'voiture').voiture.vitesse == 20); C[1].auto = false; tours(14); voir('compteur caché', dernier(1, 'voiture').voiture == false)
C[1].vie = 0; tours(6); lancer(S, 'playerDied', 1, 1, 2, 5); voir('écran de mort avec le nom', dernier(1, 'mort').oui and dernier(1, 'tueur').par == 'Nour'); tours(5)
voir('Nour est recherché', S.cmds.recherches and (function() clic(2, 'menu') return dernier(2, 'donnees').donnees.joueurs[2].etoiles == 1 end)())
C[1].vie = 160; tours(6); voir('retour en jeu', dernier(1, 'mort').oui == false)
-- ---------------------------------------------------------------- les métiers à service
local function cmd(i, l) S.ExecutePlayerCommand(i, l); tours(1) end
local function aller(i, p) joueurs[i].x, joueurs[i].y, joueurs[i].z = p.x, p.y, p.z end
local function env(i, n, ...) lancer(S, n, i, ...) end
local function dit(i) local m = dernier(i, 'note') return m and m.texte or '' end
local function recu_de(i, n) for k = #recu, 1, -1 do if recu[k][1] == i and recu[k][2] == n then return table.unpack(recu[k], 3, 7) end end end
local SV = S.SERVICES
aller(1, { x = 0, y = 0 }); aller(2, { x = 0, y = 0 })
cmd(1, '/service police'); voir('service refusé loin du commissariat', not S.MIRAGE.en_service(1) and dit(1):find('Va au lieu'))
cmd(1, '/menotter 2'); voir('menotter refusé hors service', not S.MIRAGE.bloque(2))
-- Éboueur
aller(1, SV.eboueur); tours(8); cmd(1, '/service eboueur'); voir('éboueur en service', S.MIRAGE.en_service(1) == 'eboueur' and etats[1].service == 'eboueur')
tours(8); cmd(1, '/tournee'); voir('tournée refusée sans camion', dit(1):find('Sors d’abord'))
tours(20); cmd(1, '/vehicule 1'); autos[4] = { x = 0, y = 0, modele = tonumber(SV.eboueur.vehicules[1].modele), chef = 2 }; env(1, 'metier:cree', 4); tours(100); cmd(1, '/ranger'); voir('triche : le camion d’un autre n’est pas rangé', autos[4] ~= nil)
tours(40); cmd(1, '/vehicule 1'); autos[5] = { x = SV.eboueur.garage.x, y = SV.eboueur.garage.y, modele = tonumber(SV.eboueur.vehicules[1].modele) }; env(1, 'metier:cree', 5); tours(20)
S.math = setmetatable({ random = function(a, b) return b and a or a and 1 or 0.5 end }, { __index = math })
cmd(1, '/tournee'); tours(4)
local t = recu_de(1, 'ordures:etat'); voir('tournée tracée, camion connu', t and t.n >= 2 and t.arret and t.veh == 5)
env(1, 'ordures:prendre'); voir('triche : sac ramassé de loin refusé', not recu_de(1, 'ordures:etat').porte)
local avant_argent, sacs = S.MIRAGE.argent(1), 0
aller(2, SV.eboueur); cmd(2, '/service eboueur'); tours(4)
for _ = 1, 60 do
  t = recu_de(1, 'ordures:etat'); if not t or not t.arret then break end
  aller(1, t.arret); autos[5].x, autos[5].y = t.arret.x + 300, t.arret.y; tours(4)
  env(1, 'ordures:prendre'); tours(4)
  if sacs == 0 then local a = S.MIRAGE.argent(1); env(1, 'ordures:jeter'); voir('triche : benne à 300 m, sac pas payé', S.MIRAGE.argent(1) == a); tours(4) end
  autos[5].x = t.arret.x + 3; env(1, 'ordures:jeter'); sacs = sacs + 1; tours(4)
end
voir('tous les sacs payés 45 $', sacs >= 4 and S.MIRAGE.argent(1) == avant_argent + 45 * sacs)
env(1, 'ordures:vider'); voir('prime refusée loin du dépôt', S.MIRAGE.argent(1) == avant_argent + 45 * sacs)
aller(1, SV.eboueur); autos[5].x, autos[5].y = SV.eboueur.x + 5, SV.eboueur.y; tours(12); env(1, 'ordures:vider')
voir('prime au dépôt', S.MIRAGE.argent(1) == avant_argent + 45 * sacs + 60 * t.n and recu_de(1, 'ordures:etat') == false)
tours(20); cmd(1, '/service'); voir('fin de service : camion rangé', not S.MIRAGE.en_service(1) and autos[5] == nil)
tours(8); cmd(2, '/service'); tours(8)
-- Pompier
aller(1, SV.pompier); cmd(1, '/service pompier'); tours(14); cmd(1, '/vehicule 1'); autos[6] = { x = 0, y = 0, modele = tonumber(SV.pompier.vehicules[1].modele) }; env(1, 'metier:cree', 6)
tours(120); local n_feu, f = recu_de(1, 'feu:etat'); voir('un feu est signalé', f and #f.foyers >= 4)
local a0 = S.MIRAGE.argent(1); env(1, 'feu:eau', n_feu, 1); voir('triche : arroser de loin refusé', S.MIRAGE.argent(1) == a0)
aller(1, f); for _ = 1, 25 do env(1, 'feu:eau', n_feu, 1); tours(1) end; voir('sans camion, pas d’eau', S.MIRAGE.argent(1) == a0)
autos[6] = { x = f.x + 20, y = f.y, modele = tonumber(SV.pompier.vehicules[1].modele) }; for i = 1, #f.foyers do for _ = 1, 21 do env(1, 'feu:eau', n_feu, i); tours(1) end end
voir('incendie éteint et payé', recu_de(1, 'feu:etat') == n_feu and select(2, recu_de(1, 'feu:etat')) == false and S.MIRAGE.argent(1) == a0 + 40 * #f.foyers + 500)
env(2, 'feu:eau', 99, 1); env(2, 'feu:eau', 'x', {}); voir('feu inventé : ignoré', true)
tours(8); cmd(1, '/service'); tours(8)
-- Policier
aller(1, SV.police); aller(2, SV.police); cmd(1, '/service police'); tours(14); cmd(1, '/vehicule 1'); autos[7] = { x = SV.police.x, y = SV.police.y, modele = tonumber(SV.police.vehicules[1].modele) }; env(1, 'metier:cree', 7)
aller(2, { x = SV.police.x + 80, y = SV.police.y }); cmd(1, '/menotter 2'); voir('triche : menotter à 80 m refusé', not S.MIRAGE.bloque(2))
aller(2, { x = SV.police.x + 2, y = SV.police.y }); tours(4); cmd(1, '/menotter 2'); voir('menotté', S.MIRAGE.bloque(2) and etats[2].menotte)
tours(4); cmd(1, '/escorter 2'); voir('escorté', recu_de(2, 'police:etat').escorte == 1); cmd(1, '/embarquer 2'); voir('embarqué', recu_de(2, 'police:etat').voiture == 7); cmd(1, '/sortir 2'); voir('sorti', recu_de(2, 'police:etat').sortir)
local a1, a2 = S.MIRAGE.argent(1), S.MIRAGE.argent(2); cmd(1, '/amende 2 500'); voir('amende : le joueur paie, 20 % au policier', S.MIRAGE.argent(2) == a2 - 500 and S.MIRAGE.argent(1) == a1 + 100)
cmd(1, '/amende 2 500'); cmd(1, '/amende 2 -900'); voir('deuxième amende et montant négatif refusés', S.MIRAGE.argent(2) == a2 - 500)
cmd(2, '/service eboueur'); voir('menotté : pas de service', not S.MIRAGE.en_service(2))
aller(1, { x = 0, y = 0 }); aller(2, { x = 1, y = 0 }); cmd(1, '/prison 2 3'); voir('prison refusée loin du commissariat', not recu_de(2, 'police:etat').prison)
aller(1, SV.police); aller(2, SV.police); cmd(1, '/prison 2 3'); voir('en prison 3 min', recu_de(2, 'police:etat').prison == 180 and etats[2].prison)
env(2, 'perso:jouer', 1); voir('changer de personnage n’ouvre pas la prison', etats[2].prison)
tours(60); env(2, 'metier:pret'); voir('prison gardée après un retour', recu_de(2, 'police:etat').prison and recu_de(2, 'police:etat').prison < 180)
tours(760); voir('libéré à la fin', recu_de(2, 'police:etat').libre and not S.MIRAGE.bloque(2))
local ap = recu_de(1, 'police:appel'); voir('un appel est arrivé tout seul', type(ap) == 'table' and ap.nom)
a1 = S.MIRAGE.argent(1); env(1, 'police:appel:pris'); env(1, 'police:appel:fini'); voir('triche : appel fini sans y aller refusé', S.MIRAGE.argent(1) == a1)
aller(1, ap); tours(8); env(1, 'police:appel:pris'); env(1, 'police:appel:fini'); voir('suspect pas encore ramené : pas payé', S.MIRAGE.argent(1) == a1)
aller(1, SV.police); tours(60); env(1, 'police:appel:fini'); voir('suspect remis : 350 $', S.MIRAGE.argent(1) == a1 + 350)
cmd(1, '/service'); tours(8)
-- Les livraisons sur un serveur neuf, et les employés
do
  local vus, num = {}, 900
  C[1].CreatePed = function() num = num + 1; vus[num] = false; return num end
  C[1].SetEntityVisible = function(g, o) vus[g] = o end
  local depot; for _, p in ipairs(S.MIRAGE.points()) do if p.type == 'depot' then depot = p end end
  aller(1, depot); tours(12)
  local tous = next(vus) ~= nil; for _, o in pairs(vus) do tous = tous and o end; voir('employés créés et rendus visibles', tous)
  env(1, 'metier:lieux', 'livraison', { { x = depot.x + 400, y = depot.y, z = 3 } }); voir('triche : adresse non demandée ignorée', recu_de(1, 'mirage:cible') == nil)
  cmd(1, '/livraison'); tours(8)
  local x, y; for k = #recu, 1, -1 do if recu[k][1] == 1 and recu[k][2] == 'mirage:cible' then x, y = recu[k][3], recu[k][4] break end end
  voir('livraison : le GPS et la carte suivent', x and dernier(1, 'trajet').but and dernier(1, 'trajet').but.x == x)
  local d = x and math.sqrt((x - depot.x) ^ 2 + (y - depot.y) ^ 2) or 0
  voir('livraison sans route connue : adresse à portée', d >= 240 and d <= 960)
  a1 = S.MIRAGE.argent(1); tours(8); voir('pas payé avant l’arrivée', S.MIRAGE.argent(1) == a1)
  aller(1, { x = x, y = y }); tours(6); voir('livré et payé', S.MIRAGE.argent(1) >= a1 + 150)
  cmd(1, '/stop'); tours(8); C[1].CreatePed, C[1].SetEntityVisible = nil, nil
end
-- L'argent de poche du jeu
a1 = S.MIRAGE.argent(1); env(1, 'mirage:poche', -120); voir('dépense du jeu suivie', S.MIRAGE.argent(1) == a1 - 120)
env(1, 'mirage:poche', 900000); env(1, 'mirage:poche', 900000); voir('gain plafonné à 1 000 $', S.MIRAGE.argent(1) == a1 - 120 + 1000)
env(1, 'mirage:poche', 0 / 0); env(1, 'mirage:poche', math.huge); env(1, 'mirage:poche', 'x'); voir('montants absurdes ignorés', S.MIRAGE.argent(1) == a1 - 120 + 1000)
-- Les personnages et leur carte d'identité
local P = S.NEUF('f')
S.math = math
local AN = tonumber(S.os.date('%Y'))
local function ID(p, nn, ne) return { prenom = p, nom = nn, ne = ne or '1995-04-12', nation = 'française', parents = { 'Ana Moreau', '' } } end
local function garde(slot, ident, prof) env(1, 'perso:garder', slot, ident, prof or P); local ok, x = recu_de(1, 'perso:garde'); tours(4); return ok, x end
env(1, 'perso:demande'); voir('trois emplacements vides', recu_de(1, 'perso:liste')[1] == false and #recu_de(1, 'perso:liste') == 3)
voir('prénom avec balise refusé', garde(1, ID('Camille <b>', 'Moreau')) == false)
voir('sans identité refusé', garde(1, nil) == false)
for _, ne in ipairs({ '1995-02-30', '1999-02-29', '1995-13-01', '1995-00-10', '95-1-1', 'hier', (AN - 10) .. '-01-01', (AN - 120) .. '-01-01', (AN + 5) .. '-01-01' }) do
  voir('naissance refusée : ' .. ne, garde(1, ID('Camille', 'Moreau', ne)) == false)
end
voir('29 février d’une année bissextile compris', S.AGE('2000-02-29', { a = 2026, m = 2, j = 28 }) == 25 and S.AGE('2000-02-29', { a = 2026, m = 3, j = 1 }) == 26)
voir('18 ans le jour même, pas la veille', S.IDENTITE(ID('Ana', 'Roy', '2008-12-30'), { a = 2026, m = 12, j = 30 }) and not S.IDENTITE(ID('Ana', 'Roy', '2008-12-31'), { a = 2026, m = 12, j = 30 }))
do local i = ID('Camille', 'Moreau'); i.nation = 'martienne'; voir('nationalité inventée refusée', garde(1, i) == false); i.nation = 'belge'; i.parents = { '<script>' }; voir('parent avec balise refusé', garde(1, i) == false) end
voir('majuscules mises', S.MAJUSCULES('sacha') == 'Sacha' and S.MAJUSCULES('émile-jean de la tour') == 'Émile-Jean De La Tour' and S.MAJUSCULES('d’Arc') == 'd’Arc' and S.MAJUSCULES('Éloïse') == 'Éloïse')
voir('quatrième emplacement refusé', garde(4, ID('Camille', 'Moreau')) == false)
voir('modèle hors liste refusé', garde(1, ID('Camille', 'Moreau'), { sexe = 'f', modele = 's_m_y_cop', taille = 100, gras = 0, muscle = 0 }) == false)
voir('géant refusé', garde(1, ID('Camille', 'Moreau'), { sexe = 'f', modele = 'heros', taille = 900, gras = 0, muscle = 0 }) == false)
P.tenue = 'DROP TABLE'; voir('tenue illisible refusée', garde(1, ID('Camille', 'Moreau')) == false); P.tenue = '00DA247C0099FBBC'
P.habits.chapeaux = S.RAYON.chapeaux.f[3]
local ok, l = garde(1, ID('  Éloïse ', ' d’Arc  ')); local c1 = l[1].carte
voir('personnage gardé, nom propre, tenue gardée', ok and l[1].nom == 'Éloïse d’Arc' and l[1].profil.tenue == P.tenue)
voir('numéro de carte donné par le serveur', c1.numero:match('^VC%d%d%d%d%d%d%u$') and c1.ne == '1995-04-12')
ok, l = garde(1, { prenom = 'Voleur', nom = 'Didentite', ne = '1980-01-01', numero = 'VC000000A' }); voir('triche : l’identité ne change plus', ok and l[1].carte.prenom == 'Éloïse' and l[1].carte.numero == c1.numero)
ok, l = garde(2, { prenom = 'Zoé', nom = 'Lam', ne = '1990-01-01', nation = 'belge', numero = c1.numero }, S.NEUF('m')); voir('deux personnages, deux numéros', ok and l[2].carte.numero ~= c1.numero)
local a_un = S.MIRAGE.argent(1); env(1, 'perso:jouer', 1); voir('le premier garde l’ancien compte', S.MIRAGE.argent(1) == a_un and S.MIRAGE.nom(1) == 'Éloïse d’Arc'); tours(4)
clic(1, 'dire', { texte = 'coucou' }); voir('le chat dit le nom du personnage', dernier(2, 'ligne').nom == 'Éloïse d’Arc')
env(1, 'perso:photo', 1, 'data:image/svg+xml;base64,PHN2Zz4='); env(1, 'perso:photo', 1, 'https://ailleurs/x.jpg'); voir('photo autre que JPEG refusée', not kvp['sphoto:l1:1']); tours(8)
env(1, 'perso:photo', 1, 'data:image/jpeg;base64,/9j/AAAA'); voir('photo gardée', kvp['sphoto:l1:1'] == 'data:image/jpeg;base64,/9j/AAAA')
cmd(1, '/carte'); local m = dernier(1, 'carte'); voir('ma carte : tout y est', m.c.prenom == 'Éloïse' and m.c.age >= 30 and m.c.photo and m.c.nation == 'française' and #m.c.parents == 1 and m.c.parents[1] == 'Ana Moreau' and m.c.numero == c1.numero and m.c.moi)
voir('la carte ne dit jamais la licence', not enc(m.c):find('l1'))
aller(1, { x = 10, y = 100 }); aller(2, { x = 140, y = 100 }); tours(8); cmd(1, '/montrer'); voir('montrer de loin refusé', not dernier(2, 'carte'))
aller(2, { x = 13, y = 100 }); tours(12); cmd(1, '/montrer'); voir('montrer tout près', dernier(2, 'carte').c.nom == 'd’Arc' and dernier(2, 'carte').c.etoiles == nil)
-- Le contrôle de police
local function cartes() local k = 0 for _, x in ipairs(nui[2]) do if x.type == 'carte' then k = k + 1 end end return k end
local k0 = cartes(); cmd(2, '/controler 1'); voir('contrôle refusé hors service', not (dernier(1, 'question') or {}).q)
aller(2, SV.police); tours(8); cmd(2, '/service police'); tours(8); aller(2, { x = 13, y = 100 }); aller(1, { x = 160, y = 100 }); cmd(2, '/controler 1'); voir('contrôle refusé de loin', not (dernier(1, 'question') or {}).q)
aller(1, { x = 10, y = 100 }); tours(20); cmd(2, '/controler 1'); voir('la question arrive', dernier(1, 'question').q and dernier(1, 'question').q.titre == 'Contrôle de police' and cartes() == k0)
env(2, 'mirage:reponse', dernier(1, 'question').q.n, true); voir('triche : le policier ne répond pas à sa place', cartes() == k0)
C[1].cmds.mirage_refuser(); tours(1); voir('refusé : pas de carte', cartes() == k0 and dit(2):find('refuse'))
tours(20); cmd(2, '/controler 1'); C[1].cmds['+mirage_action'](); tours(1); voir('E montre la carte au policier, avec les étoiles', cartes() == k0 + 1 and dernier(2, 'carte').c.etoiles == 0 and dernier(1, 'question').q == false)
tours(20); cmd(2, '/controler 1'); tours(90); voir('sans réponse après 20 s', cartes() == k0 + 1 and dit(2):find('pas répondu'))
env(1, 'mirage:reponse', 999, true); voir('réponse sans question ignorée', cartes() == k0 + 1)
tours(20); cmd(2, '/controler 1'); aller(1, { x = 180, y = 100 }); C[1].cmds['+mirage_action'](); tours(1); voir('parti trop loin : pas de carte', cartes() == k0 + 1)
aller(1, { x = 10, y = 100 }); tours(8); cmd(2, '/menotter 1'); tours(20); cmd(2, '/controler 1'); voir('menotté : identifié sans son accord', cartes() == k0 + 2 and dernier(2, 'carte').c.menotte)
tours(8); cmd(2, '/menotter 1'); tours(8); cmd(2, '/service'); tours(8)
-- La banque, les factures et la paie
do
  local B, M = S.BANQUE, S.MIRAGE
  voir('grand livre : la somme fait zéro après tous les métiers', livre())
  local c1, c2 = M.comptes(1), M.comptes(2)
  local bk for _, p in ipairs(M.points()) do if p.type == 'banque' then bk = p end end
  B.transferer('l:' .. c1, 'b:' .. c1, B.liquide(c1), 'x'); B.transferer('monde', 'b:' .. c1, 5000, 'essai')
  aller(1, { x = 5000, y = 5000 }); tours(4); local b0 = B.banque(c1); cmd(1, '/banque retrait 100'); voir('guichet refusé loin de la banque', B.banque(c1) == b0)
  aller(1, bk); aller(2, bk); tours(4); cmd(1, '/banque retrait 1000'); voir('retrait', B.liquide(c1) == 1000 and B.banque(c1) == b0 - 1000)
  tours(4); cmd(1, '/banque retrait 99999999'); tours(4); cmd(1, '/banque retrait -50'); tours(4); cmd(1, '/banque retrait nan'); tours(4); cmd(1, '/banque retrait inf'); voir('retraits absurdes refusés', B.liquide(c1) == 1000 and B.banque(c1) == b0 - 1000)
  tours(4); cmd(1, '/banque depot 400'); voir('dépôt', B.liquide(c1) == 600)
  local d0 = B.banque(c2); tours(8); cmd(1, '/virement 2 250'); voir('virement', B.banque(c2) == d0 + 250)
  tours(8); local l0 = B.liquide(c2); cmd(1, '/donner 2 100'); voir('de la main à la main', B.liquide(c2) == l0 + 100 and B.liquide(c1) == 500)
  aller(2, { x = bk.x + 30, y = bk.y }); cmd(1, '/donner 2 100'); voir('donner de loin refusé', B.liquide(c1) == 500); aller(2, bk)
  tours(16); local t0 = M.argent(2); cmd(1, '/facture 2 300 Réparation'); voir('facture : rien ne bouge avant l’accord', M.argent(2) == t0 and dernier(2, 'question').q.titre:find('300'))
  C[2].cmds.mirage_refuser(); tours(1); voir('facture refusée', M.argent(2) == t0)
  tours(16); local a0 = M.argent(1); cmd(1, '/facture 2 300 Réparation'); C[2].cmds['+mirage_action'](); tours(1); voir('facture payée', M.argent(2) == t0 - 300 and M.argent(1) == a0 + 300)
  tours(16); cmd(1, '/facture 2 9999999 vol'); voir('facture énorme refusée', dernier(2, 'question').q == false)
  -- La paie : 10 heures de service de policier, puis le mois change
  kvp['sheures:' .. c1] = nil
  local grade = B.grade(c1, 'police'); voir('débutant : premier grade', grade == 1)
  for _ = 1, 600 do B.compter(c1, 'police') end
  voir('paie prévue : la moitié du mois', B.prevu(c1).brut == 4500 and B.prevu(c1).net == 4050)
  local v0, p0 = B.solde('e:ville'), B.banque(c1); voir('pas de paie avant la fin du mois', #B.verser(c1) == 0 and B.banque(c1) == p0)
  decalage = 40 * 86400
  M.payer_les_mois(1); voir('paie : le net arrive, payé par la ville', B.banque(c1) == p0 + 4050 and B.solde('e:ville') == v0 - 4050)
  M.payer_les_mois(1); voir('jamais deux fois', B.banque(c1) == p0 + 4050 and #B.verser(c1) == 0)
  local f = B.fiches(c1)[1]; voir('fiche : brut, impôt, net', f.brut == 4500 and f.impot == 450 and f.net == 4050 and f.lignes[1].nom == 'Cadet')
  B.nommer(c1, 'police', 3); for _ = 1, 60 do B.compter(c1, 'police') end; voir('le grade change la paie', B.prevu(c1).brut == 750)
  for _ = 1, 5000 do B.compter(c1, 'police') end; voir('heures plafonnées à 40', B.prevu(c1).brut == 30000)
  for _ = 1, 130 do B.compter(c2, nil) end; decalage = 80 * 86400
  B.transferer('e:ville', 'monde', B.solde('e:ville'), 'essai : caisse vide'); p0 = B.banque(c1); local q0 = B.banque(c2)
  M.payer_les_mois(1); M.payer_les_mois(2); voir('caisse vide : payé quand même, avance notée', B.banque(c1) == p0 + 27000 and B.releve('e:ville')[1] ~= nil)
  voir('civil présent : aide de la ville', B.banque(c2) == q0 + 1000)
  B.dotation(); local v = B.solde('e:ville'); B.dotation(); voir('dotation une fois par mois', v >= 50000 and B.solde('e:ville') == v)
  voir('grand livre : toujours zéro', livre())
  kvp['sargent:vieux'] = '7321'; B.ouvrir('vieux'); B.ouvrir('vieux'); voir('ancien compte repris au dollar près, une fois', B.banque('vieux') == 7321 and B.liquide('vieux') == 0)
  decalage = 0
end
-- Le sac, les magasins et les voitures
do
  local M, B, pts = S.MIRAGE, S.BANQUE, S.MIRAGE.points()
  local c1, c2 = M.comptes(1), M.comptes(2)
  local lieux = {}
  for i, t in ipairs({ 'armurerie', 'concession', 'garage', 'vetements' }) do for k = #pts, 1, -1 do if pts[k].type == t then table.remove(pts, k) end end lieux[t] = { type = t, nom = t, x = 9000 + i * 500, y = 9000, z = 3 }; pts[#pts + 1] = lieux[t] end
  local function va(t) aller(1, lieux[t]); tours(6) end
  local function sac(id) local r = {} for _, o in ipairs(M.affaires(id).sac) do r[o.cle] = o.n end return r end
  local function vide() for o, n in pairs(sac(1)) do cmd(1, '/jeter ' .. o .. ' ' .. n); tours(3) end end
  vide(); B.transferer('monde', 'b:' .. c1, 100000, 'essai')
  va('armurerie'); local a = M.argent(1)
  cmd(1, '/acheter pistolet'); tours(4); voir('arme refusée sans permis', M.argent(1) == a and not sac(1).pistolet)
  M.noter_casier(1, 'essai'); cmd(1, '/permis'); tours(8); voir('permis refusé : casier récent', M.argent(1) == a)
  kvp['scasier:' .. c1] = ''; cmd(1, '/permis'); tours(4); voir('permis accordé et payé', M.argent(1) == a - 1500)
  local v = B.solde('e:ville'); a = M.argent(1); cmd(1, '/panier pistolet:1 munitions:2'); tours(4); voir('panier payé d’un coup, taxe à la ville', M.argent(1) == a - 2020 and sac(1).pistolet == 1 and sac(1).munitions == 2 and B.solde('e:ville') == v + 202)
  cmd(1, '/utiliser munitions'); tours(6); voir('munitions gardées sans arme en main', sac(1).munitions == 2)
  cmd(1, '/utiliser pistolet'); tours(6); cmd(1, '/utiliser munitions'); tours(6); voir('munitions chargées', sac(1).munitions == 1 and recu_de(1, 'mirage:arme') == S.OBJETS.pistolet.arme)
  do -- la faim et la soif
    M.nourrir(1, 1000, 1000); local b0 = M.besoins(1); tours(20); local b1 = M.besoins(1)
    voir('la faim et la soif baissent, la soif plus vite', b1.faim < b0.faim and b1.soif < b0.soif and b0.soif - b1.soif > b0.faim - b1.faim)
    voir('les cercles reçoivent les chiffres', recu_de(1, 'mirage:besoins') == math.ceil(b1.faim))
    M.nourrir(1, -100, -100); tours(80); voir('à zéro : on faiblit, le compte ne descend pas plus', M.besoins(1).faim == 0 and M.besoins(1).soif == 0 and (function() for _, r in ipairs(recu) do if r[2] == 'mirage:affaibli' then return true end end end)())
    aller(1, { x = -2274.9, y = -5936.5, z = 2.9 }); tours(6); cmd(1, '/panier eau:1 burger:1'); tours(4); va('armurerie'); cmd(1, '/utiliser eau'); tours(6); cmd(1, '/utiliser burger'); tours(6)
    voir('boire et manger remontent', M.besoins(1).soif > 25 and M.besoins(1).faim > 50 and not sac(1).eau and not sac(1).burger)
    M.nourrir(1, 1000, 0 / 0); voir('jamais plus de 100', M.besoins(1).faim == 100 and M.besoins(1).soif <= 100)
    voir('gardé pour la prochaine fois', (kvp['sbesoins:' .. c1] or ''):find('faim'))
  end
  a = M.argent(1); cmd(1, '/panier gilet:4 batte:9'); tours(4); voir('sac trop lourd : rien n’est payé', M.argent(1) == a and not sac(1).gilet)
  cmd(1, '/panier gilet:-1'); tours(4); cmd(1, '/panier gilet:1 gilet:1'); tours(4); cmd(1, '/panier fusee:1'); tours(4); voir('paniers bizarres refusés', M.argent(1) == a and not sac(1).gilet)
  aller(2, lieux.armurerie); cmd(1, '/offrir 2 pistolet 1'); tours(6); voir('arme donnée, retirée de la main', sac(2).pistolet == 1 and not sac(1).pistolet and recu_de(1, 'mirage:arme') == false)
  aller(2, { x = 0, y = 0 }); cmd(1, '/offrir 2 munitions 1'); tours(6); voir('donner de loin refusé', sac(1).munitions == 1)
  S.exports['mirage-online']:payer_habits(1, 3); voir('habits payés', M.argent(1) == a - 240)
  -- Les voitures
  va('concession'); a = M.argent(1); cmd(1, '/auto acheter buggy'); tours(6); local g = M.affaires(1).autos
  voir('voiture achetée, plaque unique', #g == 1 and M.argent(1) == a - 14000 and #g[1].plaque == 7 and kvp['splaque:' .. g[1].plaque] == c1)
  cmd(1, '/auto sortir 1'); tours(6); voir('sortir ailleurs qu’au garage refusé', M.affaires(1).autos[1].etat == 'garage')
  va('garage'); S.GetEntityType = function(n) return autos[n] and 2 or 1 end; S.DoesEntityExist = function(n) return autos[n] ~= nil end; S.GetEntityModel = function(n) return autos[n] and autos[n].modele end
  local buggy = 0x10B562DEC1E138AA
  autos[70] = { x = lieux.garage.x, y = 9000, modele = 5 }; autos[71] = { x = lieux.garage.x, y = 9000, modele = buggy }
  env(1, 'auto:cree', 71); voir('triche : véhicule jamais demandé', M.affaires(1).autos[1].etat == 'garage')
  C[1].CreateVehicle = function() return 70 end; cmd(1, '/auto sortir 1'); tours(30); voir('triche : mauvais modèle refusé', M.affaires(1).autos[1].etat == 'garage')
  tours(100); C[1].CreateVehicle = function() autos[71] = autos[71] or { x = lieux.garage.x, y = 9000, modele = buggy } return 71 end; cmd(1, '/auto sortir 1'); tours(30); voir('voiture sortie', M.affaires(1).autos[1].etat == 'dehors' and M.proprietaire(71) == M.nom(1))
  cmd(1, '/auto sortir 1'); tours(30); voir('pas deux fois', autos[71] ~= nil)
  autos[71].x = 0; cmd(1, '/auto ranger 1'); tours(6); voir('ranger de loin refusé', M.affaires(1).autos[1].etat == 'dehors')
  autos[71].x = lieux.garage.x; cmd(1, '/auto ranger 1'); tours(6); voir('rangée', M.affaires(1).autos[1].etat == 'garage' and not autos[71])
  autos[71] = { x = lieux.garage.x, y = 9000, modele = buggy }; cmd(1, '/auto sortir 1'); tours(30); autos[71] = nil; lancer(S, 'entityRemoved', 1, 71, 1, 2, 'x'); voir('détruite : fourrière', M.affaires(1).autos[1].etat == 'fourriere')
  a = M.argent(1); autos[71] = { x = lieux.garage.x, y = 9000, modele = buggy }; cmd(1, '/auto sortir 1'); tours(30); voir('fourrière payée 300 $', M.argent(1) == a - 300 and M.affaires(1).autos[1].etat == 'dehors')
  lancer(S, 'entityRemoved', 1, 71, 1, 2, 'expired'); voir('retirée par le serveur : au garage, sans fourrière', M.affaires(1).autos[1].etat == 'garage')
  tours(8); C[1].NetworkGetNetworkIdFromEntity = function() return 0 end; cmd(1, '/auto sortir 1'); tours(60); voir('pas encore conduite : déjà dehors', M.affaires(1).autos[1].etat == 'dehors')
  tours(100); recu = {}; cmd(1, '/auto sortir 1'); tours(6); local deux = false; for _, r in ipairs(recu) do if r[2] == 'auto:creer' then deux = true end end; voir('jamais deux fois la même, même 30 s après', not deux)
  tours(8); cmd(1, '/auto ranger 1'); tours(8); voir('rangée sans avoir été conduite', M.affaires(1).autos[1].etat == 'garage' and not autos[71])
  C[1].NetworkGetNetworkIdFromEntity = function(v) return v end; tours(8); cmd(1, '/auto sortir 1'); tours(30); voir('et ressortie', M.affaires(1).autos[1].etat == 'dehors')
  local garde_sac, garde_auto = kvp['ssac:' .. c1], kvp['sautos:' .. c1]; voir('tout est gardé', garde_sac:find('munitions') and garde_auto:find(g[1].plaque))
  voir('grand livre après les achats', livre())
  for _, t in ipairs({ 'armurerie', 'concession', 'garage', 'vetements' }) do for k = #pts, 1, -1 do if pts[k].type == t then table.remove(pts, k) end end end
end
-- Où l'on arrive : la première fois au hasard, ensuite là où l'on a quitté
do
  local function lieu() return recu_de(1, 'perso:lieu') end
  local vrais = S.LIEUX; S.LIEUX = { { x = 10, y = 10, z = 3 }, { x = 900, y = 900, z = 3 } }
  aller(1, { x = 1500, y = 700, z = 12 }); tours(24); lancer(S, 'playerDropped', 1)
  local g = json.decode(kvp['slieu:l1:1']); voir('le lieu est gardé en partant', g.x == 1500 and g.y == 700)
  env(1, 'perso:demande'); local _, _, _, d1 = recu_de(1, 'perso:liste'); env(2, 'perso:demande'); local _, _, _, d2 = recu_de(2, 'perso:liste')
  voir('deux joueurs, deux décors pour choisir', d1 and d2 and d1.x ~= d2.x)
  tours(8); env(1, 'perso:jouer', 1); voir('retour là où l’on a quitté', lieu().x == 1500 and lieu().z == 12)
  aller(1, { x = 0, y = 0 }); tours(24); lancer(S, 'playerDropped', 1); voir('position inconnue : l’ancienne reste', json.decode(kvp['slieu:l1:1']).x == 1500)
  aller(1, { x = 200, y = 0, z = 900 }); env(1, 'perso:demande'); tours(8); env(1, 'perso:jouer', 1); tours(24); lancer(S, 'playerDropped', 1); voir('en plein ciel : l’ancienne reste', json.decode(kvp['slieu:l1:1']).x == 1500)
  aller(1, { x = 10, y = 100 }); env(1, 'perso:demande'); tours(8); env(1, 'perso:jouer', 1); tours(8); S.LIEUX = vrais
end
-- Le téléphone : numéro, messages, contacts, appels, virement, urgences
do
  local M, B = S.MIRAGE, S.BANQUE
  local function tel(i, q, ...) temps = temps + 5000; C[i].TriggerServerEvent('tel:' .. q, ...) end
  local function don(i) tel(i, 'demande') local v for _, m in ipairs(nui[i]) do if m.type == 'tel_donnees' then v = m.d end end return v end
  local n1, n2 = don(1).numero, don(2).numero
  voir('un numéro chacun, toujours le même', n1:match('^55%d%-%d%d%d%d$') and n1 ~= n2 and don(1).numero == n1)
  tel(1, 'sms', n2, '  Salut <b>toi</b>  '); voir('message reçu tel quel', don(2).fils[1].num == n1 and don(2).fils[1].l[1].t == 'Salut <b>toi</b>' and don(2).fils[1].non_lus == 1)
  voir('avis à l’écran', dernier(2, 'tel_notif').d.num == n1); tel(2, 'lu', n1); voir('lu', don(2).fils[1].non_lus == 0)
  local avant = #don(2).fils[1].l; C[1].TriggerServerEvent('tel:sms', n2, 'a'); C[1].TriggerServerEvent('tel:sms', n2, 'b'); voir('pas de rafale', #don(2).fils[1].l == avant + 1)
  for _, x in ipairs({ '555-000', n1, 5, 'solde:l1', false }) do tel(1, 'sms', x, 'non') end; tel(1, 'sms', n2, ('é'):rep(900)); tel(1, 'sms', n2, '   '); voir('messages impossibles refusés', #don(2).fils[1].l == avant + 1 and #don(1).fils == 1)
  tel(1, 'sms', n2, ('é'):rep(240)); for _ = 1, 45 do tel(1, 'sms', n2, 'x') end; voir('40 messages gardés au plus', #don(2).fils[1].l == 40)
  voir('place inconnue : rien ne part', (function() local a = joueurs[1].x local b = joueurs[1].y joueurs[1].x, joueurs[1].y = 0, 0 tel(1, 'sms', n2, '', true) joueurs[1].x, joueurs[1].y = a, b return don(2).fils[1].l[40].lieu == nil end)())
  aller(1, { x = 120.0, y = -340.0, z = 5.0 }); tel(1, 'sms', n2, '', true); voir('ma position', type(don(2).fils[1].l[40].lieu.x) == 'number')
  tel(1, 'contact', 'garder', n2, 'Zed'); voir('contact gardé', don(1).contacts[1].nom == 'Zed'); tel(1, 'contact', 'garder', '555-xxxx', 'Faux'); voir('faux numéro refusé', #don(1).contacts == 1)
  tel(1, 'appeler', n2); voir('ça sonne', dernier(1, 'tel_appel').d.etat == 'sonne' and dernier(2, 'tel_appel').d.etat == 'recu' and dernier(1, 'tel_appel').d.nom == 'Zed')
  tel(1, 'decrocher'); voir('on ne décroche pas son propre appel', dernier(1, 'tel_appel').d.etat == 'sonne')
  tel(2, 'decrocher'); voir('ils se parlent', dernier(1, 'tel_appel').d.avec == 2 and dernier(2, 'tel_appel').d.avec == 1); tel(1, 'raccrocher'); voir('raccroché, noté des deux côtés', dernier(2, 'tel_appel').d.etat == 'fini' and don(2).appels[1].sens == 'entrant' and don(1).appels[1].sens == 'sortant')
  tel(1, 'appeler', n2); tel(2, 'raccrocher'); voir('refusé : appel manqué', don(2).appels[1].sens == 'manque')
  local b1, b2 = B.banque(M.comptes(1)), B.banque(M.comptes(2))
  tel(1, 'virement', n2, 10); voir('virement', B.banque(M.comptes(1)) == b1 - 10 and B.banque(M.comptes(2)) == b2 + 10)
  for _, x in ipairs({ -5, 0, 0 / 0, 1e12, b1 * 2, 'tout' }) do tel(1, 'virement', n2, x) end; tel(1, 'virement', n1, 5); voir('virements impossibles refusés', B.banque(M.comptes(1)) == b1 - 10 and livre())
  tel(1, 'urgence', 'police', 'Au vol'); tel(1, 'urgence', 'mirage', 'x'); voir('urgence sans policier : dit', dernier(1, 'note').texte:find('policier'))
  clic(1, 'tel', { quoi = 'argent', a = 5 }); voir('l’écran ne demande que ce qui est prévu', B.banque(M.comptes(1)) == b1 - 10)
  C[1].cmds.mirage_tel(); voir('sorti : on peut marcher', dernier(1, 'tel').oui and C[1].focus == false); clic(1, 'tel_ecrit', { oui = true }); voir('on écrit', C[1].focus == true)
  C[1].cmds.mirage_pause(); voir('Échap le range', dernier(1, 'tel').oui == false and C[1].focus == false)
  clic(1, 'aller_a', { x = 5, y = 5, nom = 'Ici' }); voir('trajet', dernier(1, 'trajet').but.nom == 'Ici'); clic(1, 'aller_a', {}); voir('trajet arrêté', dernier(1, 'trajet').but == false)
end
-- L'embauche : candidature, entretien face à face, contrat, grades, renvoi, démission
do
  local M, B = S.MIRAGE, S.BANQUE
  local function emp(i, q, ...) temps = temps + 5000; C[i].TriggerServerEvent('emploi:' .. q, ...) end
  local function don(i) emp(i, 'demande') return dernier(i, 'emploi_donnees').d end
  local function offre(i, m) for _, o in ipairs(don(i).offres) do if o.cle == m then return o end end end
  for i = 1, 2 do if M.en_service(i) then M.finir_service(i) end M.changer_metier(i, 'civil') end
  local n1, n2 = M.numero(M.comptes(1)), M.numero(M.comptes(2))
  aller(1, { x = 5000, y = 5000 }); aller(2, { x = 5000, y = 5003 })
  emp(2, 'postuler', 'pompier', 'x'); voir('sans patron : il faut aller sur place', M.metier(2) == 'civil')
  aller(2, SV.pompier); emp(2, 'postuler', 'pompier', 'x'); voir('sans patron : embauché sur place, premier grade', M.metier(2) == 'pompier' and B.grade(M.comptes(2), 'pompier') == 1)
  emp(2, 'partir'); voir('démission', M.metier(2) == 'civil')
  cmd(2, '/patron 2 police'); voir('un joueur ne se nomme pas patron', M.metier(2) == 'civil')
  S.ExecutePlayerCommand(0, '/patron 1 police'); voir('patron nommé', M.metier(1) == 'police' and don(1).equipe.patron and offre(2, 'police').entretien and don(2).equipe == nil)
  emp(1, 'ouvrir', false); emp(2, 'postuler', 'police', 'Bonjour'); voir('recrutement fermé', offre(2, 'police').demande == nil); emp(1, 'ouvrir', true)
  aller(2, SV.police); cmd(2, '/service police'); voir('pas de service sans contrat', M.metier(2) == 'civil' and not M.en_service(2)); voir('la candidature est partie', offre(2, 'police').demande == 'attente' and #don(1).equipe.candidats == 1)
  voir('aucune licence à l’écran', not json.encode(don(1)):find('"l2"') and don(1).equipe.candidats[1].num == n2)
  emp(2, 'convoquer', n2); emp(2, 'contrat', 1); emp(2, 'grade', n1, 1); emp(2, 'commencer', n2); voir('un candidat ne décide de rien', offre(2, 'police').demande == 'attente' and M.metier(2) == 'civil' and B.grade(M.comptes(1), 'police') == 5)
  emp(1, 'convoquer', n2); voir('convoqué par message', offre(2, 'police').demande == 'convoque' and dernier(2, 'tel_notif').d.texte:find('rendez'))
  aller(1, { x = 0.5, y = 900 }); emp(1, 'commencer', n2); voir('entretien : il faut être ensemble', dernier(1, 'emploi_entretien') == nil)
  aller(1, SV.police); emp(1, 'commencer', n2); local e = dernier(1, 'emploi_entretien').d; voir('entretien commencé', e and #e.questions == 5)
  emp(1, 'poser', 4); voir('la question est montrée', dernier(2, 'tel_notif').d.texte == e.questions[4].t)
  emp(1, 'contrat', 1); voir('pas de contrat sans avoir tout noté', not dernier(2, 'question') or not dernier(2, 'question').q)
  for i = 1, 5 do emp(1, 'noter', i, 9); emp(1, 'noter', i, 4) end; emp(1, 'contrat', 5); voir('pas de grade égal au sien', M.metier(2) == 'civil')
  local function signer(oui) local q for k = #recu, 1, -1 do if recu[k][1] == 2 and recu[k][2] == 'mirage-ui:question' and type(recu[k][3]) == 'table' then q = recu[k][3] break end end env(2, 'mirage:reponse', q.n, oui) return q end
  emp(1, 'contrat', 2); local q = signer(false); voir('contrat clair, refusé', q.titre == 'Contrat de travail' and q.texte:find('12 000') and M.metier(2) == 'civil')
  emp(1, 'contrat', 2); signer(true); voir('contrat signé : agent', M.metier(2) == 'police' and B.grade(M.comptes(2), 'police') == 2 and #don(1).equipe.gens == 2 and #don(1).equipe.candidats == 0)
  emp(2, 'grade', n1, 1); emp(2, 'grade', n2, 4); voir('un agent ne change aucun grade', B.grade(M.comptes(1), 'police') == 5 and B.grade(M.comptes(2), 'police') == 2)
  emp(1, 'grade', n2, 3); voir('promu sergent : il recrute', don(2).equipe and not don(2).equipe.patron); emp(2, 'grade', n1, 0); voir('un sergent ne renvoie pas le patron', M.metier(1) == 'police')
  emp(1, 'grade', n2, 1.5); emp(1, 'grade', n2, 0 / 0); emp(1, 'grade', n2, 5); voir('grades impossibles refusés', B.grade(M.comptes(2), 'police') == 3)
  cmd(2, '/service'); voir('en service', M.en_service(2) == 'police'); emp(1, 'grade', n2, 0); voir('renvoyé : service fini, civil', not M.en_service(2) and M.metier(2) == 'civil' and don(2).equipe == nil)
  emp(1, 'partir'); voir('patron parti : la ville embauche de nouveau', M.metier(1) == 'civil' and not offre(2, 'police').entretien); voir('grand livre juste après tout ça', livre())
end
-- Les missions : valise, braquage, duel, bagarre
do
  local M, B = S.MIRAGE, S.BANQUE
  local annule = 0; S.CancelEvent = function() annule = annule + 1 end
  local vie = { 200, 200 }; S.GetEntityHealth = function(p) return vie[p] or 200 end
  local function ev(i, q, ...) C[i].TriggerServerEvent('mission:' .. q, ...) end
  local function main(i, h) lancer(S, 'playerWeaponChanged', i, i, h) end
  local function coup(a, v) annule = 0; lancer(S, 'weaponDamageEvent', a, a, { hitGlobalId = v, hitGlobalIds = { v } }) return annule == 0 end
  local function mort(v, t) lancer(S, 'playerDied', v, v, t, 0) end
  local function rep(i, oui) for k = #recu, 1, -1 do if recu[k][1] == i and recu[k][2] == 'mirage-ui:question' and type(recu[k][3]) == 'table' then return env(i, 'mirage:reponse', recu[k][3].n, oui) end end end
  local function lib() for i = 1, 2 do if M.en_service(i) then M.finir_service(i) end M.changer_metier(i, 'civil') M.effacer_etoiles(i) main(i, '0x0000000000000000') end end
  lib(); temps = temps + 3600 * 1000
  local z = { x = 3000, y = 3000, z = 3 }
  aller(1, z); aller(2, { x = 3002, y = 3000, z = 3 })
  -- la valise
  local n0 = #recu; cmd(1, '/valise'); M.SUITE.valise(1, { { x = 3100, y = 3000, z = 3 }, { x = 3150, y = 3000, z = 3 }, { x = 3700, y = 3000, z = 3 } })
  local v = recu_de(1, 'mission:valise'); voir('valise lancée, but loin', v.x == 3100 and v.but.x == 3700 and v.prime == 400); voir('les autres sont invités', recu_de(2, 'mirage-ui:question').titre:find('valise'))
  ev(1, 'valise:prendre'); voir('triche : valise prise de loin refusée', recu_de(1, 'mission:valise').porteur == false)
  rep(2, true); voir('à deux, grosse prime', recu_de(2, 'mission:valise').prime == 2500)
  aller(1, { x = 3101, y = 3000, z = 3 }); ev(1, 'valise:prendre'); voir('valise prise', recu_de(2, 'mission:valise').porteur == 1); aller(2, { x = 3101, y = 3001, z = 3 }); ev(2, 'valise:prendre'); voir('une seule personne la porte', recu_de(2, 'mission:valise').porteur == 1)
  aller(1, { x = 3300, y = 3000, z = 3 }); tours(4); local l1 = B.liquide(M.comptes(1)); mort(1, 2); voir('tué pour la valise : elle tombe là, sans vol ni étoile', recu_de(2, 'mission:valise').porteur == false and math.abs(recu_de(2, 'mission:valise').x - 3300) < 1 and M.etoiles(2) == 0 and B.liquide(M.comptes(1)) == l1)
  aller(2, { x = 3300, y = 3001, z = 3 }); ev(2, 'valise:prendre'); local b2 = B.banque(M.comptes(2)); aller(2, { x = 3695, y = 3000, z = 3 }); tours(8); voir('valise livrée, payée une fois', B.banque(M.comptes(2)) == b2 + 2500 and recu_de(1, 'mission:valise') == false and livre())
  cmd(2, '/valise'); voir('pas deux valises de suite', recu_de(2, 'chat:addMessage').args[2]:find('prochaine'))
  -- le braquage
  local sup; for _, p in ipairs(M.points()) do if p.type == 'boutique' then sup = p break end end
  aller(1, sup); cmd(1, '/braquer'); voir('braquage : il faut une arme', recu_de(1, 'mission:braquage') == nil); main(1, '0x1234'); B.transferer('monde', 'e:commerce', 5000, 'essai'); local l, c = B.liquide(M.comptes(1)), B.solde('e:commerce')
  cmd(1, '/braquer'); voir('braquage lancé, recherché', recu_de(1, 'mission:braquage').reste == 60 and M.etoiles(1) == 2); tours(16); voir('rien avant la fin', B.liquide(M.comptes(1)) == l); temps = temps + 61000; tours(8); local g = B.liquide(M.comptes(1)) - l; voir('caisse prise au commerce, en liquide', g >= 233 and g <= 433 and B.solde('e:commerce') == c - g and livre())
  cmd(1, '/braquer'); voir('pas deux fois la même caisse', B.liquide(M.comptes(1)) == l + g and recu_de(1, 'chat:addMessage').args[2]:find('vide')); temps = temps + 1900 * 1000; M.effacer_etoiles(1); cmd(1, '/braquer'); aller(1, z); tours(8); voir('partir : raté', recu_de(1, 'mission:braquage') == false)
  -- le duel
  lib(); aller(1, z); aller(2, { x = 3002, y = 3000, z = 3 }); B.transferer('monde', 'l:' .. M.comptes(1), 1000, 'essai'); B.transferer('monde', 'l:' .. M.comptes(2), 1000, 'essai')
  for _, x in ipairs({ '1 5', '2 -5', '2 nan', '9 5', '2 99999' }) do temps = temps + 40000; cmd(1, '/duel ' .. x) end; voir('duels impossibles refusés', recu_de(1, 'mission:duel') == nil)
  temps = temps + 40000; cmd(1, '/duel 2 500'); rep(2, false); voir('duel refusé', recu_de(1, 'mission:duel') == nil); temps = temps + 40000; cmd(1, '/duel 2 500'); rep(2, true); voir('duel accepté', recu_de(1, 'mission:duel').contre == M.nom(2) and recu_de(2, 'mission:duel'))
  voir('pas de coup avant le départ', not coup(1, 2)); temps = temps + 5000; voir('coups de poing permis', coup(1, 2)); main(1, '0x1234'); voir('pas d’arme en duel', not coup(1, 2)); main(1, '0x0000000000000000'); voir('un duelliste ne frappe pas les autres, ni l’inverse', not coup(1, 3) and not coup(3, 2) and coup(3, 4))
  local x1, x2 = B.liquide(M.comptes(1)), B.liquide(M.comptes(2)); tours(4); mort(2, 1); voir('le gagnant prend la mise, rien d’autre', B.liquide(M.comptes(1)) == x1 + 500 and B.liquide(M.comptes(2)) == x2 - 500 and M.etoiles(1) == 0 and livre())
  temps = temps + 40000; cmd(2, '/duel 1 100'); rep(1, true); tours(8); x1 = B.liquide(M.comptes(1)); aller(2, { x = 3200, y = 3000, z = 3 }); tours(8); voir('fuir, c’est perdre', B.liquide(M.comptes(1)) == x1 + 100); temps = temps + 10000
  local e = M.etoiles(1); mort(2, 1); voir('hors duel : la loi revient', M.etoiles(1) == e + 1); M.effacer_etoiles(1)
  -- la bagarre
  temps = temps + 600 * 1000; aller(1, z); cmd(1, '/bagarre'); M.SUITE.bagarre(1, { { x = 3300, y = 3000, z = 3 } }); local b1 = B.banque(M.comptes(1)); ev(1, 'bagarre:fini'); voir('triche : bagarre finie de loin refusée', B.banque(M.comptes(1)) == b1)
  aller(1, { x = 3301, y = 3000, z = 3 }); tours(8); ev(1, 'bagarre:fini'); voir('triche : trop vite refusé', B.banque(M.comptes(1)) == b1); temps = temps + 15000; ev(1, 'bagarre:fini'); ev(1, 'bagarre:fini'); voir('bagarre payée une fois', B.banque(M.comptes(1)) == b1 + 300 and livre())
  cmd(1, '/bagarre'); voir('pas deux bagarres de suite', recu_de(1, 'mission:bagarre') == false)
  env(1, 'mirage:menu:demande'); temps = temps + 1000; env(1, 'mirage:menu:demande'); voir('le menu montre les missions', recu_de(1, 'mirage:menu').missions.prime.valise == 2500); lib()
end
-- Le pont vers les autres ressources (mirage-online/pont.lua)
do
  local X, vu = {}, nil
  S.exports = function(n, f) X[n] = f end; charger(S, 'mirage-online/pont.lua')
  S.AddEventHandler('mirage:app:action', function(id, cle, action, valeur, champs) vu = { id, cle, action, valeur, champs } end)
  voir('pont : appli mal nommée refusée', X.appli({ cle = 'a b' }) == false)
  X.appli({ cle = 'banc', nom = 'Banc', icone = 'M0 0h1z' }); voir('pont : l’appli arrive au téléphone', dernier(1, 'tel_applis').liste[1].cle == 'banc')
  temps = temps + 1000; clic(1, 'app', { cle = 'banc', action = 'ouvrir', valeur = 4, champs = { prix = '12' } }); voir('pont : un clic arrive au serveur', vu[1] == 1 and vu[2] == 'banc' and vu[4] == 4 and vu[5].prix == '12')
  vu = nil; temps = temps + 1000; clic(1, 'app', { cle = 'inconnue', action = 'x' }); voir('pont : appli inconnue ignorée', vu == nil)
  temps = temps + 1000; env(1, 'mirage:app', 'banc', 'x', {}, { a = {}, b = ('z'):rep(900) }); voir('pont : valeurs nettoyées', vu[4] == nil and vu[5].a == nil and #vu[5].b == 300)
  X.montrer(1, 'banc', { titre = 'T', blocs = {} }); voir('pont : la page arrive', dernier(1, 'tel_page').p.titre == 'T')
  local a, c = X.argent(1), X.caisse('e:banc'); voir('pont : payer', a > 10 and X.payer(1, 'e:banc', 10, 'Banc') and X.argent(1) == a - 10 and X.caisse('e:banc') == c + 10)
  voir('pont : montants faux refusés', not X.payer(1, 'e:banc', -5) and not X.payer(1, 'e:banc', 1e12) and not X.gagner(1, 'e:banc', 'x') and X.argent(1) == a - 10)
  voir('pont : gagner', X.gagner(1, 'e:banc', 10, 'Banc') and X.argent(1) == a and livre())
end
-- Le taxi
do
  charger(S, 'mirage-online/taxi.lua'); for _, c in ipairs(C) do charger(c, 'mirage-online/taxi_client.lua') end
  local M, B, sieges = S.MIRAGE, S.BANQUE, { [1] = 50 }
  local avant = S.GetVehiclePedIsIn
  S.GetVehiclePedIsIn = function(p) return sieges[p] or 0 end
  local function course(i) for k = #recu, 1, -1 do if recu[k][1] == i and recu[k][2] == 'taxi:course' then return recu[k][3] end end end
  local function rep(i, oui) local q for k = #recu, 1, -1 do if recu[k][1] == i and recu[k][2] == 'mirage-ui:question' then q = recu[k][3] break end end env(i, 'mirage:reponse', q.n, oui) end
  local function app(i, a) temps = temps + 9000; env(i, 'mirage:app', 'taxi', a) end
  M.changer_metier(1, 'taxi'); aller(1, S.SERVICES.taxi); temps = temps + 5000; cmd(1, '/service taxi'); voir('taxi : prise de service', M.en_service(1) == 'taxi')
  temps = temps + 5000; cmd(1, '/taxi'); tours(12); local c = course(1); voir('taxi : un client attend', c and c.etape == 'prise' and c.depart)
  env(1, 'taxi:arrive'); temps = temps + 3000; env(1, 'taxi:monter'); voir('taxi : monter de loin refusé', course(1).etape == 'prise')
  aller(1, c.depart); temps = temps + 3000; env(1, 'taxi:monter'); tours(4); c = course(1); voir('taxi : la destination arrive', c.etape == 'route' and c.but and c.prix > 12)
  local a = M.argent(1); aller(1, c.but); env(1, 'taxi:arrive'); voir('taxi : arrivé trop vite refusé', M.argent(1) == a)
  temps = temps + 120000; env(1, 'taxi:arrive'); voir('taxi : course payée une fois', M.argent(1) > a and livre()); a = M.argent(1); temps = temps + 3000; env(1, 'taxi:arrive'); voir('taxi : pas deux fois', M.argent(1) == a)
  temps = temps + 5000; cmd(1, '/taxi stop'); tours(4)
  -- un vrai joueur appelle
  aller(2, { x = 100, y = 100, z = 3 }); app(2, 'ouvrir'); voir('taxi : l’appli s’ouvre', dernier(2, 'tel_page').p.titre == 'Taxi')
  app(2, 'appeler'); rep(1, true); tours(4); c = course(1); voir('taxi : appel accepté', c and c.quoi == 'joueur' and c.depart.x == 100)
  aller(1, { x = 101, y = 100, z = 3 }); sieges[2] = 50; tours(8); voir('taxi : le compteur démarre', course(1).etape == 'route')
  for i = 1, 10 do aller(1, { x = 101 + i * 40, y = 100, z = 3 }); aller(2, { x = 100 + i * 40, y = 100, z = 3 }); tours(4) end
  c = course(1); voir('taxi : le compteur suit le trajet', c.prix >= 40 and c.prix <= 52)
  aller(1, { x = 9000, y = 100, z = 3 }); aller(2, { x = 9000, y = 100, z = 3 }); tours(5); voir('taxi : téléportation non comptée', course(1).prix <= 60)
  local a2 = M.argent(2); a = M.argent(1); temps = temps + 5000; env(1, 'taxi:note'); rep(2, true); voir('taxi : le client paie', M.argent(2) < a2 and M.argent(1) > a and livre())
  tours(3); voir('taxi : course finie', course(1) == false or course(1).quoi == 'pnj'); temps = temps + 5000; cmd(1, '/taxi stop')
  app(2, 'appeler'); rep(1, true); tours(8); a2 = M.argent(2); temps = temps + 5000; env(1, 'taxi:note'); app(2, 'annuler'); rep(2, true); voir('taxi : annuler au moment de payer refusé', M.argent(2) < a2); tours(3); temps = temps + 5000; cmd(1, '/taxi stop'); sieges[2] = nil
  app(2, 'appeler'); rep(1, true); tours(4); app(2, 'annuler'); voir('taxi : le client annule', course(1) == false)
  temps = temps + 5000; cmd(1, '/service'); M.changer_metier(1, 'civil'); S.GetVehiclePedIsIn = avant; tours(4)
end
-- La même carte dans les deux écrans
for _, f in ipairs({ 'carte.js', 'carte.css' }) do
  local function lis(x) local h = assert(io.open(x .. '/html/' .. f, 'rb')); local t = h:read('a'); h:close(); return t end
  voir('même ' .. f .. ' dans mirage-perso et mirage-ui', lis('mirage-perso') == lis('mirage-ui'))
end
-- Un personnage d'avant les cartes
kvp['sperso:l1:3'] = json.encode({ nom = 'Ancien', profil = S.NEUF('m') }); lancer(S, 'playerDropped', 1); env(1, 'perso:demande')
env(1, 'perso:jouer', 3); voir('ancien personnage : pas sans identité', S.MIRAGE.nom(1) ~= 'Ancien'); tours(4)
ok, l = garde(3, ID('Ancien', 'Joueur'), S.NEUF('m')); voir('ancien personnage : sa carte est faite', ok and l[3].carte.numero)
env(1, 'perso:jouer', 2); voir('le deuxième a son propre compte', S.MIRAGE.argent(1) == 2500 and S.MIRAGE.nom(1) == 'Zoé Lam'); tours(4)
env(1, 'perso:effacer', 2); voir('on n’efface pas celui avec qui on joue', kvp['sperso:l1:2'] ~= ''); tours(4)
env(1, 'perso:effacer', 1); voir('effacé, photo comprise', kvp['sperso:l1:1'] == '' and kvp['sphoto:l1:1'] == ''); tours(4)
lancer(S, 'playerDropped', 1); env(1, 'perso:demande'); voir('retrouvé au retour', recu_de(1, 'perso:liste')[2].nom == 'Zoé Lam' and recu_de(1, 'perso:liste')[1] == false)
lancer(S, 'playerDropped', 2, 'timed out'); voir('départ annoncé', dernier(1, 'ligne').texte:find('perdu la connexion'))
voir('grand livre : zéro à la fin de tout', livre())
print(n .. ' vérifications passées')
