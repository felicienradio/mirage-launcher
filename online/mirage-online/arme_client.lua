
local function essai(nom, ...)
    local f = _G[nom]
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if ok then return a, b end
end
local function vrai(x) return x == true or x == 1 end
-- Vu en jeu : la sauvegarde solo de GTA garde ses propres armes, et l'inventaire du jeu refuse alors d'en ajouter une
-- du même genre. On sort dans ce cas la plus proche que la personne porte déjà.
local MAINS_NUES = 0x5595784F   -- vu en jeu : pas le numéro de FiveM
local POCHE = 'pistol_polymer_auto pistol_polymer_default pistol_service_default pistol_civilian_default pistol_military_default pistol_tactical_default pistol_fiftycal_default pistol_military_burst revolver_civilian_default revolver_compact_default revolver_heavy_default revolver_long_default revolver_magnum_default'
local PROCHES = {
    pistol = POCHE, revolver = POCHE,
    melee_knife = 'melee_knife_edc melee_knife_fixed melee_knife_diver melee_machete_default',
    melee_baton = 'melee_bat_metal melee_bat_default',
    shotgun = 'shotgun_double_short shotgun_pumpaction_default shotgun_pumpaction_short shotgun_sbs_default shotgun_semiauto_default shotgun_combat_default',
}
local function code(nom) return GetHashKey(nom) & 0xFFFFFFFF end
local function tenue(voulue)
    local _, h = essai('GetCurrentPedWeapon', PlayerPedId(), true)
    h = tonumber(h)
    return h and h & 0xFFFFFFFF == voulue
end
function ranger_arme() essai('SetCurrentPedWeapon', PlayerPedId(), MAINS_NUES, true, 0, false, false) end
-- À appeler dans un thread. Rend le nom de l'arme en main (peut-être une voisine), ou nil.
function sortir_arme(arme, balles, encore)
    local nom = arme:lower():gsub('^weaponspec_', '')
    local essais = { nom }
    for debut, liste in pairs(PROCHES) do
        if nom:sub(1, #debut) == debut then for n in liste:gmatch('%S+') do if n ~= nom then essais[#essais + 1] = n end end end
    end
    ranger_arme()
    Wait(300)
    for _, n in ipairs(essais) do
        local h = code('weaponspec_' .. n)
        if essai('GiveWeaponToPed', PlayerPedId(), h, balles or 0) or vrai(essai('HasPedGotWeapon', PlayerPedId(), h, false)) then
            for _ = 1, 4 do
                essai('SetCurrentPedWeapon', PlayerPedId(), h, true, 0, false, false)
                Wait(400)
                if encore and not encore() then return end
                if tenue(h) then return 'weaponspec_' .. n end
            end
        end
    end
end
