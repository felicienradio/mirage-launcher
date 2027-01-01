-- La météo du pays où l'on est, et ses habitants. Il faut « set vimp_weather none » : sinon le serveur remet la sienne.
-- SetWeatherType met en pause l'heure du serveur pendant 10 secondes (VI:MP) : on ne l'appelle donc qu'une fois par changement.
local tous, montre, fondu = nil, nil, 0
local function poser(id)
    ESSAI('SetWeatherType', GetHashKey(id), true, false, true, 0.0, false, false)
    montre = id
end
local function changer()
    local id = tous and ICI and tous[ICI]
    if not id or id == montre then return end
    fondu = fondu + 1
    local moi, avant = fondu, montre
    if not avant then return poser(id) end
    montre = id
    CreateThread(function()
        local a, b, debut = GetHashKey(avant), GetHashKey(id), GetGameTimer()
        while moi == fondu do
            local part = (GetGameTimer() - debut) / (MONDE.fondu * 1000)
            if part >= 1 then break end
            if not pcall(SetCurrWeatherState, a, b, part + 0.0, true) then break end
            Wait(0)
        end
        if moi == fondu then poser(id) end
    end)
end
RegisterNetEvent('monde:temps', function(t) if type(t) == 'table' then tous = t changer() end end)
AddEventHandler('monde:ici', changer)
-- Le jeu change parfois le temps tout seul : une vérification par minute.
CreateThread(function()
    while true do
        Wait(60000)
        local id, moi = montre, fondu
        if id then
            local vu = ESSAI('GetPrevWeatherTypeHashName')
            if vu and vu ~= 0 and (vu & 0xFFFFFFFF) ~= (GetHashKey(id) & 0xFFFFFFFF) and moi == fondu and id == montre then poser(id) end
        end
    end
end)

-- Plus ou moins de monde. Ces natives ne valent que pour une image : il faut les redire à chaque fois.
CreateThread(function()
    while true do
        local p = ICI and PAYS[ICI]
        if p and (p.foule < 1 or p.autos < 1) then
            ESSAI('SetPedDensityMultiplierThisFrame', p.foule)
            ESSAI('SetScenarioPedDensityMultiplierThisFrame', p.foule)
            ESSAI('SetVehicleDensityMultiplierThisFrame', p.autos)
            ESSAI('SetRandomVehicleDensityMultiplierThisFrame', p.autos)
            Wait(0)
        else Wait(500) end
    end
end)
-- Plus ou moins nerveux : seulement les passants du jeu, une fois chacun.
local faits = {}
AddEventHandler('monde:ici', function() faits = {} end)
CreateThread(function()
    while true do
        Wait(4000)
        local n = ICI and PAYS[ICI].nervosite or 0
        if n > 0 then
            local la = {}
            for _, ped in ipairs(ESSAI('GetGamePool', 'CPed') or {}) do
                la[ped] = true
                if not faits[ped] and not VRAI(ESSAI('IsPedAPlayer', ped)) then ESSAI('SetPedAlertness', ped, n) end
            end
            faits = la
        end
    end
end)
