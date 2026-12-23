# Contrats des mondes (vagues 1 et 2)

Les noms figés que se partagent les tâches de progression, d'obstacles, World et UI des specs
`docs/specs/2026-12-14-agrandissement-vague1.md` et `docs/specs/2026-12-15-agrandissement-vague2.md`. Un nom de cette
page ne change pas sans prévenir les autres tâches.
Les textes vus par le joueur n'affichent jamais ces noms techniques (tags, attributs, unités).

## Les mondes : `src/partage/Mondes.luau`

| numero | id (stable) | nom affiché | nbEtapes | type |
|---|---|---|---|---|
| 1 | `tuto` | Tuto | `Reglages.NB_ETAPES` (15) | `parcours` |
| 2 | `tour` | L'Ascension | 6 | `tour` |
| 3 | `ciel` | Ciel | 24 (vague 2 ; 12 en vague 1) | `parcours` |
| 4 | `usine` | Usine | 24 (vague 2 ; 12 en vague 1) | `parcours` |
| 5 | `jungle` | Jungle | 24 | `parcours` |
| 6 | `glace` | Glace | 24 | `parcours` |
| 7 | `volcan` | Volcan | 24 | `parcours` |

- Checkpoints d'un monde : `0` (départ) à `nbEtapes` (arrivée du monde). HUD d'un `parcours` : « Ciel · 4/24 » (étape /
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

## Obstacles : le kit (`kit/`, vague 2)

Depuis la vague 2, les obstacles des mondes après la tour viennent du kit (sous-module `kit/`) : le cœur (`Helice`,
`PlateformeMobile`, `TapisRoulant`, `Vent`, `BlocRythme`, `Marteau`, `Effondrable`) et les mécaniques des thèmes
(`Chute`, `Rouleau`, `Coulant`, `NiveauLave`, `Geyser`, `Projectile`, `SolGlissant`). Le contrat (tags, attributs,
défauts, bornes, fonctions de position) est **`kit/docs/contrats-kit.md`** ; les attributs du cœur n'ont pas changé
depuis la vague 1. La copie du jeu (`src/partage/ObstaclesMondes.luau`, `src/client/ObstaclesMondes.luau`,
`src/serveur/Obstacles/<Tag>.luau` de ces tags) est supprimée.

- Réglages : les défauts sont ceux du kit (`kit/src/Partage/Reglages.luau`) ; les écarts propres au jeu sont dans
  `src/partage/ReglagesKit.luau` (monté sous `ReplicatedStorage.Kit.ReglagesJeu`) : `VENT_VITESSE_MAX` 15 (décision
  du 2026-12-14). Les réglages du jeu qui doublaient ceux du kit (`HELICE_*`, `PLATEFORME_*`, `TAPIS_*`, `VENT_*`,
  `BLOC_*`, `EFFONDRABLE_*`) sont retirés de `src/partage/Reglages.luau`.
- Les anciens `Mobile`, `Tournant`, `Balancier`, `Laser`, `PiegeMur` restent ceux du jeu (tuto et tour).
- Tags dans `TAGS_CONNUS` (`outils/monde/verifier-contrats.luau`), avec le fichier du kit qui les lit.

## Sauvegarde v3 (vague 1, `src/partage/Regles.luau`)

Champs de `Regles.Donnees` :
- `monde: string` : id du monde atteint (`"tuto"` pour un joueur neuf).
- `etape: number` : garde son nom, et devient « dernier checkpoint atteint dans `monde` » (0..nbEtapes).
- `recordsMondes: { [string]: number }` : meilleur temps (s) par id de monde, pour les mondes au-delà de la tour. Le tuto
  garde `meilleurTemps` (classement `MeilleursTemps_v1`), la tour `meilleurTempsAscension` (`VERSION_TOUR` 2), sans
  changement de forme.
- Migration v2 → v3 : `tutoFini` → `monde = "tour"`, `etape = 0` ; sinon `monde = "tuto"`, `etape` inchangée ;
  `recordsMondes = {}`. Aucun champ existant supprimé.
- Classements des nouveaux mondes : OrderedDataStore `TempsMonde_<id>_v<n>` (`Regles.nomClassementMonde`, voir v4).
  Panneaux facultatifs : tag `TableauTemps_<id>` (même forme que `TableauClassement` ; à ajouter à `TAGS_CONNUS` avec
  `src/serveur/Classement.luau` pour lecteur le jour où une carte en pose).
- Sauvegardé à l'arrivée d'un monde qui a un suivant (serveur arrêté pendant la transition) : le chargement le met au
  checkpoint 0 du suivant (`Regles.avancerSiArrivee`). À l'arrivée du dernier monde, le joueur y reste.
- « Passer l'étape » : étape suivante du monde en cours, dans les mondes de type `parcours` seulement (jamais dans la
  tour), tant que l'arrivée n'est pas atteinte (`Regles.peutPasserEtape`, à confirmer).

## Sauvegarde v4 (vague 2, `src/partage/Regles.luau`)

- `VERSION_DONNEES = 4` : mêmes champs que la v3 ; un serveur v3 refuse une sauvegarde v4 au lieu de l'écraser.
- Migration v3 → v4 : la progression est gardée (monde et checkpoint) ; Ciel et Usine sont doublés, mais leurs
  checkpoints 0..11 gardent leur numéro (le checkpoint 7 du Ciel devient le checkpoint 7 du nouveau Ciel). Un joueur
  sauvegardé à l'ancienne arrivée (checkpoint 12) de Ciel ou d'Usine a fini ce monde : il passe au départ du suivant
  (Usine, ou Jungle). Les records perso de Ciel et Usine (`recordsMondes.ciel`, `.usine`) sont remis à zéro ; les
  autres sont gardés.
- Classements : `TempsMonde_ciel_v2`, `TempsMonde_usine_v2` (les `_v1` restent stockés et ne sont plus lus),
  `TempsMonde_jungle_v1`, `TempsMonde_glace_v1`, `TempsMonde_volcan_v1` (table `VERSIONS_CLASSEMENT` de `Regles.luau`).
  Panneaux : tag `TableauTemps_<id>` (déjà dans `TAGS_CONNUS` pour les 5 mondes).

## Brancher un monde « parcours » (agents World)

Un monde existe dans `src/partage/Mondes.luau` avant d'avoir sa carte : sans checkpoint sur la carte, le serveur
l'annonce en avertissement et n'y place personne (`Parcours.lireCheckpoints`), rien ne casse. Pour lui donner sa carte :

1. **Générateur** `outils/monde/<Nom>.luau` (`return function(R, biblio)`, outils et palettes de `biblio`), loin des
   autres cartes (Ciel en x 3000, Usine en x 6000 : prendre un x libre). Racine avec l'attribut `Monde = "<id>"`.
2. **Chemin** : pièces `Pas<rang>` (rangs 1..n sans trou), ancrées, horizontales ; checkpoints tag `Checkpoint`,
   attributs `Monde = "<id>"` et `Numero` 0..`nbEtapes`, dans l'ordre du chemin, jamais sur un virage, ni sur une pièce
   qui bouge, s'effondre ou coule, ni sous une menace (zone mortelle, rouleau, marteau, laser). Le chemin commence au
   checkpoint 0 et finit sur le checkpoint `nbEtapes`. Une zone mortelle (`Mortel`, ou une nappe `NiveauLave`) sous
   chaque pièce du chemin.
3. **Forme** : un zigzag d'au moins 6 étages qui montent (un demi-tour de 12 studs au moins sur l'axe principal du
   chemin, chaque étage au moins 4 studs plus haut que le précédent en moyenne).
   **Monde refait avec le catalogue des étages** (`outils/monde/Etages.luau`, spec vague 2b ; reconnu dès qu'une pièce
   `Pas` est dans un dossier à l'attribut `Forme`, donc tous les mondes à parcours) : chaque pièce `Pas` est dans un dossier
   d'étage à l'attribut `Forme` (une de `Etages.FORMES` : `couloir`, `spirale`, `ilots`, `tour`, `epingles`,
   `bifurcation`), parcouru d'un seul tenant ; au moins 4 formes, jamais deux étages de même forme d'affilée, au
   moins une bifurcation ; longueur à plat du chemin (centres des `Pas` successifs) d'au moins 6 000 studs ; jamais
   plus de 3 sauts identiques d'affilée (même obstacle à l'arrivée, même vide à 10 % près). **Bifurcation** : un
   dossier aux attributs `Depart` et `Retour` (rangs des `Pas` où le chemin court part et revient) contient les pièces
   `Bis<rang>` (1..m sans trou), jugées comme le chemin (sauts, menaces, zone mortelle, plafonds) ; aucun checkpoint
   entre `Depart` et `Retour` ni sur une pièce `Bis`, et le chemin court l'est vraiment. Le premier saut du chemin
   court, de la fourche à `Bis001`, a au plus 10 studs de vide (`VIDE_FOURCHE` d'`Etages.luau`) : il se fait au double
   saut seul, sans le tiret (QA en jeu du 2026-12-18 : 10 studs passent à la Jungle, 11,8 non à l'Usine) ;
   `verifier-mondes.luau` le mesure bord à bord, de la pièce `Pas<Depart>` (la fourche, dernière pièce sûre commune) à
   `Bis001`, et le refuse au-delà de `VIDE_FOURCHE` (à 0,01 près ; vague 2c : Usine 10,00, Volcan 8,99, Ciel 9,24,
   Glace 8,17, Jungle 10,00).
   **Chemin replié** (tous les
   mondes) : deux pièces `Pas` qui ne se suivent pas ne se superposent pas, même presque (le centre de l'une à 1 stud
   ou moins de l'emprise de l'autre, dessus à moins de 5 studs l'un de l'autre). **Chutes** : d'une pièce `Pas`
   ou `Bis`, on ne tombe pas (à 6 studs à plat de son emprise) sur une pièce d'un tronçon déjà franchi (checkpoint plus
   petit) d'un autre étage que le sien et que celui de son checkpoint, sans zone mortelle entre les deux ; une pièce
   fixe du chemin entre les deux arrête la chute. `Etages.garder(racine, dossier)`, appelé en fin de construction, pose
   les nappes de garde invisibles qui manquent (et fait échouer la génération si aucune ne tient).
   **Étages qui tournent** (spec vague 2c, critères 17 à 19 ; `verifier-mondes.luau`, pour tous les mondes) :
   - *Segment droit* : une suite de pièces consécutives d'un étage (ses `Pas`, ou les `Bis` d'une bifurcation) dont
     aucun centre ne s'écarte de la corde (premier → dernier centre, à plat) de plus de max(12 studs, corde × tan 5°)
     est une ligne droite ; sa corde ne dépasse pas **200 studs** (`SEGMENT_MAX`). 12 studs : une file de dalles qui
     ondule, ou d'îlots à moins de 12 studs de part et d'autre de l'axe, se voit droite d'en haut ; 5° : un arc de
     moins de 286 studs de rayon tourne de plus de 40° sur 200 studs, il se voit.
   - *D'un étage au suivant* (relecture du 2026-12-18, décision de Titouan « les casser ») : la même mesure sur le
     chemin `Pas` entier, dans l'ordre, frontières d'étages comprises, avec une tolérance plafonnée :
     min(max(12, corde × tan 5°), **20 studs**) (`SEGMENT_ECART_MAX`) ; sa corde ne dépasse pas non plus **200 studs**.
     Sans plafond, une bande d'étages alignés le long d'un mur se voit « droite » sur 1 120 studs. Le joueur tourne
     donc en passant d'un étage au suivant (virage d'entrée, dernier tronçon court ou de travers). Le chemin risqué
     d'une bifurcation (fourche, `Bis`, sortie de la jonction) n'est pas jugé par cette mesure (exception décidée par
     Titouan) ; la mesure par étage, plus stricte au-delà de 228 studs de corde, reste en place et juge aussi les `Bis`.
   - *Étirement* : pour chaque direction du plan (tous les 2°), étendue au sol de l'étage (emprises de ses `Pas` et
     `Bis`) divisée par son étendue dans la direction perpendiculaire ; le plus grand rapport ne dépasse pas **4**
     (`ETIREMENT_MAX`). Mesuré en vague 2b : spirales, tours et épingles de 1,1 à 2,6, étages en ligne de 6,4 à 38 ; un
     L, un Z ou un U de tronçons d'au plus 130 studs reste sous 3,5.
   - *Obstacles* : au moins **7 types** d'obstacles du kit sur le chemin (les 14 tags du cœur et des thèmes, comptés
     sur les pièces `Pas` et `Bis`, sur ce qui les menace, et sur les vents que traversent leurs sauts), ceux du thème
     compris, chacun présenté seul d'abord (critère 13).
   - Les étages longs (couloir, îlots, bifurcation) se construisent avec un **plan** (`outils/monde/Etages.luau`,
     en-tête) : `plan = "L" | "Z" | "U" | "S"` (serpentin) avec `longueur` et `sensPlan` (+1 : premier virage à
     droite), ou une table `{ longueur, angle, longueur, … }` (angle en degrés, positif à droite). Tronçons droits de
     50 à `Etages.TRONCON_MAX` (130) studs, virages de `rayonVirage` (16) studs ; la génération échoue au-delà. Une
     bifurcation porte sa fourche sur son premier tronçon (corde d'au plus 180 en plus des 130). Un plan « S » progresse
     de côté (vers `sensPlan`), ses tronçons allant et venant dans l'axe de `cap` : choisir `cap` perpendiculaire à la
     direction où l'étage doit avancer. Exemple : la Jungle (anneau de dix étages autour du gouffre).
   - Dans un monde refait, les étages du contrôle de zigzag (au moins 6, chacun 4 studs plus haut en moyenne que le
     précédent) sont ses dossiers d'étage, dans l'ordre du chemin : les demi-tours d'un étage qui tourne n'en sont pas.
4. **Obstacles** : tags et attributs de `kit/docs/contrats-kit.md` ; `verifier-mondes.luau` les lit par les fonctions
   du kit. Un geyser se pose sur la pièce de départ du saut qu'il porte (pied de la colonne au ras de son dessus) ; un
   sol glissant à l'arrivée d'un saut doit être assez long pour s'y arrêter ; une plateforme qui coule se juge depuis
   son fond. Tout autre tag : l'ajouter à `TAGS_CONNUS` avec le fichier qui le lit.
5. **Registre** `outils/monde/monde.json` : `generateur`, `sortie` `monde/<Nom>.rbxm`, `auteur` `claude`,
   `controle` `outils/monde/verifier-mondes.luau`, `note`.
6. **Chantier** : retirer la ligne du monde dans `outils/monde/chantier.luau` dans le même commit que la carte. Tant
   qu'elle y est, les contrôles jugent la carte actuelle (Ciel et Usine : 12 checkpoints de la vague 1) et n'exigent ni
   zigzag ni plancher de temps.
7. **`nbEtapes`** : 24 ± 2 selon la carte, figé dans `src/partage/Mondes.luau` (le changer décale l'entonnoir
   d'analytique des mondes suivants : voir l'en-tête de `src/partage/Mesures.luau`).
8. **Plancher de temps** : `lune run outils/tests/verifier-planchers.luau` donne la valeur à mettre dans
   `Reglages.MONDE_TEMPS_MIN_CLASSABLE.<id>` (obligatoire pour un monde sorti du chantier).
9. **Panneau** facultatif `TableauTemps_<id>`.
   **Décor principal** : l'élément qui donne au monde sa silhouette (l'île du Ciel, la halle de l'Usine, le gouffre de
   la Jungle, le cirque de la Glace, le cône du Volcan) est déclaré dans `DECOR_PRINCIPAL` de `verifier-mondes.luau`
   (chemin depuis la racine, ex. `Decor.Massif`) ; il doit exister et porter au moins une pièce (QA en jeu du
   2026-12-18 : le cône du Volcan était vide). Un monde « parcours » absent de la table est refusé.
   **Décor solide** (QA du 2026-12-22 : le cône du Volcan est solide) : aucun solide hors du chemin ne monte d'en
   dessous dans le volume du joueur au-dessus d'une pièce `Pas` ou `Bis` (`CONTROLE_HAUTEUR_LIBRE` studs, au-delà d'une
   marche de 0,5 ; `verifier-mondes.luau`, « solide dans le volume du joueur »). Le volume du joueur est l'emprise de la
   pièce en retrait de 0,5 stud (jamais plus de la moitié de la pièce) ; un bloc s'y juge par intersection exacte des
   boîtes, une autre forme (cylindre, boule, coin) par points au pas de la moitié de sa plus petite dimension (relecture
   du 2026-12-22 : au pas d'un stud, un mur de moins d'un stud d'épaisseur passait). Un décor solide où l'on pourrait se
   poser hors du chemin (marches du cône, remparts du cratère) porte une peau mortelle invisible (`Mortel`) : on ne s'y
   tient pas, la chute renvoie au checkpoint.
   **Décor en couches** (`COUCHES_DECOR` de `verifier-mondes.luau`, le cône du Volcan) : les couches (`Couronne`) se
   suivent sans vide de la plus basse à la plus haute, et la pile va de l'attribut `CouchesBas` à l'attribut
   `CouchesHaut` du décor principal (hauteurs voulues, posées par le générateur : une couche manquante tout en bas ou
   tout en haut se voit). Chaque couche et chaque pièce de la coiffe (`Decor.Cratere`, les `Rempart`) est solide
   (`CanCollide`), et chaque surface où l'on se poserait (marche d'une couche que la suivante ne recouvre pas, dessus
   d'un rempart) est couverte, 0,2 stud au-dessus, par une peau mortelle (tag `Mortel`) du dossier `Lave.Peaux`.
10. `lune run outils/monde/generer.luau <Nom>`, puis `lourd node outils/tout-verifier.mjs` (contrats, sauts,
    planchers, cartes cassées), et commiter le `.rbxm` avec le générateur.
