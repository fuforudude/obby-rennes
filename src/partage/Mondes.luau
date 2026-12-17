--!strict
-- Les mondes du jeu, dans l'ordre où on les traverse (« mondes à la suite », spec 2026-12-14-agrandissement-vague1) :
-- fonctions pures, sans jeu ni horloge. Contrat partagé par la progression (serveur), la carte (outils/monde/) et
-- l'interface : détail dans docs/contrats-mondes.md.
--
-- Chaque monde a ses checkpoints numérotés de 0 (départ) à `nbEtapes` (arrivée du monde), comme le tuto (0..15) :
-- l'interface affiche « Ciel · 4/24 » (étape / nbEtapes). L'identifiant est stable : c'est lui que gardent la
-- sauvegarde, l'attribut `Monde` du joueur, l'attribut `Monde` des checkpoints et les noms des classements. Il ne
-- change jamais, même si le nom affiché change. Un nouveau monde s'ajoute à la fin de LISTE.
--
-- RÈGLE : ajouter un monde = VERSION_DONNEES + 1 dans src/partage/Regles.luau, avec une migration sans changement
-- (`MIGRATIONS[n] = function() end`). Ainsi un ancien serveur, pendant le déploiement, refuse la sauvegarde d'un joueur
-- déjà entré dans le nouveau monde (`Regles.estPlusRecente`) au lieu de la réécrire en le renvoyant en arrière.
-- (Filet de sécurité si on l'oublie : une sauvegarde à la version actuelle dont le monde est un nom inconnu est aussi
-- tenue pour plus récente.) Le nouveau monde a aussi besoin de son plancher Reglages.MONDE_TEMPS_MIN_CLASSABLE.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Reglages = require(ReplicatedStorage.Partage.Reglages)

-- « parcours » : HUD « monde · étape/nbEtapes » ; « tour » : HUD hauteur + chrono (comme l'ascension aujourd'hui).
export type TypeMonde = "parcours" | "tour"

export type Monde = {
	numero: number, -- rang dans l'ordre de traversée, 1 = le tuto
	id: string, -- identifiant stable (minuscules, sans accent ni espace)
	nom: string, -- nom affiché (HUD, transition, bandeau de fin) ; jamais de terme technique
	nbEtapes: number, -- dernier checkpoint du monde : checkpoints 0 (départ) .. nbEtapes (arrivée)
	type: TypeMonde,
}

local LISTE: { Monde } = {
	-- Le tuto rennais actuel : ses checkpoints sont ceux de src/partage/Etapes.luau (0..Reglages.NB_ETAPES).
	{ numero = 1, id = "tuto", nom = "Tuto", nbEtapes = Reglages.NB_ETAPES, type = "parcours" },
	-- La tour : 0 = le pied, 1..5 = le début des tranches 2 à 6 (une par tranche), 6 = le sommet.
	{ numero = 2, id = "tour", nom = "L'Ascension", nbEtapes = 6, type = "tour" },
	-- Mondes en zigzag qui monte (spec 2026-12-15-agrandissement-vague2) : ~24 étapes chacun, le nombre exact est figé ici
	-- par la tâche qui construit la carte (± 2). Tant qu'une carte n'est pas construite, son monde est déclaré dans
	-- outils/monde/chantier.luau (contrôles de carte) ; en jeu, un monde sans checkpoint sur la carte n'est pas jouable
	-- (src/serveur/Parcours.luau le signale, le joueur n'est pas placé).
	{ numero = 3, id = "ciel", nom = "Ciel", nbEtapes = 24, type = "parcours" },
	{ numero = 4, id = "usine", nom = "Usine", nbEtapes = 24, type = "parcours" },
	{ numero = 5, id = "jungle", nom = "Jungle", nbEtapes = 24, type = "parcours" },
	{ numero = 6, id = "glace", nom = "Glace", nbEtapes = 24, type = "parcours" },
	{ numero = 7, id = "volcan", nom = "Volcan", nbEtapes = 24, type = "parcours" },
}

local PAR_ID: { [string]: Monde } = {}
for _, monde in LISTE do
	table.freeze(monde)
	PAR_ID[monde.id] = monde
end
table.freeze(LISTE)

local Mondes = {}

-- Attributs posés par le serveur sur le joueur (Player), lus par l'interface (docs/contrats-mondes.md).
Mondes.ATTRIBUT_MONDE = "Monde" -- string : identifiant du monde en cours
Mondes.ATTRIBUT_ETAPE = "EtapeMonde" -- number : dernier checkpoint atteint dans ce monde (0..nbEtapes)
Mondes.ATTRIBUT_DEBUT = "DebutMonde" -- number ou absent : heure serveur du départ du chrono du monde ; absent = arrêté

--- Tous les mondes, dans l'ordre (table gelée).
function Mondes.liste(): { Monde }
	return LISTE
end

function Mondes.nombre(): number
	return #LISTE
end

--- Le premier monde (le tuto) : celui d'un joueur neuf.
function Mondes.premier(): Monde
	return LISTE[1]
end

--- Le monde de cet identifiant, ou nil (identifiant inconnu, ou pas une chaîne : valeur venue d'un client ou d'une
--- vieille sauvegarde).
function Mondes.obtenir(id: any): Monde?
	if type(id) ~= "string" then
		return nil
	end
	return PAR_ID[id]
end

--- Le monde qui suit celui-ci, ou nil (dernier monde, ou identifiant inconnu). Son nom est le titre de la transition.
function Mondes.suivant(id: any): Monde?
	local monde = Mondes.obtenir(id)
	return if monde then LISTE[monde.numero + 1] else nil
end

--- Cette étape existe-t-elle dans ce monde ? Un entier de 0 à nbEtapes ; tout le reste (NaN, décimal, négatif, trop
--- grand, pas un nombre, monde inconnu) est refusé.
function Mondes.etapeValide(id: any, etape: any): boolean
	local monde = Mondes.obtenir(id)
	return monde ~= nil
		and type(etape) == "number"
		and etape == math.floor(etape)
		and etape >= 0
		and etape <= monde.nbEtapes
end

--- Cette étape est-elle l'arrivée du monde (son dernier checkpoint) ?
function Mondes.estArrivee(id: any, etape: any): boolean
	local monde = Mondes.obtenir(id)
	return monde ~= nil and etape == monde.nbEtapes
end

return table.freeze(Mondes)
