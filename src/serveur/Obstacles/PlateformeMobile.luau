--!strict
-- PlateformeMobile : va et vient (ou monte et descend) sur un trajet fixe (critère 8). Chaque client l'anime et emporte
-- le joueur posé dessus (src/client/ObstaclesMondes.luau) ; le serveur vérifie les attributs (vitesse de pointe sous
-- Reglages.PLATEFORME_VITESSE_MAX, donc sous la surveillance anti-triche). Rien à juger.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObstaclesMondes = require(ReplicatedStorage.Partage.ObstaclesMondes)
local Commun = require(script.Parent.Commun)

return Commun.familleMonde(
	ObstaclesMondes.TAG_PLATEFORME,
	ObstaclesMondes.plateformeDepuisAttributs,
	"Deplacement / Periode / Decalage"
)
