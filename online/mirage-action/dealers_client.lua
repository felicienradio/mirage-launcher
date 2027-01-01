-- Les dealers, vus dans chaque jeu : une personne debout au coin du moment. Tout se passe dans l'appli « La rue ».
local VU = 70.0
local liste, corps, salue = {}, {}, {}

local function enlever(g)
    local c = corps[g]
    corps[g] = nil
    if c then A.oter(c.ped) end
end
RegisterNetEvent('action:dealers', function(l)
    if type(l) ~= 'table' then return end
    liste = l
    for g in pairs(corps) do enlever(g) end
end)

-- Lieu du relevé : c'est le milieu d'un bâtiment. On cherche la route la plus proche, la même pour tous les joueurs.
local function debout(d, moi)
    if d.exact then return d.x, d.y, (A.sol(d.x, d.y, d.z + 1.0) or d.z - 1.0) + 0.05 end
    local ok, trouve, v = pcall(GetClosestVehicleNodeWithHeading, vector3(d.x, d.y, moi.z), Citizen.PointerValueVector(), Citizen.PointerValueFloat(), 1, 3.0, false)
    local x, y, z = d.x, d.y, moi.z
    if ok and A.vrai(trouve) and v and v.x ~= 0 and ACTION.plat(v, d) < 35 then
        -- Cinq mètres vers le bâtiment : le trottoir plutôt que la route.
        local e = math.max(0.1, ACTION.plat(v, d))
        x, y, z = v.x + (d.x - v.x) / e * math.min(5, e), v.y + (d.y - v.y) / e * math.min(5, e), v.z
    end
    local s = A.sol(x, y, z + 3.0)
    if s then return x, y, s + 0.05 end
end
CreateThread(function()
    TriggerServerEvent('action:dealers:demande')
    while true do
        Wait(1000)
        local moi = A.ici()
        for g, d in pairs(moi and liste or {}) do
            local loin, c = ACTION.plat(moi, d), corps[g]
            if c and (loin > VU + 15 or c.ped and not A.existe(c.ped)) then enlever(g) c = nil end
            if not c and loin < VU then
                local x, y, z = debout(d, moi)
                if x then
                    c = {}
                    corps[g] = c
                    A.creer(d.modele, x, y, z, 0.0, function(ped)
                        if corps[g] ~= c then return A.oter(ped) end
                        c.ped, c.rate = ped, not ped and GetGameTimer() + 30000 or nil
                        if not ped then return end
                        A.essai('SetBlockingOfNonTemporaryEvents', ped, true)
                        A.essai('SetEntityInvincible', ped, true)
                        A.essai('TaskStandStill', ped, -1)
                    end)
                end
            elseif c and c.rate and GetGameTimer() > c.rate then corps[g] = nil end
            local p = c and c.ped and A.essai('GetEntityCoords', c.ped)
            if p and ACTION.plat(moi, p) < 4 and GetGameTimer() > (salue[g] or 0) then
                salue[g] = GetGameTimer() + 300000
                TriggerEvent('mirage-ui:alerte', { titre = d.nom, texte = 'Ouvre l’appli La rue.' })
            end
        end
    end
end)
AddEventHandler('onResourceStop', function(r) if r == GetCurrentResourceName() then for g in pairs(corps) do enlever(g) end end end)
