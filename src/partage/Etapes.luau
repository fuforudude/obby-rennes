--!strict
-- Les étapes du parcours : le nom de la zone de chaque checkpoint (titre des panneaux du décor, nom d'arche contrôlé
-- par outils/monde/verifier-contrats.luau, libellé des mesures). Numéros 0 (départ) à 15 (arrivée), dans le même ordre
-- que outils/monde/Parcours.luau.
export type Etape = {
	numero: number,
	zone: string,
}

local LISTE: { Etape } = {
	{ numero = 0, zone = "La coloc à Villejean" },
	{ numero = 1, zone = "Fac bloquée" },
	{ numero = 2, zone = "L'amphi bloqué" },
	{ numero = 3, zone = "Le viaduc de la ligne B" },
	{ numero = 4, zone = "La station" },
	{ numero = 5, zone = "Place de la République" },
	{ numero = 6, zone = "Le cortège" },
	{ numero = 7, zone = "Barricades de poubelles" },
	{ numero = 8, zone = "La tour" },
	{ numero = 9, zone = "Rue de la Soif" },
	{ numero = 10, zone = "Le dernier bar avant le partiel" },
	{ numero = 11, zone = "La Vilaine" },
	{ numero = 12, zone = "Les quais" },
	{ numero = 13, zone = "Sur le toit du Parlement" },
	{ numero = 14, zone = "Le Thabor" },
	{ numero = 15, zone = "Sup de Vinci · salle de partiel" },
}

local Etapes = {}

--- L'étape de ce numéro, ou nil s'il n'existe pas.
function Etapes.obtenir(numero: number): Etape?
	return LISTE[numero + 1]
end

--- Nombre de checkpoints, départ compris.
function Etapes.nombre(): number
	return #LISTE
end

return Etapes
