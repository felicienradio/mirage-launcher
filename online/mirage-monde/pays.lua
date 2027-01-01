-- Tous les réglages du monde. Les durées sont en secondes, l'argent en dollars, les lieux en coordonnées du jeu.
MONDE = { jour = 86400 }
ORDRE_PAYS = { 'vice', 'mariana', 'gellhorn', 'kalaga' }
PAYS = {
    vice = {
        nom = 'République de Vice', de = 'de la République de Vice', le = 'la République de Vice', a = 'en République de Vice', couleur = '#3ddc84', regime = 'République', habitant = 'Vicéen',
        texte = 'Un président et une assemblée élus.', dirigeant = 'Président', nomme = false,
        scrutins = { { cle = 'chef', nom = 'Président', sieges = 1 }, { cle = 'assemblee', nom = 'Assemblée', sieges = 5 } },
        controle = true, visa = true, police = true,
        lois = { impot = 10, amendes = 100, visa = 100, couvre_feu = 'non', armes = 'permis' },
        villes = { 'Vice City', 'Vice Beach', 'Belville', 'Waning Sands' },
        meteo = { am_sunny = 45, am_scattered_clouds = 25, am_clouds = 12, am_shower = 10, am_thunder = 3 },
        temperature = 27, foule = 1.0, autos = 1.0, nervosite = 0,
    },
    mariana = {
        nom = 'Royaume de Mariana', de = 'du Royaume de Mariana', le = 'le Royaume de Mariana', a = 'au Royaume de Mariana', couleur = '#5a8bff', regime = 'Royaume', habitant = 'Marianais',
        texte = 'Un roi nommé, un Premier ministre élu.', dirigeant = 'Roi', nomme = true,
        -- Le Premier ministre propose les lois ; le roi signe. Sans roi, elles passent tout de suite.
        scrutins = { { cle = 'premier', nom = 'Premier ministre', sieges = 1 } },
        controle = true, visa = true, police = true,
        lois = { impot = 5, amendes = 100, visa = 50, couvre_feu = 'non', armes = 'permis' },
        villes = { 'Key Lento', 'Hamlet', 'Watson Bay', 'Southwind' },
        meteo = { am_highpressure = 30, am_scattered_clouds = 25, am_shower = 18, am_heavyrain = 10, am_thunder_storm = 7, am_seafog = 5 },
        temperature = 29, foule = 0.7, autos = 0.7, nervosite = 0,
    },
    gellhorn = {
        nom = 'État de Gellhorn', de = 'de l’État de Gellhorn', le = 'l’État de Gellhorn', a = 'dans l’État de Gellhorn', couleur = '#ffd23f', regime = 'Dictature', habitant = 'Gellhornien',
        texte = 'Un seul homme décide de tout.', dirigeant = 'Dictateur', nomme = true, scrutins = {},
        controle = true, visa = true, police = true,
        lois = { impot = 15, amendes = 200, visa = 250, couvre_feu = '22-6', armes = 'interdites' },
        villes = { 'Port Gellhorn', 'Capri', 'Ambrosia' },
        coup = { nom = 'Mairie de Port Gellhorn', x = -6240, y = 3064 },
        meteo = { am_haze = 30, am_overcast = 30, am_clouds = 20, am_drizzle = 12, am_misty = 8 },
        temperature = 25, foule = 0.5, autos = 0.6, nervosite = 2,
    },
    kalaga = {
        nom = 'Terres libres de Kalaga', de = 'des Terres libres de Kalaga', le = 'les Terres libres de Kalaga', a = 'dans les Terres libres de Kalaga', couleur = '#ff5a5a', regime = 'Anarchie', habitant = 'Kalagan',
        texte = 'Ni chef, ni impôt, ni contrôle.', dirigeant = nil, nomme = false, scrutins = {},
        controle = false, visa = false, police = false,
        lois = { impot = 0, amendes = 0, visa = 0, couvre_feu = 'non', armes = 'libres' },
        villes = {},
        meteo = { am_clear_cool = 30, am_fog = 20, am_overcast = 20, am_rain = 15, am_patchymist = 15 },
        temperature = 19, foule = 0.3, autos = 0.3, nervosite = 3,
    },
}

-- ------------------------------------------------------------ frontières
-- Chaque ligne est partagée par les deux pays qu'elle sépare : il ne peut donc y avoir ni trou ni recouvrement.
-- Tracé d'après la carte du joueur, puis calé sur les lieux connus (gtadb.org, CC BY 4.0 : voir CREDITS.md).
LIGNES = {
    gellhorn_kalaga = { { -9002, 4444 }, { -8466, 4109 }, { -7930, 4015 }, { -7528, 4149 }, { -7059, 4645 }, { -6657, 4900 }, { -5920, 4846 }, { -5317, 4846 }, { -4580, 5114 }, { -3910, 5290 }, { -2838, 5409 } },
    kalaga_vice = { { -2838, 5409 }, { -2436, 5610 }, { -1766, 5650 }, { -1498, 5181 }, { -1096, 4846 }, { -627, 4870 }, { -399, 5382 }, { -413, 6200 }, { 110, 6655 }, { 360, 7260 } },
    gellhorn_vice = { { -2838, 5409 }, { -2600, 5114 }, { -2230, 4042 }, { -2130, 3700 }, { -2350, 3372 }, { -2838, 2836 }, { -2972, 2032 }, { -3000, 1362 }, { -3000, 600 }, { -3776, 560 }, { -5116, 600 }, { -5491, 491 } },
    gellhorn_mariana = { { -8131, -1090 }, { -7729, -600 }, { -7059, -560 }, { -6590, -742 }, { -6255, -648 }, { -5900, -150 }, { -5491, 491 } },
    mariana_vice = { { -5491, 491 }, { -3910, -983 }, { -3240, -1586 }, { -2436, -2725 }, { -2168, -2926 }, { -1364, -3127 }, { -895, -3529 }, { -493, -3636 } },
    -- En mer, loin de tout : les eaux de chaque pays s'arrêtent au bord de la carte.
    large_kalaga = { { 360, 7260 }, { 8000, 11000 }, { 8000, 14000 }, { -16000, 14000 }, { -16000, 7000 }, { -9002, 4444 } },
    large_gellhorn = { { -9002, 4444 }, { -16000, 7000 }, { -16000, -4000 }, { -8131, -1090 } },
    large_vice = { { -493, -3636 }, { 8000, -8000 }, { 8000, 11000 }, { 360, 7260 } },
    large_mariana = { { -8131, -1090 }, { -16000, -4000 }, { -16000, -13000 }, { 8000, -13000 }, { 8000, -8000 }, { -493, -3636 } },
    -- Pour le dessin seulement : le contour du joueur, près des côtes.
    cote_kalaga = { { 360, 7260 }, { 378, 7928 }, { 177, 9536 }, { -560, 10206 }, { -2436, 10380 }, { -5384, 10099 }, { -6992, 9402 }, { -8332, 7995 }, { -9136, 6722 }, { -9471, 5315 }, { -9002, 4444 } },
    cote_gellhorn = { { -9002, 4444 }, { -9471, 4444 }, { -9940, 3975 }, { -10275, 3104 }, { -10208, 1898 }, { -9672, 156 }, { -8667, -1050 }, { -8131, -1090 } },
    cote_vice = { { -493, -3636 }, { 646, -3395 }, { 1450, -2859 }, { 2388, -1720 }, { 2522, -782 }, { 2500, 1500 }, { 2350, 2900 }, { 1986, 4176 }, { 1300, 5100 }, { 1250, 6300 }, { 1000, 7100 }, { 360, 7260 } },
    cote_mariana = { { -8131, -1090 }, { -8868, -1586 }, { -9377, -3060 }, { -9364, -6008 }, { -8734, -7482 }, { -7528, -8152 }, { -5518, -8380 }, { -3374, -7817 }, { -2168, -7080 }, { -828, -5606 }, { -520, -4936 }, { -493, -3636 } },
}
-- Le tour de chaque pays, ligne après ligne. « - » : la ligne se lit à l'envers.
TOURS = {
    kalaga = { 'gellhorn_kalaga', 'kalaga_vice', '@kalaga' },
    gellhorn = { '-gellhorn_vice', '-gellhorn_kalaga', '@gellhorn', 'gellhorn_mariana' },
    vice = { 'gellhorn_vice', 'mariana_vice', '@vice', '-kalaga_vice' },
    mariana = { '-mariana_vice', '-gellhorn_mariana', '@mariana' },
}
MONDE.bord = 25          -- mètres à dépasser après la frontière avant de changer de pays (pas de clignotement au bord)
MONDE.redire = 45        -- pas deux fois « Bienvenue à » dans le même pays en moins de

-- ------------------------------------------------------------ papiers
MONDE.depart = 'mariana' -- pays d'un personnage qui n'a rien choisi : la ville de départ (Key Lento) y est
MONDE.visa = 7 * 86400
MONDE.naturaliser = { prix = 2500, attente = 7 * 86400 } -- changer de pays après le premier choix, gratuit
MONDE.amende_visa = 2    -- un visa pris après un passage irrégulier coûte deux fois plus
MONDE.sursis = { terre = 45, mer = 240 } -- temps pour faire demi-tour, prendre un visa ou aller à un poste
MONDE.recherche = 1      -- étoiles d'un passage irrégulier
MONDE.encore = 600       -- puis plus rien pour la même entrée avant
MONDE.poste = 120        -- rayon d'un poste
MONDE.douane = 10        -- % de la valeur des armes déclarées à la frontière
-- Postes sur les routes qui coupent une frontière, et ports. Chacun sert les deux côtés de la frontière.
POSTES = {
    { nom = 'Poste du pont de Draper', x = -6532, y = 4964 },
    { nom = 'Poste du nord d’Ambrosia', x = -2700, y = 5420 },
    { nom = 'Poste de Mount Hailes', x = -627, y = 4870 },
    { nom = 'Poste de Barebone', x = -405, y = 5800 },
    { nom = 'Poste de Belville', x = -2838, y = 2836 },
    { nom = 'Poste de Buckskin', x = -3000, y = 700 },
    { nom = 'Poste de Kelly sud', x = -5116, y = 600 },
    { nom = 'Poste de Capri', x = -5975, y = -173 },
    { nom = 'Poste de Bobcat Key', x = -6436, y = -720 },
    { nom = 'Poste de la carrière', x = -3910, y = -983 },
    { nom = 'Poste de Bluegrass', x = -2436, y = -2725 },
    { nom = 'Poste de Hamlet nord', x = -2168, y = -2926 },
    { nom = 'Poste de Isla Maldia', x = -646, y = -3595 },
    { nom = 'Port de Vice Beach', x = 1360, y = -108, port = true },
    { nom = 'Marina de Vice City', x = -132, y = 154, port = true },
    { nom = 'Marina de Peacock Bay', x = -923, y = -2357, port = true },
    { nom = 'Marina de Manatee Bay', x = 745, y = -1739, port = true },
    { nom = 'Marina de Key Lento', x = -2539, y = -5858, port = true },
    { nom = 'Marina de Watson Bay', x = -5152, y = -3397, port = true },
    { nom = 'Marina de Goose Key', x = -6260, y = -6559, port = true },
    { nom = 'Marina d’Ambrosia', x = -2334, y = 3894, port = true },
    { nom = 'Port de Port Gellhorn', x = -6585, y = 3124, port = true },
}

-- ------------------------------------------------------------ métiers
MONDE.transfert = 600    -- une demande sans chef de police pour répondre est acceptée après
MONDE.retransfert = 3600 -- entre deux transferts du même métier
NOMS_METIERS = { police = 'Policier', pompier = 'Pompier', eboueur = 'Éboueur', livreur = 'Livreur', taxi = 'Chauffeur de taxi' }

-- ------------------------------------------------------------ pouvoir
MONDE.residence = 86400              -- habiter le pays depuis un jour pour voter ou se présenter
MONDE.candidatures = 2 * 86400
MONDE.vote = 2 * 86400
MONDE.mandat = 14 * 86400
MONDE.loi_vote = 86400               -- durée du vote d'une loi à l'assemblée
MONDE.loi_pause = 3600               -- entre deux changements de la même loi
MONDE.versement = { 1000, 5000, 20000 } -- ce que le dirigeant peut verser aux services de la ville
MONDE.coup = { prix = 5000, soutiens = 3, tenir = 600, limite = 1200, rayon = 60, pause = 7 * 86400, absent = 7 * 86400, etoiles = 3, mandat = 86400 }
ORDRE_LOIS = { 'impot', 'amendes', 'visa', 'couvre_feu', 'armes' }
LOIS = {
    impot = { nom = 'Impôt sur les salaires', choix = { 0, 5, 10, 15, 20, 30 }, unite = ' %' },
    amendes = { nom = 'Montant des amendes', choix = { 50, 100, 150, 200 }, unite = ' %' },
    visa = { nom = 'Prix du visa', choix = { 0, 50, 100, 250, 500, 1000 }, unite = ' $' },
    couvre_feu = { nom = 'Couvre-feu', choix = { 'non', '22-6', '0-6' }, noms = { non = 'Aucun', ['22-6'] = 'De 22 h à 6 h', ['0-6'] = 'De minuit à 6 h' } },
    armes = { nom = 'Armes', choix = { 'libres', 'permis', 'interdites' }, noms = { libres = 'Libres', permis = 'Avec un permis', interdites = 'Interdites' } },
}

-- ------------------------------------------------------------ temps
MONDE.heure_france = true  -- le serveur règle vimp_time_utc_offset (1 l'hiver, 2 l'été) ; false : ne pas y toucher
MONDE.meteo = 1800         -- la météo de chaque pays change toutes les
MONDE.fondu = 25           -- durée du passage d'un temps à l'autre
-- Nom affiché, effet sur la température.
METEOS = {
    am_sunny = { 'Soleil', 2 }, am_highpressure = { 'Grand soleil', 3 }, am_clear_cool = { 'Ciel clair', 0 }, am_scattered_clouds = { 'Quelques nuages', 0 },
    am_clouds = { 'Nuages', -1 }, am_overcast = { 'Ciel couvert', -2 }, am_haze = { 'Brume de chaleur', 1 }, am_misty = { 'Brume', -2 }, am_patchymist = { 'Brume par endroits', -2 },
    am_fog = { 'Brouillard', -3 }, am_seafog = { 'Brouillard de mer', -2 }, am_drizzle = { 'Bruine', -2 }, am_shower = { 'Averses', -3 }, am_rain = { 'Pluie', -4 },
    am_heavyrain = { 'Forte pluie', -5 }, am_thunder = { 'Orage', -4 }, am_thunder_storm = { 'Tempête', -6 },
}

-- ------------------------------------------------------------ avions
-- x, y : vrais aéroports de la carte. z : seulement un point de départ, le jeu cherche le sol et la route la plus proche.
AEROPORTS = {
    vice = { nom = 'Vice City International', x = -1725, y = -504, z = 3.7 },
    mariana = { nom = 'Henry J Edwards', x = -5904, y = -2464, z = 30 },
    gellhorn = { nom = 'Wild Hog Airfield', x = -7335, y = 3252, z = 30 },
    kalaga = { nom = 'Saunders Airfield', x = -3607, y = 7823, z = 120 },
}
VOLS = {
    toutes = 1200,        -- un départ toutes les 20 minutes vers chaque pays, décalé selon la destination
    embarquement = 300,   -- ouvert 5 minutes avant le départ
    places = 8, prix = 150, par_km = 20, rayon = 150,
    duree = 15,           -- écran de vol
    part_pays = 30,       -- % du billet versé au pays de départ
    affiches = 2,         -- prochains départs montrés par destination
}
