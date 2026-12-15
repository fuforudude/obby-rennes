--!strict
-- Réglages du kit (kit/src/Partage/Reglages.luau) propres à obby-rennes, montés dans le kit sous le nom `ReglagesJeu`
-- (default.project.json, docs/inclure-le-kit.md). Le kit les lit au démarrage, côté serveur comme client, et refuse de
-- démarrer sur un nom inconnu, un type changé ou une valeur hors borne. Ne mettre ici que ce que le jeu décide lui-même :
-- tout le reste prend la valeur du kit (reprise telle quelle d'obby-rennes, tests/Equivalence.spec.luau du kit).
-- Contraintes du jeu sur les réglages du kit (poussée sous le dash, mêmes marges que les lasers…) : vérifiées par
-- tests/partage/ReglagesKit.spec.luau.
return {
	-- Vent : vitesse ajoutée au joueur plafonnée à 15 studs/s (décision de l'utilisateur, spec 2026-12-14) : aucun
	-- rappel injuste de la surveillance, quelle que soit la zone. Écrit ici pour qu'un défaut du kit qui changerait ne
	-- change pas le jeu en silence.
	VENT_VITESSE_MAX = 15,
}
