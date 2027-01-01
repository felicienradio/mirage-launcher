# Le pont : écrire une nouvelle ressource Mirage

Chaque nouveauté vit dans **sa propre ressource** (`mirage-vie`, `mirage-maisons`, `mirage-monde`…). Elle ne modifie pas
`mirage-online`, `mirage-ui` ni `mirage-perso` : elle leur parle par ce qui suit (code : `mirage-online/pont.lua`).
Dans son `fxmanifest.lua` : `dependency 'mirage-online'`.

## Serveur : `exports['mirage-online']:…`
| Fonction | Rend |
|---|---|
| `cle(id)` | l'identifiant du **personnage** choisi, ou nil. Tout ce qu'on garde (KVP) se range sous cette clé |
| `qui(cle)` | le joueur connecté qui a ce personnage, ou nil |
| `nom(id)`, `ou(id)` | nom du personnage ; `{x,y,z}` vu par le serveur, ou nil |
| `dire(id, texte)`, `dollars(n)` | message dans le chat ; « 1 200 $ » |
| `admin(id)`, `empeche(id)` | admin ? ; mort, menotté ou en prison ? |
| `metier(id)`, `en_service(id)`, `changer_metier(id, m)` | clé du métier (`civil`, `police`, `pompier`, `eboueur`, `livreur`, `taxi`) |
| `etoiles(id)`, `rechercher(id, n)` | indice de recherche ; l'augmenter |
| `argent(id)` | liquide + banque |
| `payer(id, compte, n, motif)` | vrai si le joueur a payé (liquide puis carte) au compte d'entreprise |
| `gagner(id, compte, n, motif)` | vrai si le compte a versé en banque |
| `caisse(compte)`, `virer(de, vers, n, motif)` | solde ; virement entre comptes d'entreprise |
| `demander(id, {titre, texte, oui, non, duree}, suite)` | question à l'écran, puis `suite(reponse)` |
| `points()` | les lieux posés sur la carte `{type, nom, x, y, z}` |

Comptes : `'e:ville'`, `'e:commerce'`, ou un nouveau `'e:quelquechose'`. L'argent ne se crée jamais : il va d'un compte à l'autre.

## Appli de téléphone, au style Mirage, sans écrire d'interface
```lua
local P = exports['mirage-online']
P:appli{ cle = 'maisons', nom = 'Maisons', couleurs = '#ffb36b,#d9672a', icone = 'M12 3l9 8h-3v9H6v-9H3z' } -- tracé SVG 24×24
AddEventHandler('mirage:app:action', function(id, cle, action, valeur, champs)
    if cle ~= 'maisons' then return end
    -- action 'ouvrir' : la page vient d'être ouverte
    P:montrer(id, 'maisons', { titre = 'Maisons', retour = nil, vider = { 'prix' }, blocs = {
        { t = 'titre', texte = 'À vendre' }, { t = 'texte', texte = '…' }, { t = 'vide', texte = 'Rien ici.' },
        { t = 'ligne', titre = 'Studio', sous = 'Vice Beach', fin = '4 500 $', action = 'voir', valeur = 3 },
        { t = 'champ', cle = 'prix', texte = 'Ton prix', chiffres = true, max = 7 }, -- revient dans champs.prix
        { t = 'jauge', titre = 'Essence', valeur = 60 }, { t = 'bouton', texte = 'Acheter', action = 'acheter', valeur = 3, genre = 'vert' },
    } })
end)
P:prevenir(id, 'maisons', 'Loyer', 'À payer avant ce soir') -- notification
```
Relancer `P:appli` si `mirage-online` redémarre (`onResourceStart`). Textes courts : le téléphone est étroit.

## Règles
- **Le serveur décide tout** : position, prix, droit, délai. Un jeu modifié peut envoyer n'importe quel évènement : vérifier type,
  longueur, distance (`ou(id)`), et limiter la cadence.
- Français simple à l'écran. Violet nuit. Ni menu déroulant, ni barre de défilement Windows, ni cercle bleu au sol.
- Touches prises : E (agir), F1 (menu), flèche du haut (téléphone), M (carte), F2 (VI:MP), T (chat), H, Y, N. Une touche nouvelle passe par
  `RegisterKeyMapping`, et ce qu'elle fait doit aussi exister dans une appli.
- E est écouté par `mirage-ui` ; sa ressource peut lire l'état de la touche, mais ne doit rien faire si `mirage-ui` a un lieu affiché.
- Code repris d'un mod libre : en-tête de fichier avec auteur, lien et licence, et ligne dans `CREDITS.md` de la ressource. Mirage est
  en GPL 3. Un mod sans licence écrite : ne pas lire son code pour le copier, refaire l'idée.
- Pièges du jeu : cap en radians, sauf `CreateVehicle` (degrés) ; `CreateX` dans un `CreateThread` ; **ne jamais appeler la native
  0xCB938A84ADA7AA53** (fige le jeu) ; `IsModelInCdimage` rend toujours faux ; entourer les natives d'un `pcall`.
