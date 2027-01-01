-- La géométrie, la même des deux côtés : dans quel pays est ce point, et à combien de la frontière ?
local contours, dessins, boites = {}, {}, {}
local function ajouter(t, nom)
    local envers = nom:sub(1, 1) == '-'
    local l = assert(LIGNES[envers and nom:sub(2) or nom], nom)
    for i = 1, #l do
        local p = l[envers and #l + 1 - i or i]
        local d = t[#t]
        if not d or d[1] ~= p[1] or d[2] ~= p[2] then t[#t + 1] = p end
    end
end
for cle, tour in pairs(TOURS) do
    local a, b = {}, {}
    for _, n in ipairs(tour) do
        ajouter(a, (n:gsub('^@', 'large_')))
        ajouter(b, (n:gsub('^@', 'cote_')))
    end
    for _, t in ipairs({ a, b }) do -- le dernier point retombe sur le premier
        assert(t[1][1] == t[#t][1] and t[1][2] == t[#t][2], 'pays ouvert : ' .. cle)
        t[#t] = nil
    end
    contours[cle], dessins[cle] = a, b
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, p in ipairs(a) do x0, y0, x1, y1 = math.min(x0, p[1]), math.min(y0, p[2]), math.max(x1, p[1]), math.max(y1, p[2]) end
    boites[cle] = { x0, y0, x1, y1 }
end
local function dedans(t, x, y)
    local c, j = false, #t
    for i = 1, #t do
        local a, b = t[i], t[j]
        if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then c = not c end
        j = i
    end
    return c
end
-- La clé du pays, ou nil au bout du monde.
function PAYS_A(x, y)
    x, y = tonumber(x), tonumber(y)
    if not x or not y or x ~= x or y ~= y then return nil end
    for _, cle in ipairs(ORDRE_PAYS) do
        local b = boites[cle]
        if x >= b[1] and y >= b[2] and x <= b[3] and y <= b[4] and dedans(contours[cle], x, y) then return cle end
    end
end
-- Mètres jusqu'à la frontière la plus proche entre deux pays.
function BORD_A(x, y)
    local mieux = math.huge
    for nom, l in pairs(LIGNES) do
        if not nom:find('^cote_') then
            for i = 1, #l - 1 do
                local a, b = l[i], l[i + 1]
                local dx, dy = b[1] - a[1], b[2] - a[2]
                local t = math.max(0, math.min(1, ((x - a[1]) * dx + (y - a[2]) * dy) / (dx * dx + dy * dy)))
                mieux = math.min(mieux, (x - a[1] - t * dx) ^ 2 + (y - a[2] - t * dy) ^ 2)
            end
        end
    end
    return math.sqrt(mieux)
end
-- Pour dessiner la carte : { { cle, nom, couleur, trace = { {x, y}, … } }, … }
function TRACE_PAYS()
    local r = {}
    for i, cle in ipairs(ORDRE_PAYS) do r[i] = { cle = cle, nom = PAYS[cle].nom, couleur = PAYS[cle].couleur, trace = dessins[cle] } end
    return r
end
exports('pays_a', PAYS_A)
exports('trace', TRACE_PAYS)
