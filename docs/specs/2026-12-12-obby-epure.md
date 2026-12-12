# Obby épuré : moins de texte, transition vers l'ascension

Statut : validée (2026-12-12)
Date : 2026-12-12

## Besoin
Le jeu devient un vrai jeu de parcours (obby). Les références à Rennes restent, mais plus rares. Aujourd'hui, l'écran montre trop de textes : vannes, anecdotes, aura, record… Et le passage de la fin du tuto au début de l'ascension est brouillon : un panneau de fin, des annonces, puis le joueur doit rejoindre la tour lui-même. Le joueur doit voir l'essentiel et passer d'une partie à l'autre sans flottement.

## Périmètre
- Dedans : allègement de l'interface et des panneaux du décor, transition automatique entre la fin du tuto et le pied de l'ascension.
- Hors périmètre : carte, difficulté, sauvegarde, classements, achats. L'aura reste comptée par le serveur et visible dans la liste des joueurs de Roblox. Les corrections de lasers, sons et poussoirs sont faites à part, sur la même branche (agents/corrections-jeu).

## Critères d'acceptation
1. Pendant le tuto, l'écran ne montre que le numéro de l'étape (« 7/15 ») et le chrono. Les icônes des capacités débloquées sont en bas, et le petit bouton Menu reste dans son coin.
2. Pendant l'ascension, l'écran ne montre que la hauteur (« 182 m »), le chrono et les icônes des capacités.
3. « Recommencer » et « Passer l'étape » sont dans le menu du coin, plus à l'écran en permanence.
4. Il n'y a plus de vanne quand on tombe, plus de nom de zone affiché à chaque checkpoint, et plus de ligne record / non classé pendant l'ascension. Le record et « non classé » ne se voient qu'à l'arrivée au sommet.
5. Les panneaux du décor ne portent plus que le nom du lieu (le titre), sans anecdote ni vanne.
6. Le déblocage d'une capacité s'annonce en une courte ligne : « Double saut débloqué ! » suivi de la touche (ou « le bouton » sur mobile). Plus de phrase d'humour.
7. Le joueur qui atteint la fin du tuto voit l'écran s'assombrir en 0,5 s environ. Le grand titre « L'Ascension » s'affiche au centre, avec une seule ligne dessous : son temps du tuto et, le cas échéant, « Nouveau record ». Environ 1,5 s plus tard, il réapparaît au pied de la tour, l'écran s'éclaircit, et le chrono de l'ascension est prêt. Il n'y a ni panneau à fermer ni marche à faire.
8. Pendant la transition, aucun autre texte ne s'affiche : une annonce de capacité débloquée à l'arrivée du tuto attend la fin du fondu.
10. Au sommet de la tour, une ligne s’affiche au centre pendant 3 s : « Sommet ! » et le temps de la montée, plus « Nouveau record » ou « non classé » s’il y a lieu. Aucun bouton à fermer.
11. Les panneaux du décor sont réduits à la taille d’une enseigne qui porte le nom du lieu, bien lisible, sans zone vide.
9. Le mode vol des testeurs, la musique, les sons, la sauvegarde et le classement fonctionnent comme avant.

## Décisions
| Choix | Options | Retenu | Pourquoi |
|---|---|---|---|
| Transition tuto → ascension | Fondu + titre / continuité à pied / portail | Fondu + titre | Court et propre ; aucune retouche de carte. |
| Informations à l'écran | Étape + chrono / étape seule / tout en plus discret | Étape + chrono + icônes des capacités | L'essentiel d'un obby, rien d'autre. |
| Références à Rennes | Décor seulement / décor + noms / les retirer | Décor seulement | Le thème reste visible sans texte à lire. |
| Panneau de fin du tuto | Garder / remplacer par l'écran de transition | Remplacé par l'écran de transition | Une seule étape, pas de bouton « Fermer ». |
| Vol | — | Rien à changer | La touche F fonctionne. |
| Mort pendant le fondu | Pied de la tour / dernier checkpoint | Pied de la tour | La transition est toujours complète. |
| Rentrée des poussoirs | ~0,9 s / ~1,5 s / 0,5 s | ~0,9 s (6 fois la sortie) | On voit la pointe revenir ; la fenêtre de passage ne change pas. |
| Affichage au sommet | Bandeau 3 s / rien | Bandeau 3 s | Il n’existait aucun panneau au sommet : sans lui, le record ne se voyait plus. |
| Panneaux du décor | Réduits / retirés / tels quels | Réduits à une enseigne | Titre seul : plus de grande zone vide. |
| Jugement des lasers | Tester d’abord / marge selon la vitesse / le client signale | Tester d’abord | La QA joue avec une latence simulée ; on ne change que si c’est injuste. |
| Sortie des pointes chez le client | Départ à réception / non solide / tester tel quel | Départ à réception | Pointe solide, sortie toujours fluide, sans rattraper le retard réseau. |
| Boutons Musique / Effets | Dans le menu / les laisser | Dans le menu du coin | Écran vraiment épuré. |
| Joueur qui revient, tuto fini | Pied de la tour / fin du tuto | Pied de la tour | Le tuto reste accessible par Recommencer. |
| Contact des lasers (après QA : ~6 morts sur 10 injustes à l’esquive) | Le client signale / marge réduite / tel quel | Le client signale, le serveur vérifie la plausibilité | Juste à l’écran ; rien à gagner en trichant, le classement exclut déjà les parties suspectes. |
| Affiches à blagues du décor | Garder / alléger / retirer | Les garder | Références dans le décor, rien à lire pendant la partie. |
| Retard des sons | — | Rien de plus que le préchargement | Retard dû au casque Bluetooth de l’utilisateur. |

## Tâches
- **Gameplay** (serveur) : quand le tuto est fini, le serveur envoie `Arrivee` comme aujourd'hui, puis replace le joueur au pied de l'ascension (`PiedAscension`) après `Reglages.TRANSITION_ASCENSION` secondes (environ 1,5 s). Il pose `EnAscension` et appelle `Capacites.autoriserTeleportation` dans la même image. Pas de nouveau remote. Si le joueur meurt ou part pendant l'attente, rien ne casse. Tests du délai et du placement.
- **UI** (client) : `Hud.luau`, `Textes.luau`, `Panneaux.luau`, `AnnonceCapacite.luau`. Il retire ce que listent les critères 1 à 6, et remplace le panneau d'arrivée du tuto par l'écran de transition (fondu, titre, une ligne), calé sur `Reglages.TRANSITION_ASCENSION`. Le panneau d'arrivée du sommet de la tour reste. Aperçu dans Studio quand Studio lui est donné.

## Impacts
Aucune donnée sauvegardée ni aucun achat ne change. Le texte des vannes et des anecdotes reste dans le dépôt tant qu'il sert ailleurs ; le code qui n'est plus utilisé est retiré.

## Questions ouvertes
Aucune.
