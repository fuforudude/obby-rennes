--!strict
-- L'annonce d'un déblocage : un petit bandeau d'une seule ligne, « Double saut débloqué !  ·  Espace » (ou « le bouton »
-- sur mobile), au tiers haut de l'écran pendant 3 secondes, à la réception du remote `CapaciteDebloquee(capacite)`. Il
-- ne bloque rien (aucun bouton, aucun focus) et ne clignote pas. Pendant l'écran de transition (Transition.luau), rien
-- ne s'affiche : une annonce reçue alors attend la fin du fondu, une annonce déjà à l'écran s'efface et revient après.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Affichage = require(ReplicatedStorage.Partage.Affichage)

local Composants = require(script.Parent.Composants)
local Textes = require(script.Parent.Textes)
local Transition = require(script.Parent.Transition)

local COULEURS = Composants.COULEURS
local creer = Composants.creer
local jouer = Composants.jouer

local DUREE_ANNONCE = 3

local AnnonceCapacite = {}

local monte = false

--- Crée le bandeau dans l'interface `gui` (une seule fois) et écoute le serveur.
function AnnonceCapacite.monter(gui: ScreenGui)
	if monte then
		return
	end
	monte = true

	-- 60 % de la largeur (300 à 520 px), 11 % de la hauteur (44 à 60 px), au tiers haut de l'écran (hors du personnage).
	local bandeau = creer("Frame", {
		Name = "AnnonceCapacite",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromScale(0.6, 0.11),
		BackgroundColor3 = COULEURS.fond,
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	Composants.arrondir(bandeau, 14)
	creer("UISizeConstraint", { MinSize = Vector2.new(300, 44), MaxSize = Vector2.new(520, 60) }, bandeau)
	local contour: UIStroke = creer("UIStroke", { Color = COULEURS.or_, Thickness = 2, Transparency = 1 }, bandeau)
	creer("UIPadding", {
		PaddingLeft = UDim.new(0.04, 0),
		PaddingRight = UDim.new(0.04, 0),
		PaddingTop = UDim.new(0.1, 0),
		PaddingBottom = UDim.new(0.1, 0),
	}, bandeau)

	local texte = Composants.libelle(bandeau, {
		Size = UDim2.fromScale(1, 1),
		TextColor3 = COULEURS.or_,
		Font = Enum.Font.GothamBlack,
		TextTransparency = 1,
		TailleMax = 26,
	})

	local jeton = 0
	local affichee: string? = nil -- le texte à l'écran, pour le remettre si la transition l'interrompt
	local enAttente: string? = nil -- une annonce à montrer à la fin de la transition
	local function apparition(visible: boolean)
		jouer(bandeau, Composants.DUREE_FONDU, { BackgroundTransparency = if visible then 0.12 else 1 })
		jouer(contour, Composants.DUREE_FONDU, { Transparency = if visible then 0 else 1 })
		jouer(texte, Composants.DUREE_FONDU, { TextTransparency = if visible then 0 else 1 })
	end

	local function montrer(ligne: string)
		texte.Text = ligne
		affichee = ligne
		bandeau.Visible = true
		apparition(true)
		jeton += 1
		local mien = jeton
		task.delay(DUREE_ANNONCE - Composants.DUREE_FONDU, function()
			if mien == jeton then
				apparition(false)
				task.delay(Composants.DUREE_FONDU, function()
					if mien == jeton then
						bandeau.Visible = false
						affichee = nil
					end
				end)
			end
		end)
	end

	Transition.suivre(function(commence: boolean)
		if commence then
			jeton += 1 -- annule l'extinction prévue
			if affichee then
				enAttente = affichee
				affichee = nil
			end
			bandeau.Visible = false
		elseif enAttente then
			local ligne = enAttente
			enAttente = nil
			montrer(ligne)
		end
	end)

	local remote = Composants.remote("CapaciteDebloquee")
	if not remote then
		return
	end
	remote.OnClientEvent:Connect(function(capacite: any)
		local annonce = Affichage.annonce(capacite, UserInputService.TouchEnabled)
		if not annonce then
			return -- une valeur inconnue du réseau n'affiche rien
		end
		local ligne = Textes.annonce(annonce.capacite, annonce.touche)
		if Transition.enCours() then
			enAttente = ligne
		else
			montrer(ligne)
		end
	end)
end

return AnnonceCapacite
