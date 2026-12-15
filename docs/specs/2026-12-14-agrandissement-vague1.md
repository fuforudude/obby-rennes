# Agrandissement ×10, vague 1 : des mondes à la suite, nouveaux obstacles, Ciel et Usine

Statut : validée (2026-12-14)
Date : 2026-12-14

## Besoin
Le jeu doit devenir environ dix fois plus grand : 1 à 2 heures pour tout finir, au lieu d'une dizaine de minutes. Le parcours devient une suite de 9 à 10 mondes, chacun avec son thème et ses checkpoints, de plus en plus durs. On reprend toujours où on s'est arrêté. De nouveaux obstacles, classiques des jeux de parcours, apportent de la variété : hélices tournantes, plateformes mobiles, tapis roulants et vents, blocs qui disparaissent, balanciers et marteaux. Rennes reste en clins d'œil rares dans le décor.

L'agrandissement se fait par vagues jouables, publiées sur la place de test. Cette spec couvre la **vague 1** : la structure en mondes, les nouveaux obstacles, des checkpoints dans la tour, et les mondes 3 « Ciel » et 4 « Usine ».

## Plan d'ensemble (toutes vagues)
| Monde | Contenu | Vague |
|---|---|---|
| 1 | Tuto rennais actuel (15 étapes) | existant |
| 2 | La tour actuelle, avec des checkpoints | 1 |
| 3 | Ciel : lignes droites dans les airs, plateformes mobiles | 1 |
| 4 | Usine : hélices, tapis roulants, marteaux | 1 |
| 5 à 9 ou 10 | Thèmes variés (glace, jungle, nuit néon…), 2 à 3 mondes par vague | 2 et suivantes |

Courbe de difficulté en dents de scie : chaque monde commence facile et finit dur, et chaque monde est un peu plus dur que le précédent. Un monde nouveau dure environ 8 à 12 minutes pour un joueur moyen.

## Périmètre de la vague 1
- Dedans : progression par mondes (sauvegarde, réapparition, transitions), « Recommencer » au début du monde, record et classement par monde, checkpoints dans la tour, les cinq nouveaux types d'obstacles, les mondes 3 et 4.
- Hors périmètre : mondes 5 et suivants, achats, aura (elle reste comptée comme aujourd'hui), mode vol (inchangé).

## Critères d'acceptation
1. Le joueur qui atteint le sommet de la tour voit la transition actuelle (fondu, titre du monde suivant, ici « Ciel ») puis réapparaît au départ du monde 3. Même transition entre chaque monde.
2. La tour a des checkpoints (environ 4 à 6, répartis sur la montée) : tomber ramène au dernier checkpoint atteint de la tour, plus au pied.
3. Le joueur qui quitte et revient réapparaît au dernier checkpoint atteint, dans le bon monde. Un joueur qui avait fini le tuto avant cette version réapparaît au pied de la tour (début du monde 2), sans rien perdre.
4. « Recommencer », dans le menu, ramène au premier checkpoint du monde en cours, avec confirmation. Les mondes déjà franchis restent acquis.
5. Pendant un monde, l'écran ne montre que le monde et l'étape (« Ciel · 4/12 ») et le chrono du monde, plus les icônes des capacités. Dans la tour : la hauteur et le chrono, comme aujourd'hui.
6. Chaque monde a son record (meilleur temps du premier au dernier checkpoint, sans « Passer l'étape » ni vol) et son classement. À la fin d'un monde, un bandeau de 3 s comme celui du sommet : « Ciel terminé ! », le temps, et « Nouveau record » ou « non classé ».
7. **Hélice** : une grande plateforme qui tourne sur elle-même à vitesse régulière. Le joueur qui se tient dessus tourne avec elle sans glisser, et peut sauter vers le bloc suivant quand elle a fait un demi-tour.
8. **Plateforme mobile** : elle va et vient (ou monte et descend) sur un trajet fixe. Le joueur dessus est transporté avec elle, sans glisser ni saccades.
9. **Tapis roulant** : il entraîne le joueur dans son sens. **Vent** : une zone visible (particules) qui pousse le joueur sur le côté pendant qu'il la traverse.
10. **Bloc qui disparaît** : il clignote environ 1 s, disparaît, puis revient selon un rythme régulier et visible. Variante : il s'effondre 0,5 s après qu'on a marché dessus, puis revient.
11. **Balancier ou marteau** : un gros obstacle qui balaie le passage à rythme régulier ; le toucher pousse le joueur, sans le tuer, avec la même sensation de poussée que les poussoirs.
12. Tous les obstacles mobiles sont fluides à l'écran pour tous les joueurs, comme les lasers aujourd'hui, et synchronisés entre joueurs.
13. Monde 3 « Ciel » : environ 12 checkpoints, des lignes droites dans les airs façon tuto, puis plateformes mobiles, vents et blocs qui disparaissent. Il commence plus facile que la fin de la tour.
14. Monde 4 « Usine » : environ 12 checkpoints, hélices, tapis roulants, balanciers et marteaux, plus quelques obstacles déjà connus.
15. Chaque saut de ces mondes est faisable avec les capacités du joueur (le dash est horizontal) : les contrôles de carte le vérifient.
16. Le jeu reste fluide sur mobile avec la carte agrandie (le streaming de Roblox, activé dans le dépôt, ne charge que les environs du joueur).
17. Aucun texte technique n'apparaît en jeu. Les mondes 1 et 2, la musique, les sons, le mode vol, la sauvegarde et les classements existants fonctionnent comme avant.

## Décisions
| Choix | Options | Retenu | Pourquoi |
|---|---|---|---|
| Structure | Mondes à la suite / hub avec portails / une seule ligne géante | Mondes à la suite | On reprend où on s'est arrêté ; simple à comprendre. |
| Durée visée | 1 à 2 h / 30 à 45 min / 3 h et plus | 1 à 2 h | Environ dix fois l'actuel ; on revient plusieurs fois. |
| Nouveaux obstacles | Hélices, plateformes mobiles, tapis et vents, blocs qui disparaissent, balanciers et marteaux | Tous | Variété des jeux de parcours. |
| Ordre des mondes | Tuto, tour, nouveaux / tour à la fin / alterner | Tuto, tour, puis nouveaux | Rien ne bouge pour les joueurs actuels. |
| Ambiance | Thèmes variés / Rennes partout / neutre coloré | Thèmes variés, clins d'œil rennais rares | Chaque monde a son identité. |
| Livraison | Par vagues / tout d'un coup | Par vagues | On corrige le tir à chaque vague. |
| Difficulté | Dents de scie / montée régulière / niveau affiché | Dents de scie | Le joueur respire en début de monde. |
| Tour, monde 2 | Checkpoints ajoutés / inchangée obligatoire / facultative | Checkpoints ajoutés | Évite le mur qui bloquerait l'accès aux mondes suivants. Records actuels archivés, nouveau classement de tour. |
| « Recommencer » | Début du monde / début du jeu / au choix | Début du monde | Lourd de tout refaire avec 1 à 2 h de jeu. |
| Chronos et classements | Record par monde / temps total / les deux | Record par monde | On bat un record sans tout refaire. |
| Transport sur hélice et plateforme mobile | Moteur Roblox (vitesse donnée à la pièce animée par le client) avec repli script / script dès le départ / physique serveur | Moteur Roblox, repli script si on glisse sur l'hélice | Le plus fluide, peu de code ; le repli est prévu. |
| Durée de la transition entre mondes | 1,5 s / 3,5 s | 1,5 s | Passage vif ; le temps et le statut restent lisibles sur l'écran noir (le bandeau de 3 s n'est donc visible qu'environ 0,7 s). |
| Chute dans la tour | Remonter à pied / renvoi dès qu'on tombe sous le checkpoint | Remonter à pied ; renvoi seulement sous le pied ou à la mort | Aucun renvoi à tort. |
| « Passer l'étape » | Tuto, Ciel, Usine (pas la tour) / tuto seulement | Partout sauf la tour ; bouton caché dans la tour et à l'arrivée d'un monde | Aucun achat perdu. |
| Aura dans la tour | Un paiement par étage et par montée / repayer à chaque retour | Un paiement par montée ; Ciel et Usine comme le tuto | Pas d'aura gagnée en tombant exprès. |
| Vitesse maximale du vent | 15 / 30 | 15 | Aucun rappel injuste de l'anti-triche, quelle que soit la zone. |
| Streaming (chargement des environs seulement) | Activer / laisser désactivé | Activer, réglé dans le dépôt | La place l'avait désactivé ; la carte va encore grandir et doit tenir sur mobile. |
| Marteaux de l'Usine | Laisser / passerelles élargies (sans chute) / adoucir le dernier | Laisser tel quel | Correction de la QA : le marteau frappe la passerelle avant l'arrivée, pas le checkpoint ; aucun checkpoint n'est menacé (déjà contrôlé) et il reste au moins 1,3 s de passage. Le coup ne tue pas, la chute oui : obstacle dangereux assumé. |
| Équilibrage (durées estimées Ciel 8-11 min, Usine 10-14 min) | Essayer d'abord / adoucir le Ciel / raccourcir l'Usine | L'utilisateur essaie d'abord sur la place de test | Juger en jouant plutôt que sur une estimation. |
| Mondes de la vague 1 | Ciel + Usine / Ciel + Glace / proposition de World | Ciel + Usine | Lignes aériennes et hélices, les deux demandes de départ. |

## Données sauvegardées (changement irréversible)
- `VERSION_DONNEES` passe à 3. Nouveaux champs : le monde atteint, le checkpoint dans ce monde, les records par monde. Migration v2 → v3 : un joueur du tuto garde son étape (monde 1) ; un joueur avec `tutoFini` passe au début du monde 2. Aucun champ existant n'est perdu.
- `VERSION_TOUR` passe à 2 (la tour change) : les records de la tour 1 sont archivés par le mécanisme existant (`anciensRecordsTour`), un nouveau classement de tour démarre.
- Nouveaux classements (OrderedDataStore) par monde, versionnés comme ceux de la tour.

## Découpage
Ordre : d'abord les contrats (Gameplay, seul), puis Gameplay, World et UI en parallèle sur cette base.

1. **Gameplay : contrats** : liste des mondes (identifiant, nom, nombre de checkpoints) dans `src/partage/Mondes.luau` ; tags et attributs des cinq obstacles (vitesse, trajet, rythme, phase) ; remotes et attributs du joueur (`Monde`, `EtapeMonde`) ; réglages. Fournit aux autres : ces noms, figés.
2. **Gameplay : progression** : sauvegarde v3 et migration (tests), réapparition par monde, transitions entre mondes (reprise de `Transition`), « Recommencer » au début du monde, records et classements par monde, checkpoints de la tour et `VERSION_TOUR 2`.
3. **Gameplay : obstacles** : les cinq obstacles côté serveur et client, animés par chaque client comme les lasers, synchronisés sur l'heure du serveur ; transport du joueur sur l'hélice et les plateformes mobiles ; poussée des balanciers (même mécanisme que les poussoirs). Mise à jour du modèle physique des contrôles de carte (dash horizontal).
4. **World : mondes 3 et 4** : constructions `outils/monde/` régénérées en `monde/`, checkpoints de la tour, contrôles de carte (sauts faisables, bords solides), décor et éclairage par thème, clins d'œil rennais rares.
5. **UI** : HUD par monde (« Ciel · 4/12 », chrono), bandeau de fin de monde, titre du monde dans la transition, « Recommencer » (début du monde).

Puis relecture du code et vérification en jeu dans Studio, et publication sur la place de test.

## Ajout : téléportation des testeurs (2026-12-14)
Demande de l'utilisateur pendant la vague 1. Pour tester vite chaque monde.
- 18. Un testeur (liste `Reglages.TESTEURS`, comme le vol) voit un petit panneau « Testeur » avec un bouton par monde (Tuto, L'Ascension, Ciel, Usine) ; un autre joueur ne le voit pas, et le serveur refuse sa demande même avec un client modifié.
- 19. Un clic place le testeur au checkpoint 0 du monde choisi, qui devient son monde en cours (sauvegardé). La course est « non classé », comme avec le vol, jusqu'à « Recommencer ».
- Contrat : remote client → serveur `DemanderTeleportTesteur(idMonde: string)`, validé côté serveur (testeur, monde connu, personnage vivant, cadence minimale).
- Décisions : menu testeur (pas de touches) ; départ du monde, non classé.
