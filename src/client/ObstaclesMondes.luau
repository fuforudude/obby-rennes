--!strict
-- Les obstacles des nouveaux mondes, côté client (spec 2026-12-14-agrandissement-vague1, critères 7 à 12 ; contrat :
-- docs/contrats-mondes.md). Comme les lasers (src/client/Obstacles.luau) : une pièce ancrée déplacée par le serveur
-- n'arrive chez le joueur que par à-coups, donc chaque client anime lui-même, à chaque image, sa copie des pièces avec
-- les fonctions pures de src/partage/ObstaclesMondes.luau et l'heure du serveur (`workspace:GetServerTimeNow()`) : tous
-- les joueurs voient le même obstacle au même instant. Le serveur laisse les pièces à leur pose de repos et ne fait que
-- vérifier leurs attributs (src/serveur/Obstacles/), sauf le marteau dont il juge le contact.
--
--   Helice, PlateformeMobile : la pièce (et ses pièces enfants ancrées) suit sa pose de l'instant. Le joueur posé
--     dessus est emporté par le moteur : la pièce reçoit aussi sa vitesse (AssemblyLinearVelocity /
--     AssemblyAngularVelocity), que le personnage, simulé par ce client, prend comme celle de son sol. Repli, si en jeu
--     le joueur glisse : Reglages.TRANSPORT_SCRIPT_HELICE / TRANSPORT_SCRIPT_PLATEFORME à true ; la pièce n'a alors plus
--     de vitesse et ce client décale son personnage du déplacement exact de la pièce sous ses pieds
--     (ObstaclesMondes.emporter ; rayon vers le bas, seulement quand il touche le sol).
--   TapisRoulant : la pièce reçoit la vitesse du tapis (direction × vitesse) : le moteur entraîne le personnage posé
--     dessus, comme sur un sol qui bouge.
--   Vent : tant que le centre du personnage local est dans la zone, il est décalé à chaque image de
--     direction × vitesse × durée de l'image (décalage plutôt que vitesse : le contrôleur du personnage écraserait une
--     vitesse ajoutée). Des particules (créées ici, sauf si la carte en a déjà mis) montrent le vent.
--   BlocRythme : solide et visible, il clignote (ObstaclesMondes.apparenceBloc), puis devient invisible et traversable
--     pour ce client, et revient. Ses pièces et décalques enfants suivent.
--   Marteau : la pièce suit sa pose de l'instant (traversable : c'est la poussée du serveur, src/serveur/Obstacles/
--     Marteau.luau, qui écarte le joueur ; src/client/Capacites.luau la coupe au bout de PIEGE_DUREE_POUSSEE).
--
-- Mise à jour avant chaque pas de physique (RunService.PreSimulation) : la physique voit la pièce là où elle s'affiche,
-- et le personnage posé dessus est rendu à la même image qu'elle (pas de décalage d'une image).
-- Streaming : les objets arrivent et partent avec leur tag (GetInstanceAddedSignal / RemovedSignal) ; leurs pièces
-- enfants peuvent arriver après eux (DescendantAdded). Toutes les connexions d'un objet sont coupées à son départ.
-- La pose de repos de chaque pièce et l'état d'origine des blocs sont retenus à leur première arrivée (`posesRepos`,
-- `piecesRepos`, `decalquesRepos`) : Roblox ne garantit pas qu'une pièce qui revient du streaming a perdu ce que ce
-- client lui avait donné (pose de l'instant, bloc estompé).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local O = require(ReplicatedStorage.Partage.ObstaclesMondes)
local Pieges = require(ReplicatedStorage.Partage.Pieges)
local Reglages = require(ReplicatedStorage.Partage.Reglages)

local DEFAUTS = O.defauts()
-- Le rayon qui cherche la pièce sous les pieds descend de la hauteur des jambes (au moins 2 studs, le R6 annonce 0),
-- de la demi-hauteur de la racine, et de cette marge.
local MARGE_SOL = 1.5

-- Un corps rigide : la pièce taguée et ses pièces enfants ancrées (une pièce soudée à la racine la suit déjà).
type Corps = {
	racine: BasePart,
	pose: CFrame, -- pose de repos : là où le serveur l'a posée et la laisse
	courante: CFrame, -- dernière pose appliquée
	pieces: { [BasePart]: CFrame }, -- décalage de chaque pièce par rapport à la pose de repos
}

type Suivi = {
	maj: ((t: number) -> ())?, -- à chaque image ; nil : rien à faire par image (tapis, vent, attributs refusés)
	connexions: { RBXScriptConnection },
}

local suivis: { [Instance]: Suivi } = {}
-- shortcut: jamais vidées (quelques centaines de pièces, jamais détruites en jeu) ; à vider sur Destroying si la carte
-- se met à en détruire.
local posesRepos: { [BasePart]: CFrame } = {}
local piecesRepos: { [BasePart]: { transparence: number, collision: boolean } } = {}
local decalquesRepos: { [Decal]: number } = {}
local transportScript: { [BasePart]: Corps } = {} -- pièces qui emportent le joueur par script (repli)
local filtreAJour = false
local parametresRayon = RaycastParams.new()
parametresRayon.FilterType = Enum.RaycastFilterType.Include
local vents: { [BasePart]: O.ParametresPoussant } = {}
local demarre = false

-- Le personnage local, retrouvé quand il change (pas de recherche à chaque image).
local personnageSuivi: Model? = nil
local racineLocale: BasePart? = nil
local humanoideLocal: Humanoid? = nil

local function personnageLocal(): (BasePart?, Humanoid?)
	local personnage = Players.LocalPlayer.Character
	if personnage ~= personnageSuivi or racineLocale == nil or humanoideLocal == nil then
		personnageSuivi = personnage
		local humanoide = personnage and personnage:FindFirstChildOfClass("Humanoid")
		local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
		humanoideLocal = humanoide
		racineLocale = if racine and racine:IsA("BasePart") then racine else nil
	end
	local racine, humanoide = racineLocale, humanoideLocal
	if racine and humanoide and racine.Parent ~= nil and humanoide.Health > 0 then
		return racine, humanoide
	end
	return nil, nil
end

-- Corps rigides --------------------------------------------------------------------------------------------------

--- La pose de repos de la pièce : celle où le serveur l'a posée et la laisse, vue à sa première arrivée.
local function poseRepos(part: BasePart): CFrame
	local pose = posesRepos[part] or part.CFrame
	posesRepos[part] = pose
	return pose
end

local function nouveauCorps(racine: BasePart, connexions: { RBXScriptConnection }): Corps
	local pose = poseRepos(racine)
	local corps: Corps = { racine = racine, pose = pose, courante = pose, pieces = { [racine] = CFrame.identity } }
	local function ajouter(d: Instance)
		if d:IsA("BasePart") and d.Anchored and not corps.pieces[d] then
			local decalage = corps.pose:ToObjectSpace(poseRepos(d))
			corps.pieces[d] = decalage
			d.CFrame = corps.courante * decalage
		end
	end
	for _, d in racine:GetDescendants() do
		ajouter(d)
	end
	table.insert(connexions, racine.DescendantAdded:Connect(ajouter))
	table.insert(
		connexions,
		racine.DescendantRemoving:Connect(function(d)
			if d:IsA("BasePart") then
				corps.pieces[d] = nil
			end
		end)
	)
	return corps
end

--- Place le corps à `pose`. Avec `lineaire` (vitesse du centre de la racine) et `angulaire`, chaque pièce reçoit la
--- vitesse de son centre dans ce mouvement rigide : le moteur emporte ce qui est posé dessus.
local function placer(corps: Corps, pose: CFrame, lineaire: Vector3?, angulaire: Vector3?)
	corps.courante = pose
	for part, decalage in corps.pieces do
		local cf = pose * decalage
		part.CFrame = cf
		if lineaire and angulaire then
			part.AssemblyLinearVelocity = lineaire + angulaire:Cross(cf.Position - pose.Position)
			part.AssemblyAngularVelocity = angulaire
		end
	end
end

local function emporterParScript(part: BasePart, corps: Corps)
	transportScript[part] = corps
	filtreAJour = false
end

--- Le corps (transport par script) sous les pieds du personnage local, ou nil (en l'air, ou sol ordinaire).
local function corpsSousLesPieds(racine: BasePart, humanoide: Humanoid): Corps?
	if humanoide.FloorMaterial == Enum.Material.Air then
		return nil
	end
	if not filtreAJour then
		local liste: { Instance } = {}
		for part in transportScript do
			table.insert(liste, part)
		end
		parametresRayon.FilterDescendantsInstances = liste
		filtreAJour = true
	end
	local portee = math.max(humanoide.HipHeight, 2) + racine.Size.Y / 2 + MARGE_SOL
	local resultat = workspace:Raycast(racine.Position, Vector3.new(0, -portee, 0), parametresRayon)
	local touche: Instance? = if resultat then resultat.Instance else nil
	while touche do
		if touche:IsA("BasePart") and transportScript[touche] then
			return transportScript[touche]
		end
		touche = touche.Parent
	end
	return nil
end

-- Les familles ---------------------------------------------------------------------------------------------------
-- Chacune lit les attributs (refusés : rien, le serveur l'a signalé) et rend sa mise à jour par image, ou nil.

local function preparerHelice(part: BasePart, connexions: { RBXScriptConnection }): ((number) -> ())?
	local p = O.heliceDepuisAttributs(part:GetAttributes(), DEFAUTS)
	if not p then
		return nil
	end
	local corps = nouveauCorps(part, connexions)
	local parScript = Reglages.TRANSPORT_SCRIPT_HELICE
	if parScript then
		emporterParScript(part, corps)
	end
	local angulaire = O.vitesseAngulaireHelice(p)
	return function(t: number)
		local pose = O.poseHelice(corps.pose, t, p)
		if parScript then
			placer(corps, pose)
		else
			placer(corps, pose, Vector3.zero, angulaire)
		end
	end
end

local function preparerPlateforme(part: BasePart, connexions: { RBXScriptConnection }): ((number) -> ())?
	local p = O.plateformeDepuisAttributs(part:GetAttributes(), DEFAUTS)
	if not p then
		return nil
	end
	local corps = nouveauCorps(part, connexions)
	local parScript = Reglages.TRANSPORT_SCRIPT_PLATEFORME
	if parScript then
		emporterParScript(part, corps)
	end
	return function(t: number)
		local pose = O.posePlateforme(corps.pose, t, p)
		if parScript then
			placer(corps, pose)
		else
			placer(corps, pose, O.vitessePlateforme(t, p), Vector3.zero)
		end
	end
end

local function preparerMarteau(part: BasePart, connexions: { RBXScriptConnection }): ((number) -> ())?
	local p = O.marteauDepuisAttributs(part:GetAttributes(), DEFAUTS)
	if not p then
		return nil
	end
	local corps = nouveauCorps(part, connexions)
	return function(t: number)
		placer(corps, O.poseMarteau(corps.pose, t, p))
	end
end

local function preparerTapis(part: BasePart, _: { RBXScriptConnection }): ((number) -> ())?
	local p = O.tapisDepuisAttributs(part:GetAttributes(), DEFAUTS)
	if p then
		part.AssemblyLinearVelocity = p.direction * p.vitesse
	end
	return nil
end

--- Des particules qui filent dans le sens du vent, dans tout le volume de la zone. La face d'émission est celle de la
--- zone la plus proche du sens du vent (les zones sont des boîtes, le vent suit en général un de leurs axes).
local function creerParticules(part: BasePart, p: O.ParametresPoussant)
	if part:FindFirstChildWhichIsA("ParticleEmitter") then
		return -- la carte a mis les siennes
	end
	local l = part.CFrame:VectorToObjectSpace(p.direction)
	local ax, ay, az = math.abs(l.X), math.abs(l.Y), math.abs(l.Z)
	local face, longueur
	if ax >= ay and ax >= az then
		face, longueur = if l.X > 0 then Enum.NormalId.Right else Enum.NormalId.Left, part.Size.X
	elseif az >= ay then
		face, longueur = if l.Z > 0 then Enum.NormalId.Back else Enum.NormalId.Front, part.Size.Z
	else
		face, longueur = if l.Y > 0 then Enum.NormalId.Top else Enum.NormalId.Bottom, part.Size.Y
	end
	local vitesse = p.vitesse * 2 -- plus vite que la poussée : le vent se lit d'un coup d'œil
	local emetteur = Instance.new("ParticleEmitter")
	emetteur.Name = "ParticulesVent"
	emetteur.Shape = Enum.ParticleEmitterShape.Box
	emetteur.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emetteur.EmissionDirection = face
	emetteur.Speed = NumberRange.new(vitesse)
	emetteur.Lifetime = NumberRange.new(math.clamp(longueur / vitesse, 0.3, 2))
	emetteur.Rate = math.clamp(part.Size.X * part.Size.Y * part.Size.Z / 40, 10, 80)
	emetteur.Orientation = Enum.ParticleOrientation.VelocityParallel
	emetteur.Size = NumberSequence.new(0.25)
	emetteur.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.4),
		NumberSequenceKeypoint.new(0.8, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	emetteur.LightEmission = 0.5
	emetteur.Color = ColorSequence.new(Color3.new(1, 1, 1))
	emetteur.Parent = part
end

local function preparerVent(part: BasePart, _: { RBXScriptConnection }): ((number) -> ())?
	local p = O.ventDepuisAttributs(part:GetAttributes(), DEFAUTS)
	if p then
		vents[part] = p
		creerParticules(part, p)
	end
	return nil
end

local function preparerBloc(part: BasePart, connexions: { RBXScriptConnection }): ((number) -> ())?
	local p = O.blocDepuisAttributs(part:GetAttributes(), DEFAUTS)
	if not p then
		return nil
	end
	-- L'état d'origine de chaque pièce et décalque (transparence, collision), tel que la carte l'a posé.
	local pieces: { [BasePart]: { transparence: number, collision: boolean } } = {}
	local decalques: { [Decal]: number } = {}
	local solide, estompe = true, 0
	local function poser(objet: Instance)
		if objet:IsA("BasePart") then
			local o = pieces[objet]
			if o then
				objet.Transparency = o.transparence + (1 - o.transparence) * estompe
				objet.CanCollide = o.collision and solide
			end
		elseif objet:IsA("Decal") then -- Texture compris
			local o = decalques[objet]
			if o then
				objet.Transparency = o + (1 - o) * estompe
			end
		end
	end
	local function ajouter(objet: Instance)
		if objet:IsA("BasePart") and not pieces[objet] then
			local o = piecesRepos[objet] or { transparence = objet.Transparency, collision = objet.CanCollide }
			piecesRepos[objet] = o
			pieces[objet] = o
			poser(objet)
		elseif objet:IsA("Decal") and not decalques[objet] then
			local o = decalquesRepos[objet] or objet.Transparency
			decalquesRepos[objet] = o
			decalques[objet] = o
			poser(objet)
		end
	end
	ajouter(part)
	for _, d in part:GetDescendants() do
		ajouter(d)
	end
	table.insert(connexions, part.DescendantAdded:Connect(ajouter))
	table.insert(
		connexions,
		part.DescendantRemoving:Connect(function(d)
			if d:IsA("BasePart") then
				pieces[d] = nil
			elseif d:IsA("Decal") then
				decalques[d] = nil
			end
		end)
	)
	return function(t: number)
		local s, e = O.apparenceBloc(t, p, Reglages.EVENEMENT_CLIGNOTEMENT)
		if s == solide and e == estompe then
			return
		end
		solide, estompe = s, e
		for piece in pieces do
			poser(piece)
		end
		for decalque in decalques do
			poser(decalque)
		end
	end
end

local PREPARER: { [string]: (BasePart, { RBXScriptConnection }) -> ((number) -> ())? } = {
	[O.TAG_HELICE] = preparerHelice,
	[O.TAG_PLATEFORME] = preparerPlateforme,
	[O.TAG_TAPIS] = preparerTapis,
	[O.TAG_VENT] = preparerVent,
	[O.TAG_BLOC] = preparerBloc,
	[O.TAG_MARTEAU] = preparerMarteau,
}

local function ajouter(tag: string, objet: Instance)
	if suivis[objet] or not objet:IsA("BasePart") then
		return -- déjà suivi, ou pas une BasePart (le serveur l'a signalé)
	end
	local suivi: Suivi = { maj = nil, connexions = {} }
	suivis[objet] = suivi
	suivi.maj = PREPARER[tag](objet, suivi.connexions)
end

local function retirer(objet: Instance)
	local suivi = suivis[objet]
	if not suivi then
		return
	end
	suivis[objet] = nil
	for _, connexion in suivi.connexions do
		connexion:Disconnect()
	end
	if objet:IsA("BasePart") then
		vents[objet] = nil
		if transportScript[objet] then
			transportScript[objet] = nil
			filtreAJour = false
		end
	end
end

-- Chaque image ---------------------------------------------------------------------------------------------------

local function surImage(dt: number)
	local t = workspace:GetServerTimeNow()
	local racine, humanoide = personnageLocal()
	local porteur = if racine and humanoide and next(transportScript) then corpsSousLesPieds(racine, humanoide) else nil
	local avant = if porteur then porteur.courante else nil
	for _, suivi in suivis do
		local maj = suivi.maj
		if maj then
			maj(t)
		end
	end
	if not racine then
		return
	end
	local poussee = Vector3.zero
	for part, p in vents do
		if Pieges.dansBoite(part.CFrame, part.Size / 2, racine.Position, Vector3.zero) then
			poussee += p.direction * p.vitesse * dt
		end
	end
	if porteur and avant then
		racine.CFrame = O.emporter(avant, porteur.courante, racine.CFrame) + poussee
	elseif poussee ~= Vector3.zero then
		racine.CFrame += poussee
	end
end

local ObstaclesMondes = {}

function ObstaclesMondes.demarrer()
	if demarre then
		return
	end
	demarre = true
	for tag in PREPARER do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(objet)
			ajouter(tag, objet)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(retirer)
		for _, objet in CollectionService:GetTagged(tag) do
			ajouter(tag, objet)
		end
	end
	-- Une seule connexion pour tous ces obstacles, vivante tant que le jeu tourne.
	RunService.PreSimulation:Connect(surImage)
end

return ObstaclesMondes
