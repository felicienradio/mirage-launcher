-- Ce qui se vend et se porte. `prix` en dollars, `poids` en grammes, `ou` : le magasin (boutique ou armurerie).
SAC_MAX, SAC_SORTES = 20000, 16
OBJETS = {
    eau = { nom = 'Bouteille d’eau', prix = 3, poids = 500, ou = 'boutique', rayon = 'Boissons', effet = 'vie', valeur = 5, soif = 40, geste = 'Tu bois.' },
    soda = { nom = 'Soda', prix = 4, poids = 350, ou = 'boutique', rayon = 'Boissons', effet = 'vie', valeur = 8, soif = 30, faim = 5, geste = 'Tu bois.' },
    cafe = { nom = 'Café', prix = 5, poids = 250, ou = 'boutique', rayon = 'Boissons', effet = 'vie', valeur = 8, soif = 20, geste = 'Tu bois.' },
    barre = { nom = 'Barre chocolatée', prix = 3, poids = 80, ou = 'boutique', rayon = 'À manger', effet = 'vie', valeur = 6, faim = 15, geste = 'Tu manges.' },
    sandwich = { nom = 'Sandwich', prix = 9, poids = 300, ou = 'boutique', rayon = 'À manger', effet = 'vie', valeur = 18, faim = 40, geste = 'Tu manges.' },
    burger = { nom = 'Burger', prix = 12, poids = 350, ou = 'boutique', rayon = 'À manger', effet = 'vie', valeur = 25, faim = 55, geste = 'Tu manges.' },
    pansement = { nom = 'Pansements', prix = 40, poids = 150, ou = 'boutique', rayon = 'Soins', effet = 'vie', valeur = 35, geste = 'Tu te soignes.' },
    soin = { nom = 'Trousse de soin', prix = 150, poids = 900, ou = 'boutique', rayon = 'Soins', effet = 'soin', geste = 'Tu te soignes. Toute ta santé est revenue.' },
    reparation = { nom = 'Kit de réparation', prix = 250, poids = 5000, ou = 'boutique', rayon = 'Outils', effet = 'reparer', geste = 'Tu répares le véhicule.' },
    gilet = { nom = 'Gilet pare-balles', prix = 400, poids = 4000, ou = 'armurerie', rayon = 'Protection', effet = 'gilet', geste = 'Tu mets le gilet.' },
    batte = { nom = 'Batte de baseball', prix = 90, poids = 1000, ou = 'armurerie', rayon = 'Armes', arme = 'weaponspec_melee_bat_default' },
    couteau = { nom = 'Couteau', prix = 120, poids = 300, ou = 'armurerie', rayon = 'Armes', arme = 'weaponspec_melee_knife_default' },
    pistolet = { nom = 'Pistolet', prix = 1800, poids = 1100, ou = 'armurerie', rayon = 'Armes', arme = 'weaponspec_pistol_civilian_default', permis = true, feu = true },
    revolver = { nom = 'Revolver', prix = 2400, poids = 1300, ou = 'armurerie', rayon = 'Armes', arme = 'weaponspec_revolver_civilian_default', permis = true, feu = true },
    fusil = { nom = 'Fusil à deux coups', prix = 3600, poids = 3500, ou = 'armurerie', rayon = 'Armes', arme = 'weaponspec_shotgun_double_default', permis = true, feu = true },
    munitions = { nom = 'Boîte de munitions', prix = 110, poids = 500, ou = 'armurerie', rayon = 'Munitions', effet = 'munitions', valeur = 24, permis = true, geste = 'Munitions chargées dans ton arme.' },
}
PERMIS_ARME = 1500       -- versé à la ville
HABIT_PRIX = 80          -- par pièce changée
FOURRIERE, ESSAI_AUTO, AUTOS_MAX = 300, 90, 6
-- Les voitures du concessionnaire, avec leur nom dans le jeu.
AUTOS = {
    buggy = { nom = 'Dominator Buggy', prix = 14000, modele = '0x10B562DEC1E138AA' },
    lowline = { nom = 'Lowline', prix = 18000, modele = '0xE72C86983FEF4C16' },
    montagne = { nom = 'Vapid Montagne', prix = 21000, modele = '0xAB8A9425D879B1C4' },
    bison = { nom = 'Bison', prix = 24000, modele = '0x090032E09079F6FE' },
    buffaloc = { nom = 'Buffalo Classic', prix = 27000, modele = '0x4A107770FE63D53A' },
    landstalker = { nom = 'Landstalker', prix = 30000, modele = '0x0969E976D376E60B' },
    buffalo = { nom = 'Buffalo', prix = 34000, modele = '0x006FB8715D528CAE' },
    granger = { nom = 'Granger', prix = 36000, modele = '0x1226EFAFEE3CCE80' },
    gauntlet = { nom = 'Gauntlet', prix = 42000, modele = '0x1E4C5B339626C217' },
}
