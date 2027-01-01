-- Les missions côté jeu : le panneau, la flèche, le colis, les ennemis. Le serveur suit les étapes et décide de tout.
-- Les ennemis d'un script ne se voient que dans un seul jeu (CLIENT-API, Peds) : chaque équipier a les siens, et un ennemi
-- mis au sol chez l'un disparaît chez les autres.
local MODELES = { 's_m_x_aa_bouncerlow_00', 'cmp_weedg_m_00', 'cmp_clubh_m_00', 'cmp_boaty_m_00' }
local COLIS = { 'prop_am_duffelbag_01a', 'prop_am_briefcase_01a', 'prop_am_binbag_01a' }
local FLECHE = 0x0C5B4035
local ASSAUT = 3 -- ennemis à la fois quand il faut tenir
local m, montre, ennemis, fleche, la, sac = nil, false, {}, nil, nil, nil

local function panneau(x)
    if x or montre then TriggerEvent('mirage-ui:mission', x) end
    montre = x ~= nil
end
local function vider()
    for _, g in pairs(ennemis) do A.oter(g.ped) end
    ennemis = {}
end
local function marquer(b)
    if b and la and b.x == la.x and b.y == la.y and b.vu == la.vu then return end
    if fleche then pcall(DeleteWorldMarker, fleche) end
    fleche, la = nil, b
    if b then fleche = A.essai('CreateWorldMarker', FLECHE, b.x, b.y, b.z + 1.6, 180.0, 0.0, 0.0, 0.8, 0.8, 0.8, 'COLOR_PURPLE', 220) or nil end
end
local function poser_sac(c)
    if sac and (not c or sac.x ~= c.x or sac.y ~= c.y) then
        if sac.objet then pcall(DeleteObject, sac.objet) end
        sac = nil
    end
    if not c or sac then return end
    local s = { x = c.x, y = c.y }
    sac = s
    CreateThread(function()
        for _, n in ipairs(COLIS) do
            local ok, o = pcall(CreateObject, n, c.x + 0.0, c.y + 0.0, (A.sol(c.x, c.y, c.z + 1.0) or c.z - 0.9) + 0.05, false, false, false)
            if ok and o and o ~= 0 then
                if sac ~= s then pcall(DeleteObject, o) else s.objet = o end
                return
            end
        end
    end)
end
RegisterNetEvent('action:mission', function(x)
    local avant = m
    m = type(x) == 'table' and type(x.etape) == 'table' and x or nil
    if not m or avant and avant.i ~= m.i then vider() marquer(nil) poser_sac(nil) end
    if not m then return panneau(nil) end
    for i in pairs(type(m.morts) == 'table' and m.morts or {}) do
        local g = ennemis[i]
        if g and g.ped and not A.vrai(A.essai('IsEntityDead', g.ped)) then A.oter(g.ped) end -- mis au sol dans un autre jeu
        if g then ennemis[i] = { fini = true, ped = g.ped } end
    end
end)

local function lever(i, e, total)
    local g, pour = {}, m.i
    ennemis[i] = g
    local a = i * 6.283 / total
    local x, y = e.x + math.cos(a) * (3 + total * 0.5), e.y + math.sin(a) * (3 + total * 0.5)
    A.creer(MODELES[(i - 1) % #MODELES + 1], x, y, (A.sol(x, y, e.z + 2.0) or e.z - 0.9) + 0.1, a, function(ped)
        if not m or m.i ~= pour or ennemis[i] ~= g then return A.oter(ped) end
        g.ped, g.rate = ped, not ped and GetGameTimer() + 5000 or nil
        if not ped then return end
        A.essai('SetEntityVisible', ped, true)
        A.essai('SetBlockingOfNonTemporaryEvents', ped, true)
        A.essai('SetPedFleeAttributes', ped, 0, false)
        A.essai('SetPedCombatAttributes', ped, 46, true)
    end)
end
local function combattre(e, d)
    if d > ACTION.missions.combat then return end
    local total, t = e.t == 'tuer' and e.n or ASSAUT, GetGameTimer()
    for i = 1, total do
        local g = ennemis[i]
        if not g then lever(i, e, total)
        elseif g.fini then -- rien : déjà compté par le serveur
        elseif g.ped then
            if not A.existe(g.ped) then ennemis[i] = nil -- perdu par le jeu : il revient
            elseif A.vrai(A.essai('IsEntityDead', g.ped)) then
                if e.t == 'tuer' then
                    if t > (g.dit or 0) then g.dit = t + 1000 TriggerServerEvent('action:mission:ko', m.i, i) end
                elseif not g.retour then g.retour = t + 10000
                elseif t > g.retour then A.oter(g.ped) ennemis[i] = nil end
            elseif d < 40 and t > (g.ordre or 0) then
                g.ordre = t + 3000
                if not A.vrai(A.essai('IsPedInMeleeCombat', g.ped)) then A.essai('TaskCombatPed', g.ped, PlayerPedId(), 0, 16, 0, 0) end
            end
        elseif g.rate and t > g.rate then ennemis[i] = nil end
    end
end
CreateThread(function()
    TriggerServerEvent('action:mission:demande')
    while true do
        Wait(m and 300 or 1000)
        local p = m and A.ici()
        if p and m then
            local e = m.etape
            local moi = m.porteur == GetPlayerServerId(PlayerId())
            local b = e.t == 'livrer' and not m.porteur and m.colis or e
            local d = ACTION.plat(p, b)
            local texte = e.texte
            if e.t == 'livrer' then
                poser_sac(not m.porteur and m.colis and d < 90 and m.colis or nil)
                texte = moi and 'Livre le colis' or m.porteur and 'Protège qui porte le colis' or 'Prends le colis, à pied'
            elseif e.t == 'tuer' then
                local reste = e.n
                for _ in pairs(m.morts or {}) do reste = reste - 1 end
                texte = ('%s : encore %d'):format(e.texte, reste)
                combattre(e, d)
            elseif e.t == 'survivre' then
                texte = ('%s : %d s'):format(e.texte, math.max(0, e.n - (m.tenu or 0)))
                combattre(e, d)
            end
            marquer((e.t == 'aller' or e.t == 'livrer') and d < 200 and { x = b.x, y = b.y, z = b.z } or nil)
            panneau({ titre = m.titre, gros = d > 12 and math.floor(d) or nil, texte = texte, fin = ('%d / %d'):format(m.i, m.total) })
        end
    end
end)
AddEventHandler('onResourceStop', function(r)
    if r ~= GetCurrentResourceName() then return end
    vider() marquer(nil) poser_sac(nil) panneau(nil)
end)
