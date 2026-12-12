--!strict
-- L'écran de transition entre la fin du tuto et l'ascension : fondu au noir (0,5 s), le grand titre « L'Ascension » au
-- centre avec une seule ligne dessous (le temps du tuto, et « Nouveau record » s'il y a lieu), puis éclaircissement.
-- Il est calé sur `Reglages.TRANSITION_ASCENSION` : le serveur replace le joueur au pied de la tour à ce moment-là, et
-- l'écran est alors noir (le message d'arrivée met un peu de temps à nous parvenir : `MARGE` garde le noir un instant de
-- plus). Si le joueur meurt pendant le fondu, le serveur ne le place qu'après sa réapparition (au checkpoint 15) :
-- l'écran reste noir jusqu'à ce que l'attribut `EnAscension` du joueur passe à vrai (il est alors au pied), au plus
-- `ATTENTE_MAX` secondes après le début pour ne jamais rester bloqué. Aucun bouton, aucun focus, rien à fermer. L'écran vit dans son propre ScreenGui, sans marges d'écran, au-dessus
-- du reste (HUD compris) : rien d'autre n'est lisible pendant ce temps. Les autres éléments de l'interface qui doivent
-- s'effacer ou attendre (annonce d'une capacité, sommet) suivent `Transition.suivre`.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Regles = require(ReplicatedStorage.Partage.Regles)
local Reglages = require(ReplicatedStorage.Partage.Reglages)

local Composants = require(script.Parent.Composants)
local Textes = require(script.Parent.Textes)

local COULEURS = Composants.COULEURS
local creer = Composants.creer
local jouer = Composants.jouer

local DUREE_ASSOMBRIR = 0.5
local DUREE_ECLAIRCIR = 0.5
local MARGE = 0.3 -- secondes de noir en plus, pour le trajet du message du serveur
local ATTENTE_MAX = 5 -- secondes depuis le début : au-delà, on éclaircit même si le joueur n'est pas au pied

local Transition = {}

local ecran: ScreenGui? = nil
local fond: Frame? = nil
local titre: TextLabel? = nil
local trait: Frame? = nil
local ligne: TextLabel? = nil
local actif = false
local jeton = 0
local ecouteurs: { (boolean) -> () } = {}

--- Crée l'écran (une seule fois), caché.
function Transition.monter()
	if ecran then
		return
	end
	local gui = creer("ScreenGui", {
		Name = "Transition",
		ResetOnSpawn = false,
		DisplayOrder = 100,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		Enabled = false,
	}, nil)
	ecran = gui

	-- Le noir couvre tout l'écran ; `Active` retient les clics pour qu'ils ne traversent pas jusqu'au HUD.
	local noir = creer("Frame", {
		Name = "Noir",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
	}, gui)
	fond = noir

	-- Le groupe centré : titre, petit trait doré, une ligne. 80 % de la largeur (au plus 760 px).
	local groupe = creer("Frame", {
		Name = "Groupe",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.5),
		BackgroundTransparency = 1,
	}, noir)
	creer("UISizeConstraint", { MaxSize = Vector2.new(760, 300) }, groupe)
	creer("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0.04, 0),
	}, groupe)
	titre = Composants.libelle(groupe, {
		Name = "Titre",
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0.5),
		Text = Textes.transitionTitre,
		TextColor3 = COULEURS.or_,
		Font = Enum.Font.GothamBlack,
		TextTransparency = 1,
		TailleMax = 84,
	})
	trait = creer("Frame", {
		Name = "Trait",
		LayoutOrder = 2,
		Size = UDim2.new(0.25, 0, 0, 3),
		BackgroundColor3 = COULEURS.or_,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, groupe)
	ligne = Composants.libelle(groupe, {
		Name = "Ligne",
		LayoutOrder = 3,
		Size = UDim2.fromScale(1, 0.14),
		Font = Enum.Font.Gotham,
		TextTransparency = 1,
		TailleMax = 28,
	})

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

--- La transition est-elle en cours (de l'assombrissement à la fin de l'éclaircissement) ?
function Transition.enCours(): boolean
	return actif
end

--- `fonction(true)` au début de chaque transition, `fonction(false)` à sa fin.
function Transition.suivre(fonction: (boolean) -> ())
	table.insert(ecouteurs, fonction)
end

local function changer(valeur: boolean)
	actif = valeur
	for _, fonction in ecouteurs do
		fonction(valeur)
	end
end

--- Joue la transition : `temps` est le temps du tuto déjà mis en forme (« 1:23.46 »), `record` s'il bat le record.
function Transition.jouer(temps: string, record: boolean)
	Transition.monter()
	local gui, noir, texteTitre, barre, texteLigne = ecran, fond, titre, trait, ligne
	if not (gui and noir and texteTitre and barre and texteLigne) then
		return
	end
	jeton += 1
	local mien = jeton
	texteLigne.Text = Textes.transitionLigne(temps, record)
	gui.Enabled = true
	if not actif then
		changer(true)
	end

	jouer(noir, DUREE_ASSOMBRIR, { BackgroundTransparency = 0 })
	jouer(texteTitre, DUREE_ASSOMBRIR, { TextTransparency = 0 })
	jouer(barre, DUREE_ASSOMBRIR, { BackgroundTransparency = 0 })
	jouer(texteLigne, DUREE_ASSOMBRIR, { TextTransparency = 0 })

	local function eclaircir()
		if mien ~= jeton then
			return -- une transition plus récente a pris le relais
		end
		jouer(noir, DUREE_ECLAIRCIR, { BackgroundTransparency = 1 })
		jouer(texteTitre, DUREE_ECLAIRCIR, { TextTransparency = 1 })
		jouer(barre, DUREE_ECLAIRCIR, { BackgroundTransparency = 1 })
		jouer(texteLigne, DUREE_ECLAIRCIR, { TextTransparency = 1 })
		task.delay(DUREE_ECLAIRCIR, function()
			if mien ~= jeton then
				return
			end
			gui.Enabled = false
			changer(false)
		end)
	end

	-- Le joueur est replacé au pied de la tour pendant que l'écran est noir : on éclaircit après ce délai, et une fois
	-- au pied (attribut `EnAscension`) s'il est mort entre-temps.
	local joueur = Players.LocalPlayer
	local function auPied(): boolean
		return joueur:GetAttribute(Regles.ATTRIBUT_EN_ASCENSION) == true
	end
	task.delay(Reglages.TRANSITION_ASCENSION + MARGE, function()
		if mien ~= jeton then
			return
		end
		if auPied() then
			eclaircir()
			return
		end
		local fini = false
		local ecoute: RBXScriptConnection? = nil
		local function terminer()
			if fini then
				return
			end
			fini = true
			if ecoute then
				ecoute:Disconnect()
			end
			eclaircir()
		end
		ecoute = joueur:GetAttributeChangedSignal(Regles.ATTRIBUT_EN_ASCENSION):Connect(function()
			if auPied() then
				task.delay(MARGE, terminer) -- le temps que la position du personnage nous parvienne
			end
		end)
		task.delay(ATTENTE_MAX - (Reglages.TRANSITION_ASCENSION + MARGE), terminer)
	end)
end

return Transition
