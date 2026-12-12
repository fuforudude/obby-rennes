--!strict
-- L'affichage des obstacles que le serveur ne déplace plus lui-même : le rayon des lasers (tag Laser) et la pointe
-- des pièges de mur (tag PiegeMur). Une pièce ancrée déplacée par le serveur à chaque image n'arrive chez le joueur
-- que par à-coups (la réplication n'envoie pas toutes les images) : chaque client la déplace donc lui-même, à chaque
-- image, avec les fonctions de src/partage/Pieges.luau et l'horloge du serveur (`workspace:GetServerTimeNow()`).
-- Tous les joueurs voient les lasers au même moment ; la pointe, chacun à la réception de son départ (voir plus bas).
--
-- Rien ici ne décide de rien : la mort par le laser et la poussée de la pointe sont jugées par le serveur
-- (src/serveur/Obstacles/Laser.luau, PiegeMur.luau). La pointe déplacée ici est solide pour le personnage local :
-- c'est ce qui l'empêche de la traverser.
--
-- Laser : position = Pieges.positionLaser(t). Pointe : le serveur écrit l'heure de son départ dans l'attribut
-- `Debut` du Model ; avancement = Pieges.phasePiege(t - départ affiché). Le départ affiché est l'instant où ce client
-- reçoit le nouveau `Debut` (Pieges.debutRecu, décision de l'utilisateur : départ à réception) : la sortie se voit
-- toujours en entier, sans rattraper le retard réseau, et la pointe reste solide. Seul le premier affichage d'un piège
-- déjà en cours (streaming, arrivée du joueur) se cale sur l'heure serveur de `Debut`. Le serveur, lui, juge le
-- contact sur son propre `Debut`.
-- Streaming : les objets arrivent et partent avec leur tag (GetInstanceAddedSignal / RemovedSignal) ; la pointe d'un
-- piège peut arriver après son Model, elle est cherchée tant qu'elle manque (dans le Model seulement).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Pieges = require(ReplicatedStorage.Partage.Pieges)

type Laser = { part: BasePart, parametres: Pieges.ParametresLaser, rotation: CFrame }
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
local pieges: { [Instance]: Piege } = {}
local demarre = false

local function ajouterLaser(objet: Instance)
	if not objet:IsA("BasePart") then
		return
	end
	local parametres = Pieges.laserDepuisAttributs(objet:GetAttributes())
	if parametres then -- sinon le serveur l'a signalé et l'ignore
		lasers[objet] = { part = objet, parametres = parametres, rotation = objet.CFrame.Rotation }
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
	-- Une pointe qui arrive est à sa pose rentrée : le serveur ne la déplace jamais.
	piege.pointe = trouvee
	piege.pose = trouvee.CFrame
	piege.avancement = 0
	return trouvee
end

local function surImage()
	local t = workspace:GetServerTimeNow()
	for _, laser in lasers do
		laser.part.CFrame = CFrame.new(Pieges.positionLaser(t, laser.parametres)) * laser.rotation
	end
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
