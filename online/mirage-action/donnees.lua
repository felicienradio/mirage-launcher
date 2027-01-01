-- Tous les réglages de mirage-action. Durées en secondes, argent en dollars, lieux en coordonnées du jeu.
-- Lieux : « GTA VI Landmarks Data », gtadb.org (CC BY 4.0). Le relevé donne le milieu du lieu, sans hauteur.
ACTION = {}

function ACTION.plat(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
function ACTION.distance(a, b)
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + ((a.z or 0) - (b.z or a.z or 0)) ^ 2)
end

-- ---------------------------------------------------------------- dealers
-- Un produit inventé par bande. Une bande vend le sien et rachète celui des trois autres : il faut voyager.
ACTION.rue = {
    compte = 'e:rue',
    portee = 40, exact = 8,      -- distance au dealer : lieu du relevé, ou lieu placé par un admin
    tourne = 2700,               -- le dealer change de coin toutes les 45 minutes
    sac = 20,                    -- doses portées au plus
    stock = 40, reassort = 10,   -- par bande ; ce qui revient chaque heure
    rachat = 1.5, passant = 1.3, -- prix payé par une autre bande ; par un passant
    pause_passant = 60, pas = 40, oui = 65, -- entre deux passants : secondes, mètres ; % qui achètent
    risque = 12, risque_passant = 20, risque_police = 35, -- % d'être vu ; en plus si un policier est à moins de :
    oeil = 150, peur = 50,       -- à moins de 50 m d'un policier en service, le dealer ne vend plus
    -- Les clients de la rue dépensent un peu moins dans les boutiques : une fois par jour, rien n'est créé.
    source = 'e:commerce', apport = 3000, garde = 15000, plafond = 12000,
}
BANDES = {
    { cle = 'flamants', nom = 'Les Flamants', produit = 'Rose néon', prix = 60, modele = 'cmp_clubh_m_00', lieux = {
        { nom = 'Vice City Pawn', x = -672.5, y = 1143.8, z = 2.5 }, { nom = 'Marché de Shoreline', x = -205.0, y = -115.9, z = 3.0 }, { nom = 'Garage Del Rio', x = -1020.0, y = 1373.0, z = 4.5 } } },
    { cle = 'passeurs', nom = 'Les Passeurs', produit = 'Fumée des îles', prix = 45, modele = 'cmp_boaty_m_00', lieux = {
        { nom = 'Three Sheets, Key Lento', x = -2493.0, y = -5996.6, z = 4.5 }, { nom = 'Casse de Hamlet', x = -2467.4, y = -3391.4, z = 9.4 }, { nom = 'Nate’s Bar, Watson Bay', x = -4990.8, y = -3605.2, z = 3.0 } } },
    { cle = 'rouilles', nom = 'Les Rouilles', produit = 'Poussière grise', prix = 80, modele = 's_m_x_aa_warehouseworker_00', lieux = {
        { nom = 'Garage de Port Gellhorn', x = -6397.6, y = 4103.5, z = 17.6 }, { nom = 'Garage Vela Rota, Capri', x = -6875.7, y = 13.0, z = 8.5 }, { nom = 'Ambrosia Liquors', x = -3249.2, y = 4266.8, z = 29.5 } } },
    { cle = 'corbeaux', nom = 'Les Corbeaux', produit = 'Gnôle de Kalaga', prix = 50, modele = 'cmp_weedg_m_00', lieux = {
        { nom = 'Garage Colton', x = -3644.9, y = 7220.1, z = 53.3 }, { nom = 'Taverne Jacob, Millport', x = -1103.0, y = 6463.0, z = 30.0 }, { nom = 'Grady’s Store', x = -3652.0, y = 7986.0, z = 96.2 } } },
}

-- ---------------------------------------------------------------- tempête, tornade, séisme
ACTION.evenements = { auto = true, min = 2 * 3600, max = 4 * 3600, alerte = 120, abri = 60, abri_exact = 25, vie_min = 20 }
GENRES = {
    tempete = { nom = 'Tempête', duree = 420, meteo = 'am_thunder_storm', poids = 5, conseil = 'Gare-toi ou va dans un abri.', foudre = 20, chance = 35, degats = 10 },
    tornade = { nom = 'Tornade', duree = 160, meteo = 'am_thunder_storm', poids = 2, conseil = 'Va vite dans un abri, ou fuis sur le côté.', vitesse = 7, depart = 550, rayon = 35, souffle = 90, degats = 8 },
    seisme = { nom = 'Séisme', duree = 90, poids = 2, conseil = 'Éloigne-toi des bâtiments ou va dans un abri.', pause = { 10, 20 }, secousse = 5, degats = 5 },
}
ORDRE_GENRES = { 'tempete', 'tornade', 'seisme' }
ABRIS = {
    { nom = 'Sahara Arena', x = -304, y = 457 }, { nom = 'Vice Civic Center', x = -879, y = 102 }, { nom = 'Centre Harrison Copeland', x = -955, y = -1511 },
    { nom = 'Hôpital St. Vitus', x = 1037, y = 2106 }, { nom = 'Bibliothèque de Belville', x = -1379, y = 2699 },
    { nom = 'Centre Donovan Roeder', x = -2124, y = -5360 }, { nom = 'Centre de Key Lento', x = -2753, y = -6207 }, { nom = 'Centre de Hamlet', x = -2856, y = -3208 },
    { nom = 'Stade de Capri', x = -6402, y = -208 }, { nom = 'Mairie de Port Gellhorn', x = -6240, y = 3064 }, { nom = 'Stade d’Ambrosia', x = -2735, y = 4694 },
    { nom = 'Église de Millport', x = -1065, y = 6440 }, { nom = 'Accueil du mont Kalaga', x = -3234, y = 6845 }, { nom = 'Église de Bonanza', x = -3980, y = 8453 },
}

-- ---------------------------------------------------------------- mer lumineuse
ACTION.mer = { chance = 30, debut = 21, fin = 6, pays = { mariana = true } } -- % des soirs ; heures ; sans mirage-monde : partout

-- ---------------------------------------------------------------- missions
ACTION.missions = {
    compte = 'e:missions', payeurs = { { 'e:ville', 'La ville' }, { 'e:commerce', 'Les boutiques' } },
    max = 30, etapes = 10, equipe = 4, prime = 5000, ennemis = 8, tenir = { 15, 600 },
    attente = 300, duree = 2400, pause = 1800, -- attente de l'équipe ; mission entière ; avant de refaire la même
    zone = 12, prendre = 4, combat = 80, tenir_rayon = 30, presence = 200, -- mètres
    vitesse = 120, -- mètres par seconde : plus vite, ce n'est pas un trajet
    ko = 800,      -- millisecondes entre deux ennemis au sol dits par le même joueur
}
ETAPES = { aller = 'Aller', livrer = 'Livrer', tuer = 'Combattre', survivre = 'Tenir' }
