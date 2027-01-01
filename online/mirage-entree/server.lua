-- La whitelist. Le launcher donne au jeu un laissez-passer du panel ; le serveur demande au panel à qui il est
-- (VIMP_GAME_LINK_REDEEM) et le joueur reçoit alors l'identifiant `discord:`. Le panel ne répond que pour un compte
-- permis : pas d'identifiant, pas d'entrée. Rien de ce que dit le joueur ne compte.
--
-- server.cfg : set mirage_whitelist "http://<panel>/v1/internal/mp-whitelist"   la liste, relue pour faire sortir ceux qu'on retire

local REFUS = 'Ce serveur est privé. Ton compte Discord n’est pas sur la liste. / This server is private: your Discord account is not on the list.'
local SORTIE = 'Ton accès à ce serveur a été retiré. / Your access to this server was removed.'

AddEventHandler('playerConnecting', function(nom, _, attente)
    local id = source
    attente.defer()
    Wait(0)
    if GetPlayerIdentifierByType(id, 'discord') then return attente.done() end
    print(('refusé, pas sur la whitelist : %s'):format(tostring(nom)))
    attente.done(REFUS)
end)

CreateThread(function()
    local url = GetConvar('mirage_whitelist', '')
    if url == '' then return print('mirage_whitelist n’est pas réglé : un joueur retiré de la liste reste jusqu’à son départ') end
    while true do
        Wait(20000)
        local code, corps = PerformHttpRequestAwait(url, 'GET')
        local ok, r = pcall(json.decode, corps or '')
        -- Le panel ne répond pas : personne ne sort. Seule une vraie liste fait sortir quelqu'un.
        if code == 200 and ok and type(r) == 'table' and type(r.ids) == 'table' then
            local permis = {}
            for _, d in ipairs(r.ids) do permis['discord:' .. d] = true end
            for _, id in ipairs(GetPlayers()) do
                if not permis[GetPlayerIdentifierByType(tonumber(id), 'discord') or ''] then DropPlayer(tonumber(id), SORTIE) end
            end
        end
    end
end)
