# Agrandissement, vague 2 : mondes doublés en zigzag et trois nouveaux mondes

Statut : proposée
Date : 2026-12-15

## Besoin
Titouan veut plus de contenu par monde : des allers-retours qui jouent sur la verticalité. Ciel et Usine doublent de
longueur en zigzag qui monte, et trois nouveaux mondes (Jungle, Glace, Volcan) sont construits sur ce modèle avec le
kit réutilisable `fuforudude/kit-roblox` (spec `kit-roblox/docs/specs/2026-12-15-kit-themes-v1.md`).

## Périmètre
- Dedans : inclure le kit dans obby-rennes (sous-module `kit/` épinglé) et lui confier les 7 obstacles (suppression de
  la copie du jeu) ; Ciel et Usine à ~24 étapes ; mondes 5 Jungle, 6 Glace, 7 Volcan à ~24 étapes chacun ; nouveaux
  classements de Ciel et Usine ; sauvegarde v4.
- Hors périmètre : le tuto et la tour (inchangés) ; la production (toujours sur accord de Titouan).

## Forme d'un monde : le zigzag qui monte
Le parcours part dans un sens sur un étage, remonte d'un étage (rampe, montée d'obstacles, geyser, plateforme…),
revient dans l'autre sens au-dessus, et ainsi de suite. D'en haut, on voit les étages déjà faits. Chaque étage est un
segment de 2 à 4 étapes ; la difficulté suit les dents de scie (facile en début de monde, dur à la fin). Un étage ne
doit pas laisser tomber le joueur sur un étage inférieur déjà franchi sans que la chute le renvoie au checkpoint
(décision de la vague 1 : dans un `parcours`, tomber hors du chemin renvoie au checkpoint).

## Critères d'acceptation
Kit
- [ ] 1. obby-rennes inclut `kit-roblox` en sous-module `kit/`, épinglé (tag `v0.1.0` dès qu'il existe, commit de
  `agents/kit-v1` en attendant), monté selon `kit/docs/inclure-le-kit.md` ; la CI du jeu récupère le sous-module avec un
  jeton en lecture (secret créé par Titouan).
- [ ] 2. Les 7 obstacles (Hélice, PlateformeMobile, TapisRoulant, Vent, BlocRythme, Marteau, Effondrable) viennent du
  kit ; la copie du jeu est supprimée ; Ciel et Usine se comportent comme avant (QA en jeu).
- [ ] 3. Les réglages propres au jeu passent par `ReglagesJeu` (ex. vent max 15, décision du 2026-12-14).

Mondes
- [ ] 4. Ordre : Tuto, L'Ascension, Ciel, Usine, Jungle, Glace, Volcan. `Mondes.luau` : ciel 24, usine 24, jungle 24,
  glace 24, volcan 24 étapes (± 2 selon la carte, figé dans `Mondes.luau`).
- [ ] 5. Chaque monde est un zigzag d'au moins 6 étages qui montent ; au moins un aller-retour par étage ; chaque
  monde dure 15 à 25 min pour un joueur moyen (estimation par les contrôles de carte, puis essai de Titouan).
- [ ] 6. Jungle, Glace et Volcan utilisent l'ambiance, les décors et les obstacles de leur thème du kit, plus des
  obstacles du cœur ; chaque obstacle du thème apparaît au moins 3 fois, avec une montée en difficulté.
- [ ] 7. Contrôles de carte verts pour les 5 mondes (sauts faisables, checkpoints sûrs, planchers de temps,
  préavis), y compris avec les nouvelles mécaniques (fonctions de position du kit).
- [ ] 8. Passage d'un monde au suivant, « Recommencer ce monde », téléportation des testeurs : marchent pour les 7
  mondes.

Données et classements
- [ ] 9. Sauvegarde v4 : ajout des mondes 5 à 7 ; records perso de Ciel et Usine remis à zéro ; progression gardée
  (monde et checkpoint). Migration v3 → v4 testée ; un joueur au checkpoint 7 du Ciel réapparaît au checkpoint 7 du
  nouveau Ciel.
- [ ] 10. Classements `TempsMonde_ciel_v2` et `TempsMonde_usine_v2` ; les `_v1` restent intacts (archivés) ; nouveaux
  classements pour jungle, glace, volcan.

## Décisions
| Question | Options envisagées | Choix | Raison |
|---|---|---|---|
| Mondes agrandis | Ciel, Usine, Tuto, nouveaux | Ciel, Usine et les 3 nouveaux | Choix de Titouan |
| Taille | ×1,5, ×2, ×3 | ×2 (~24 étapes, 15 à 25 min) | Vise 1 à 2 h pour le jeu entier |
| Forme | zigzag qui monte, montées/descentes, les deux | Zigzag qui monte | On voit les étages déjà faits |
| Records de Ciel et Usine | nouveau classement, garder | Nouveau classement (`_v2`), anciens archivés | Temps non comparables |
| Records perso de Ciel et Usine | à zéro, ancien gardé à part | À zéro, progression gardée | Cohérent avec le classement |
| Ordre des nouveaux mondes | Jungle-Glace-Volcan, Glace-Jungle-Volcan, Jungle-Volcan-Glace | Jungle, Glace, Volcan | Difficulté croissante, Volcan en final |
| Quota de lecture des classements (9 panneaux) | mondes occupés, 90 s, à tour de rôle | Relire seulement les panneaux des mondes occupés (+ général) | Panneaux visibles à jour toutes les 60 s, quota respecté |
| Copie des obstacles du jeu | passer au kit, garder les deux | Passer au kit | Un seul code à maintenir |
| Durée de Jungle, Glace, Volcan (QA : 8-10, 11-13, 11-13 min estimées) | essayer d'abord, accepter, rallonger | Rallonger avant la publication de test : chemin d'au moins ~6 000 studs (comme le Ciel), 24 étapes gardées | Choix de Titouan, 15 à 25 min visés |
| Couleur de la lave du Volcan (rouge pur 255,0,0 sur l'aperçu) | juger en test, orange, garder | Orange incandescent (vers 255,110,30) | Choix de Titouan, assorti à la palette |
| Niveaux répétitifs (vu sur les captures : mêmes obstacles, même forme d'étage, même rythme) | 5 mondes, 3 nouveaux | Repenser les étages des 5 mondes (voir « Vague 2b ») | Choix de Titouan, rien n'est encore en production |
| Variété visée | formes, difficulté, rythme | Les trois : formes d'étage variées, courbe de difficulté, rythme avec pauses | Choix de Titouan |
| Chute sur un tronçon déjà franchi (spirale, tour : pas la place pour une nappe) | règle stricte (refaire les tracés), tolérance | Tolérance : chute acceptée dans le même étage ou celui du checkpoint (perte d'un tour au plus) ; ailleurs, nappe de garde (`Etages.garder`) | Choix de Titouan, tracés gardés |

## Découpage
Ordre : d'abord la tâche 1 (inclusion du kit, contrats des mondes), seule ; puis les mondes en parallèle (World), une
seule tâche à la fois dans Studio pour les aperçus.
1. **Kit et contrats** (Gameplay, opus) : sous-module, montage Rojo, `ReglagesJeu`, suppression de la copie des
   obstacles, `Mondes.luau` (5 mondes à ~24 étapes), sauvegarde v4 et migration, classements `_v2`, contrôles de carte
   branchés sur les fonctions du kit, CI. Durée estimée : 2 h à 3 h.
2. **Ciel ×2** (World, opus). 3. **Usine ×2** (World, opus). 4. **Jungle**, 5. **Glace**, 6. **Volcan** (World, opus,
   un par monde). Durée estimée : 2 h 30 à 4 h chacun.
7. **Relecture** (`socle:reviewer`) et **QA en jeu** (`roblox:qa`), puis publication sur la place de test.

## Vague 2b : variété des étages (après la QA du 2026-12-16)
La QA estime Jungle 8-10 min, Glace et Volcan 11-13 min, et Titouan trouve les niveaux répétitifs sur les captures.
Les 5 mondes à parcours sont repensés ; le monde garde sa montée générale en zigzag, ses 24 étapes, son thème.

Formes d'étage (un catalogue commun, `outils/monde/Etages.luau`) : chaque monde mélange **au moins 4 formes** parmi
- couloir aller-retour (le zigzag actuel, au plus 2 étages d'affilée) ;
- spirale autour d'un pilier ou d'un élément du décor ;
- îlots dans le vide (plateformes éparses, sauts dans plusieurs directions) ;
- tour à grimper (montée verticale serrée, sauts courts) ;
- rampe en épingles (virages serrés qui montent) ;
- bifurcation : deux chemins (un sûr et long, un risqué et court) qui se rejoignent avant le checkpoint suivant.
Deux étages consécutifs n'ont jamais la même forme.

Courbe de difficulté : chaque obstacle est **présenté seul** (facile, sans vide dessous si possible), puis
**combiné** avec un autre (ex. saut au-dessus de la lave pendant le passage d'une boule de feu), puis **durci** en fin
de monde. Aucun tronçon de plus de 3 sauts identiques (même obstacle, même écart) d'affilée.

Rythme : une **zone de repos** à chaque checkpoint (plateforme large, sans obstacle) ; un **passage marquant** vers
le milieu du monde (élément de décor spectaculaire traversé, ex. dans la gueule du volcan, sous la cascade, dans la
grotte de glace) ; un **défi final** avant l'arrivée (l'étage le plus dur, combinaisons).

Critères d'acceptation (en plus des 1 à 10)
- [ ] 11. Chaque monde : au moins 4 formes d'étage, jamais deux fois la même d'affilée, une bifurcation au moins.
- [ ] 12. Chaque monde : chemin d'au moins ~6 000 studs (méthode QA : longueur horizontale des `Pas`), soit 15 à
  25 min estimées ; les contrôles de carte calculent et affichent cette longueur et l'imposent.
- [ ] 13. Présentation, combinaison, durcissement : chaque obstacle du monde apparaît d'abord seul ; le contrôle de
  carte signale plus de 3 sauts identiques d'affilée.
- [ ] 14. Repos à chaque checkpoint, un passage marquant, un défi final (nommés dans la construction, visibles sur
  les captures de la QA).
- [ ] 15. Lave du Volcan orange incandescent (vers 255,110,30), plus de rouge pur.
- [ ] 16. Les critères 5 à 10 restent vrais (contrôles de carte verts, sauvegarde v4, classements).

Découpage de la vague 2b
1. **Catalogue des formes** (World, opus) : `outils/monde/Etages.luau` (les 6 formes, le repos, l'assemblage), les
   contrôles 11 à 13 (bifurcation comprise dans `verifier-mondes`, longueur du chemin, sauts identiques), et la
   **Jungle** refaite avec, comme premier exemple. Durée estimée : 4 h à 6 h.
2. En parallèle de 1 : **lave orange** dans le kit (World, sonnet), petite tâche. Durée estimée : 30 min à 1 h.
3. Après 1 : **Ciel, Usine, Glace, Volcan** refaits avec le catalogue, un agent World (opus) par monde, en parallèle,
   sans Studio. Durée estimée : 3 h à 5 h chacun.
4. Planchers de temps (`MONDE_TEMPS_MIN_CLASSABLE`) recalculés par chaque agent pour son monde ; relecture
   (`socle:reviewer`) et QA en jeu (`roblox:qa`), puis publication sur la place de test.

## Vague 2c : étages qui tournent (après la QA en jeu du 2026-12-17)
La QA en jeu de la vague 2b (captures `docs/apercus/vague2b-*.jpg`) montre que la variété est surtout dans les noms :
dans chaque monde, 5 à 6 étages sur 10 sont une ligne droite d'environ 800 studs (30 à 125 studs de large) ; les
« îlots » longs sont des couloirs de plateformes éparses ; le Ciel n'a que 5 types d'obstacles sur son chemin. Les
formes compactes (spirale, tour, épingles) sont réussies et restent. Titouan choisit de corriger avant d'essayer.

Ce qui change
- **Virages dans chaque étage** : même nombre d'étages, mais chaque étage tourne (formes en L, Z, U, serpentin) ;
  aucun segment droit de plus d'environ 200 studs. Les îlots partent dans plusieurs directions (gauche, droite, haut),
  pas en file. La longueur du chemin (au moins ~6 000 studs par monde) et les 24 étapes sont gardées.
- **Contrôle automatique** dans `verifier-mondes` : refuse un segment droit trop long dans un étage et un étage trop
  étiré (longueur bien plus grande que la largeur), avec une carte cassée par règle.
- **Obstacles** : chaque monde utilise au moins **7 types d'obstacles** du kit sur son chemin, en gardant ceux de son
  thème ; le contrôle de carte les compte et l'impose.

Critères d'acceptation (en plus des 1 à 16)
- [ ] 17. Aucun étage d'un monde refait n'a de segment droit de plus d'environ 200 studs à plat (la règle exacte,
  seuil et tolérance d'angle, est écrite dans `verifier-mondes` et dans `docs/contrats-mondes.md`).
- [ ] 18. Aucun étage n'est « étiré » : le rapport entre sa plus grande et sa plus petite dimension au sol reste
  sous un seuil documenté ; les îlots sont posés dans au moins deux directions.
- [ ] 19. Chaque monde : au moins 7 types d'obstacles sur le chemin, chacun présenté seul d'abord (critère 13).
- [ ] 20. Les critères 11 à 16 restent vrais (formes, longueur, repos, passage marquant, défi final, lave orange,
  gardes de chute, cartes cassées).
- [ ] 21. Captures de la QA : sur une vue d'ensemble, chaque monde ne montre plus de longues lignes droites.

Décisions de la vague 2c
| Question | Options envisagées | Choix | Raison |
|---|---|---|---|
| Casser les lignes droites | virages dans l'étage, étages courts, les deux | Virages dans l'étage (L, Z, U, serpentin), segment droit ≤ ~200 studs, longueur totale gardée | Choix de Titouan |
| Garde-fou | contrôle automatique, rien | Contrôle dans `verifier-mondes` + cartes cassées | Choix de Titouan |
| Obstacles | 7 types minimum partout, Ciel seul, rien | Au moins 7 types du kit par monde, contrôlé | Choix de Titouan |
| Ligne droite du chemin risqué (relecture du 2026-12-18 : 207 à 248 studs de la fourche à la sortie de la jonction) | contrôler et raccourcir, exception | Exception assumée : le chemin risqué d'une bifurcation peut dépasser ~200 studs en ligne droite (c'est un raccourci) ; le critère 17 ne vise que le chemin sûr | Choix de Titouan |
| Ligne droite qui continue d'un étage au suivant (relecture : 242 à 272 studs) | contrôle sur tout le chemin, juger sur les captures | D'abord jugé sur les vues d'ensemble de la QA ; faute de captures, jugé sur les plans vus de haut (QA du 2026-12-18 : 3 à 5 passages de 200 à 334 studs par monde) : contrôle de ligne droite sur le chemin entier (tolérance plafonnée) et chaque passage cassé par un virage | Choix de Titouan |
| Pointes en arrière après une pièce qui force la direction dans un virage (`capForce`, ex. Glace Pas290 à Pas292) | corriger maintenant, plus tard | Plus tard (prochaine vague) : sans danger, aucun checkpoint sautable | Choix de Titouan |
| Critère 5 « zigzag » pour les mondes refaits | aller-retour dans chaque étage, étages qui montent | Au moins 6 étages (`Etage<n>`) qui montent ; les étages en anneau ne font pas d'aller-retour | Choix de Titouan |
| Cône du Volcan absent (QA en jeu du 2026-12-18 : `Decor.Massif` vide, E8 et E9 traversent le centre de l'anneau) | déplacer E8-E9, cône étroit entre les étages, sans cône | E8 et E9 contournent le cône, qui revient au milieu de l'anneau ; le défi final monte vers le cratère ; un contrôle refuse un massif vide | Choix de Titouan |
| Fourche de l'Usine (`Pas141` → `Bis001`, 11 studs en biais, double saut seul insuffisant) | rapprocher la dalle, garder (tiret exigé) | Dalle rapprochée à ~10 studs, franchissable au double saut comme la Jungle | Choix de Titouan |
| Collision du cône du Volcan (QA du 2026-12-22 : les pièces de `Decor.Massif` sont en `CanCollide=false`, un joueur qui tombe de E8 ou E9 traverse le cône) | cône solide, laisser traversable | Cône solide : la chute rebondit sur la pente et reste mortelle si elle finit dans la lave ; aucune pièce du chemin ne doit être bloquée | Choix de Titouan |
| Chute sur le cône solide (marches de 14 studs gravissables au double saut, chemin à portée) | peau mortelle, cône où l'on survit | Peau mortelle invisible sur chaque marche et rempart : toucher le cône renvoie au checkpoint | Choix de Titouan |

Découpage de la vague 2c
1. **Catalogue et contrôles** (World, opus) : formes qui tournent dans `outils/monde/Etages.luau`, contrôles 17 à 19
   dans `verifier-mondes`, cartes cassées, et la **Jungle** refaite en premier exemple. Durée estimée : 3 h à 5 h.
2. Après 1 : **Ciel, Usine, Glace, Volcan** refaits, un agent World (opus) par monde, en parallèle, sans Studio.
   Durée estimée : 2 h 30 à 4 h chacun.
3. Planchers de temps recalculés par monde ; relecture (`socle:reviewer`) et QA en jeu (`roblox:qa`), puis PR vers
   `develop` (publication de test).

## Ce que Titouan doit faire
- Créer un jeton GitHub en lecture seule sur `kit-roblox` et l'ajouter en secret au dépôt obby-rennes (nom donné par
  la tâche 1).
- Essayer en ligne ; la production reste sur son accord (sauvegarde v4 irréversible).

## Impacts
- Données : sauvegarde v4 (irréversible en production), records perso de Ciel et Usine remis à zéro.
- Classements : `_v2` pour Ciel et Usine, nouveaux pour Jungle, Glace, Volcan.
- Dépendance : le kit `v0.1.0` (reprise des décors et passe Studio en cours).
