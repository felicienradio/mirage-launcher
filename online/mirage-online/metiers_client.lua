-- Policier, éboueur, pompier, côté joueur : véhicules, tenues, sacs, flammes, jet d'eau, menottes, suspects.
-- Rien n'est décidé ici : le serveur (metiers_serveur.lua) dit ce qui se passe, et vérifie ce que ce jeu lui dit.
local service, vehicule = nil, 0
local appuie, action_en_cours = false, nil
local FX = 'core'

local function essai(nom, ...)
    local f = _G[nom]
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end
local function vrai(v) return v == true or v == 1 end
local function dire(t) TriggerEvent('chat:addMessage', { args = { 'Mirage', t } }) end
local function ici() return essai('GetEntityCoords', PlayerPedId()) end
local function loin(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
local function sol(x, y, z)
    local ok, trouve, h = pcall(GetGroundZFor_3dCoord, x, y, (z or 5) + 4.0)
    return ok and trouve and h or z or 3.0
end
local function devant(m)
    local p, h = ici(), GetEntityHeading(PlayerPedId())
    return p.x - math.sin(h) * m, p.y + math.cos(h) * m, p.z, h
end
local function a_pied() return not vrai(essai('IsPedInAnyVehicle', PlayerPedId(), false, false, false)) end
local function anim(d, clip, duree, drapeau)
    CreateThread(function()
        RequestAnimDict(d)
        for _ = 1, 30 do if HasAnimDictLoaded(d) then break end Wait(50) end
        essai('TaskPlayAnim', PlayerPedId(), d, clip or 'base', 8.0, -8.0, duree or -1, drapeau or 0)
    end)
end
local function mission(m) TriggerEvent('mirage-ui:mission', m) end

-- ---------------------------------------------------------------- repères sur la carte
local reperes = {}
local function repere(cle, p, nom)
    if reperes[cle] then pcall(RemoveBlip, reperes[cle]) reperes[cle] = nil end
    TriggerEvent('mirage-ui:repere', cle, p and { x = p.x, y = p.y, z = p.z, nom = nom } or nil)
    if not p then return end
    local ok, b = pcall(BlipAddForCoords, GetHashKey('blip_style_objective'), p.x, p.y, p.z)
    if not (ok and b and b ~= 0) then ok, b = pcall(BlipAddForCoords, GetHashKey('blip_style_buddy'), p.x, p.y, p.z) end
    if ok and b and b ~= 0 then
        reperes[cle] = b
        pcall(SetBlipCustomName, b, nom)
        pcall(SetBlipInLegend, b, true)
    end
end
RegisterNetEvent('metier:alerte', function(titre, texte, p)
    TriggerEvent('mirage-ui:alerte', { titre = titre, texte = texte })
    repere('alerte', p, titre)
end)

-- Des points au bord des routes autour d'un centre, pour le serveur.
RegisterNetEvent('metier:lieux?', function(quoi, c, min, max, combien)
    CreateThread(function()
        local t = {}
        for i = 1, 160 do
            local a, r = math.random() * 6.283, min + math.random() * (max - min)
            local ok, trouve, v, h = pcall(GetClosestVehicleNodeWithHeading, vector3(c.x + math.cos(a) * r, c.y + math.sin(a) * r, c.z), Citizen.PointerValueVector(), Citizen.PointerValueFloat(), 1, 3.0, false)
            if ok and vrai(trouve) and v and v.x ~= 0 then
                -- Le bord que le jeu connaît (de 2 à 10 m selon la rue), et un mètre de plus : le trottoir, jamais une maison.
                local okb, bord, b = pcall(GetPositionBySideOfRoad, v, 0, Citizen.PointerValueVector())
                local ecart = okb and vrai(bord) and b and loin(b, v) or 0
                if ecart > 0.5 and ecart < 15 then
                    local k = (ecart + 1.0) / ecart
                    t[#t + 1] = { x = v.x + (b.x - v.x) * k, y = v.y + (b.y - v.y) * k, z = b.z }
                else
                    h = tonumber(h) or 0.0
                    t[#t + 1] = { x = v.x + math.cos(h) * 4.0, y = v.y + math.sin(h) * 4.0, z = v.z }
                end
                if #t >= combien * 5 then break end
            end
            if i % 20 == 0 then Wait(0) end
        end
        TriggerServerEvent('metier:lieux', quoi, t)
    end)
end)

OUTILS = { essai = essai, vrai = vrai, ici = ici, loin = loin, sol = sol, repere = repere } -- pour missions_client.lua

-- ---------------------------------------------------------------- service, tenue, véhicule
RegisterNetEvent('metier:service', function(q)
    q = q or nil
    if q == service then return end
    local avant = service
    service = q
    if q then
        local s = SERVICES[q]
        local homme = vrai(essai('IsPedMale', PlayerPedId()))
        TriggerEvent('mirage-perso:tenue', homme and s.tenue.h or s.tenue.f or nil)
        if s.armes then
            SetTimeout(4000, function()
                if service ~= q then return end
                for _, a in ipairs(s.armes) do essai('GiveWeaponToPed', PlayerPedId(), a, 60) end
                essai('SetCurrentPedWeapon', PlayerPedId(), 0x5595784F, true)
            end)
        end
    else
        if avant and SERVICES[avant].armes then for _, a in ipairs(SERVICES[avant].armes) do essai('RemoveWeaponFromPed', PlayerPedId(), a) end end
        if avant then TriggerEvent('mirage-perso:tenue', nil) end
        repere('alerte')
        repere('garage')
        mission(nil)
    end
end)

-- Un seul véhicule de service : l'ancien part avant que le nouveau n'arrive, même si le serveur ne l'a jamais connu.
local ordre, vehicule_modele = 0, nil
local function effacer_vehicule()
    ordre = ordre + 1
    if vehicule ~= 0 and vrai(essai('DoesEntityExist', vehicule)) and essai('GetEntityModel', vehicule) == vehicule_modele then essai('SetEntityAsMissionEntity', vehicule, true, true) essai('DeleteEntity', vehicule) end
    vehicule = 0
end
RegisterNetEvent('metier:effacer', effacer_vehicule)
RegisterNetEvent('metier:creer', function(v, g)
    effacer_vehicule()
    local mien = ordre
    CreateThread(function()
        local x, y, z, cap = g.x, g.y, g.z, g.cap
        if g.route then
            local ok, trouve, n, h = pcall(GetClosestVehicleNodeWithHeading, vector3(x, y, z), Citizen.PointerValueVector(), Citizen.PointerValueFloat(), 1, 3.0, false)
            if ok and vrai(trouve) and n and n.x ~= 0 then x, y, z, cap = n.x, n.y, n.z, math.deg(h or 0.0) end
        end
        local ok, veh = pcall(CreateVehicle, v.modele, x + 0.0, y + 0.0, sol(x, y, z) + 0.6, cap + 0.0)
        if not (ok and veh and veh ~= 0) then return dire('Le véhicule n’a pas pu sortir. Libère le garage et réessaie.') end
        if ordre ~= mien then return pcall(DeleteEntity, veh) end
        vehicule, vehicule_modele = veh, essai('GetEntityModel', veh)
        if v.livree then pcall(Citizen.InvokeNative, 0x6641A3E95C5A9BCF, veh, v.livree) end
        repere('garage', { x = x, y = y, z = z }, 'Véhicule de service')
        dire(v.nom .. ' : il t’attend au garage.')
        SetTimeout(30000, function() repere('garage') end)
        -- Son numéro réseau n'arrive que lorsqu'on le conduit.
        while ordre == mien and vrai(essai('DoesEntityExist', veh)) do
            Wait(250)
            local net = essai('NetworkGetNetworkIdFromEntity', veh) or 0
            if net ~= 0 then
                Wait(700)
                if ordre == mien then TriggerServerEvent('metier:cree', net) end
                return
            end
        end
    end)
end)

-- ---------------------------------------------------------------- éboueur
local tournee, sacs, sac_main = nil, {}, nil
local MODELES_SAC = { 'prop_am_binbag_01a', 'prop_am_binbag_02a', 'prop_am_binbag_04a' }
local function vider_sacs()
    for _, o in ipairs(sacs) do pcall(DeleteObject, o) end
    sacs = {}
end
local arret_pose = nil
local function poser_sacs()
    local a = tournee and tournee.arret
    local cle = a and ('%d/%d'):format(tournee.i, a.sacs)
    if not a then vider_sacs() arret_pose = nil return end
    local p = ici()
    if not p or loin(p, a) > 90 then if arret_pose then vider_sacs() arret_pose = nil end return end
    if arret_pose == cle then return end
    arret_pose = cle
    vider_sacs()
    for i = 1, a.sacs do
        local x, y = a.x + math.cos(i * 2.1) * 0.8, a.y + math.sin(i * 2.1) * 0.8
        local ok, o = pcall(CreateObject, MODELES_SAC[(i - 1) % 3 + 1], x, y, sol(x, y, a.z), false, false, false)
        if ok and o and o ~= 0 then sacs[#sacs + 1] = o end
    end
end
local function sac_en_main(oui)
    if oui and not sac_main then
        local p = ici()
        local ok, o = pcall(CreateObject, 'prop_am_binbag_01a', p.x, p.y, p.z + 3, true, false, true)
        if ok and o and o ~= 0 then
            sac_main = o
            local ped = PlayerPedId()
            pcall(AttachEntityToEntity, o, ped, GetEntityBoneIndexByName(ped, 'PH_R_Hand'), vector3(0.0, 0.0, -0.35), vector3(0.0, 0.0, 0.0), false, false, false, false, 2, true, false, false)
        end
    elseif not oui and sac_main then
        pcall(DeleteObject, sac_main)
        sac_main = nil
    end
end
RegisterNetEvent('ordures:etat', function(t)
    tournee = t or nil
    CreateThread(function()
        sac_en_main(tournee and tournee.porte)
        poser_sacs()
        local a = tournee and tournee.arret
        repere('arret', a or (tournee and SERVICES.eboueur) or nil, a and 'Sacs à ramasser' or 'Dépôt de la propreté')
        if not tournee then mission(nil) end
    end)
end)
local function camion_ordures()
    if not tournee or tournee.veh == 0 then return nil end
    local v = essai('NetworkGetEntityFromNetworkId', tournee.veh)
    return v and v ~= 0 and essai('GetEntityCoords', v) or nil
end
local function faire_ordures(p)
    if not tournee then return nil end
    local a, c = tournee.arret, camion_ordures()
    if a then
        mission({ titre = ('ARRÊT %d / %d'):format(tournee.i, tournee.n), gros = loin(p, a), texte = tournee.porte and 'Jette le sac dans la benne' or a.sacs > 0 and ('%d sac%s à ramasser'):format(a.sacs, a.sacs > 1 and 's' or '') or 'Un collègue finit', fin = ('%d chargés'):format(tournee.sacs) })
    else
        mission({ titre = 'RETOUR AU DÉPÔT', gros = loin(p, SERVICES.eboueur), texte = tournee.porte and 'Jette le sac dans la benne' or 'Vide la benne pour toucher la prime', fin = ('%d chargés'):format(tournee.sacs) })
    end
    if tournee.porte then
        if c and loin(p, c) < 8.5 and a_pied() then
            return { nom = 'Jeter le sac', aide = 'Dans la benne', faire = function()
                anim('ambient@scenarios@carry@putdown@grabberarm@trashbag@ground@female_a@average@stand_enter_withprop', 'stand_enter', 1200)
                TriggerServerEvent('ordures:jeter')
            end }
        end
    elseif a and a.sacs > 0 and a_pied() and loin(p, a) < 3.2 then
        return { nom = 'Ramasser le sac', aide = ('Il en reste %d'):format(a.sacs), faire = function()
            anim('ambient@scenarios@carry@pickup@grabberarm@trashbag@ground@female_a@average@base', 'base', 900)
            SetTimeout(600, function() TriggerServerEvent('ordures:prendre') end)
        end }
    elseif not a and loin(p, SERVICES.eboueur) < 45 then
        return { nom = 'Vider la benne', aide = 'Fin de la tournée', faire = function() TriggerServerEvent('ordures:vider') end }
    end
end

-- ---------------------------------------------------------------- pompier : les flammes, vues de tous
local feux, flammes, jets = {}, {}, {}
local fx_pret = false
local function charger_fx()
    if fx_pret and vrai(essai('HasNamedPtfxAssetLoaded', GetHashKey(FX))) then return true end
    essai('RequestNamedPtfxAsset', GetHashKey(FX))
    fx_pret = vrai(essai('HasNamedPtfxAssetLoaded', GetHashKey(FX)))
    return fx_pret
end
local function effet(nom, x, y, z, taille)
    if not charger_fx() then return nil end
    essai('UseParticleFxAsset', GetHashKey(FX))
    local h = essai('N_0x98df1d7ac33cd18c', GetHashKey(nom), vector3(x, y, z), vector3(0.0, 0.0, 0.0), taille + 0.0, false, false, false, false, 0)
    return h and h ~= 0 and h or nil
end
local function eteindre_flamme(cle)
    if not flammes[cle] then return end
    for _, h in ipairs(flammes[cle].fx) do pcall(RemoveParticleFx, h, false) end
    flammes[cle] = nil
end
local function vapeur(x, y, z)
    local h = effet('fire_extinguish', x, y, z, 1.6)
    if h then SetTimeout(3500, function() pcall(RemoveParticleFx, h, false) end) end
end
RegisterNetEvent('feu:etat', function(n, f)
    local vieux = feux[n]
    feux[n] = f or nil
    if vieux and not f then
        for i in ipairs(vieux.foyers) do eteindre_flamme(n .. '/' .. i) end
        if service == 'pompier' then repere('alerte') mission(nil) end
    end
end)
RegisterNetEvent('feu:foyer', function(n, i, vie)
    local y = feux[n] and feux[n].foyers[i]
    if not y then return end
    if y.vie > 0 and vie <= 0 and y.z then vapeur(y.x, y.y, y.z) end
    y.vie = vie
end)
-- Un foyer : plusieurs bouffées de flammes serrées, plus grosses quand il est vif, et une lueur.
CreateThread(function()
    while true do
        Wait(300)
        local p = next(feux) and ici()
        if p then
            for n, f in pairs(feux) do
                local pres = loin(p, f) < 160
                for i, y in ipairs(f.foyers) do
                    local cle = n .. '/' .. i
                    local palier = y.vie <= 0 and 0 or math.ceil(y.vie / 34)
                    if not pres or palier == 0 then
                        eteindre_flamme(cle)
                    elseif not flammes[cle] or flammes[cle].palier ~= palier then
                        y.z = y.z or sol(y.x, y.y, f.z)
                        eteindre_flamme(cle)
                        local t = {}
                        for k = 1, 5 do
                            local a = k * 1.257
                            local r = k == 5 and 0 or 0.35 + 0.12 * palier
                            local h = effet('fire_petrol_pool', y.x + math.cos(a) * r, y.y + math.sin(a) * r, y.z + 0.03, 0.9 + 0.75 * palier)
                            if h then t[#t + 1] = h end
                        end
                        if #t > 0 then flammes[cle] = { fx = t, palier = palier } end
                    end
                end
            end
        else
            Wait(700)
        end
    end
end)
-- La lueur des flammes, et la brûlure de qui marche dedans (sauf en tenue de feu).
CreateThread(function()
    local brule = 0
    while true do
        if next(flammes) then
            local p, t = ici(), GetGameTimer()
            for n, f in pairs(feux) do
                if p and loin(p, f) < 90 then
                    essai('DrawLightWithRange', vector3(f.x, f.y, (f.foyers[1].z or f.z) + 1.4), 255, 120, 30, 14.0, 5.0 + math.sin(t / 90) * 1.5)
                    if t - brule > 700 and service ~= 'pompier' then
                        for _, y in ipairs(f.foyers) do
                            if y.vie > 0 and loin(p, y) < 1.3 then
                                brule = t
                                essai('ApplyDamageToPed', PlayerPedId(), 8, false)
                                break
                            end
                        end
                    end
                end
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

-- La lance : un jet accroché au pompier, chez lui et chez ceux qui le voient (état « lance » du joueur).
local HOSE = 'ambient@scenarios@stand@hose@driveway@male_a@average@base'
local function jet(ped)
    if not charger_fx() then return nil end
    essai('UseParticleFxAsset', GetHashKey(FX))
    local h = essai('N_0x5841bd5608ddae5f', GetHashKey('water_cannon_jet'), ped, vector3(0.12, 0.55, 0.12), vector3(0.0, 0.0, math.pi / 2), 0.6, false, false, false, false, 0)
    return h and h ~= 0 and h or nil
end
local lance, lance_objet = false, nil
local function couper_lance()
    appuie = false
    if not lance then return end
    lance = false
    pcall(function() LocalPlayer.state:set('lance', false, true) end)
    if jets.moi then pcall(RemoveParticleFx, jets.moi, false) jets.moi = nil end
    if lance_objet then pcall(DeleteObject, lance_objet) lance_objet = nil end
    essai('ClearPedTasks', PlayerPedId())
end
local function ouvrir_lance()
    if lance then return end
    lance = true
    pcall(function() LocalPlayer.state:set('lance', true, true) end)
    local ped = PlayerPedId()
    anim(HOSE, 'base', -1, 1)
    CreateThread(function()
        local p = ici()
        local ok, o = pcall(CreateObject, 'prop_am_ped_gardenhose_wand_anim_01a', p.x, p.y, p.z + 3, true, false, true)
        if ok and o and o ~= 0 then
            if not lance then pcall(DeleteObject, o) return end
            lance_objet = o
            pcall(AttachEntityToEntity, o, ped, GetEntityBoneIndexByName(ped, 'PH_R_Hand'), vector3(0.0, 0.0, 0.0), vector3(0.0, 0.0, 0.0), false, false, false, false, 2, true, false, false)
        end
    end)
    jets.moi = jet(ped)
end
CreateThread(function()
    while true do
        Wait(400)
        local vus = {}
        for _, i in ipairs(GetActivePlayers()) do
            if i ~= PlayerId() then
                local id, ped = GetPlayerServerId(i), GetPlayerPed(i)
                local ok, l = pcall(function() return Player(id).state.lance end)
                if ok and l and ped ~= 0 then
                    vus[id] = true
                    if not jets[id] then jets[id] = jet(ped) end
                end
            end
        end
        for id, h in pairs(jets) do if id ~= 'moi' and not vus[id] then pcall(RemoveParticleFx, h, false) jets[id] = nil end end
    end
end)
local function camion_feu(p)
    if vehicule ~= 0 and vrai(essai('DoesEntityExist', vehicule)) and loin(p, GetEntityCoords(vehicule)) < 65 then return true end
    for _, v in ipairs(essai('GetGamePool', 'CVehicle') or {}) do
        if essai('GetEntityModel', v) == 0x9F174535F0776A5B and loin(p, GetEntityCoords(v)) < 65 then return true end
    end
    return false
end
local feu_a, camion_ok, camion_t = 0, false, 0
local function faire_feu(p)
    local mieux, n = nil, nil
    for k, f in pairs(feux) do if not mieux or loin(p, f) < loin(p, mieux) then mieux, n = f, k end end
    if not mieux then couper_lance() return nil end
    local reste, total = 0, #mieux.foyers
    for _, y in ipairs(mieux.foyers) do if y.vie > 0 then reste = reste + 1 end end
    local d = loin(p, mieux)
    if GetGameTimer() - camion_t > 1500 then camion_ok, camion_t = camion_feu(p), GetGameTimer() end
    mission({ titre = 'INCENDIE', gros = d, texte = d > 30 and 'Va sur place avec le camion' or not camion_ok and 'Approche le camion : l’eau vient de lui' or 'Vise les flammes et arrose', fin = ('%d / %d foyers'):format(total - reste, total), part = 1 - reste / total })
    if d > 32 or not a_pied() or not camion_ok then couper_lance() return nil end
    if appuie then
        ouvrir_lance()
        -- Le jet va tout droit : le foyer le plus proche de cette ligne, à moins de 20 m, reçoit l'eau.
        local h = GetEntityHeading(PlayerPedId())
        local fx, fy = -math.sin(h), math.cos(h)
        local cible, ecart = nil, 1e9
        for i, y in ipairs(mieux.foyers) do
            if y.vie > 0 then
                local vx, vy = y.x - p.x, y.y - p.y
                local le_long, cote = vx * fx + vy * fy, math.abs(vx * fy - vy * fx)
                if le_long > 0 and le_long < 20 and cote < 2.2 + le_long * 0.12 and cote + le_long * 0.05 < ecart then cible, ecart = i, cote + le_long * 0.05 end
            end
        end
        if cible and GetGameTimer() - feu_a > 200 then
            feu_a = GetGameTimer()
            TriggerServerEvent('feu:eau', n, cible)
        end
    else
        couper_lance()
    end
    -- Un appui ouvre, un autre coupe : garder E enfoncé ouvre un menu de GTA qui floute l'écran.
    return { nom = lance and 'Lance ouverte' or 'Lance à incendie', aide = lance and 'Couper l’eau' or 'Ouvrir l’eau', garde = true }
end

-- ---------------------------------------------------------------- policier : ce que vit celui qui est menotté
local menotte, escorte, prison_fin, attache = false, nil, nil, false
local function lacher()
    if attache then attache = false essai('DetachEntity', PlayerPedId(), true, true) end
end
RegisterNetEvent('police:etat', function(e)
    CreateThread(function()
        local ped = PlayerPedId()
        if e.menotte and not menotte then
            menotte = true
            essai('SetCurrentPedWeapon', ped, 0x5595784F, true)
            essai('SetEnableHandcuffs', ped, true, true)
            essai('CuffPed', ped)
        elseif not e.menotte and menotte then
            menotte = false
            lacher()
            escorte = nil
            essai('UncuffPed', ped)
            essai('SetEnableHandcuffs', ped, false, false)
        end
        if e.escorte ~= nil then
            escorte = e.escorte or nil
            if not escorte then lacher() end
        end
        if e.voiture then
            escorte = nil
            lacher()
            local v = essai('NetworkGetEntityFromNetworkId', e.voiture)
            if v and v ~= 0 then
                for _, place in ipairs({ 1, 2, 0 }) do
                    if vrai(essai('IsVehicleSeatFree', v, place)) then essai('SetPedIntoVehicle', ped, v, place) break end
                end
            end
        end
        if e.sortir then
            local v = essai('GetVehiclePedIsIn', ped, false)
            if v and v ~= 0 then essai('TaskLeaveVehicle', ped, v, 0) end
        end
        if e.prison then
            prison_fin = GetGameTimer() + e.prison * 1000
            TriggerEvent('mirage:voile', true, 'En route pour la prison')
            Wait(450)
            ped = PlayerPedId()
            SetEntityCoords(ped, PRISON.x, PRISON.y, sol(PRISON.x, PRISON.y, PRISON.z) + 0.1, false, false, false, true)
            Wait(1400)
            TriggerEvent('mirage:voile', false)
        end
        if e.libre then
            prison_fin = nil
            mission(nil)
            TriggerEvent('mirage:voile', true, 'Tu es libre')
            Wait(450)
            ped = PlayerPedId()
            SetEntityCoords(ped, SORTIE_PRISON.x, SORTIE_PRISON.y, sol(SORTIE_PRISON.x, SORTIE_PRISON.y, SORTIE_PRISON.z) + 0.1, false, false, false, true)
            Wait(1400)
            TriggerEvent('mirage:voile', false)
        end
    end)
end)
CreateThread(function()
    while true do
        if menotte then
            -- Attaquer, viser, conduire, sortir du véhicule.
            for _, c in ipairs({ 24, 25, 140, 141, 142, 257, 263, 23, 75, 59, 71, 72 }) do essai('DisableControlAction', 0, c, true) end
            essai('DisablePlayerFiring', PlayerId(), true)
        end
        Wait(menotte and 0 or 300)
    end
end)
CreateThread(function()
    while true do
        Wait(250)
        if escorte and not attache then
            for _, i in ipairs(GetActivePlayers()) do
                if GetPlayerServerId(i) == escorte then
                    local ped = GetPlayerPed(i)
                    if ped ~= 0 and ped ~= PlayerPedId() then
                        attache = true
                        pcall(AttachEntityToEntity, PlayerPedId(), ped, 0, vector3(0.35, 0.65, 0.0), vector3(0.0, 0.0, 0.0), false, false, false, false, 2, true, false, false)
                    end
                end
            end
        end
        if prison_fin then
            local p, reste = ici(), math.max(0, math.ceil((prison_fin - GetGameTimer()) / 1000))
            mission({ titre = 'EN PRISON', temps = reste, texte = 'Attends la fin de ta peine' })
            if p and loin(p, PRISON) > PRISON.rayon then
                SetEntityCoords(PlayerPedId(), PRISON.x, PRISON.y, sol(PRISON.x, PRISON.y, PRISON.z) + 0.1, false, false, false, true)
            end
            Wait(500)
        end
    end
end)

-- ---------------------------------------------------------------- policier : appels, suspects, cônes, sirène
local appel, suspect, suspect_etat, fuite_a = nil, 0, nil, 0
local SUSPECTS = { 's_m_x_aa_dockworker_00', 's_m_x_aa_warehouseworker_00', 's_m_x_aa_factoryworker_00', 's_f_x_aa_factoryworker_00', 's_m_x_aa_loggingworker_00' }
local function effacer_suspect()
    if suspect ~= 0 then essai('DetachEntity', suspect, true, true) pcall(DeletePed, suspect) end
    suspect, suspect_etat = 0, nil
end
RegisterNetEvent('police:appel', function(a)
    effacer_suspect()
    appel = a or nil
    if not appel then repere('alerte') mission(nil) end
end)
local function menotter_suspect()
    suspect_etat = 'suivre'
    essai('ClearPedTasksImmediately', suspect, false, false)
    essai('SetEnableHandcuffs', suspect, true, true)
    essai('CuffPed', suspect)
    TriggerServerEvent('police:appel:pris')
    repere('alerte', SERVICES.police, 'Commissariat')
end
local function suivre()
    essai('AttachEntityToEntity', suspect, PlayerPedId(), 0, vector3(0.35, 0.65, 0.0), vector3(0.0, 0.0, 0.0), false, false, false, false, 2, true, false, false)
end
local function faire_police(p)
    if not appel then return nil end
    if suspect == 0 then
        local d = loin(p, appel)
        mission({ titre = appel.nom:upper(), gros = d, texte = 'Va sur place', fin = '350 $' })
        if d < 70 and not suspect_etat then
            suspect_etat = 'arrive'
            local pour = appel
            CreateThread(function()
                local ok, s = pcall(CreatePed, 4, SUSPECTS[math.random(#SUSPECTS)], appel.x, appel.y, sol(appel.x, appel.y, appel.z) + 0.1, 0.0)
                if appel ~= pour then -- l'appel a changé pendant que ce corps arrivait
                    if ok and s and s ~= 0 then pcall(DeletePed, s) end
                    return
                end
                if not (ok and s and s ~= 0) then Wait(2000) if appel == pour then suspect_etat = nil end return end
                suspect, suspect_etat = s, 'libre'
                essai('SetEntityVisible', s, true, false)
                essai('SetBlockingOfNonTemporaryEvents', s, true)
                essai('TaskWanderStandard', s, 10.0, 10)
            end)
        end
        return nil
    end
    if not vrai(essai('DoesEntityExist', suspect)) or vrai(essai('IsEntityDead', suspect)) then
        effacer_suspect()
        TriggerServerEvent('police:appel:perdu')
        appel = nil
        return nil
    end
    local s = GetEntityCoords(suspect)
    local d = loin(p, s)
    if suspect_etat == 'libre' or suspect_etat == 'fuit' then
        if d > 220 then effacer_suspect() appel = nil TriggerServerEvent('police:appel:perdu') return nil end
        mission({ titre = appel.nom:upper(), gros = d, texte = suspect_etat == 'fuit' and 'Il s’enfuit ! Taser, ou cours plus vite' or 'Approche le suspect', fin = '350 $' })
        if suspect_etat == 'libre' and d < 9 then
            if math.random() < 0.6 then suspect_etat = 'fuit' else suspect_etat = 'rendu' essai('ClearPedTasks', suspect) essai('TaskHandsUp', suspect, 60000, PlayerPedId(), -1, 1) end
        end
        if suspect_etat == 'fuit' and GetGameTimer() - fuite_a > 6000 and not vrai(essai('IsPedRagdoll', suspect)) then
            fuite_a = GetGameTimer()
            essai('TaskFleePed', suspect, PlayerPedId(), 0, 0)
        end
        local a_terre = vrai(essai('IsPedRagdoll', suspect)) or vrai(essai('IsPedBeingStunned', suspect, 0))
        if d < (a_terre and 3.0 or 1.9) and a_pied() then return { nom = 'Passer les menottes', aide = 'Au suspect', faire = menotter_suspect } end
        return nil
    end
    if suspect_etat == 'rendu' then
        mission({ titre = appel.nom:upper(), gros = d, texte = 'Il se rend : menotte-le', fin = '350 $' })
        if d < 2.6 and a_pied() then return { nom = 'Passer les menottes', aide = 'Il se rend', faire = menotter_suspect } end
        return nil
    end
    -- Menotté : à pied avec le policier, puis dans la voiture, puis au commissariat.
    local dc = loin(p, SERVICES.police)
    local au_poste = dc < 30
    mission({ titre = 'SUSPECT ARRÊTÉ', gros = dc, texte = au_poste and 'Remets-le au commissariat' or suspect_etat == 'voiture' and 'Ramène-le au commissariat' or 'Mets-le dans ta voiture', fin = '350 $' })
    if au_poste then
        return { nom = 'Remettre le suspect', aide = 'Au commissariat', faire = function()
            effacer_suspect()
            TriggerServerEvent('police:appel:fini')
        end }
    end
    local voiture = vehicule ~= 0 and vrai(essai('DoesEntityExist', vehicule)) and vehicule or nil
    if suspect_etat == 'escorte' or suspect_etat == 'suivre' then
        if suspect_etat == 'suivre' then suspect_etat = 'escorte' SetTimeout(900, function() if suspect ~= 0 and suspect_etat == 'escorte' then suivre() end end) end
        if voiture and loin(p, GetEntityCoords(voiture)) < 5 and a_pied() then
            return { nom = 'Embarquer le suspect', aide = 'À l’arrière', faire = function()
                essai('DetachEntity', suspect, true, true)
                for _, place in ipairs({ 1, 2, 0 }) do
                    if vrai(essai('IsVehicleSeatFree', voiture, place)) then essai('SetPedIntoVehicle', suspect, voiture, place) suspect_etat = 'voiture' break end
                end
            end }
        end
    end
end

local poses = {}
local OBJETS = { cone = 'prop_am_roadcone_01a', barriere = 'prop_am_barrier_plastic_01a', ruban = 'prop_am_barrier_metal_tape_01a' }
local function peut_poser() if service == 'police' or service == 'pompier' then return true end dire('Réservé aux policiers et aux pompiers en service.') end
for cle, modele in pairs(OBJETS) do
    RegisterCommand(cle, function()
        if not peut_poser() then return end
        if #poses >= 20 then return dire('Tu as déjà posé 20 objets. Ramasse-en d’abord.') end
        CreateThread(function()
            local x, y, z, h = devant(1.6)
            local ok, o = pcall(CreateObject, modele, x, y, sol(x, y, z), true, false, false)
            if ok and o and o ~= 0 then essai('SetEntityHeading', o, h) poses[#poses + 1] = o else dire('Impossible de poser ça ici.') end
        end)
    end, false)
end
RegisterCommand('ramasser', function()
    local p, k, d = ici(), nil, 4.0
    for i, o in ipairs(poses) do
        local q = essai('GetEntityCoords', o)
        if q and loin(p, q) < d then k, d = i, loin(p, q) end
    end
    if not k then return dire('Aucun objet à toi à moins de 4 m.') end
    pcall(DeleteObject, table.remove(poses, k))
end, false)
RegisterCommand('sirene', function()
    local v = essai('GetVehiclePedIsIn', PlayerPedId(), false)
    if not v or v == 0 or not service then return end
    essai('SetVehicleSiren', v, not vrai(essai('IsVehicleSirenOn', v)))
end, false)
RegisterKeyMapping('sirene', 'Sirène (en service)', 'keyboard', 'G')

-- ---------------------------------------------------------------- la touche d'action, et ce qu'elle fait ici
FAIRE_METIER = { eboueur = faire_ordures, pompier = faire_feu, police = faire_police }
CreateThread(function()
    local dit = nil
    while true do
        local a, p = nil, ici()
        if service and p and FAIRE_METIER[service] and not vrai(essai('IsEntityDead', PlayerPedId())) then
            local ok, r = pcall(FAIRE_METIER[service], p)
            if ok then a = r else print('metiers : ' .. tostring(r)) end
        elseif lance then
            couper_lance()
        elseif p and MISSION_ACTION then
            local ok, r = pcall(MISSION_ACTION, p)
            if ok then a = r else print('missions : ' .. tostring(r)) end
        end
        if service == 'eboueur' then pcall(poser_sacs) end
        action_en_cours = a
        local cle = a and a.nom .. a.aide or nil
        if cle ~= dit then dit = cle TriggerEvent('mirage-ui:action', a and { nom = a.nom, aide = a.aide } or nil) end
        Wait(service == 'pompier' and appuie and 60 or 200)
    end
end)
local fait_a = 0
AddEventHandler('mirage:action', function(oui)
    if oui and action_en_cours and action_en_cours.garde then appuie = not appuie end
    if oui and action_en_cours and action_en_cours.faire and GetGameTimer() - fait_a > 900 then
        fait_a = GetGameTimer()
        action_en_cours.faire()
    end
end)

-- ---------------------------------------------------------------- la police du jeu laisse tranquilles les policiers en service
CreateThread(function()
    while true do
        Wait(1000)
        if service == 'police' or service == 'pompier' then essai('ClearPlayerWantedLevel', PlayerId()) end
    end
end)

CreateThread(function() Wait(4000) TriggerServerEvent('metier:pret') end)
AddEventHandler('mirage:perso:choisi', function() TriggerServerEvent('metier:pret') end)
RegisterNetEvent('mirage:perso:choisi')
AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    effacer_vehicule()
    couper_lance()
    vider_sacs()
    sac_en_main(false)
    effacer_suspect()
    if menotte then essai('UncuffPed', PlayerPedId()) essai('SetEnableHandcuffs', PlayerPedId(), false, false) end
    lacher()
    for _, o in ipairs(poses) do pcall(DeleteObject, o) end
    for cle in pairs(flammes) do eteindre_flamme(cle) end
    for _, h in pairs(jets) do pcall(RemoveParticleFx, h, false) end
    for cle, b in pairs(reperes) do pcall(RemoveBlip, b) TriggerEvent('mirage-ui:repere', cle, nil) end
end)
