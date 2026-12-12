--!strict
-- Laser : la pièce balaie régulièrement de `Depart` à `Arrivee` et revient, un aller-retour par `Periode`, calé sur
-- `workspace:GetServerTimeNow()` par le même cycle que les autres horaires de la carte (partage/Horaires via
-- partage/Pieges) : le rythme est le même pour tous les joueurs, donc apprenable.
-- Elle tue au contact, et ne bloque pas le passage (pas de collision) : c'est le rayon qui tue, pas le mur.
--
-- Qui fait quoi : chaque client déplace la pièce visible à chaque image (src/client/Obstacles.luau, même fonction,
-- même horloge) ; le serveur ne la déplace pas — une pièce ancrée déplacée par le serveur n'arrive chez les joueurs
-- que par à-coups. Le contact, le client le voit sur sa position et son rayon affiché, et le signale (remote
-- ToucheParLaser) ; le serveur vérifie qu'il est plausible puis tue (src/serveur/Evenements.luau, règle pure
-- partage/Signalement.validerLaser). Le serveur ne juge plus lui-même le contact sur sa position du joueur, en
-- retard de la latence : morts injustes et dashs qui traversaient (décision de l'utilisateur, spec obby épuré).
-- Ce module ne fait donc que vérifier les attributs et préparer la pièce : il ne suit pas l'horloge.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pieges = require(ReplicatedStorage.Partage.Pieges)
local Commun = require(script.Parent.Commun)

local function preparer(objet: Instance): Commun.Maj?
	local part = objet :: BasePart
	if not Pieges.laserDepuisAttributs(part:GetAttributes()) then
		warn(`[Obstacles] {part:GetFullName()} : attributs Depart / Arrivee / Periode / Decalage invalides`)
		return nil
	end
	part.Anchored = true
	part.CanCollide = false
	return nil
end

local famille: Commun.Famille = { tag = "Laser", classe = "BasePart", preparer = preparer }

return famille
