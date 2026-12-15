--!strict
-- Ambiance des mondes habillés par un thème du kit (kit/src/Themes/<Id>/Ambiance.luau, contrat kit/docs/contrats-kit.md
-- « Structure d'un thème ») : quand le monde du joueur local (attribut Monde, posé par le serveur) a un thème, le client
-- pose son éclairage, son atmosphère, son ciel, ses effets d'image et ses particules (neige qui suit le joueur) ; en
-- quittant ce monde, il remet les valeurs d'origine de la place. Les sons et musiques du thème ne sont pas joués : la
-- musique du jeu est tenue par Sons.luau. `Lighting.Technology` ne se change pas par script (reste celui du projet).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Mondes = require(ReplicatedStorage.Partage.Mondes)

-- Identifiant du monde -> thème du kit. Un monde habillé par un thème ajoute sa ligne ici.
local THEMES: { [string]: string } = {
	glace = "Glace",
}

local Ambiance = {}

local origine: { [Instance]: { [string]: any } } = {} -- valeurs de la place avant le premier thème posé
local crees: { Instance } = {} -- objets créés par un thème (ciel, effet absent de la place) : retirés en sortant
local plaque: Part? = nil
local suivi: RBXScriptConnection? = nil
local courant: string? = nil

local function regler(o: Instance, proprietes: { [string]: any })
	origine[o] = origine[o] or {}
	for cle, valeur in proprietes do
		if origine[o][cle] == nil then
			origine[o][cle] = (o :: any)[cle]
		end
		(o :: any)[cle] = valeur
	end
end

--- L'objet de Lighting de cette classe (celui de la place), créé s'il manque.
local function objet(classe: string): Instance
	local o = Lighting:FindFirstChildOfClass(classe :: any)
	if not o then
		o = Instance.new(classe :: any)
		o.Parent = Lighting
		table.insert(crees, o)
	end
	return o :: Instance
end

local function retirer()
	for o, valeurs in origine do
		for cle, valeur in valeurs do
			(o :: any)[cle] = valeur
		end
	end
	origine = {}
	for _, o in crees do
		o:Destroy()
	end
	crees = {}
	if suivi then
		suivi:Disconnect()
		suivi = nil
	end
	if plaque then
		plaque:Destroy()
		plaque = nil
	end
end

local function poser(theme: string)
	local a = require((ReplicatedStorage :: any).Kit.Themes[theme].Ambiance) :: any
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
	-- Les particules tombent d'une grande plaque invisible qui suit le joueur, au-dessus de lui.
	local p = Instance.new("Part")
	p.Name = "ParticulesAmbiance"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Transparency = 1
	p.Size = Vector3.new(140, 1, 140)
	for _, def in a.particules or {} do
		local e = Instance.new("ParticleEmitter")
		e.Name = def.nom
		for cle, valeur in def.proprietes do
			(e :: any)[cle] = valeur
		end
		e.Parent = p
	end
	p.Parent = Workspace
	plaque = p
	suivi = RunService.Heartbeat:Connect(function()
		local perso = Players.LocalPlayer.Character
		local racine = perso and perso:FindFirstChild("HumanoidRootPart") :: BasePart?
		if racine then
			p.CFrame = CFrame.new(racine.Position + Vector3.new(0, 35, 0))
		end
	end)
end

local function mettreAJour()
	local monde = Players.LocalPlayer:GetAttribute(Mondes.ATTRIBUT_MONDE)
	local theme = if type(monde) == "string" then THEMES[monde] else nil
	if theme == courant then
		return
	end
	retirer()
	courant = theme
	if theme then
		poser(theme)
	end
end

function Ambiance.demarrer()
	Players.LocalPlayer:GetAttributeChangedSignal(Mondes.ATTRIBUT_MONDE):Connect(mettreAJour)
	mettreAJour()
end

return Ambiance
