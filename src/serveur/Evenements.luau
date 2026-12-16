--!strict
-- Les événements de la carte (tag Evenement) sont animés par chaque client, calés sur l'horloge du serveur
-- (src/client/Evenements.luau). Le serveur ne les déplace pas : il écoute seulement « je suis touché » et tue le
-- joueur, ce qui déclenche Humanoid.Died donc le décompte de la chute dans Parcours.luau.
-- Le serveur ne fait pas confiance au client : le danger doit être actif à cet instant (à la tolérance du réseau
-- près), le joueur près de la trajectoire, vivant, et les signalements espacés. Un tricheur n'y gagne rien d'autre
-- que de se tuer lui-même ; un client qui ne signale pas ne meurt pas (choix de la spec : décision de l'étudiant).
-- La règle elle-même est une fonction pure et testée (src/partage/Signalement.luau) ; ce service rassemble les
-- données du jeu et applique la décision.
--
-- Même modèle pour le rayon des lasers (tag Laser, remote ToucheParLaser) : le client, qui anime le rayon à l'heure
-- serveur (src/client/Obstacles.luau), voit le contact sur SA position et SON rayon affiché, et dit où et quand. Le
-- serveur vérifie la plausibilité (Signalement.validerLaser) puis tue. Il ne juge plus lui-même le contact sur sa
-- position du joueur, en retard de la latence : c'était des morts perçues injustes (tué déjà hors du rayon à l'écran)
-- et des dashs qui traversaient le rayon entre deux images (décision de l'utilisateur, spec obby épuré).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Reglages = require(ReplicatedStorage.Partage.Reglages)
local Remotes = require(ReplicatedStorage.Partage.Remotes)
local Signalement = require(ReplicatedStorage.Partage.Signalement)
local Commun = require(script.Parent.Obstacles.Commun)

local toucheParEvenement: RemoteEvent
local toucheParLaser: RemoteEvent

local dernierSignalement: { [Player]: number } = {}
local dernierLaser: { [Player]: number } = {}

--- La racine et l'état de vie du personnage du joueur.
local function personnageDe(joueur: Player): (Humanoid?, Vector3?)
	local personnage = joueur.Character
	local humanoide = personnage and personnage:FindFirstChildOfClass("Humanoid")
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	local position: Vector3? = if racine and racine:IsA("BasePart") then racine.Position else nil
	return humanoide, position
end

local function demiTaille(objet: Instance): number
	if objet:IsA("Model") then
		return objet:GetExtentsSize().Magnitude / 2
	elseif objet:IsA("BasePart") then
		return objet.Size.Magnitude / 2
	end
	return math.huge
end

--- Rassemble ce que la règle (Signalement.valider) doit savoir, sans rien décider.
local function rassembler(joueur: Player, objet: unknown): Signalement.Entree
	local valide = typeof(objet) == "Instance"
		and objet:IsDescendantOf(workspace)
		and (objet:IsA("Model") or objet:IsA("BasePart"))
	local instance: any = if valide then objet else nil

	local humanoide, position = personnageDe(joueur)

	return {
		objetValide = valide,
		avecTag = instance ~= nil and CollectionService:HasTag(instance, "Evenement"),
		attributs = if instance then instance:GetAttributes() else {},
		heureServeur = workspace:GetServerTimeNow(),
		tolerance = Reglages.EVENEMENT_TOLERANCE,
		vivant = humanoide ~= nil and humanoide.Health > 0,
		position = position,
		posee = if instance then instance:GetPivot().Position else Vector3.zero,
		demiTaille = if instance then demiTaille(instance) else 0,
		distanceMax = Reglages.EVENEMENT_DISTANCE_MAX,
	}
end

--- Rassemble ce que la règle (Signalement.validerLaser) doit savoir, sans rien décider.
local function rassemblerLaser(
	joueur: Player,
	laser: unknown,
	position: unknown,
	heure: unknown
): Signalement.EntreeLaser
	local valide = typeof(laser) == "Instance" and laser:IsA("BasePart") and laser:IsDescendantOf(workspace)
	local part: BasePart? = if valide then laser :: BasePart else nil
	local humanoide, positionServeur = personnageDe(joueur)
	return {
		objetValide = valide,
		avecTag = part ~= nil and CollectionService:HasTag(part, "Laser"),
		attributs = if part then part:GetAttributes() else {},
		rotation = if part then part.CFrame.Rotation else CFrame.identity,
		demi = if part then part.Size / 2 else Vector3.zero,
		position = position,
		heure = heure,
		heureServeur = workspace:GetServerTimeNow(),
		vivant = humanoide ~= nil and humanoide.Health > 0,
		positionServeur = positionServeur,
		marge = Commun.MARGE_CONTACT,
		toleranceHeure = Reglages.LASER_TOLERANCE_HEURE,
		ecartPosition = Reglages.LASER_ECART_POSITION,
		toleranceRayon = Reglages.LASER_TOLERANCE_RAYON,
	}
end

local function tuer(joueur: Player)
	local humanoide = personnageDe(joueur)
	if humanoide then
		humanoide.Health = 0 -- le serveur voit Died : Parcours.luau compte la chute
	end
end

local function surLaser(joueur: Player, laser: unknown, position: unknown, heure: unknown)
	local accepte = Signalement.traiterLaser(dernierLaser, joueur, os.clock(), Reglages.LASER_DELAI_MIN, function()
		return rassemblerLaser(joueur, laser, position, heure)
	end)
	if accepte then
		tuer(joueur)
	end
end

local function surSignalement(joueur: Player, objet: unknown)
	-- Cadence puis validation : une seule fonction pure et testée (les rafales sont écartées avant de rassembler).
	local accepte = Signalement.traiter(dernierSignalement, joueur, os.clock(), Reglages.EVENEMENT_DELAI_MIN, function()
		return rassembler(joueur, objet)
	end)
	if accepte then
		tuer(joueur)
	end
end

local Evenements = {}

function Evenements.demarrer()
	toucheParEvenement = Remotes.obtenir("ToucheParEvenement")
	toucheParEvenement.OnServerEvent:Connect(surSignalement)
	toucheParLaser = Remotes.obtenir("ToucheParLaser")
	toucheParLaser.OnServerEvent:Connect(surLaser)
	Players.PlayerRemoving:Connect(function(joueur)
		dernierSignalement[joueur] = nil
		dernierLaser[joueur] = nil
	end)
end

return Evenements
