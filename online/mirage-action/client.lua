-- Ce que les modules partagent côté jeu. Rien n'est décidé ici : le serveur dit ce qui se passe.
A = {}
function A.essai(nom, ...)
    local f = _G[nom]
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end
function A.vrai(v) return v == true or v == 1 end
function A.ici() return A.essai('GetEntityCoords', PlayerPedId()) end
function A.existe(e) return e and e ~= 0 and A.vrai(A.essai('DoesEntityExist', e)) end
-- La hauteur du sol sous ce point, ou nil si le jeu ne l'a pas encore chargé.
function A.sol(x, y, z)
    local trouve, h = A.essai('GetGroundZFor_3dCoord', x + 0.0, y + 0.0, z + 0.0)
    return A.vrai(trouve) and h or nil
end
function A.dedans() return (A.essai('GetInteriorFromEntity', PlayerPedId()) or 0) ~= 0 end

-- L'événement du trajet, par la ressource qui trace déjà la carte.
RegisterNetEvent('action:gps', function(p)
    if type(p) == 'table' then TriggerEvent('mirage:gps', p) end
end)
-- Fabriquer un personnage du jeu, vu ici seulement. `suite` reçoit le ped, ou nil.
function A.creer(modele, x, y, z, h, suite)
    CreateThread(function()
        local ok, ped = pcall(CreatePed, 4, modele, x + 0.0, y + 0.0, z + 0.0, (h or 0) + 0.0)
        ped = ok and tonumber(ped) or 0
        if ped ~= 0 then pcall(SetEntityVisible, ped, true, false) end -- un corps créé par un script naît invisible
        suite(ped ~= 0 and ped or nil)
    end)
end
function A.oter(ped) if ped then pcall(DeletePed, ped) end end
