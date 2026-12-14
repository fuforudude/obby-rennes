--!strict
-- TapisRoulant : entraîne le joueur posé dessus dans son sens (critère 9). Chaque client donne la vitesse du tapis à sa
-- copie de la pièce (src/client/ObstaclesMondes.luau) : le moteur entraîne le personnage, que son client simule. Le
-- serveur vérifie les attributs. Rien à juger.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObstaclesMondes = require(ReplicatedStorage.Partage.ObstaclesMondes)
local Commun = require(script.Parent.Commun)

return Commun.familleMonde(ObstaclesMondes.TAG_TAPIS, ObstaclesMondes.tapisDepuisAttributs, "Direction / Vitesse")
