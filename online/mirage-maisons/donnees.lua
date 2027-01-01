-- Données de Frosted Homes & Storage (GPL 3) — https://github.com/Frosty9999/Frosted-Homes-Storage
-- Noms traduits pour Mirage. x, y, z : l'intérieur, pas la porte.
MAISONS = {
    { id = "velvet_palm", nom = "Motel Velvet Palm", genre = "motel", prix = 4500, x = -1139.60, y = -971.80, z = 2.40, dedans = { x = -1133.69, y = -965.69, z = 5.67 } },
    { id = "sunrise", nom = "Motel Sunrise", genre = "motel", prix = 5500, x = -947.42, y = -930.32, z = 3.20, dedans = { x = -949.25, y = -936.30, z = 2.11 } },
    { id = "sunlite", nom = "Motel Sunlite", genre = "motel", prix = 6500, x = 1914.70, y = 415.46, z = 7.72, dedans = { x = 1916.33, y = 420.17, z = 6.18 } },
    { id = "manatee", nom = "Motel Manatee", genre = "motel", prix = 7500, x = -3018.10, y = -4118.74, z = 2.90, dedans = { x = -3017.00, y = -4114.38, z = 1.85 } },
    { id = "plaza_island", nom = "Motel Plaza Island", genre = "motel", prix = 8500, x = -5151.67, y = -3125.22, z = 3.90, dedans = { x = -5147.35, y = -3122.29, z = 2.81 } },
    { id = "apt_10th_ave", nom = "Appartement 10e Avenue", genre = "apartment", prix = 9500, x = -1001.5, y = 1070.5, z = 6.1, dedans = { x = -996.92, y = 1073.16, z = 5.06 } },
    { id = "starlet", nom = "Motel Starlet", genre = "motel", prix = 11000, x = -5338.86, y = 3504.67, z = 67.00, dedans = { x = -5344.22, y = 3511.42, z = 65.80 } },
    { id = "big_day", nom = "Motel Big Day", genre = "motel", prix = 13000, x = -2787.20, y = 4519.99, z = 24.24, dedans = { x = -2784.01, y = 4519.95, z = 22.89 } },
    { id = "grayson", nom = "Motel Grayson", genre = "motel", prix = 16500, x = -4238.50, y = 7337.77, z = 51.92, dedans = { x = -4223.44, y = 7347.29, z = 42.64 } },
    { id = "ch4_hotel_lobby", nom = "Hôtel, chambre du bas", genre = "hotel", prix = 19500, x = 1987.31, y = 1588.54, z = 4.54 },
    { id = "cottage_hamlet", nom = "Petite maison de Hamlet", genre = "cottage", prix = 22000, x = -2668.8, y = -3226.7, z = 6.7, dedans = { x = -2666.12, y = -3225.86, z = 6.05 } },
    { id = "ch4_hotel_suite_701", nom = "Hôtel, suite 701", genre = "hotel", prix = 27500, x = 2001.47, y = 1588.82, z = 25.72, dedans = { x = 2001.47, y = 1588.82, z = 25.72, n = 126465 } },
    { id = "kingfishers", nom = "Maison sur pilotis", genre = "house", prix = 35000, x = 79.04, y = -3049.01, z = 2.40, dedans = { x = 77.20, y = -3040.86, z = 4.91 } },
    { id = "house_ss2", nom = "Maison de Southside 2", genre = "house", prix = 38000, x = -1874.5, y = -2074.7, z = 5.8, dedans = { x = -1873.32, y = -2068.29, z = 4.83 } },
    { id = "abandoned_cabin", nom = "Cabane abandonnée", genre = "cabin", prix = 42000, x = -4536.23, y = -2379.90, z = 2.92, dedans = { x = -4535.41, y = -2381.63, z = 1.35 } },
    { id = "house_9th_ave", nom = "Maison 9e Avenue", genre = "house", prix = 48000, x = -778.7, y = 1470.7, z = 4.0, dedans = { x = -774.56, y = 1473.80, z = 2.95 } },
    { id = "house_ky34", nom = "Maison de Key Lento", genre = "house", prix = 55000, x = -2214.50, y = -5454.20, z = 3.60, dedans = { x = -2205.96, y = -5453.57, z = 2.65 } },
    { id = "house_tw2", nom = "Maison de la côte ouest", genre = "house", prix = 58000, x = -2799.80, y = -3328.70, z = 4.60, dedans = { x = -2803.19, y = -3324.80, z = 3.62 } },
    { id = "house_ss42", nom = "Maison de Southside", genre = "house", prix = 65000, x = -1356.46, y = -726.73, z = 4.48, dedans = { x = -1352.81, y = -733.92, z = 2.74 } },
    { id = "cabin_tallaloko", nom = "Chalet de Tallaloko", genre = "cabin", prix = 82000, x = -1958.5, y = 7047.4, z = 44.8, dedans = { x = -1953.14, y = 7044.47, z = 43.79 } },
    { id = "lake_view", nom = "Chalet vue sur lac", genre = "cabin", prix = 95000, x = -2019.21, y = 7045.94, z = 41.80, dedans = { x = -2015.73, y = 7042.18, z = 40.24 } },
    { id = "house_belville", nom = "Maison de Belville", genre = "house", prix = 108000, x = -1444.0, y = 2986.4, z = 15.2, dedans = { x = -1443.49, y = 2993.86, z = 14.24 } },
    { id = "house_tw5", nom = "Maison du nord", genre = "house", prix = 118000, x = -1419.20, y = 2989.10, z = 14.80, dedans = { x = -1414.44, y = 2995.35, z = 14.74 } },
    { id = "private_res", attente = true, nom = "Résidence privée", genre = "house", prix = 128000, x = -773.90, y = 1138.60, z = 3.10 },
    { id = "house_kelly_county", nom = "Maison du comté de Kelly", genre = "house", prix = 140000, x = -2585.3, y = 4244.0, z = 23.2, dedans = { x = -2577.77, y = 4245.04, z = 22.21 } },
    { id = "calder", nom = "Maison Calder", genre = "house", prix = 150000, x = 1840.19, y = 347.09, z = 3.90, dedans = { x = 1848.68, y = 357.06, z = 2.77 } },
    { id = "watson_bay_1", nom = "Maison de Watson Bay", genre = "house", prix = 165000, x = -2202.06, y = -5238.58, z = 3.50, dedans = { x = -2195.02, y = -5239.37, z = 6.10 } },
    { id = "house_watson_lake", nom = "Maison du lac Watson", genre = "house", prix = 175000, x = -4578.9, y = -2939.8, z = 6.3, dedans = { x = -4580.71, y = -2932.35, z = 5.23 } },
    { id = "jason_house", attente = true, nom = "Maison de Jason", genre = "house", prix = 215000, x = -2351.63, y = -5522.83, z = 8.42 },
    { id = "house_lake_bonner", nom = "Maison du lac Bonner", genre = "house", prix = 235000, x = -15.9, y = 3507.9, z = 3.7, dedans = { x = -6.17, y = 3509.53, z = 2.68 } },
    { id = "winery_house", nom = "Maison du vignoble", genre = "house", prix = 275000, x = -3866.96, y = 5318.86, z = 56.51, dedans = { x = -3872.11, y = 5309.93, z = 52.33 } },
    { id = "mansion_leaf_links", attente = true, nom = "Villa du golf", genre = "mansion", prix = 420000, x = 537.4, y = 2288.2, z = 4.3 },
    { id = "mansion_capri", nom = "Villa de Capri", genre = "mansion", prix = 600000, x = -6661.0, y = -263.7, z = 5.7, dedans = { x = -6655.13, y = -246.69, z = 8.64 } },
    { id = "mansion_star_island", attente = true, nom = "Villa de Star Island", genre = "mansion", prix = 900000, x = 595.1, y = 378.9, z = 4.8 },
}
-- Les portes : numéro du jeu, en hexadécimal ; les maisons sans liste : voir client.lua.
PORTES = {
    apt_10th_ave = { 0x40b48587b3137644, 0x9cce074ac45b3d0d, 0xc9a2e30bb7b464de, 0xa5a47d59d062ce51, 0x76311e7bd1796ec8, },
    house_9th_ave = { 0xf3e8f40ddd459755, 0x3247c6dd1fc9fe45, 0xcfce528c5d1cd601, 0x4e86ceaa35d86ed9, 0xe82fa135ef57965b, },
    mansion_capri = { 0xa746a433b81cf206, 0x17f2deada907e3d7, 0x585d074ac928b27b, 0x590500b91cfce1f6, 0xa0d429e59430c79c, 0x3002243ade6bddbd, 0x40e6500e46dcabe2, 0xbd6d0756f5094ce1, 0xe3a3cbed38e43903, 0xce7280ea30f38808, 0x22bc15dccbb290f3, 0x41ae6ac07fdc9643, 0x4882fa369bfd6b7d, },
    mansion_star_island = { 0xfa3329dcaa69e715, 0x7f6b1ebd52355dce, 0xe8d8bd9cf35c9bf3, 0xc0598a897d0f6273, 0xc832659f0919a6aa, 0xa67f74e8f15680c4, 0xfc0b7c447c8c52de, 0x46b4be701b3c6a75, 0xf6a13a14daf5a864, 0x6003e337a38474e0, 0x42d85b7956c5b7cc, 0xee1c5663ebc038b5, 0x2d7c24c58978fb71, },
    mansion_leaf_links = { 0xf0151182d851f5fd, 0x12157e7c51ad399b, 0x710e5d90f2ac3818, 0x5cda4583de1743be, 0xcc65ee026b5edad6, 0xfe91a4b92a265a44, 0xe6fa6d90e571531f, 0x75f5b8c8a942bb3c, 0x5d929fa9a0b251f5, 0x3c7aebe084eddf4b, 0x0c64de9de0b2afed, 0x9d4e5a772c4e2c87, 0xcbea8810488e1707, 0xd91d950c1b57fc12, 0xd8a38418a45375d0, 0x6e5711574a479458, 0xc70f18ad546b6c50, 0xd0b6e4be587562e9, 0x0a2cba1bd7525d76, 0x4f0f15900d40fa9d, 0x707b7cf72abc7a48, 0xb1ec2af2f9644da4, },
    house_belville = { 0x32ab4442aa99d356, 0xcb3b6ce022ce9901, 0x067762b2276325b0, 0x5df182355b591dac, 0xdc58598b5b26be1a, 0xaf7d4973d59bee4b, 0x1506f96a904124a8, 0xdc6f7bee2274ecd2, 0xdbddfb97f1e74a6b, 0xe5cddd0652630448, 0x597d9d0374bfe3a7, 0xa3895fd34513fe27, 0x802a24f69cffd503, },
    house_lake_bonner = { 0xed1e28819967019c, 0xa43461cf5e3742ac, 0x1ad9076dd2d7f794, 0x2390824e009ef95c, 0x170d038f4ba245e6, 0xcfead991f5272b14, 0xea3f029482366608, 0x29b7cedd26440305, 0x0a83c1914859a667, },
    house_ss42 = { 0xb7f44fc0431a550e, 0x62c4df353f235aea, 0x01d06b2e725f85dc, },
    cottage_hamlet = { 0x8c9c6604345e428f, 0xdced77567133ace6, 0xff9b472080395945, 0xd2681b047d2aa5f5, 0x3ca4856eb5100aa4, 0xb28fe5e8572d5ba1, },
    cabin_tallaloko = { 0x06f6f66092d80c42, 0x42c808d1a4924da9, 0x254f0ed43d8a7d91, 0x91d6b378f40ff46b, 0x62e709fc21e4b176, 0xccf3705affd2cba2, 0xde02e36d27a3762d, 0x1a20062234774b68, 0x0c6ba7ff3d9e172b, 0xe00c9934c5e48a31, },
    house_watson_lake = { 0x7959a58df8257165, 0x382680e94d70948b, 0xda738c78d744fb93, 0x59f48cf6b47ea72e, 0x2cb00a4cc6eb30ea, 0x43c100c2cc0a30c0, 0xa424f04ee426f27d, 0xac1ede4a8f190fc7, 0x86133271562ba08e, 0x6dc92ad05aa8a472, },
    house_kelly_county = { 0x08134dac18100bbc, 0xdff3d8a3176dda19, 0x722704c0839f8c18, 0x99c470b96f5673aa, 0x0ad224b2b7fd6860, 0x7be8696f9ae74b7b, 0x09b95247f63d6a92, 0x678d4e1f9a47a4b4, 0x6256177d5ca6064a, 0xc090c1200b8d62a8, 0x0c27d3ca12e4c36d, },
    house_ss2 = { 0x88ad393149ae2622, 0x987c336badc8f29f, 0x7075ce9cdc0794eb, 0x1978cbeae8602039, 0xb3dbcea1becc5d55, 0x67a96a76629d4798, 0xb7fbdaea04d69007, 0x51c30bc23d782c99, 0xcb383ed52cfebb3c, 0xf5bd6cd090aa39e3, 0xe4be741779764154, 0x655b60b7ee30e581, 0xa7fb328a0f3b635d, 0x39c1dd25c644cf33, },
    jason_house = { 0x1e35a8a756c77ffb, 0x267dbb9df962b729, 0xc5255e09e9c3e088, },
}
-- Les places de garage : x, y, z, cap en degrés.
PLACES = {
    house_9th_ave = { { -788.13, 1476.78, 3.7, 311.8 }, { -782.61, 1481.30, 3.6, 310 }, },
    house_belville = { { -1433.35, 2982.35, 15.1, 0 }, },
    house_kelly_county = { { -2580.20, 4234.70, 23.2, 302 }, { -2588.62, 4227.36, 23.0, 303 }, },
    house_ss2 = { { -1865.07, -2079.67, 4.9, 332 }, { -1861.37, -2072.82, 4.8, 331 }, },
    house_ss42 = { { -1351.41, -723.15, 3.5, 204 }, { -1353.71, -718.25, 3.5, 206 }, },
    mansion_star_island = { { 603.95, 370.97, 4.8, 120 }, { 617.17, 378.94, 4.7, 209 }, { 620.60, 387.29, 4.7, 298 }, { 613.36, 399.99, 4.8, 30 }, { 603.16, 393.76, 4.8, 30 }, },
    mansion_leaf_links = { { 519.82, 2260.84, 3.9, 268 }, { 556.26, 2262.77, 3.9, 181 }, { 545.95, 2257.16, 3.9, 92 }, { 531.00, 2256.56, 3.9, 93 }, },
    jason_house = { { -2350.37, -5532.45, 2.9, 5 }, { -2338.74, -5529.79, 3.0, 359 }, { -2338.70, -5537.76, 2.9, 2 }, },
}

-- `attente` : adresses connues, mais dont le jeu ne charge pas (encore) l'intérieur. Elles ne sont pas en vente.
do
    local bonnes = {}
    for _, m in ipairs(MAISONS) do if not m.attente then bonnes[#bonnes + 1] = m end end
    MAISONS = bonnes
end
