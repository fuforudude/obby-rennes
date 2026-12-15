--!strict
-- PiegeMur (sur un Model, enfant `Pointe`) : une pointe (ou une barre) rentrée dans le mur, dont le seul indice est
-- une fente et une trace d'usure posées par la carte. Dès qu'un joueur vivant entre dans `Portee` studs de la fente,
-- elle sort en `DureeSortie` secondes, rentre en `DureeRentree`, puis se repose avant de pouvoir repartir. Elle ne
-- tue pas : au contact elle projette le joueur à l'horizontale (voir Commun.pousser). Elle est solide (CanCollide) : on ne
-- la traverse pas.
--
-- Qui fait quoi :
-- - le serveur décide quand elle part (joueur à portée, pointe prête) et écrit l'heure du départ dans l'attribut
--   `Debut` du Model (heure de `workspace:GetServerTimeNow()`) ;
-- - chaque client déplace la pointe visible à chaque image d'après `Debut` (src/client/Obstacles.luau, mêmes
--   fonctions de partage/Pieges) : une pièce ancrée déplacée par le serveur n'arrive chez les joueurs que par à-coups ;
-- - le serveur juge seul le contact (à chaque image, la pointe calculée contre le centre de chaque personnage vivant,
--   Pieges.dansBoite), puis pousse (Commun.pousser : la contrainte, sa durée et la cadence PIEGE_DELAI_POUSSEE).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pieges = require(ReplicatedStorage.Partage.Pieges)
local Commun = require(script.Parent.Commun)

type Piege = {
	modele: Model,
	pose: CFrame, -- la pointe rentrée : l'origine de sa course et le centre de sa portée
	demi: Vector3, -- demi-taille de la pointe
	parametres: Pieges.ParametresPiege,
	debut: number, -- GetServerTimeNow() du dernier déclenchement ; -inf tant qu'elle n'a jamais bougé
}

--- Distance du plus proche de ces points à `point`, ou nil s'il n'y en a aucun.
local function distanceAuPlusProche(positions: { Vector3 }, point: Vector3): number?
	local meilleure: number? = nil
	for _, position in positions do
		local d = (position - point).Magnitude
		if meilleure == nil or d < meilleure then
			meilleure = d
		end
	end
	return meilleure
end

local function majPiege(piege: Piege, instant: Commun.Instant)
	local p = piege.parametres
	local phase: Pieges.PhasePiege, avancement = Pieges.phasePiege(instant.serveur - piege.debut, p)
	if
		instant.positions
		and Pieges.doitDeclencher(phase, distanceAuPlusProche(instant.positions, piege.pose.Position), p.portee)
	then
		piege.debut = instant.serveur
		piege.modele:SetAttribute("Debut", piege.debut)
		phase, avancement = "sortie", 0
	end
	-- Pointe rentrée (prête ou au repos) : on ne pousse pas en frôlant le mur.
	if phase ~= "sortie" and phase ~= "rentree" then
		return
	end
	local pose = Pieges.posePointe(piege.pose, p, avancement)
	for _, vivant in instant.vivants do
		if Pieges.dansBoite(pose, piege.demi, vivant.racine.Position, Commun.MARGE_CONTACT) then
			Commun.pousser(vivant.racine, Pieges.vitesseApresPoussee(Vector3.zero, p.direction, p.poussee))
		end
	end
end

local function preparer(objet: Instance): Commun.Maj?
	local modele = objet :: Model
	-- Les défauts viennent de Pieges.defautsPiege() (avec pousseeMax) : la même table que les tests.
	local parametres = Pieges.piegeDepuisAttributs(modele:GetAttributes(), Pieges.defautsPiege())
	if not parametres then
		warn(
			`[Obstacles] {modele:GetFullName()} : attributs Direction / Distance / DureeSortie / DureeRentree / Portee / Poussee invalides`
		)
		return nil
	end
	local pointe = modele:FindFirstChild("Pointe")
	if not pointe or not pointe:IsA("BasePart") then
		warn(`[Obstacles] {modele:GetFullName()} : enfant Pointe (BasePart) attendu`)
		return nil
	end
	pointe.Anchored = true
	modele:SetAttribute("Debut", nil) -- jamais déclenchée : la pointe est rentrée et prête
	local piege: Piege = {
		modele = modele,
		pose = pointe.CFrame,
		demi = pointe.Size / 2,
		parametres = parametres,
		debut = -math.huge,
	}
	return function(instant: Commun.Instant)
		majPiege(piege, instant)
	end
end

local famille: Commun.Famille = { tag = "PiegeMur", classe = "Model", preparer = preparer }

return famille
