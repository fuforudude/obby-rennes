--!strict
-- Ce que partagent les familles d'obstacles (src/serveur/Obstacles/) : la forme d'une famille, l'instant passé à
-- ceux qui suivent l'horloge, et la recherche du joueur derrière une pièce touchée. Ce n'est pas une famille :
-- init.luau le saute en parcourant le dossier.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObstaclesMondes = require(ReplicatedStorage.Partage.ObstaclesMondes)
local Pieges = require(ReplicatedStorage.Partage.Pieges)
local Reglages = require(ReplicatedStorage.Partage.Reglages)

-- Attribut posé sur le HumanoidRootPart : heure du dernier coup de poussoir reçu (pointe ou marteau). Sur le personnage
-- plutôt que dans une table du service : il disparaît avec lui, donc rien à nettoyer et rien qui fuit.
local ATTRIBUT_DERNIERE_POUSSEE = "DernierePousseePiege"
local NOM_POUSSEE = Pieges.NOM_POUSSEE

-- Un personnage vivant, tel que le serveur le voit.
export type Vivant = { racine: BasePart, humanoide: Humanoid }

-- Ce que voit, à chaque image, un obstacle qui suit l'horloge.
export type Instant = {
	serveur: number, -- workspace:GetServerTimeNow() : le même pour tous les joueurs (balanciers, lasers, pointes)
	horloge: number, -- os.clock() du serveur
	-- Positions des joueurs vivants, relevées toutes les Reglages.PIEGE_PERIODE_SCAN secondes : nil aux autres images.
	positions: { Vector3 }?,
	-- Les personnages vivants, relevés à chaque image : le contact des pointes, que le serveur juge lui-même (voir
	-- PiegeMur.luau ; celui des lasers est signalé par le client, voir Laser.luau).
	vivants: { Vivant },
}

-- Mise à jour d'un obstacle à chaque image (Heartbeat), tant qu'il existe.
export type Maj = (Instant) -> ()

-- Une famille d'obstacles : un module de src/serveur/Obstacles/ qui rend cette table.
export type Famille = {
	tag: string, -- le tag posé par la carte (CollectionService)
	classe: "BasePart" | "Model", -- la classe attendue de l'objet tagué ; un autre est signalé et ignoré
	-- Prépare un objet tagué (déjà vérifié de la bonne classe). Rend sa mise à jour s'il suit l'horloge, sinon nil.
	-- Une erreur ou un attribut invalide n'arrête que cet objet.
	preparer: (objet: Instance) -> Maj?,
}

local Commun = {}

-- Marges du contact (Pieges.dansBoite ; aussi celles du contact laser, vu par le client et vérifié par le serveur,
-- recopiées dans src/client/Obstacles.luau) : le corps déborde de son centre. Les mêmes que celles
-- des contrôles de carte (outils/monde/verifier-ascension.luau), donc les fenêtres de passage vérifiées tiennent.
Commun.MARGE_CONTACT = Vector3.new(
	Reglages.EVENEMENT_MARGE_HORIZONTALE,
	Reglages.EVENEMENT_MARGE_VERTICALE,
	Reglages.EVENEMENT_MARGE_HORIZONTALE
)

function Commun.nombreFini(x: any): boolean
	return type(x) == "number" and x == x and x > -math.huge and x < math.huge
end

--- L'humanoïde vivant derrière une pièce touchée, ou nil.
function Commun.humanoideVivant(touche: BasePart): Humanoid?
	local modele = touche:FindFirstAncestorOfClass("Model")
	local humanoide = modele and modele:FindFirstChildOfClass("Humanoid")
	if humanoide and humanoide.Health > 0 then
		return humanoide
	end
	return nil
end

--- La pièce tue au toucher (tag Mortel). Le laser, qui bouge, juge son contact autrement : voir Laser.luau.
function Commun.tuerAuContact(part: BasePart)
	part.Touched:Connect(function(touche)
		local humanoide = Commun.humanoideVivant(touche)
		if humanoide then
			humanoide.Health = 0
		end
	end)
end

--- Le coup d'un poussoir (pointe d'un PiegeMur, Marteau) : pendant PIEGE_DUREE_POUSSEE secondes, la vitesse horizontale
--- du joueur est imposée à `vitesse` (Pieges.vitesseApresPoussee ; la verticale reste libre). Elle ne tue jamais
--- (c'est le vide qui tue) et reste rattrapable : voir Reglages.PIEGE_POUSSEE.
--- Pourquoi une contrainte créée par le serveur plutôt qu'une vitesse écrite sur la racine : le personnage appartient
--- physiquement à son client, qui écrase toute vitesse écrite par le serveur. Une contrainte, elle, est répliquée
--- chez lui et c'est sa physique qui l'applique : le serveur ordonne, sans RemoteEvent, et le client ne décide rien.
--- Un même joueur n'est repoussé qu'une fois par PIEGE_DELAI_POUSSEE secondes.
--- Durée : le client coupe la contrainte (Enabled = false, sans la détruire) PIEGE_DUREE_POUSSEE secondes après l'avoir
--- reçue (src/client/Capacites.luau), pour que la gigue entre l'arrivée de sa création et celle de sa destruction ne
--- change pas la longueur du coup ; il la coupe aussi aussitôt pendant un dash ou un vol, qui l'emportent toujours. Le
--- serveur, seul à la détruire, le fait PIEGE_MARGE_POUSSEE secondes plus tard, pour le ménage.
function Commun.pousser(racine: BasePart, vitesse: Vector3)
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

--- Une famille des nouveaux mondes (docs/contrats-mondes.md) : le serveur ne fait que vérifier les attributs avec la
--- lecture du contrat (`lire`, par exemple ObstaclesMondes.heliceDepuisAttributs), signaler une pièce mal réglée, et
--- ancrer la pièce ; chaque client l'anime (src/client/ObstaclesMondes.luau). `apres`, s'il est donné, finit de la
--- préparer avec ses paramètres lus (et rend sa mise à jour si le serveur juge quelque chose à chaque image).
function Commun.familleMonde(
	tag: string,
	lire: ({ [string]: any }, ObstaclesMondes.Defauts) -> any,
	attributs: string,
	apres: ((BasePart, any) -> Maj?)?
): Famille
	local function preparer(objet: Instance): Maj?
		local part = objet :: BasePart
		local parametres = lire(part:GetAttributes(), ObstaclesMondes.defauts())
		if parametres == nil then
			warn(`[Obstacles] {part:GetFullName()} ({tag}) : attributs {attributs} invalides, obstacle ignoré`)
			return nil
		end
		part.Anchored = true
		return if apres then apres(part, parametres) else nil
	end
	return { tag = tag, classe = "BasePart", preparer = preparer }
end

return Commun
