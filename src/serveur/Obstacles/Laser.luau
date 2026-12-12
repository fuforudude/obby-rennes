--!strict
-- Laser : la pièce balaie régulièrement de `Depart` à `Arrivee` et revient, un aller-retour par `Periode`, calé sur
-- `workspace:GetServerTimeNow()` par le même cycle que les autres horaires de la carte (partage/Horaires via
-- partage/Pieges) : le rythme est le même pour tous les joueurs, donc apprenable.
-- Elle tue au contact, et ne bloque pas le passage (pas de collision) : c'est le rayon qui tue, pas le mur.
--
-- Qui fait quoi : chaque client déplace la pièce visible à chaque image (src/client/Obstacles.luau, même fonction,
-- même horloge) ; le serveur ne la déplace pas — une pièce ancrée déplacée par le serveur n'arrive chez les joueurs
-- que par à-coups. Le serveur, lui, décide seul de la mort : à chaque image il calcule où est le rayon et tue le
-- joueur vivant dont le centre y est, marges comprises (Pieges.dansBoite). Rien ne vient du client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pieges = require(ReplicatedStorage.Partage.Pieges)
local Commun = require(script.Parent.Commun)

local function preparer(objet: Instance): Commun.Maj?
	local part = objet :: BasePart
	local parametres = Pieges.laserDepuisAttributs(part:GetAttributes())
	if not parametres then
		warn(`[Obstacles] {part:GetFullName()} : attributs Depart / Arrivee / Periode / Decalage invalides`)
		return nil
	end
	part.Anchored = true
	part.CanCollide = false
	local rotation = part.CFrame.Rotation
	local demi = part.Size / 2
	return function(instant: Commun.Instant)
		if #instant.vivants == 0 then
			return
		end
		local pose = CFrame.new(Pieges.positionLaser(instant.serveur, parametres)) * rotation
		for _, vivant in instant.vivants do
			if Pieges.dansBoite(pose, demi, vivant.racine.Position, Commun.MARGE_CONTACT) then
				vivant.humanoide.Health = 0
			end
		end
	end
end

local famille: Commun.Famille = { tag = "Laser", classe = "BasePart", preparer = preparer }

return famille
