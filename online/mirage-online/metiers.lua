-- Les trois métiers à service (policier, éboueur, pompier) : lieux, véhicules, tenues et tarifs, lus des deux côtés.
SERVICES = {
    police = {
        nom = 'Policier', lieu = 'Commissariat', x = -2766.0, y = -6249.0, z = 2.6, -- devant le « Key Lento Police Dept », vu en jeu
        garage = { x = -2752.0, y = -6260.0, z = 3.7, cap = 225.0 }, couleur = 'blip_style_buddy',
        accueil = 's_f_x_kl_policedispatch_00', tenue = { h = 's_m_x_kl_policedispatch_00', f = 's_f_x_kl_policedispatch_00' },
        vehicules = {
            { nom = 'Patrouille Stanier', modele = '0xBF0A70C52349C98F', livree = 0x8BDE041C },
            { nom = 'Patrouille Buffalo', modele = '0x006FB8715D528CAE', livree = 0x845C4327 },
            { nom = 'Fourgon blindé Riot', modele = '0x0BB9FDEFC4BDE3DB', livree = 0x0948AC66 },
        },
        armes = { 'weaponspec_special_stungun_default', 'weaponspec_melee_baton_default', 'WEAPONSPEC_PISTOL_POLYMER_DEFAULT' },
        texte = 'Appels, menottes, amendes et prison. Avec un vrai Taser.',
    },
    eboueur = {
        nom = 'Éboueur', lieu = 'Dépôt de la propreté', x = -2402.0, y = -5898.0, z = 2.4,
        garage = { x = -2396.0, y = -5905.0, z = 2.4, cap = 40.0 },
        accueil = 's_m_x_aa_sanitationworker_00', tenue = { h = 's_m_x_aa_sanitationworker_00', f = 's_f_x_aa_sanitationworker_00' },
        vehicules = { { nom = 'Camion-benne', modele = '0x81641535832FBD74' } },
        texte = 'Ramasse les sacs de la ville, seul ou en équipe.',
    },
    pompier = {
        nom = 'Pompier', lieu = 'Caserne des pompiers', x = -802.0, y = 1752.0, z = 4.8, -- devant « City of Vice Fire-Rescue » à La Perle, vu en jeu
        garage = { x = -812.0, y = 1751.0, z = 5.0, cap = 50.0 },
        accueil = 's_m_x_pg_firefighterstation_00', tenue = { h = 's_m_x_lc_firefighteruniform_00', f = 's_f_x_lc_firefighteruniform_00' },
        vehicules = { { nom = 'Camion de pompiers', modele = '0x9F174535F0776A5B' }, { nom = 'Ambulance', modele = '0x3B0670BEA7102573' } },
        texte = 'Éteins les vrais feux de la ville à la lance.',
    },
    taxi = {
        nom = 'Chauffeur de taxi', lieu = 'Compagnie de taxis', x = -2330.0, y = -5921.0, z = 2.6,
        garage = { x = -2330.0, y = -5921.0, z = 2.6, cap = 0.0, route = true },
        accueil = 's_m_x_aa_taxidriver_00', tenue = { h = 's_m_x_aa_taxidriver_00', f = nil },
        vehicules = {
            -- Vu en jeu le 31/12/2026. La berline Stanier existe aussi en taxi, mais elle y perd sa carrosserie (numéros : Kerosene, MIT).
            { nom = 'Taxi Sojourn', modele = '0xAFB9906D03F76A66', livree = 0x1E3584FF },
        },
        texte = 'Emmène les gens de la ville et les joueurs qui t’appellent.',
    },
}
PRISON = { x = -2341.0, y = -5861.0, z = 2.4, rayon = 22.0 }
SORTIE_PRISON = { x = -2760.0, y = -6252.0, z = 2.9 }
TARIF = { sac = 45, arret = 60, foyer = 40, feu = 350, appel = 350, prison = 150, etoile = 100, part_amende = 0.2 }
