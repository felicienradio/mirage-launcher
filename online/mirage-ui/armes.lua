-- Les armes du jeu par leur nom interne : ce que notre affichage écrit et dessine quand on en tient une.
local NOMS = [[
autorifle_assault_default autorifle_assault_short autorifle_battle_default autorifle_bullpup_default autorifle_carbine_default 
autorifle_special_default heavy_combatmg_default heavy_gpmg_default launched_compactgl_default launched_grenade_default launched_rpg_default 
launched_rpg_homing launched_speargun_default melee_bat_default melee_bat_metal melee_baton_default melee_crowbar_01a melee_golfclub_default 
melee_hammer_default melee_knife_default melee_knife_diver melee_knife_edc melee_knife_fixed melee_knuckle_default melee_machete_default 
melee_pipewrench_default melee_poolcue_default melee_shovel_01a melee_shovel_02a melee_sledgehammer_01a melee_spade_01a melee_spade_02a 
melee_switchblade_default pistol_civilian_default pistol_fiftycal_default pistol_military_burst pistol_military_default pistol_polymer_auto 
pistol_polymer_default pistol_service_default pistol_tactical_default proximity_mine_default revolver_civilian_default revolver_compact_default 
revolver_heavy_default revolver_long_default revolver_magnum_default shotgun_assault_default shotgun_auto_default shotgun_combat_default 
shotgun_double_default shotgun_double_short shotgun_pumpaction_default shotgun_pumpaction_short shotgun_sbs_default shotgun_sbs_short 
shotgun_semiauto_default shotgun_semiauto_short smg_assault_default smg_combatpdw_default smg_compact_default smg_compact_short smg_heavy_default 
smg_machine_default smg_micro_default smg_tactical_default sniper_country_default sniper_heavy_default sniper_hunter_adv sniper_hunter_default 
sniper_service_default special_flaregun_default special_stungun_default sports_american_football_default sports_american_football_egg 
sports_american_football_mini sports_basketball_default sports_fishingrod_default sports_flying_disc_default sports_tennis_racket_default 
sports_volleyball_default tacrifle_carbine_default tacrifle_hunting_default tacrifle_marksman_adv tacrifle_marksman_default tacrifle_sporting_default 
thrown_bomb_default thrown_flashbang_default thrown_grenade_default thrown_item_default thrown_molotov_default tool_binoculars_hightech 
tool_flashlight_default 
]]
local FAMILLE = { autorifle = 'Fusil d’assaut', tacrifle = 'Carabine', sniper = 'Fusil de précision', smg = 'Pistolet-mitrailleur', shotgun = 'Fusil à pompe', pistol = 'Pistolet', revolver = 'Revolver', heavy = 'Mitrailleuse', launched = 'Lanceur', thrown = 'Projectile', proximity = 'Mine', melee = 'Arme blanche', sports = 'Sport', special = 'Équipement', tool = 'Outil' }
local PRECIS = { melee_bat = 'Batte', melee_baton = 'Matraque', melee_crowbar = 'Pied-de-biche', melee_golfclub = 'Club de golf', melee_hammer = 'Marteau', melee_knife = 'Couteau', melee_knuckle = 'Poing américain', melee_machete = 'Machette', melee_pipewrench = 'Clé à molette', melee_poolcue = 'Queue de billard', melee_shovel = 'Pelle', melee_sledgehammer = 'Masse', melee_spade = 'Bêche', melee_switchblade = 'Cran d’arrêt',
    special_stungun = 'Taser', special_flaregun = 'Pistolet de détresse', thrown_molotov = 'Cocktail Molotov', thrown_grenade = 'Grenade', thrown_flashbang = 'Grenade aveuglante', thrown_bomb = 'Bombe', launched_rpg = 'Lance-roquettes', launched_speargun = 'Fusil-harpon', shotgun_double = 'Fusil à deux coups', sports_fishingrod = 'Canne à pêche', tool_flashlight = 'Lampe', tool_binoculars = 'Jumelles', sports_basketball = 'Ballon', sports_volleyball = 'Ballon', sports_american_football = 'Ballon' }
local DESSIN = { autorifle = 'fusil', tacrifle = 'fusil', sniper = 'fusil', heavy = 'fusil', shotgun = 'fusil', launched = 'fusil', smg = 'mitraillette', pistol = 'pistolet', revolver = 'pistolet', special = 'pistolet', thrown = 'grenade', proximity = 'grenade', melee = 'lame' }
ARMES = {}
for nom in NOMS:gmatch('%S+') do
    local f, suite = nom:match('^(%a+)_(.+)$')
    if f then
        local titre = FAMILLE[f]
        for cle, t in pairs(PRECIS) do if nom:sub(1, #cle + 1) == cle .. '_' then titre = t end end
        ARMES[GetHashKey('weaponspec_' .. nom) & 0xFFFFFFFF] = { nom = titre or 'Arme', dessin = DESSIN[f] or 'main' }
    end
end
