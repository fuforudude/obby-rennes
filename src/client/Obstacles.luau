--!strict
-- L'affichage des obstacles que le serveur ne déplace plus lui-même : le rayon des lasers (tag Laser) et la pointe
-- des pièges de mur (tag PiegeMur). Une pièce ancrée déplacée par le serveur à chaque image n'arrive chez le joueur
-- que par à-coups (la réplication n'envoie pas toutes les images) : chaque client la déplace donc lui-même, à chaque
-- image, avec les fonctions de src/partage/Pieges.luau et l'horloge du serveur (`workspace:GetServerTimeNow()`).
-- Tous les joueurs voient les lasers au même moment ; la pointe, chacun à la réception de son départ (voir plus bas).
--
-- La poussée de la pointe est jugée par le serveur seul (src/serveur/Obstacles/PiegeMur.luau). La pointe déplacée ici
-- est solide pour le personnage local : c'est ce qui l'empêche de la traverser.
--
-- Contact du laser (décision de l'utilisateur : le client signale, le serveur vérifie la plausibilité) : ce client le
-- voit sur la position de SON personnage et le rayon qu'IL affiche, donc ce qui est à l'écran fait foi (plus de mort
-- alors qu'on est déjà hors du rayon). Le test est continu entre deux images (Pieges.contactLaser : le segment
-- parcouru par le personnage contre la boîte du rayon, dans le repère du rayon qui bouge aussi) : un dash ou un
-- balayage rapide ne passent pas entre deux images. Il signale où et quand il est entré dans le rayon (remote
-- ToucheParLaser) ; le serveur vérifie puis le tue (src/serveur/Evenements.luau). Un client qui ne signale pas ne
-- meurt pas : accepté (rien à y gagner, le classement écarte déjà les parties suspectes).
--
-- Laser : position = Pieges.positionLaser(t). Pointe : le serveur écrit l'heure de son départ dans l'attribut
-- `Debut` du Model ; avancement = Pieges.phasePiege(t - départ affiché). Le départ affiché est l'instant où ce client
-- reçoit le nouveau `Debut` (Pieges.debutRecu, décision de l'utilisateur : départ à réception) : la sortie se voit
-- toujours en entier, sans rattraper le retard réseau, et la pointe reste solide. Seul le premier affichage d'un piège
-- déjà en cours (streaming, arrivée du joueur) se cale sur l'heure serveur de `Debut`. Le serveur, lui, juge le
-- contact sur son propre `Debut`.
-- Streaming : les objets arrivent et partent avec leur tag (GetInstanceAddedSignal / RemovedSignal) ; la pointe d'un
-- piège peut arriver après son Model, elle est cherchée tant qu'elle manque (dans le Model seulement). Sa pose rentrée
-- est retenue à sa première arrivée (`posesRepos`) : Roblox ne garantit pas qu'une pièce qui revient du streaming a
-- perdu la pose que ce client lui avait donnée (pointe sortie).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Pieges = require(ReplicatedStorage.Partage.Pieges)
local Reglages = require(ReplicatedStorage.Partage.Reglages)
local Remotes = require(ReplicatedStorage.Partage.Remotes)

-- Les marges du contact, les mêmes que celles du serveur (src/serveur/Obstacles/Commun.luau, MARGE_CONTACT) et des
-- contrôles de carte : le corps déborde de son centre.
local MARGE_CONTACT = Vector3.new(
	Reglages.EVENEMENT_MARGE_HORIZONTALE,
	Reglages.EVENEMENT_MARGE_VERTICALE,
	Reglages.EVENEMENT_MARGE_HORIZONTALE
)
-- Un déplacement de plus que ça en une image n'est pas une course mais une téléportation (réapparition, checkpoint,
-- retour au pied) : on ne trace pas de segment à travers la carte, on juge la seule position d'arrivée.
local SAUT_MAX = 20
local DELAI_ENTRE_SIGNALEMENTS = Reglages.LASER_DELAI_MIN + 0.1 -- un peu plus que le serveur, qui ignore les rafales

type Laser = { part: BasePart, parametres: Pieges.ParametresLaser, rotation: CFrame, demi: Vector3 }
type Piege = {
	modele: Model,
	parametres: Pieges.ParametresPiege,
	pointe: BasePart?,
	pose: CFrame, -- la pointe rentrée, telle que le serveur l'a posée
	avancement: number, -- dernier avancement affiché : on ne réécrit pas un CFrame identique
	debut: number, -- départ affiché (heure serveur estimée), voir l'en-tête
	connexion: RBXScriptConnection, -- changement de `Debut`, coupée quand le piège part (tag retiré)
}

local lasers: { [Instance]: Laser } = {}
-- shortcut: jamais vidée (quelques dizaines de pointes, jamais détruites en jeu) ; à vider sur Destroying si la carte
-- se met à en détruire.
local posesRepos: { [BasePart]: CFrame } = {}
local pieges: { [Instance]: Piege } = {}
local demarre = false

local toucheParLaser: RemoteEvent? = nil
local dernierSignalement = -math.huge
-- Le personnage local à l'image précédente : son centre et l'heure serveur. nil après une mort ou un changement.
local personnageSuivi: Model? = nil
local precedent: { t: number, position: Vector3 }? = nil

local function ajouterLaser(objet: Instance)
	if not objet:IsA("BasePart") then
		return
	end
	local parametres = Pieges.laserDepuisAttributs(objet:GetAttributes())
	if parametres then -- sinon le serveur l'a signalé et l'ignore
		lasers[objet] =
			{ part = objet, parametres = parametres, rotation = objet.CFrame.Rotation, demi = objet.Size / 2 }
	end
end

local function ajouterPiege(objet: Instance)
	if not objet:IsA("Model") or pieges[objet] then
		return -- déjà suivi : pas une seconde connexion
	end
	local parametres = Pieges.piegeDepuisAttributs(objet:GetAttributes(), Pieges.defautsPiege())
	if parametres then
		local piege: Piege
		piege = {
			modele = objet,
			parametres = parametres,
			pointe = nil,
			pose = CFrame.identity,
			avancement = 0,
			debut = Pieges.debutPiege(objet:GetAttribute("Debut")), -- déjà en cours : calé sur l'heure serveur
			connexion = objet:GetAttributeChangedSignal("Debut"):Connect(function()
				piege.debut = Pieges.debutRecu(objet:GetAttribute("Debut"), workspace:GetServerTimeNow())
			end),
		}
		pieges[objet] = piege
	end
end

--- La pointe du piège, retrouvée si elle vient d'arriver (streaming) ; nil tant qu'elle n'est pas là.
local function pointeDe(piege: Piege): BasePart?
	local pointe = piege.pointe
	if pointe and pointe.Parent == piege.modele then
		return pointe
	end
	local trouvee = piege.modele:FindFirstChild("Pointe")
	if not trouvee or not trouvee:IsA("BasePart") then
		piege.pointe = nil
		return nil
	end
	-- Le serveur ne la déplace jamais : sa première pose vue est la pose rentrée.
	local pose = posesRepos[trouvee] or trouvee.CFrame
	posesRepos[trouvee] = pose
	piege.pointe = trouvee
	piege.pose = pose
	piege.avancement = -1 -- hors de [0, 1] : la prochaine image la repose, même si elle revient sortie
	return trouvee
end

--- Le centre du personnage local s'il est vivant, sinon nil.
local function positionLocale(): Vector3?
	local personnage = Players.LocalPlayer.Character
	if personnage ~= personnageSuivi then
		personnageSuivi = personnage
		precedent = nil
	end
	local humanoide = personnage and personnage:FindFirstChildOfClass("Humanoid")
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	if not humanoide or humanoide.Health <= 0 or not racine or not racine:IsA("BasePart") then
		return nil
	end
	return racine.Position
end

local function signaler(laser: BasePart, position: Vector3, heure: number)
	local instant = os.clock()
	if instant - dernierSignalement < DELAI_ENTRE_SIGNALEMENTS then
		return
	end
	dernierSignalement = instant
	if toucheParLaser then
		toucheParLaser:FireServer(laser, position, heure)
	end
end

--- Le personnage local est-il entré dans un rayon depuis l'image précédente ? (Voir l'en-tête.)
local function verifierLasers(t: number)
	local p1 = positionLocale()
	if not p1 then
		precedent = nil
		return
	end
	local t0, p0 = t, p1
	local avant = precedent
	if avant and t > avant.t and (p1 - avant.position).Magnitude <= SAUT_MAX then
		t0, p0 = avant.t, avant.position
	end
	precedent = { t = t, position = p1 }
	for _, laser in lasers do
		local c0 = Pieges.positionLaser(t0, laser.parametres)
		local c1 = Pieges.positionLaser(t, laser.parametres)
		local u = Pieges.contactLaser(laser.rotation, c0, c1, p0, p1, laser.demi, MARGE_CONTACT)
		if u then
			-- Où et quand il est entré dans le rayon : c'est ce que le serveur recalcule pour vérifier.
			signaler(laser.part, p0:Lerp(p1, u), t0 + (t - t0) * u)
			return
		end
	end
end

local function surImage()
	local t = workspace:GetServerTimeNow()
	for _, laser in lasers do
		laser.part.CFrame = CFrame.new(Pieges.positionLaser(t, laser.parametres)) * laser.rotation
	end
	verifierLasers(t)
	for _, piege in pieges do
		local pointe = pointeDe(piege)
		if not pointe then
			continue
		end
		local _, avancement = Pieges.phasePiege(t - piege.debut, piege.parametres)
		if math.abs(avancement - piege.avancement) > 1e-4 then
			piege.avancement = avancement
			pointe.CFrame = Pieges.posePointe(piege.pose, piege.parametres, avancement)
		end
	end
end

local Obstacles = {}

function Obstacles.demarrer()
	if demarre then
		return
	end
	demarre = true
	toucheParLaser = Remotes.obtenir("ToucheParLaser")
	for tag, ajouter in { Laser = ajouterLaser, PiegeMur = ajouterPiege } :: { [string]: (Instance) -> () } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(ajouter)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(objet)
			lasers[objet] = nil
			local piege = pieges[objet]
			if piege then
				piege.connexion:Disconnect()
				pieges[objet] = nil
			end
		end)
		for _, objet in CollectionService:GetTagged(tag) do
			ajouter(objet)
		end
	end
	-- Une seule connexion pour tous ces obstacles, vivante tant que le jeu tourne.
	RunService.RenderStepped:Connect(surImage)
end

return Obstacles
