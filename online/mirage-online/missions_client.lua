-- Les missions côté joueur : la valise, le braquage, le duel et la bagarre de bar. Le serveur (missions.lua) décide de tout.
local O = OUTILS -- metiers_client.lua
local essai, vrai, ici, loin, sol, repere = O.essai, O.vrai, O.ici, O.loin, O.sol, O.repere
local COSTAUDS = { 's_m_x_aa_bouncerlow_00', 'cmp_clubh_m_00', 'cmp_weedg_m_00', 'cmp_boaty_m_00' }
local MALLE = { 'prop_am_briefcase_01a', 'prop_am_suitcase_01a', 'prop_am_duffelbag_01a', 'prop_am_binbag_01a' }
local valise, braquage, duel, bagarre = nil, nil, nil, nil
local objet, tenue, costauds, montre = nil, nil, {}, false

local function panneau(m)
    if m or montre then TriggerEvent('mirage-ui:mission', m) end
    montre = m ~= nil
end
local function creer(x, y, z)
    for _, n in ipairs(MALLE) do
        local ok, o = pcall(CreateObject, n, x, y, z, false, false, false)
        if ok and o and o ~= 0 then return o end
    end
end
local function oter(o) if o then pcall(DeleteObject, o) end end
local function vider_costauds()
    for _, g in ipairs(costauds) do pcall(DeletePed, g) end
    costauds = {}
end

-- ---------------------------------------------------------------- la valise
RegisterNetEvent('mission:valise', function(v)
    valise = v or nil
    if not valise then
        oter(objet) oter(tenue)
        objet, tenue = nil, nil
        repere('valise') repere('valise_but')
        return panneau(nil)
    end
    local moi = valise.porteur == GetPlayerServerId(PlayerId())
    if moi then repere('valise') else repere('valise', valise, valise.nom and ('Valise : ' .. valise.nom) or 'La valise') end
    repere('valise_but', moi and valise.but or nil, 'Livraison de la valise')
end)
local function faire_valise(p)
    local moi = valise.porteur == GetPlayerServerId(PlayerId())
    local fin = ('%d $'):format(valise.prime)
    if moi then
        oter(objet) objet = nil
        if not tenue then
            tenue = creer(p.x, p.y, p.z + 3)
            local ped = PlayerPedId()
            if tenue then pcall(AttachEntityToEntity, tenue, ped, GetEntityBoneIndexByName(ped, 'PH_R_Hand'), vector3(0.0, 0.0, -0.3), vector3(0.0, 0.0, 0.0), false, false, false, false, 2, true, false, false) end
        end
        return panneau({ titre = 'TU AS LA VALISE', gros = loin(p, valise.but), texte = 'Livre-la : tout le monde te voit', fin = fin })
    end
    oter(tenue) tenue = nil
    local d = loin(p, valise)
    if valise.porteur then
        oter(objet) objet = nil
        return panneau({ titre = 'LA VALISE', gros = d, texte = valise.nom .. ' l’a : arrête cette personne', fin = fin })
    end
    if d < 90 and not objet then objet = creer(valise.x, valise.y, sol(valise.x, valise.y, valise.z)) end
    panneau({ titre = 'LA VALISE', gros = d, texte = 'Prends-la le premier', fin = fin })
    if d < 4 then return { nom = 'La valise', aide = 'Prendre', faire = function() TriggerServerEvent('mission:valise:prendre') end } end
end

-- ---------------------------------------------------------------- le braquage
RegisterNetEvent('mission:braquage', function(b)
    braquage = b and { fin = GetGameTimer() + b.reste * 1000, x = b.x, y = b.y } or nil
    if not braquage then panneau(nil) end
end)

-- ---------------------------------------------------------------- le duel
RegisterNetEvent('mission:duel', function(d)
    duel = d and { contre = d.contre, debut = GetGameTimer() + d.dans * 1000 } or nil
    if not duel then return panneau(nil) end
    essai('SetCurrentPedWeapon', PlayerPedId(), 0x5595784F, true)
end)

-- ---------------------------------------------------------------- la bagarre de bar
RegisterNetEvent('mission:bagarre', function(b)
    vider_costauds()
    bagarre = b or nil
    repere('bagarre', bagarre, 'Bagarre')
    if not bagarre then panneau(nil) end
end)
local function lever(pour)
    CreateThread(function()
        for i = 1, 3 do
            local x, y = pour.x + math.cos(i * 2.1) * 2.0, pour.y + math.sin(i * 2.1) * 2.0
            local g
            for k = 0, #COSTAUDS - 1 do
                local ok, h = pcall(CreatePed, 4, COSTAUDS[(i + k) % #COSTAUDS + 1], x, y, sol(x, y, pour.z) + 0.1, i * 2.1)
                if ok and h and h ~= 0 then g = h break end
            end
            if bagarre ~= pour then if g then pcall(DeletePed, g) end return end
            if g then
                costauds[#costauds + 1] = g
                essai('SetEntityVisible', g, true, false)
                essai('SetBlockingOfNonTemporaryEvents', g, true)
                essai('SetPedFleeAttributes', g, 0, false)
                essai('SetPedCombatAttributes', g, 46, true)
            end
        end
        if #costauds == 0 then bagarre.leves = nil Wait(3000) end
    end)
end
local function faire_bagarre(p)
    local d = loin(p, bagarre)
    if not bagarre.leves then
        panneau({ titre = 'BAGARRE', gros = d, texte = 'Va sur place', fin = '300 $' })
        if d < 60 then bagarre.leves = true lever(bagarre) end
        return
    end
    if #costauds == 0 then return end
    local debout = 0
    for _, g in ipairs(costauds) do
        if vrai(essai('DoesEntityExist', g)) and not vrai(essai('IsEntityDead', g)) then
            debout = debout + 1
            if d < 25 and not vrai(essai('IsPedInMeleeCombat', g)) and GetGameTimer() - (bagarre.ordre or 0) > 2500 then essai('TaskCombatPed', g, PlayerPedId(), 0, 16) end
        end
    end
    if GetGameTimer() - (bagarre.ordre or 0) > 2500 then bagarre.ordre = GetGameTimer() end
    if debout == 0 then
        panneau({ titre = 'BAGARRE', texte = 'Ils sont tous au sol', fin = '300 $' })
        if GetGameTimer() - (bagarre.dit or 0) > 2000 then bagarre.dit = GetGameTimer() TriggerServerEvent('mission:bagarre:fini') end
        return
    end
    panneau({ titre = 'BAGARRE', gros = d > 25 and d or nil, texte = debout > 1 and ('Encore %d debout'):format(debout) or 'Encore un debout', fin = '300 $' })
end

-- Ce que fait la touche d'action pendant une mission (appelé par metiers_client.lua, cinq fois par seconde).
function MISSION_ACTION(p)
    if duel then
        local r = math.ceil((duel.debut - GetGameTimer()) / 1000)
        panneau({ titre = 'DUEL À MAINS NUES', texte = r > 0 and ('Dans %d…'):format(r) or ('Bats-toi contre ' .. duel.contre) })
        return
    end
    if braquage then
        panneau({ titre = 'BRAQUAGE', texte = ('Reste devant la caisse : %d s'):format(math.max(0, math.ceil((braquage.fin - GetGameTimer()) / 1000))) })
        return
    end
    if bagarre then return faire_bagarre(p) end
    if valise then return faire_valise(p) end
end
AddEventHandler('onResourceStop', function(nom)
    if nom ~= GetCurrentResourceName() then return end
    oter(objet) oter(tenue)
    vider_costauds()
end)
