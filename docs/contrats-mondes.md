# Contrats des mondes (vague 1)

Les noms figés que se partagent les tâches 2 (progression), 3 (obstacles), 4 (World) et 5 (UI) de la spec
`docs/specs/2026-12-14-agrandissement-vague1.md`. Un nom de cette page ne change pas sans prévenir les autres tâches.
Les textes vus par le joueur n'affichent jamais ces noms techniques (tags, attributs, unités).

## Les mondes : `src/partage/Mondes.luau`

| numero | id (stable) | nom affiché | nbEtapes | type |
|---|---|---|---|---|
| 1 | `tuto` | Tuto | `Reglages.NB_ETAPES` (15) | `parcours` |
| 2 | `tour` | L'Ascension | 6 | `tour` |
| 3 | `ciel` | Ciel | 12 | `parcours` |
| 4 | `usine` | Usine | 12 | `parcours` |

- Checkpoints d'un monde : `0` (départ) à `nbEtapes` (arrivée du monde). HUD d'un `parcours` : « Ciel · 4/12 » (étape /
  nbEtapes) ; HUD de la `tour` : hauteur et chrono, comme aujourd'hui.
- Tour : `0` = le pied, `1..5` = le début des tranches 2 à 6 (une par tranche), `6` = le sommet.
- L'`id` est ce que gardent la sauvegarde, les attributs et les noms de classement. Un monde nouveau s'ajoute à la fin.
- Fonctions : `liste()`, `nombre()`, `premier()`, `obtenir(id)` (nil si inconnu ou pas une chaîne), `suivant(id)` (nil
  après le dernier : son `nom` est le titre de la transition), `etapeValide(id, etape)` (entier de 0 à nbEtapes),
  `estArrivee(id, etape)`.
- `src/partage/Etapes.luau` reste la liste des zones du tuto, inchangée.

## Checkpoints sur les cartes (tâches 2 et 4)

Tag `Checkpoint` + attribut `Numero` (entier, 0..nbEtapes) + attribut **`Monde`** (string, id du monde). Sans
attribut `Monde`, le checkpoint est du tuto (les cartes actuelles ne bougent pas). Pour la tour, le checkpoint 0 est au
pied et le 6 au sommet (ils peuvent partager la pièce `PiedAscension` / `SommetAscension`).
À mettre à jour avec : `verifier-contrats.luau` contrôle aujourd'hui que **tous** les `Numero` font exactement
0..`NB_ETAPES` ; il doit passer à « pour chaque monde, exactement 0..nbEtapes », lu dans `Mondes.luau`.

## Attributs du joueur (posés par le serveur, lus par l'interface)

| Attribut | Constante | Type | Sens |
|---|---|---|---|
| `Monde` | `Mondes.ATTRIBUT_MONDE` | string | id du monde en cours |
| `EtapeMonde` | `Mondes.ATTRIBUT_ETAPE` | number | dernier checkpoint atteint dans ce monde (0..nbEtapes) |
| `DebutMonde` | `Mondes.ATTRIBUT_DEBUT` | number ou absent | heure serveur (`GetServerTimeNow`) du départ du chrono du monde ; absent = chrono arrêté |

Chrono affiché = `workspace:GetServerTimeNow() - DebutMonde`. `EnAscension` (existant) ne change pas.

## Remotes : `src/partage/Remotes.luau`

- **`FinMonde(fin)`**, serveur → client, à l'arrivée de **chaque** monde (tuto et tour compris). Charge construite par
  `Remotes.finMonde(monde, temps, classable, record, suivant)` (testée) :
  `{ monde: string, temps: number (s), classable: boolean, record: boolean, suivant: string? }`.
  `record` est toujours `false` quand `classable` est `false`. L'interface affiche le bandeau de 3 s (« Ciel terminé ! »,
  temps, « Nouveau record » ou « non classé »), puis la transition au titre `Mondes.suivant(monde).nom` ; le serveur place
  le joueur au départ du monde suivant `Reglages.TRANSITION_MONDE` s après l'envoi. `suivant = nil` : dernier monde,
  pas de transition.
- **`DemanderRecommencer()`** (existant, aucun argument) : désormais « repartir du checkpoint 0 du monde en cours »
  (confirmation côté interface). Le serveur sait le monde ; les mondes déjà franchis restent acquis.
- `Arrivee` et `EtatAscension.recordSommet` restent envoyés tant que l'interface les lit ; la tâche 2 les retire quand
  l'interface est passée à `FinMonde`.

## Obstacles : `src/partage/ObstaclesMondes.luau`

Chaque tag se pose sur une **BasePart ancrée** dans sa pose de repos (sa position à l'instant `Decalage`). Ses BasePart
enfants suivent le même déplacement rigide (décor). Temps = heure serveur `workspace:GetServerTimeNow()` ; un `Decalage`
est une heure de ce temps-là modulo la période (0 convient, deux obstacles voisins décalés de 1,5 s : `Decalage = 1.5`).
Les fonctions de position servent au client (animation de chaque image), au serveur (jugement) et aux contrôles de carte.

Lecture : `xxxDepuisAttributs(piece:GetAttributes(), ObstaclesMondes.defauts())` rend les paramètres ou `nil`. Un
attribut facultatif absent prend le défaut ; une valeur présente mais absurde ou hors borne **refuse** l'obstacle (le
contrôle de carte doit échouer dessus). Seule la poussée du marteau est plafonnée au lieu d'être refusée.

| Tag | Attribut | Type, unité | Défaut | Bornes |
|---|---|---|---|---|
| `Helice` | `Vitesse` | number, degrés/s, signe = sens (positif = anti-horaire vu de dessus) | `HELICE_VITESSE` 45 | ≠ 0, \|v\| ≤ `HELICE_VITESSE_MAX` 90 |
| | `Decalage` | number, s | 0 | fini |
| | (taille) | rayon = demi-diagonale horizontale (`rayonHelice`) | | ≤ `HELICE_RAYON_MAX` 15 (au-delà : signalé par le serveur, risque de rappel par la surveillance) |
| `PlateformeMobile` | `Deplacement` | Vector3, studs, de la pose à l'autre bout | obligatoire | non nul |
| | `Periode` | number, s, un aller-retour | `PLATEFORME_PERIODE` 6 | > 0, et vitesse de pointe \|Deplacement\|·π/Periode ≤ `PLATEFORME_VITESSE_MAX` 12 |
| | `Decalage` | number, s (instant où elle est à sa pose) | 0 | fini |
| `TapisRoulant` | `Direction` | Vector3, ramenée à l'horizontale et à l'unité | obligatoire | composante horizontale non nulle |
| | `Vitesse` | number, studs/s | `TAPIS_VITESSE` 10 | > 0, ≤ `TAPIS_VITESSE_MAX` 14 |
| `Vent` | `Direction` | Vector3, ramenée à l'horizontale et à l'unité | obligatoire | composante horizontale non nulle |
| | `Vitesse` | number, studs/s ajoutés au joueur dans la zone | `VENT_VITESSE` 12 | > 0, ≤ `VENT_VITESSE_MAX` 15 (décision du 2026-12-14) |
| `BlocRythme` | `Periode` | number, s, un cycle | `BLOC_PERIODE` 4 | > 0 |
| | `DureeAbsence` | number, s disparu | `BLOC_ABSENCE` 1,5 | > 0, et absence + clignotement < période |
| | `Decalage` | number, s (instant où il disparaît) | 0 | fini |
| `Marteau` | `Pivot` | Vector3, position absolue de l'axe | obligatoire | |
| | `Axe` | Vector3, ramené à l'unité | obligatoire | non nul |
| | `Amplitude` | number, degrés de part et d'autre de la pose | obligatoire | ]0, 180] |
| | `Periode` | number, s, un aller-retour | obligatoire | > 0 |
| | `Decalage` | number, s (pose, puis vers l'angle positif) | 0 | fini |
| | `Poussee` | number, studs/s imposés au joueur touché | `PIEGE_POUSSEE` 60 | > 0, plafonnée à `PIEGE_POUSSEE_MAX` 65 |

Bloc qui s'effondre sous les pieds (variante du critère 10) : le tag existant **`Effondrable`** (`DelaiChute`,
`DelaiRetour`, défauts `EFFONDRABLE_DELAI` 0,5 s et `EFFONDRABLE_RETOUR` 4 s ; `src/partage/Pieges.luau`), inchangé.
Les anciens `Mobile`, `Tournant` et `Balancier` restent tels quels pour les mondes 1 et 2 ; les nouveaux mondes
utilisent les nouveaux tags.

Fonctions à l'instant `t` :
- Hélice : `angleHelice(t, p)` (degrés, [0, 360)), `poseHelice(pose, t, p)` (CFrame), `vitesseAngulaireHelice(p)` (rad/s).
- Plateforme : `fractionPlateforme(t, p)` (0 à la pose, 1 à l'autre bout, sinusoïde sans à-coup),
  `posePlateforme(pose, t, p)`, `vitessePlateforme(t, p)` (studs/s, dérivée exacte de la position).
- Tapis, vent : constants ; vitesse donnée au joueur = `p.direction * p.vitesse`.
- Bloc : `etatBloc(t, p)` → `"present"`, `"clignote"` (pendant `BLOC_CLIGNOTEMENT` = 1 s avant de disparaître ;
  rythme visuel `EVENEMENT_CLIGNOTEMENT`) ou `"absent"`, et la progression 0..1 dans l'état. Solide sauf `"absent"`.
- Marteau : `angleMarteau(t, p)` (degrés, même sinusoïde que `Horaires.angleBalancier`), `poseMarteau(pose, t, p)`,
  `directionPoussee(t, p, point)` (horizontale unitaire, sens du passage ; au bout de la course, sens du retour). La
  poussée passe par le mécanisme des poussoirs : `Pieges.vitesseApresPoussee` et la LinearVelocity `PousseePiege`
  (`PIEGE_DUREE_POUSSEE`, `PIEGE_DELAI_POUSSEE`). Il ne tue pas.

Exemple (générateur de carte) :

```lua
-- `helice`, `plateforme`, `marteau` : BasePart ancrées, dans leur pose de repos
helice:SetAttribute("Vitesse", -45) -- un demi-tour en 4 s, sens horaire
helice:AddTag("Helice")

plateforme:SetAttribute("Deplacement", Vector3.new(0, 0, 18)) -- va 18 studs vers +Z et revient
plateforme:SetAttribute("Periode", 7)
plateforme:SetAttribute("Decalage", 2)
plateforme:AddTag("PlateformeMobile")

marteau:SetAttribute("Pivot", Vector3.new(120, 60, -40))
marteau:SetAttribute("Axe", Vector3.new(1, 0, 0))
marteau:SetAttribute("Amplitude", 70)
marteau:SetAttribute("Periode", 3)
marteau:AddTag("Marteau")
```

Tags dans `TAGS_CONNUS` (`outils/monde/verifier-contrats.luau`) : les six nouveaux y sont, lus par
`src/client/ObstaclesMondes.luau` (animation, transport, vent, bloc) et `src/serveur/Obstacles/<Tag>.luau`
(vérification des attributs ; contact et poussée du marteau).

Ce que fait le jeu (tâche 3) : le serveur laisse chaque pièce à sa pose de repos ; chaque client l'anime. Hélice et
plateforme emportent le joueur par le moteur (vitesse donnée à la pièce), ou par script si
`Reglages.TRANSPORT_SCRIPT_HELICE` / `TRANSPORT_SCRIPT_PLATEFORME` vaut `true` (repli). Le tapis reçoit sa vitesse
(le moteur entraîne le joueur). Le vent décale le personnage local tant que son centre est dans la zone, et le client y
ajoute des particules si la zone n'a pas de `ParticleEmitter`. Le bloc est invisible et traversable pendant
`"absent"` (pièces et décalques enfants compris). Le marteau et ses pièces enfants sont rendus traversables : la pièce
taguée est la zone qui frappe, et c'est la poussée du serveur qui écarte le joueur.

## Réglages nouveaux : `src/partage/Reglages.luau`

`TRANSITION_MONDE` (1,5 s), `HELICE_VITESSE` / `_MAX`, `PLATEFORME_PERIODE` / `PLATEFORME_VITESSE_MAX`,
`TAPIS_VITESSE` / `_MAX`, `VENT_VITESSE` / `_MAX`, `BLOC_PERIODE`, `BLOC_ABSENCE`, `BLOC_CLIGNOTEMENT`. Réutilisés :
`EFFONDRABLE_*` (variante effondrement), `PIEGE_POUSSEE*` (marteau), `EVENEMENT_CLIGNOTEMENT` (rythme du clignotement).
Les plafonds de vitesse (hélice, plateforme) gardent la surveillance anti-triche dans sa marge : un joueur emporté se
déplace plus vite que ses capacités seules.

## Sauvegarde v3 (tâche 2, écrite : `src/partage/Regles.luau`)

Champs de `Regles.Donnees` :
- `monde: string` : id du monde atteint (`"tuto"` pour un joueur neuf).
- `etape: number` : garde son nom, et devient « dernier checkpoint atteint dans `monde` » (0..nbEtapes).
- `recordsMondes: { [string]: number }` : meilleur temps (s) par id de monde, pour les mondes au-delà de la tour. Le tuto
  garde `meilleurTemps` (classement `MeilleursTemps_v1`), la tour `meilleurTempsAscension` (`VERSION_TOUR` 2), sans
  changement de forme.
- Migration v2 → v3 : `tutoFini` → `monde = "tour"`, `etape = 0` ; sinon `monde = "tuto"`, `etape` inchangée ;
  `recordsMondes = {}`. Aucun champ existant supprimé.
- Classements des nouveaux mondes : OrderedDataStore `TempsMonde_<id>_v1` (par exemple `TempsMonde_ciel_v1`).
  Panneaux facultatifs : tag `TableauTemps_<id>` (même forme que `TableauClassement` ; à ajouter à `TAGS_CONNUS` avec
  `src/serveur/Classement.luau` pour lecteur le jour où une carte en pose).
- Sauvegardé à l'arrivée d'un monde qui a un suivant (serveur arrêté pendant la transition) : le chargement le met au
  checkpoint 0 du suivant (`Regles.avancerSiArrivee`). À l'arrivée du dernier monde, le joueur y reste.
- « Passer l'étape » : étape suivante du monde en cours, dans les mondes de type `parcours` seulement (jamais dans la
  tour), tant que l'arrivée n'est pas atteinte (`Regles.peutPasserEtape`, à confirmer).
