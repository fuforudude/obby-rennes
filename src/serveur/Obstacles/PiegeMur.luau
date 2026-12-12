--!strict
-- PiegeMur (sur un Model, enfant `Pointe`) : une pointe (ou une barre) rentrée dans le mur, dont le seul indice est
-- une fente et une trace d'usure posées par la carte. Dès qu'un joueur vivant entre dans `Portee` studs de la fente,
-- elle sort en `DureeSortie` secondes, rentre en `DureeRentree`, puis se repose avant de pouvoir repartir. Elle ne
-- tue pas : au contact elle projette le joueur à l'horizontale (voir `pousser`). Elle est solide (CanCollide) : on ne
-- la traverse pas.
--
-- Qui fait quoi :
-- - le serveur décide quand elle part (joueur à portée, pointe prête) et écrit l'heure du départ dans l'attribut
--   `Debut` du Model (heure de `workspace:GetServerTimeNow()`) ;
-- - chaque client déplace la pointe visible à chaque image d'après `Debut` (src/client/Obstacles.luau, mêmes
--   fonctions de partage/Pieges) : une pièce ancrée déplacée par le serveur n'arrive chez les joueurs que par à-coups ;
-- - le serveur juge seul le contact (à chaque image, la pointe calculée contre le centre de chaque personnage vivant,
--   Pieges.dansBoite) et la cadence (PIEGE_DELAI_POUSSEE), puis pousse.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pieges = require(ReplicatedStorage.Partage.Pieges)
local Reglages = require(ReplicatedStorage.Partage.Reglages)
local Commun = require(script.Parent.Commun)

-- Attribut posé sur le HumanoidRootPart : heure du dernier coup de pointe reçu. Sur le personnage plutôt que dans
-- une table du service : il disparaît avec lui, donc rien à nettoyer et rien qui fuit.
local ATTRIBUT_DERNIERE_POUSSEE = "DernierePousseePiege"
local NOM_POUSSEE = Pieges.NOM_POUSSEE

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

--- Le coup de pointe : pendant PIEGE_DUREE_POUSSEE secondes, la vitesse horizontale du joueur est imposée, celle du
--- piège dans sa direction (la verticale reste libre). Elle ne tue jamais (c'est le vide qui tue) et reste
--- rattrapable : voir Reglages.PIEGE_POUSSEE.
--- Pourquoi une contrainte créée par le serveur plutôt qu'une vitesse écrite sur la racine : le personnage appartient
--- physiquement à son client, qui écrase toute vitesse écrite par le serveur. Une contrainte, elle, est répliquée
--- chez lui et c'est sa physique qui l'applique : le serveur ordonne, sans RemoteEvent, et le client ne décide rien.
--- Un même joueur n'est repoussé qu'une fois par PIEGE_DELAI_POUSSEE secondes.
--- Durée : le client coupe la contrainte (Enabled = false, sans la détruire) PIEGE_DUREE_POUSSEE secondes après l'avoir
--- reçue (src/client/Capacites.luau), pour que la gigue entre l'arrivée de sa création et celle de sa destruction ne
--- change pas la longueur du coup ; il la coupe aussi aussitôt pendant un dash ou un vol, qui l'emportent toujours. Le
--- serveur, seul à la détruire, le fait PIEGE_MARGE_POUSSEE secondes plus tard, pour le ménage.
local function pousser(piege: Piege, racine: BasePart)
	local horloge = os.clock()
	local derniere = racine:GetAttribute(ATTRIBUT_DERNIERE_POUSSEE)
	if Commun.nombreFini(derniere) and horloge - (derniere :: number) < Reglages.PIEGE_DELAI_POUSSEE then
		return
	end
	racine:SetAttribute(ATTRIBUT_DERNIERE_POUSSEE, horloge)
	local ancienne = racine:FindFirstChild(NOM_POUSSEE)
	if ancienne then
		ancienne:Destroy() -- un autre piège venait de pousser : la dernière poussée remplace la précédente
	end
	local vitesse = Pieges.vitesseApresPoussee(Vector3.zero, piege.parametres.direction, piege.parametres.poussee)
	local attache = Instance.new("Attachment")
	attache.Name = NOM_POUSSEE
	local contrainte = Instance.new("LinearVelocity")
	contrainte.Attachment0 = attache
	contrainte.RelativeTo = Enum.ActuatorRelativeTo.World
	contrainte.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	contrainte.PrimaryTangentAxis = Vector3.xAxis
	contrainte.SecondaryTangentAxis = Vector3.zAxis
	contrainte.PlaneVelocity = Vector2.new(vitesse.X, vitesse.Z)
	contrainte.MaxForce = math.huge
	contrainte.Parent = attache
	attache.Parent = racine
	task.delay(Reglages.PIEGE_DUREE_POUSSEE + Reglages.PIEGE_MARGE_POUSSEE, function()
		attache:Destroy()
	end)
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
			pousser(piege, vivant.racine)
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
