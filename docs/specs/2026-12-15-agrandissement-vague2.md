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

## Découpage
Ordre : d'abord la tâche 1 (inclusion du kit, contrats des mondes), seule ; puis les mondes en parallèle (World), une
seule tâche à la fois dans Studio pour les aperçus.
1. **Kit et contrats** (Gameplay, opus) : sous-module, montage Rojo, `ReglagesJeu`, suppression de la copie des
   obstacles, `Mondes.luau` (5 mondes à ~24 étapes), sauvegarde v4 et migration, classements `_v2`, contrôles de carte
   branchés sur les fonctions du kit, CI. Durée estimée : 2 h à 3 h.
2. **Ciel ×2** (World, opus). 3. **Usine ×2** (World, opus). 4. **Jungle**, 5. **Glace**, 6. **Volcan** (World, opus,
   un par monde). Durée estimée : 2 h 30 à 4 h chacun.
7. **Relecture** (`socle:reviewer`) et **QA en jeu** (`roblox:qa`), puis publication sur la place de test.

## Ce que Titouan doit faire
- Créer un jeton GitHub en lecture seule sur `kit-roblox` et l'ajouter en secret au dépôt obby-rennes (nom donné par
  la tâche 1).
- Essayer en ligne ; la production reste sur son accord (sauvegarde v4 irréversible).

## Impacts
- Données : sauvegarde v4 (irréversible en production), records perso de Ciel et Usine remis à zéro.
- Classements : `_v2` pour Ciel et Usine, nouveaux pour Jungle, Glace, Volcan.
- Dépendance : le kit `v0.1.0` (reprise des décors et passe Studio en cours).
