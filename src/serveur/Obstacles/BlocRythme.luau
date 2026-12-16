--!strict
-- BlocRythme : présent, clignote ~1 s, disparaît (invisible et traversable), revient, en boucle (critère 10). Chaque
-- client l'affiche et le rend traversable pour son personnage d'après l'heure serveur (src/client/ObstaclesMondes.luau).
-- Le serveur vérifie les attributs. Rien à juger : on ne meurt que dans le vide. La variante qui s'effondre sous les
-- pieds est le tag Effondrable (Effondrable.luau).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObstaclesMondes = require(ReplicatedStorage.Partage.ObstaclesMondes)
local Commun = require(script.Parent.Commun)

return Commun.familleMonde(
	ObstaclesMondes.TAG_BLOC,
	ObstaclesMondes.blocDepuisAttributs,
	"Periode / DureeAbsence / Decalage"
)
