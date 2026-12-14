--!strict
-- Vent : zone traversable qui pousse sur le côté le joueur qui la traverse (critère 9). Chaque client pousse son
-- personnage tant qu'il est dans la zone et la rend visible par des particules (src/client/ObstaclesMondes.luau). Le
-- serveur vérifie les attributs et rend la zone traversable, sans toucher ni requête (la caméra ne s'y cogne pas).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObstaclesMondes = require(ReplicatedStorage.Partage.ObstaclesMondes)
local Commun = require(script.Parent.Commun)

return Commun.familleMonde(
	ObstaclesMondes.TAG_VENT,
	ObstaclesMondes.ventDepuisAttributs,
	"Direction / Vitesse",
	function(part: BasePart, _): Commun.Maj?
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		return nil
	end
)
