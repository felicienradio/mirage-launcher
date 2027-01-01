-- Tout l'équilibre de l'économie, au même endroit. Les montants sont en dollars.
ECO = {
    depart = { liquide = 500, banque = 2000 },
    impot = 0.10,          -- retenu sur chaque salaire, versé à la ville
    taxe = 0.10,           -- comprise dans chaque achat, versée à la ville
    achat_stock = 0.60,    -- ce qu'une boutique paie à ses fournisseurs, sur le prix de vente
    heures_mois = 20,      -- le salaire du contrat est pour 20 heures de service dans le mois
    heures_max = 40,       -- au-delà, les heures ne comptent plus
    pause = 600,           -- sans bouger depuis 10 minutes, le service ne compte pas
    aide = 1000,           -- civil présent au moins 2 heures dans le mois
    aide_minutes = 120,
    marge_livraison = 1.35, -- le client paie la course 35 % de plus que ce que touche le livreur
    caisse = { ville = 250000, livraison = 40000, commerce = 40000, taxi = 40000 }, -- à l'ouverture
    minimum_ville = 50000, -- sous ce montant, l'État complète la caisse le 1er du mois
    facture_max = 50000,
    comptes = { ville = 'Ville de Mirage', livraison = 'Mirage Express', commerce = 'Boutiques de Mirage', taxi = 'Taxis de Mirage', rue = 'La rue', missions = 'Missions de Mirage' },
    -- Le compte qui paie chaque métier, et ses grades : nom, salaire du mois pour 20 heures.
    metiers = {
        police = { compte = 'ville', grades = { { 'Cadet', 9000 }, { 'Agent', 12000 }, { 'Sergent', 15000 }, { 'Lieutenant', 19000 }, { 'Commissaire', 25000 } } },
        pompier = { compte = 'ville', grades = { { 'Stagiaire', 9000 }, { 'Pompier', 12000 }, { 'Caporal', 15000 }, { 'Capitaine', 19000 }, { 'Commandant', 25000 } } },
        eboueur = { compte = 'ville', grades = { { 'Stagiaire', 7000 }, { 'Agent', 9500 }, { 'Chef d’équipe', 13000 }, { 'Responsable', 18000 } } },
        taxi = { compte = 'taxi', grades = { { 'Apprenti', 6000 }, { 'Chauffeur', 8500 }, { 'Chef de station', 12000 }, { 'Directeur', 18000 } } },
        livreur = { compte = 'livraison', grades = { { 'Coursier', 6000 }, { 'Livreur', 8500 }, { 'Chef de tournée', 12000 }, { 'Directeur', 18000 } } },
    },
}
