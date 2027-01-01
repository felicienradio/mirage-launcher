# Brancher mirage-action

Le pont suffit : **aucun code à ajouter** dans `mirage-online`, `mirage-ui`, `mirage-perso` ou `mirage-monde`.

`server.cfg`, après les autres :
```
ensure mirage-monde
ensure mirage-action
```
- Avec `mirage-monde` : les événements restent dans un pays, la mer brille en Mariana, `mission_permise` est respectée.
  `mirage-monde` demande `set vimp_weather none`.
- Sans elle : un événement vaut pour toute la carte, change `vimp_weather`, puis remet l'ancienne valeur.

## Déjà fait : les noms des deux nouveaux comptes
Ajouté dans `mirage-online/economie.lua`, à la fin de la ligne `comptes = { … }`, ajouter avant l'accolade :
```lua
, rue = 'La rue', missions = 'Missions de Mirage'
```

## Ce que la ressource utilise des autres
- `mirage-online` : le pont, et les évènements client `mirage:gps`, `metier:alerte`.
- `mirage-ui` : les évènements client `mirage-ui:mission` et `mirage-ui:alerte`.
- `mirage-monde` : `pays_de`, `nom_pays`, `meteo`, `imposer_meteo`, `mission_permise`.

## Limite connue
Une mission de cette ressource et une valise ou une bagarre de `mirage-online` peuvent se faire en même temps : elles se
partagent alors le même panneau à l'écran.
