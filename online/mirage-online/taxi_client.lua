-- Le taxi côté joueur : le client de la ville qui attend, monte et descend, et le compteur. Le serveur (taxi.lua) décide.
local O = OUTILS -- metiers_client.lua
local essai, vrai, ici, loin, sol = O.essai, O.vrai, O.ici, O.loin, O.sol
local GENS = { 'cmp_weedg_m_00', 'cmp_boaty_m_00', 's_m_x_aa_bouncerlow_00' } -- complété par les passants du jeu
local course, client, dedans = nil, nil, false

local function panneau(m) TriggerEvent('mirage-ui:mission', m) end
local function oter(ped) if ped then pcall(DeletePed, ped) end end
local function renvoyer()
    local ped = client
    client, dedans = nil, false
    if not ped then return end
    pcall(TaskLeaveVehicle, ped, essai('GetVehiclePedIsIn', ped, false) or 0, 0)
    SetTimeout(3500, function() pcall(TaskWanderStandard, ped, 10.0, 10) end)
    SetTimeout(25000, function() oter(ped) end)
end
RegisterNetEvent('taxi:course', function(c)
    local avant = course
    course = c or nil
    if not course then
        TriggerEvent('mirage:gps', nil)
        if avant then panneau(nil) end
        return renvoyer()
    end
    local neuf = not avant or avant.etape ~= course.etape or avant.depart and course.depart and loin(avant.depart, course.depart) > 5
    if neuf then
        local but = course.etape == 'prise' and course.depart or course.etape == 'route' and course.but or nil
        TriggerEvent('mirage:gps', but and { x = but.x, y = but.y, z = but.z, nom = course.etape == 'prise' and 'Client' or 'Destination' } or nil)
    end
end)
RegisterNetEvent('taxi:client', function() end) -- le téléphone et le chat le disent déjà

local function voiture()
    local v = essai('GetVehiclePedIsIn', PlayerPedId(), false)
    return v and v ~= 0 and v or nil
end
-- Le client attend sur le trottoir : il n'existe que chez le chauffeur.
local function poser()
    if client or not course or course.quoi ~= 'pnj' or course.etape ~= 'prise' then return end
    local d, p = course.depart, ici()
    if not p or loin(p, d) > 90 then return end
    for _ = 1, 3 do
        local ok, ped = pcall(CreatePed, 4, GENS[math.random(#GENS)], d.x, d.y, sol(d.x, d.y, d.z), math.random() * 6.28)
        if ok and ped and ped ~= 0 then
            client = ped
            pcall(SetEntityVisible, ped, true, false) -- un corps créé par un script naît invisible
            return
        end
        Wait(300)
    end
end
local function arrete(v) return (essai('GetEntitySpeed', v) or 99) < 1.5 end
FAIRE_METIER.taxi = function(p)
    if not course then return panneau({ titre = 'TAXI', gros = 0, texte = 'Menu F1, Service : prendre des clients', fin = 'libre' }) end
    local v = voiture()
    local fin = ('%d $'):format(course.prix or 0)
    if course.quoi == 'joueur' then
        if course.etape == 'prise' then
            panneau({ titre = 'ON T’APPELLE', gros = loin(p, course.depart), texte = 'Va chercher ' .. (course.client or 'ton client'), fin = 'client' })
        else
            panneau({ titre = 'COMPTEUR', gros = course.prix or 0, unite = '$', texte = course.etape == 'note' and 'Le client règle sa course' or (course.client or 'Client') .. ' est à bord', fin = 'en course' })
            if v and arrete(v) and course.etape == 'route' then return { nom = 'Taxi', aide = 'Arrêter le compteur', faire = function() TriggerServerEvent('taxi:note') end } end
        end
        return
    end
    if course.etape == 'cherche' or course.etape == 'monte' then return panneau({ titre = 'TAXI', gros = 0, texte = course.etape == 'monte' and 'Le client monte' or 'On te cherche un client', fin = 'libre' }) end
    if course.etape == 'prise' then
        poser()
        local d = loin(p, course.depart)
        panneau({ titre = 'CLIENT', gros = d, texte = 'Il attend au bord de la route', fin = 'à prendre' })
        if v and d < 14 and arrete(v) then
            return { nom = 'Client', aide = 'Faire monter', faire = function()
                TriggerServerEvent('taxi:monter')
                if client then
                    dedans = true
                    pcall(TaskEnterVehicle, client, v, 12000, 2, 1.0, 1)
                    -- S'il n'arrive pas à la portière, on l'assied.
                    local ped = client
                    SetTimeout(9000, function() if client == ped and (essai('GetVehiclePedIsIn', ped, false) or 0) == 0 then pcall(SetPedIntoVehicle, ped, v, 2) end end)
                end
            end }
        end
        return
    end
    if course.etape == 'route' and course.but then
        local d = loin(p, course.but)
        panneau({ titre = 'COURSE', gros = d, texte = 'Emmène ton client à destination', fin = fin })
        if v and d < 14 and arrete(v) then return { nom = 'Destination', aide = 'Encaisser la course', faire = function() TriggerServerEvent('taxi:arrive') end } end
    end
end
RegisterNetEvent('metier:service', function(q) if q ~= 'taxi' and course then course = nil TriggerEvent('mirage:gps', nil) oter(client) client = nil end end)
AddEventHandler('onResourceStop', function(nom) if nom == GetCurrentResourceName() then oter(client) end end)
