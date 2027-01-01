-- vimp-loadscreen, server side: what the page says of the server, asked for once by each player as it joins.

local function started()
	local list = {}
	for i = 0, GetNumResources() - 1 do
		local name = GetResourceByFindIndex(i)
		if name and GetResourceState(name) == 'started' then list[#list + 1] = name end
	end
	return list
end

-- Mirage : les photos et les musiques choisies dans le panel. Relues toutes les dix minutes ; sans réponse, la page garde les siennes.
local photos, musiques = nil, nil
local function relire()
	PerformHttpRequest(GetConvar('mirage_panel', 'https://vi.felicien.xyz') .. '/v1/home', function(code, corps)
		if code ~= 200 then return print(('mirage-chargement: le panel a répondu %s'):format(tostring(code))) end
		local ok, home = pcall(json.decode, corps)
		if not ok or type(home) ~= 'table' then return end
		photos, musiques = {}, {}
		for _, s in ipairs(type(home.slides) == 'table' and home.slides or {}) do photos[#photos + 1] = s.url end
		for _, m in ipairs(type(home.music) == 'table' and home.music or {}) do musiques[#musiques + 1] = { titre = m.title, url = m.url } end
		print(('mirage-chargement: %d photos et %d musiques dans le panel'):format(#photos, #musiques))
	end, 'GET', '', { ['User-Agent'] = 'MirageLauncher/online' })
end
CreateThread(function() while true do relire() Wait(600000) end end)

RegisterNetEvent('vimp-loadscreen:hello', function()
	local src = source
	local max = GetConvarInt('sv_maxclients', 0)
	if max <= 0 then max = GetConvarInt('sv_maxClients', 0) end
	TriggerClientEvent('vimp-loadscreen:info', src, {
		hostname = GetConvar('sv_hostname', ''),
		desc = GetConvar('sv_projectDesc', ''),
		tags = GetConvar('tags', ''),
		players = #GetPlayers(),
		max = max,
		-- Every resource the server runs goes to the player (each one starts in its game, scripts or not): the page
		-- counts them as they start.
		resources = started(),
		photos = photos, musiques = musiques,
	})
end)
