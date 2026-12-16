--!strict
-- Helice : grande plateforme qui tourne sur elle-même à vitesse régulière (critère 7). Chaque client l'anime et
-- emporte le joueur posé dessus (src/client/ObstaclesMondes.luau) ; le serveur vérifie les attributs et signale une
-- hélice trop grande pour la surveillance anti-triche (Reglages.HELICE_RAYON_MAX). Rien à juger : on ne meurt que
-- dans le vide.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObstaclesMondes = require(ReplicatedStorage.Partage.ObstaclesMondes)
local Reglages = require(ReplicatedStorage.Partage.Reglages)
local Commun = require(script.Parent.Commun)

return Commun.familleMonde(
	ObstaclesMondes.TAG_HELICE,
	ObstaclesMondes.heliceDepuisAttributs,
	"Vitesse / Decalage",
	function(part: BasePart, _): Commun.Maj?
		local rayon = ObstaclesMondes.rayonHelice(part.Size)
		if rayon > Reglages.HELICE_RAYON_MAX then
			warn(
				`[Obstacles] {part:GetFullName()} (Helice) : rayon {math.floor(rayon * 10) / 10} > {Reglages.HELICE_RAYON_MAX} studs, le joueur emporté risque d'être ramené par la surveillance`
			)
		end
		return nil
	end
)
