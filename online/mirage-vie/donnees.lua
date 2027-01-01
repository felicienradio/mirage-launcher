-- Ce que le serveur et les jeux partagent : poses, réglages de l'essence, races.
VIE = {}

function VIE.distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + ((a.z or 0) - (b.z or 0)) ^ 2) end
function VIE.plat(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end

-- ---------------------------------------------------------------- animations
-- Codes de scénarios : catalogue de Kerosene (MIT, ACDevkit et contributeurs, github.com/ACDevkit/Kerosene), choisis dans
-- animations-gta6 de CluckinDev (GPL 3, github.com/CluckinDev/animations-gta6). « femme » : le code pour un corps de femme.
-- « homme » / « dame » : le jeu n'a l'animation que pour ce corps. « ms » : s'arrête seule.
CATEGORIES = {
    { 'assis', 'S’asseoir' }, { 'allonge', 'S’allonger' }, { 'danse', 'Danser' }, { 'sport', 'Sport' }, { 'saluer', 'Saluer et gestes' },
}
POSES = {
    { cle = 'sol', cat = 'assis', nom = 'Par terre', code = 0x889397D6 },
    { cle = 'mediter', cat = 'assis', nom = 'Méditer', code = 0x49A7A885 },
    { cle = 'dos', cat = 'allonge', nom = 'Sur le dos', code = 0xC244946D },
    { cle = 'cote', cat = 'allonge', nom = 'Sur le côté', code = 0x6F797360 },
    { cle = 'bronzer', cat = 'allonge', nom = 'Bronzer', code = 0xB8843E57 },
    { cle = 'lire', cat = 'allonge', nom = 'Lire un livre', code = 0x35BCF519 },
    { cle = 'hiphop', cat = 'danse', nom = 'Hip-hop', code = 0x2D4B22B4 },
    { cle = 'latin', cat = 'danse', nom = 'Latino', code = 0x562CB17D },
    { cle = 'rock', cat = 'danse', nom = 'Rock', code = 0x6BDDE801 },
    { cle = 'techno', cat = 'danse', nom = 'Techno', code = 0xB99AA242 },
    { cle = 'abdos', cat = 'sport', nom = 'Abdos', code = 0x30CF8238 },
    { cle = 'velo', cat = 'sport', nom = 'Abdos vélo', code = 0xCA0D442A, homme = true },
    { cle = 'hanches', cat = 'sport', nom = 'Relevés de bassin', code = 0x3E3AA593, dame = true },
    { cle = 'burpees', cat = 'sport', nom = 'Burpees', code = 0x281E9F1E, homme = true },
    { cle = 'etirer', cat = 'sport', nom = 'S’étirer', code = 0xD9FB3C93, femme = 0x65591ABB },
    { cle = 'yoga', cat = 'sport', nom = 'Yoga', code = 0xEF7C9ECA },
    { cle = 'salut', cat = 'saluer', nom = 'Saluer, bras levés', code = 0x739EC644, ms = 4000 },
    { cle = 'acclamer', cat = 'saluer', nom = 'Acclamer', code = 0x739EC644 },
    { cle = 'notes', cat = 'saluer', nom = 'Prendre des notes', code = 0x34609DAC },
    { cle = 'magazine', cat = 'saluer', nom = 'Lire un magazine', code = 0x45252D74 },
}
-- À deux. ecart : mètres entre les deux ; face : l'un en face de l'autre, sinon côte à côte. a / b : la part de chacun.
-- Danses de couple : noms de ViceHook et d'animations-gta6. Étreinte : Frosted Homes (GPL 3).
local J, L = 'gameplay@locomotion@male_character@jason@special@dance@', 'gameplay@locomotion@female_character@lucia@special@dance@'
local BRAS = 'scripted@non_interactive_events@interaction@close_goodbye@warm-embrace@generic@stand@1m_1f'
DUOS = {
    { cle = 'etreinte', nom = 'Se saluer dans les bras', ecart = 0.55, face = true, ms = 5400, a = { dico = BRAS, clip = 'action_ped_00' }, b = { dico = BRAS, clip = 'action_ped_01' } },
    { cle = 'couple', nom = 'Danser ensemble', ecart = 1.0, face = true, a = { dico = J .. 'rock@relationship@with_lucia@style_a', clip = '0_loop_lf' }, b = { dico = L .. 'rock@relationship@with_jason@style_a', clip = '0_loop_lf' } },
    { cle = 'serre', nom = 'Danser serrés', ecart = 1.0, face = true, a = { dico = J .. 'rock@relationship@with_lucia@hold_var_a', clip = 'loop_a' }, b = { dico = L .. 'hiphop@relationship_hold@with_jason@style_a', clip = '0_loop_lf' } },
    { cle = 'battle', nom = 'Hip-hop face à face', ecart = 1.6, face = true, a = { code = 0x2D4B22B4 }, b = { code = 0x2D4B22B4 } },
    { cle = 'salsa', nom = 'Latino face à face', ecart = 1.2, face = true, a = { code = 0x562CB17D }, b = { code = 0x562CB17D } },
    { cle = 'assis2', nom = 'S’asseoir côte à côte', ecart = 1.0, a = { code = 0x889397D6 }, b = { code = 0x889397D6 } },
    { cle = 'couche2', nom = 'S’allonger côte à côte', ecart = 1.0, a = { code = 0xC244946D }, b = { code = 0xC244946D } },
}

-- ---------------------------------------------------------------- essence
-- litres : le réservoir ; cent : litres pour 100 km ; heure : litres par heure, moteur tournant ; prix du litre ; secours : le
-- dépannage ; portee : distance à la station (les relevés donnent le milieu du lieu). Les trajets du jeu sont courts :
-- la consommation est multipliée par FACTEUR.
FACTEUR = 8
MOTEURS = {
    auto = { nom = 'Voiture', litres = 60, cent = 8, heure = 1, prix = 3, secours = 150, portee = 40, station = 'auto' },
    moto = { nom = 'Moto', litres = 18, cent = 5, heure = 0.6, prix = 3, secours = 100, portee = 40, station = 'auto' },
    bateau = { nom = 'Bateau', litres = 200, cent = 40, heure = 5, prix = 4, secours = 300, portee = 150, station = 'bateau' },
    helico = { nom = 'Hélicoptère', litres = 300, cent = 60, heure = 40, prix = 6, secours = 600, portee = 400, station = 'avion' },
    avion = { nom = 'Avion', litres = 500, cent = 70, heure = 40, prix = 6, secours = 600, portee = 400, station = 'avion' },
}

-- ---------------------------------------------------------------- animaux
-- Races, modèles et prix : Frosted Homes, de Frosty9999 (GPL 3), github.com/Frosty9999/Frosted-Homes-Storage, life.rs.
-- genre : petit, chien, grand, chat, autre. Seuls les chiens attaquent ; « autre » n'a pas d'animation de caresse.
RACES = {
    { 'Chat à poil court', 'crm_cat_shorthairamerican_m_00', 400, 'chat' },
    { 'Chat de gouttière', 'crm_cat_feral_m_00', 150, 'chat' },
    { 'Labrador', 'crm_dog_retrieverlabrador_m_00', 1200, 'chien' },
    { 'Berger allemand', 'crm_dog_shepherdgerman_m_00', 1500, 'grand' },
    { 'Border collie', 'crm_dog_collieborder_f_00', 1300, 'chien' },
    { 'Berger australien', 'crm_dog_shepherdaustralian_m_00', 1300, 'chien' },
    { 'Boxer', 'crm_dog_boxer_m_00', 1200, 'chien' },
    { 'Pitbull', 'crm_dog_terrierbullpitamerican_m_00', 900, 'chien' },
    { 'Rottweiler', 'crm_dog_rottweiler_m_00', 1600, 'grand' },
    { 'Dobermann', 'crm_dog_pinscherdoberman_m_00', 1700, 'grand' },
    { 'Malinois', 'crm_dog_malinoisbelgian_m_00', 1800, 'grand' },
    { 'Foxhound', 'crm_dog_foxhoundamerican_m_00', 1000, 'chien' },
    { 'Catahoula', 'crm_dog_catahoulacur_m_00', 1000, 'chien' },
    { 'Chien de Caroline', 'crm_dog_carolina_m_00', 800, 'chien' },
    { 'Caniche', 'crm_dog_poodlestandard_f_00', 1900, 'chien' },
    { 'Bouledogue français', 'crm_dog_bulldogfrench_m_00', 2500, 'petit' },
    { 'Chihuahua', 'crm_dog_chihuahua_f_00', 900, 'petit' },
    { 'Bichon maltais', 'crm_dog_maltese_f_00', 1400, 'petit' },
    { 'Yorkshire', 'crm_dog_terrieryorkshire_f_00', 1500, 'petit' },
    { 'Lapin', 'crm_rabbit_cottontaileastern_m_00', 80, 'autre' },
    { 'Poule', 'crb_chicken_leghorn_f_00', 40, 'autre' },
    { 'Canard de Pékin', 'crb_duck_pekinamerican_m_00', 60, 'autre' },
    { 'Cochon', 'crm_pig_yorkshireamerican_m_00', 350, 'autre' },
    { 'Chèvre', 'crm_goat_alpine_f_00', 300, 'autre' },
    { 'Iguane vert', 'crr_iguana_green_m_00', 250, 'autre' },
    { 'Tortue', 'crr_tortoise_gopher_m_00', 500, 'autre' },
}
-- Aucun vétérinaire à Vice City même dans le relevé : les soigneurs du zoo y font l'affaire.
VETERINAIRES = {
    { -6839, -8, 'Clinique Pet Pep, Capri' }, { -3048, -6585, 'Animal Hospital, Key Lento' },
    { -3306, 2907, 'Waggy Tails, Kelly County' }, { 300, 482, 'Soigneurs du zoo Wildland, Vice City' },
}
