--!strict
-- Marteau (balancier des nouveaux mondes) : il balaie le passage à rythme régulier autour de `Pivot` ; le toucher pousse
-- le joueur, sans le tuer, comme les poussoirs (critère 11).
--
-- Qui fait quoi :
-- - chaque client le déplace à chaque image d'après l'heure serveur (src/client/ObstaclesMondes.luau) ; le serveur ne le
--   déplace pas (une pièce ancrée déplacée par le serveur n'arrive chez les joueurs que par à-coups) ;
-- - le serveur juge seul le contact, à chaque image : la tête calculée à l'heure serveur (ObstaclesMondes.poseMarteau)
--   contre le centre de chaque personnage vivant, marges des pointes (ObstaclesMondes.pousseeMarteau), puis pousse par
--   la contrainte des poussoirs (Commun.pousser : PIEGE_DUREE_POUSSEE, PIEGE_DELAI_POUSSEE ; dash et vol l'emportent).
-- La pièce taguée est la zone qui frappe (sa boîte) ; elle et ses pièces enfants sont rendues traversables : c'est la
-- poussée qui écarte le joueur, pas une collision avec une pièce téléportée à chaque image (elle le projetterait au
-- hasard).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObstaclesMondes = require(ReplicatedStorage.Partage.ObstaclesMondes)
local Commun = require(script.Parent.Commun)

return Commun.familleMonde(
	ObstaclesMondes.TAG_MARTEAU,
	ObstaclesMondes.marteauDepuisAttributs,
	"Pivot / Axe / Amplitude / Periode / Decalage / Poussee",
	function(part: BasePart, parametres: ObstaclesMondes.ParametresMarteau): Commun.Maj?
		part.CanCollide = false
		for _, descendant in part:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.CanCollide = false
			end
		end
		local pose, demi = part.CFrame, part.Size / 2
		return function(instant: Commun.Instant)
			local courante = ObstaclesMondes.poseMarteau(pose, instant.serveur, parametres)
			for _, vivant in instant.vivants do
				local vitesse = ObstaclesMondes.pousseeMarteau(
					courante,
					demi,
					instant.serveur,
					parametres,
					vivant.racine.Position,
					Commun.MARGE_CONTACT
				)
				if vitesse then
					Commun.pousser(vivant.racine, vitesse)
				end
			end
		end
	end
)
