--!strict
-- L'ambiance du monde où se trouve le joueur : éclairage, atmosphère, ciel, effets d'image et particules du thème du kit
-- (kit/src/Themes/<Theme>/Ambiance.luau), posés quand l'attribut Monde du joueur (Mondes.ATTRIBUT_MONDE, posé par le
-- serveur) passe sur un monde de la table THEMES. Ailleurs (tuto, tour, mondes sans thème), les valeurs d'origine de la
-- place reviennent. Les sons et musiques du thème ne sont pas joués : la musique du jeu est dans client/Sons.luau.
-- Un nouveau monde à thème = une ligne dans THEMES.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Mondes = require(ReplicatedStorage.Partage.Mondes)

-- Identifiant de monde (src/partage/Mondes.luau) -> dossier de thème du kit (kit/src/Themes/).
local THEMES: { [string]: string } = {
	jungle = "Jungle",
}

local SECTIONS = { "eclairage", "atmosphere", "ciel" }
local CLASSES = { eclairage = "", atmosphere = "Atmosphere", ciel = "Sky" }

local Ambiance = {}

--- L'objet de Lighting de cette classe (Lighting lui-même pour ""), créé s'il manque.
local function objet(classe: string): Instance
	if classe == "" then
		return Lighting
	end
	local o = Lighting:FindFirstChildOfClass(classe :: any)
	if not o then
		o = Instance.new(classe :: any)
		o.Parent = Lighting
	end
	return o :: Instance
end

function Ambiance.demarrer()
	local Kit = ReplicatedStorage:WaitForChild("Kit") :: any
	local ambiances: { [string]: any } = {}
	for id, theme in THEMES do
		ambiances[id] = require(Kit.Themes[theme].Ambiance) :: any
	end

	-- Valeurs d'origine de toute propriété qu'un thème au moins règle (un objet créé ici est détruit au retour).
	local origine: { [Instance]: { [string]: any } } = {}
	local crees: { [Instance]: boolean } = {}
	local function retenir(classe: string, cle: string)
		local avant = classe == "" or Lighting:FindFirstChildOfClass(classe :: any) ~= nil
		local o = objet(classe)
		if not avant then
			crees[o] = true
		end
		origine[o] = origine[o] or {}
		if origine[o][cle] == nil then
			origine[o][cle] = (o :: any)[cle]
		end
	end
	for _, a in ambiances do
		for _, section in SECTIONS do
			for cle in a[section] or {} do
				retenir(CLASSES[section], cle)
			end
		end
		for classe, proprietes in a.effets or {} do
			for cle in proprietes do
				retenir(classe, cle)
			end
		end
	end
	for o in crees do
		o.Parent = nil
	end

	-- Les particules suivent le joueur sur une grande plaque invisible au-dessus de lui.
	local plaque = Instance.new("Part")
	plaque.Name = "ParticulesAmbiance"
	plaque.Anchored = true
	plaque.CanCollide = false
	plaque.CanTouch = false
	plaque.CanQuery = false
	plaque.Transparency = 1
	plaque.Size = Vector3.new(140, 1, 140)

	local function poser(a: any?)
		for o, valeurs in origine do
			for cle, valeur in valeurs do
				(o :: any)[cle] = valeur
			end
			if crees[o] then
				o.Parent = if a then Lighting else nil
			end
		end
		plaque:ClearAllChildren()
		plaque.Parent = nil
		if not a then
			return
		end
		for _, section in SECTIONS do
			local o = objet(CLASSES[section])
			for cle, valeur in a[section] or {} do
				(o :: any)[cle] = valeur
			end
		end
		for classe, proprietes in a.effets or {} do
			local o = objet(classe)
			for cle, valeur in proprietes do
				(o :: any)[cle] = valeur
			end
		end
		for _, p in a.particules or {} do
			local e = Instance.new("ParticleEmitter")
			e.Name = p.nom
			for cle, valeur in p.proprietes do
				(e :: any)[cle] = valeur
			end
			e.Parent = plaque
		end
		plaque.Parent = Workspace
	end

	local joueur = Players.LocalPlayer
	local courant: any? = nil
	local function suivre()
		local a = ambiances[joueur:GetAttribute(Mondes.ATTRIBUT_MONDE) :: any]
		if a ~= courant then
			courant = a
			poser(a)
		end
	end
	joueur:GetAttributeChangedSignal(Mondes.ATTRIBUT_MONDE):Connect(suivre)
	suivre()

	task.spawn(function()
		while true do
			local perso = joueur.Character
			local racine = perso and perso:FindFirstChild("HumanoidRootPart") :: BasePart?
			if courant and racine then
				plaque.CFrame = CFrame.new(racine.Position + Vector3.new(0, 35, 0))
			end
			task.wait(0.25)
		end
	end)
end

return Ambiance
