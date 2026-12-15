# Obby Rennes : « Partiel maintenu »

Obby Roblox pour étudiants : traverser Rennes pour arriver à l'heure au partiel à Sup de Vinci. Ton : satire du quotidien étudiant, sans prendre parti (pas de police, pas de slogan politique réel). Game design : `docs/game-design.md`.

## Commandes
- Tout vérifier : `lourd node outils/tout-verifier.mjs`, la commande que lance la CI (`--cartes` pour la seule partie carte). Elle régénère `monde/` : une carte pas à jour est réécrite et signalée, à commiter.
- `roblox verifier` ne fait que format, lint et construction Rojo : ni types, ni tests, ni contrôles de carte.
- `roblox tests` (cloud, place de test), `roblox publier test`. `roblox publier prod` seulement avec l'accord explicite de l'utilisateur.
- Générer une carte : `lune run outils/monde/generer.luau [Nom]`. Empreinte : `lune run outils/monde/empreinte.luau <sortie.txt> [fichiers]`.
- Places : `.claude/roblox.json`. Historique des publications : `docs/publications.md`.

## Code et cartes
- Code Luau dans `src/` (`serveur/`, `client/`, `partage/`), synchronisé par Rojo. Studio n'est jamais la source : une modification faite dans Studio est perdue si elle n'est pas reportée dans `src/`.
- Cartes dans `monde/` (.rbxm), générées par les scripts Lune de `outils/monde/` (aperçu dans Studio par Rojo : on ne colle plus de générateur dans Studio).
- `outils/monde/monde.json` est le registre des cartes (générateur, sortie, auteur, contrôle). Une carte retouchée à la main dans Studio (`auteur` : `utilisateur`) n'est plus jamais régénérée.
- Un générateur prend tout dans `biblio` (`outils/monde/biblio.luau`) : outils, palettes, `Reglages`, `parcours` (source unique du parcours figé, `outils/monde/donnees/parcours.luau`). Rien ne s'en recopie dans un générateur ; aucun tirage aléatoire dans la bibliothèque (une graine par générateur).
- Tests TestEZ dans `tests/` (`*.spec.luau`), absents de la version publiée. Règles pures testées : `src/partage/` (`Regles`, `Horaires`, `Affichage`, `Etapes`, `Reglages`, `Signalement`, `Vol`).
- Le serveur fait autorité : le client signale (laser, événements), le serveur valide avant de tuer.

## Règles qui ne se devinent pas
- Textes vus par le joueur (panneaux, interface, classements) : jamais de terme technique ni d'unité du moteur (studs, vitesses, noms d'attributs ou de tags). Hauteurs en mètres (`Ascension.formaterHauteur`), distances de jeu en mots.
- Un tag posé sur une carte doit figurer dans `TAGS_CONNUS` (`outils/monde/verifier-contrats.luau`) avec le fichier qui le lit, sinon le contrôle échoue. Nouveau tag = l'ajouter là.
- Checkpoints : pour chaque monde de `src/partage/Mondes.luau`, les `Numero` valent exactement 0..`nbEtapes` (tuto : `Reglages.NB_ETAPES`), aucun ne doit pouvoir se sauter.
- Le parcours du tuto 0..15 est figé (rien ne s'y insère) ; le changer exige `NB_ETAPES`, la source unique et `src/partage/Etapes.luau` ensemble (décision de l'utilisateur).
- Ajouter un monde = `VERSION_DONNEES` + 1 dans `src/partage/Regles.luau`.
- Un nouveau contrôle de carte s'ajoute à `outils/tout-verifier.mjs` avec sa carte cassée (`casser-*`), prouvée capable d'échouer.
- Tour : une nouvelle famille de piège = un poseur dans `poseurs` (`Ascension.luau`), un simulateur dans `FAMILLES` (`verifier-ascension.luau`), son tag dans `TAGS_CONNUS`.
- `A_TRAITER` d'`outils/analyser-types.mjs` reste vide : ne jamais y ajouter un fichier.
- Une refonte de générateur ne doit pas changer la carte : empreinte avant et après, `git diff --no-index` ; toute différence voulue va dans le message de commit.
- Anecdotes sur Rennes : faits vérifiables uniquement ; pas de logo officiel de Sup de Vinci sans accord de l'école.

## Publication
- Publication par la CI après fusion sur `main` : plus de publication manuelle depuis Studio. Production derrière approbation (onglet Actions, « Review deployments »).
- Une clé Open Cloud par expérience, secret `ROBLOX_API_KEY` de son environnement GitHub (`test` ou `production`), jamais un secret du dépôt.
- Carte commitée = carte générée : tout octet changé dans `monde/` est un échec (sauf empreinte arrondie identique).

## Détail (lire à la demande)
- Cartes, générateurs, ajout d'une tranche ou d'une carte, contrôles, cartes cassées, empreinte : `docs/claude/cartes-et-controles.md`
- Contrats carte et serveur, lasers, pièges, obstacles des mondes, événements, balancier, vol, données : `docs/claude/contrats-et-obstacles.md`
- CI, `publier.yml`, clés, approbation de la production : `docs/claude/ci-et-publication.md`
- Contrats des mondes : `docs/contrats-mondes.md`

## Corrigé deux fois
Quand l'utilisateur corrige deux fois la même erreur, ajouter ici une ligne : la règle, en une phrase, et pourquoi.
