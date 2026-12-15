--!strict
-- Ambiance des mondes à thème du kit (spec 2026-12-15-agrandissement-vague2, critère 6) : quand le joueur entre dans
-- un monde de THEMES (attribut « Monde » du joueur, Mondes.ATTRIBUT_MONDE, posé par le serveur), ce client pose le
-- préréglage d'ambiance du thème (kit/src/Themes/<Id>/Ambiance.luau) : éclairage, atmosphère, ciel, effets d'image
-- de Lighting et particules autour du joueur. Dans tout autre monde, il remet les valeurs d'origine de la place
-- (default.project.json). Les sons et musiques du thème ne sont pas joués : la musique du jeu reste celle de
-- src/client/Sons.luau. Un monde à thème s'ajoute par une entrée de SOURCES.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Mondes = require(ReplicatedStorage.Partage.Mondes)

-- Les préréglages des thèmes du kit, chargés à `demarrer` : un thème dont le module manque ou plante est signalé et
-- laissé de côté (ses mondes gardent l'ambiance de la place), sans empêcher les autres thèmes ni le reste du client.
local SOURCES: { [string]: () -> any } = {
	glace = function()
		return require(ReplicatedStorage.Kit.Themes.Glace.Ambiance)
	end,
	jungle = function()
		return require(ReplicatedStorage.Kit.Themes.Jungle.Ambiance)
	end,
	volcan = function()
		return require(ReplicatedStorage.Kit.Themes.Volcan.Ambiance)
	end,
}
local THEMES: { [string]: any } = {}

-- `xpcall` d'une fonction qui ne rend rien : cast local pour que le vérificateur de types admette `(ok, erreur)`.
local xpcallAvecErreur: (...any) -> (boolean, any) = xpcall :: any

local Ambiance = {}

local origine: { [Instance]: { [string]: any } } = {} -- valeurs d'origine de ce qu'a changé le thème posé
local crees: { Instance } = {} -- objets de Lighting créés pour le thème (le ciel), détruits en le quittant
local plaque: Part? = nil -- porte les particules, au-dessus du joueur
local courant: any = nil

--- L'objet de Lighting de cette classe, créé (et retenu pour être détruit en sortant) s'il manque.
local function objet(classe: string): Instance
	local o = Lighting:FindFirstChildOfClass(classe)
	if o then
		return o
	end
	local nouveau = Instance.new(classe :: any)
	nouveau.Parent = Lighting
	table.insert(crees, nouveau)
	return nouveau
end

local function regler(o: Instance, proprietes: { [string]: any }?)
	if not proprietes then
		return
	end
	for cle, valeur in proprietes do
		local avant = origine[o] or {}
		origine[o] = avant
		if avant[cle] == nil then
			avant[cle] = (o :: any)[cle]
		end
		(o :: any)[cle] = valeur
	end
end

local function restaurer()
	for o, valeurs in origine do
		for cle, valeur in valeurs do
			(o :: any)[cle] = valeur
		end
	end
	table.clear(origine)
	for _, o in crees do
		o:Destroy()
	end
	table.clear(crees)
	if plaque then
		plaque:Destroy()
		plaque = nil
	end
end

local function poser(a: any)
	regler(Lighting, a.eclairage)
	if a.atmosphere then
		regler(objet("Atmosphere"), a.atmosphere)
	end
	if a.ciel then
		regler(objet("Sky"), a.ciel)
	end
	for classe, proprietes in a.effets or {} do
		regler(objet(classe), proprietes)
	end
	if a.particules and #a.particules > 0 then
		local p = Instance.new("Part")
		p.Name = "ParticulesAmbiance"
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Transparency = 1
		p.Size = Vector3.new(140, 1, 140)
		for _, def in a.particules do
			local e = Instance.new("ParticleEmitter")
			e.Name = def.nom
			for cle, valeur in def.proprietes do
				(e :: any)[cle] = valeur
			end
			e.Parent = p
		end
		p.Parent = Workspace
		plaque = p
		task.spawn(function()
			while plaque == p do
				local personnage = Players.LocalPlayer.Character
				local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
				if racine and racine:IsA("BasePart") then
					p.CFrame = CFrame.new(racine.Position + Vector3.new(0, 35, 0))
				end
				task.wait(0.25)
			end
		end)
	end
end

--- Pose l'ambiance du monde `id` (une valeur venue d'un attribut : tout ce qui n'est pas un monde à thème remet
--- l'ambiance de la place).
function Ambiance.changer(id: any)
	local a = if type(id) == "string" then THEMES[id] else nil
	if a == courant then
		return
	end
	restaurer()
	courant = a
	if a then
		local ok, erreur = xpcallAvecErreur(poser, debug.traceback, a)
		if not ok then
			warn(`[Ambiance] ambiance du monde « {id} » refusée : {erreur}`)
			restaurer()
		end
	end
end

function Ambiance.demarrer()
	for id, charger in SOURCES do
		local ok, resultat = xpcallAvecErreur(charger, debug.traceback)
		if ok then
			THEMES[id] = resultat
		else
			warn(`[Ambiance] thème « {id} » du kit indisponible : {resultat}`)
		end
	end
	local joueur = Players.LocalPlayer
	joueur:GetAttributeChangedSignal(Mondes.ATTRIBUT_MONDE):Connect(function()
		Ambiance.changer(joueur:GetAttribute(Mondes.ATTRIBUT_MONDE))
	end)
	Ambiance.changer(joueur:GetAttribute(Mondes.ATTRIBUT_MONDE))
end

return Ambiance
