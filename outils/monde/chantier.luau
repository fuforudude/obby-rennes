-- Mondes de src/partage/Mondes.luau dont la carte est en construction (spec 2026-12-15-agrandissement-vague2) : pour
-- chacun, le dernier checkpoint de la carte actuellement commitée (-1 : pas encore de carte). Tant qu'un monde est ici,
-- les contrôles de carte jugent sa carte actuelle (checkpoints 0..ce numéro, arrivée comprise) et non les `nbEtapes`
-- de Mondes.luau, ne lui demandent pas encore de plancher de temps, et ne lui appliquent pas le contrôle du zigzag.
-- La tâche qui construit la carte d'un monde retire sa ligne dans le même commit que la carte : ses contrôles
-- deviennent alors ceux d'un monde fini. Le but est une table vide.
-- Lu par verifier-contrats.luau, verifier-mondes.luau et outils/tests/verifier-planchers.luau.
local CHANTIER: { [string]: number } = {
	ciel = 12, -- Ciel de la vague 1 (12 étapes en spirale), à refaire en zigzag à 24
	usine = 12, -- Usine de la vague 1 (12 rangées), à refaire en zigzag à 24
	jungle = -1,
	glace = -1,
	volcan = -1,
}

local Chantier = {}
-- Remplaçable par un contrôle (argument `chantier=<fichier>` de verifier-mondes, cartes cassées uniquement).
Chantier.liste = CHANTIER

--- Le dernier checkpoint attendu sur la carte de ce monde : celui de sa carte actuelle s'il est en chantier, sinon son
--- `nbEtapes`. -1 : pas encore de carte (aucun checkpoint attendu).
function Chantier.dernierCheckpoint(monde: { id: string, nbEtapes: number }): number
	local enCours = Chantier.liste[monde.id]
	return if enCours ~= nil then enCours else monde.nbEtapes
end

--- Ce monde est-il en construction ?
function Chantier.enCours(id: string): boolean
	return Chantier.liste[id] ~= nil
end

return Chantier
