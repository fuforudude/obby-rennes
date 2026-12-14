--!strict
-- L'écran de transition entre deux mondes : fondu au noir (0,5 s), le grand titre au centre (le nom du monde suivant)
-- avec une seule ligne dessous (le monde qui vient d'être fini, son temps, « Nouveau record » ou « non classé »), puis
-- éclaircissement. Il est lancé par FinMonde.luau à la réception du remote `FinMonde` ; le serveur replace le joueur au
-- départ du monde suivant `Reglages.TRANSITION_MONDE` s après l'envoi. Le fondu démarre assez tôt pour que l'écran soit
-- noir à ce moment-là (le message de placement met un peu de temps à nous parvenir : `MARGE` garde le noir un instant
-- de plus). Le noir dure tant que le joueur n'est pas arrivé dans le monde suivant (l'attribut `Monde` du joueur vaut
-- son identifiant) : s'il meurt pendant le fondu, le serveur ne le place qu'après sa réapparition. Au plus
-- `ATTENTE_APRES` secondes après le moment prévu, on éclaircit quand même, pour ne jamais rester bloqué. Aucun bouton,
-- aucun focus, rien à fermer. L'écran vit dans son propre ScreenGui, sans marges d'écran, au-dessus du reste (HUD
-- compris) : rien d'autre n'est lisible pendant ce temps. Les autres éléments de l'interface qui doivent s'effacer ou
-- attendre (annonce d'une capacité, bandeaux) suivent `Transition.suivre`.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mondes = require(ReplicatedStorage.Partage.Mondes)
local Reglages = require(ReplicatedStorage.Partage.Reglages)

local Composants = require(script.Parent.Composants)

local COULEURS = Composants.COULEURS
local creer = Composants.creer
local jouer = Composants.jouer

local DUREE_ASSOMBRIR = 0.5
local DUREE_ECLAIRCIR = 0.5
local MARGE = 0.3 -- secondes de noir en plus, pour le trajet du message du serveur
local ATTENTE_APRES = 3.2 -- secondes au-delà du placement prévu : on éclaircit même si le joueur n'est pas arrivé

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
		Text = "",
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

--- Joue la transition vers le monde `cible` (son identifiant) : `nomTitre` en grand (le nom du monde suivant),
--- `texteLigne` dessous (le monde fini, son temps). À appeler à la réception de FinMonde : le fondu démarre après le
--- délai qui rend l'écran noir pile au placement du joueur par le serveur.
function Transition.jouer(nomTitre: string, texteLigne: string, cible: string)
	Transition.monter()
	local gui, noir, texteTitre, barre, ligneTexte = ecran, fond, titre, trait, ligne
	if not (gui and noir and texteTitre and barre and ligneTexte) then
		return
	end
	jeton += 1
	local mien = jeton
	local placement = Reglages.TRANSITION_MONDE -- secondes, depuis maintenant, avant que le serveur place le joueur

	local function eclaircir()
		if mien ~= jeton then
			return -- une transition plus récente a pris le relais
		end
		jouer(noir, DUREE_ECLAIRCIR, { BackgroundTransparency = 1 })
		jouer(texteTitre, DUREE_ECLAIRCIR, { TextTransparency = 1 })
		jouer(barre, DUREE_ECLAIRCIR, { BackgroundTransparency = 1 })
		jouer(ligneTexte, DUREE_ECLAIRCIR, { TextTransparency = 1 })
		task.delay(DUREE_ECLAIRCIR, function()
			if mien ~= jeton then
				return
			end
			gui.Enabled = false
			changer(false)
		end)
	end

	local function assombrir()
		if mien ~= jeton then
			return
		end
		texteTitre.Text = nomTitre
		ligneTexte.Text = texteLigne
		gui.Enabled = true
		if not actif then
			changer(true)
		end
		jouer(noir, DUREE_ASSOMBRIR, { BackgroundTransparency = 0 })
		jouer(texteTitre, DUREE_ASSOMBRIR, { TextTransparency = 0 })
		jouer(barre, DUREE_ASSOMBRIR, { BackgroundTransparency = 0 })
		jouer(ligneTexte, DUREE_ASSOMBRIR, { TextTransparency = 0 })
	end
	task.delay(math.max(0, placement - DUREE_ASSOMBRIR - MARGE), assombrir)

	-- Le joueur est replacé dans le monde suivant pendant que l'écran est noir : on éclaircit après ce délai, et une
	-- fois arrivé (attribut `Monde`) s'il est mort entre-temps.
	local joueur = Players.LocalPlayer
	local function arrive(): boolean
		return joueur:GetAttribute(Mondes.ATTRIBUT_MONDE) == cible
	end
	task.delay(placement + MARGE, function()
		if mien ~= jeton then
			return
		end
		if arrive() then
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
		ecoute = joueur:GetAttributeChangedSignal(Mondes.ATTRIBUT_MONDE):Connect(function()
			if arrive() then
				task.delay(MARGE, terminer) -- le temps que la position du personnage nous parvienne
			end
		end)
		task.delay(ATTENTE_APRES, terminer)
	end)
end

return Transition
