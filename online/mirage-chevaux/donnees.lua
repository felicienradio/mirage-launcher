-- Ce que le serveur et les jeux partagent : le cheval, les ranchs, les vitesses.

-- ============================== À TROUVER EN JEU ==============================
-- Ni le modèle du cheval ni l'animation du cavalier ne figurent dans les listes que nous avons. Rien n'est inventé ici.
-- Tant que « modele » est vide, le ranch ne vend rien et ne prend pas d'argent.
-- Un admin peut les régler sans toucher à ce fichier : appli Chevaux > Réglages (admin). Voir ESSAIS-EN-JEU.md.
A_TROUVER = {
    modele = 'crm_horse_generic_m_00', -- vu en jeu le 31/12/2026 ; nom relevé dans Ofhorse (GPL 3)
    -- La pose du quad, dans le jeu : à califourchon, les mains devant (relevée dans Ofhorse, GPL 3).
    dico = 'gameplay@vehicles@motorbike@in_seat@quad@default@front@normal@moving@base', clip = 'sit_slow',
}
-- ==============================================================================
POSE_REPLI = 0x889397D6       -- assis par terre : code déjà employé par mirage-vie (Kerosene, MIT)
-- La place du cavalier : sur l’os 42, le milieu du dos, pour bouger avec lui. Ses axes : x devant, y en bas, z à gauche ; en radians.
ASSIS = { os = 42, x = 0.05, y = -0.28, z = 0.0, rx = 0.0, ry = math.pi / 2, rz = -math.pi / 2 }

CHEVAUX = {}
CHEVAUX.pays = 'kalaga'
CHEVAUX.nord = { x1 = -9400, x2 = -420, y = 5650 } -- sans mirage-monde : la partie de Kalaga sûre d'être dedans
CHEVAUX.gardes = 3
CHEVAUX.revente = 0.5
-- galop : m/s, mesuré en jeu (22 est l’allure du jeu) ; tient : secondes de galop avant d'être essoufflé.
TYPES = {
    { cle = 'balade', nom = 'Cheval de balade', texte = 'Calme et endurant.', prix = 2500, galop = 19, tient = 90 },
    { cle = 'travail', nom = 'Cheval de ranch', texte = 'Solide, bon partout.', prix = 6000, galop = 22, tient = 70 },
    { cle = 'course', nom = 'Cheval de course', texte = 'Très rapide, vite fatigué.', prix = 15000, galop = 25, tient = 45 },
}
TROT = 8            -- m/s (mesuré en jeu : 7,5 à 8)
TOLERANCE = 1.35    -- un jeu normal dépasse un peu les vitesses ci-dessus
PORTEE_MONTER = 5   -- mètres
VU = { entre = 130, sort = 160 } -- distance à laquelle un cheval est montré aux autres

-- GTADB.ORG, « GTA VI Landmarks Data » (CC BY 4.0). Le relevé n'a pas de hauteur ; il donne le milieu du lieu.
RANCHS = {
    { x = -1761, y = 5858, nom = 'Broken Oak Ranch' },
    { x = -4009, y = 8297, nom = 'Martha’s Barn, Bonanza' },
    { x = -5800, y = 5291, nom = 'Ferme de Scrumpy' },
}
RAYON_RANCH = 60

function PLAT(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
function NOMBRE(n, max) return type(n) == 'number' and n == n and math.abs(n) <= max end
