# Ce que l'assemblage doit brancher

> **Fait** : tous les blocs `mirage-online` et la carte sont branchés. Ne pas les appliquer une deuxième fois (ni `brancher-mirage-monde.ts`). `M.monde` est finalement dans `server.lua`, et l'impôt est une fonction dans `banque.lua`. Reste : `server.cfg`.

Sans ces lignes, `mirage-monde` marche, mais les métiers, missions, amendes et salaires ignorent les pays. Chaque bloc « avant » se trouve une seule fois.

## Réglages du serveur (`server.cfg`)
```
set vimp_time real
set vimp_time_utc_offset 1
set vimp_weather none
ensure mirage-monde
```
`vimp_time real` : une journée dure 24 heures ; `vimp_time_scale` ne sert alors plus. La ressource passe seule à 2 l'été.
`vimp_weather none` est obligatoire : sinon VI:MP remet sa météo partout. `ensure` va après `mirage-online`.
Pour voir des habitants, `vimp_npc_dense` et `vimp_traffic_dense` doivent être au-dessus de 0 (0 par défaut).

## mirage-online/pont.lua
Avant :
```lua
exports('points', function() return M.points() end)
```
Après :
```lua
exports('points', function() return M.points() end)
exports('finir_service', function(id) if M.finir_service then M.finir_service(id) end end)
exports('sac', function(id) return M.sac_liste(id) end)          -- { { cle, nom, n, prix, arme }, … }
exports('retirer', function(id, o, n) return M.sac_retirer(id, o, n) end)
-- Demander quelque chose à mirage-monde ; rien si elle n'est pas là.
function M.monde(quoi, ...)
    if GetResourceState('mirage-monde') ~= 'started' then return nil end
    local X = exports['mirage-monde']
    local r = table.pack(pcall(function(...) return X[quoi](X, ...) end, ...))
    if r[1] then return table.unpack(r, 2, r.n) end
end
```

## mirage-online/boutiques.lua (la douane)
Avant :
```lua
local function casier(cle) return lire('casier:' .. cle) or {} end
```
Après :
```lua
function M.sac_liste(id)
    local cle, l = M.comptes(id), {}
    if cle then for o, n in pairs(sac(cle)) do l[#l + 1] = { cle = o, nom = OBJETS[o].nom, n = n, prix = OBJETS[o].prix, arme = (OBJETS[o].arme or OBJETS[o].effet == 'munitions') and true or false } end end
    return l
end
function M.sac_retirer(id, o, n)
    local cle = M.comptes(id)
    n = entier(n, 9999)
    if not cle or not OBJETS[o] or not n or not bouger(cle, o, -n) then return false end
    if not sac(cle)[o] then lacher(id, o) end
    return true
end
local function casier(cle) return lire('casier:' .. cle) or {} end
```

## mirage-online/metiers_serveur.lua (service, puis amendes)
Avant :
```lua
    service[id] = q
    dire_service(id)
```
Après :
```lua
    local permis, pourquoi = M.monde('peut_exercer', id, q)
    if permis == false then return M.dire(id, pourquoi) end
    service[id] = q
    dire_service(id)
```
Avant :
```lua
    n = math.min(n, M.argent(c))
    if n > 0 and not M.ajouter(c, -n, 'Amende', 'e:ville') then return end
    local part = math.floor(n * TARIF.part_amende)
    if part > 0 then M.ajouter(id, part, 'Part d’amende', 'e:ville') end
```
Après :
```lua
    n = math.min(M.monde('amende', c, n) or n, M.argent(c))
    local caisse = M.monde('compte', M.monde('pays_de', c)) or 'e:ville'
    if n > 0 and not M.ajouter(c, -n, 'Amende', caisse) then return end
    local part = math.floor(n * TARIF.part_amende)
    if part > 0 then M.ajouter(id, part, 'Part d’amende', caisse) end
```

## mirage-online/server.lua (livraisons)
Avant :
```lua
    if not a_un(src, 'depot') then return dire(src, 'Il faut partir d’un dépôt de livraison.') end
```
Après :
```lua
    if not a_un(src, 'depot') then return dire(src, 'Il faut partir d’un dépôt de livraison.') end
    if metier(src) == 'livreur' then
        local permis, pourquoi = MIRAGE.monde('peut_exercer', tonumber(src), 'livreur')
        if permis == false then return dire(src, pourquoi) end
    end
```

## mirage-online/missions.lua (pas de mission à l'étranger)
Une mission spéciale appelle `M.monde('mission_permise', id, true)`.
Avant :
```lua
    if M.empeche(id) then return 'Pas maintenant.' end
```
Après :
```lua
    if M.empeche(id) then return 'Pas maintenant.' end
    local permis, pourquoi = M.monde('mission_permise', id)
    if permis == false then return pourquoi end
```

## mirage-online/banque.lua (impôt du pays sur les salaires)
Avant :
```lua
                local retenu = l.aide and 0 or math.floor(l.n * ECO.impot)
                transferer(caisse, 'b:' .. cle, l.n - retenu, 'Salaire ' .. m)
                if retenu > 0 and caisse ~= 'e:ville' then transferer(caisse, 'e:ville', retenu, 'Impôt sur les salaires') end
```
Après :
```lua
                local taux, tresor
                if not l.aide then taux, tresor = MIRAGE.monde('impot_de', cle, l.metier) end
                tresor = tresor or 'e:ville'
                local retenu = l.aide and 0 or math.floor(l.n * (taux or ECO.impot))
                transferer(caisse, 'b:' .. cle, l.n - retenu, 'Salaire ' .. m)
                if retenu > 0 and caisse ~= tresor then transferer(caisse, tresor, retenu, 'Impôt sur les salaires') end
```
La « paie prévue » du téléphone (`prevu`) garde 10 % : à changer aussi si on veut le chiffre exact.

## Carte Mirage
`mirage-monde/frontieres.json` : `[{ cle, nom, couleur, trace: [[x, y], …] }]`, quatre contours fermés, en coordonnées du jeu. Même chose en direct : `exports['mirage-monde']:trace()`.
Mettre « GTA VI Landmarks Data (CC BY 4.0) — https://map.gtadb.org » dans les crédits de la carte.

## Ce que `mirage-monde` offre aux autres (serveur)
| Fonction | Rend |
|---|---|
| `pays_de(id)`, `pays_a(x, y)`, `nom_pays(p)` | `vice`, `mariana`, `gellhorn`, `kalaga` ou nil |
| `nationalite(id)`, `papiers(id)`, `en_regle(id, p)` | pour la carte d'identité |
| `peut_exercer(id, metier)`, `affectation(id, metier)`, `mission_permise(id, speciale)` | oui/non et pourquoi ; pays et ville ; oui/non et pourquoi |
| `loi(p, nom)`, `amende(id, n)`, `impot_de(cle, metier)`, `couvre_feu(p)`, `compte(p)`, `chef_police(id)` | lois, caisse, chef de police |
| `meteo(p)`, `imposer_meteo(p, id, secondes)` | `{ id, nom, degres }` ; pour les tempêtes |
| `laisser_passer(id, secondes)` | à appeler avant de déplacer un joueur dans un autre pays |

Évènement serveur : `mirage:pays` (id, avant, après) ; `avant` est nil à l'arrivée en ville.

## À prévoir
Tous les lieux de travail actuels sont à Key Lento, donc en Mariana. Pour travailler ailleurs, un admin doit y poser un commissariat, une caserne, etc. avec `/poser`.
