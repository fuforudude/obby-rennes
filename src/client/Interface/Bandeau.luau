--!strict
-- Un bandeau d'une seule ligne, sobre, qui apparaît 3 secondes puis s'efface : le moule de l'annonce d'un déblocage
-- (AnnonceCapacite), de l'affichage au sommet (Sommet) et de la fin d'un monde (FinMonde). Il ne bloque rien (aucun bouton, aucun focus) et ne clignote
-- pas. Pendant l'écran de transition (Transition.luau), rien ne s'affiche : les lignes reçues alors attendent la fin du
-- fondu dans une petite file, une ligne déjà à l'écran s'efface et passe en tête de file ; à la fin, elles se
-- montrent l'une après l'autre (aucune n'est perdue). Sauf un bandeau `perissable` : sa ligne n'a de sens qu'au moment
-- où elle arrive (« Ciel terminé ! » ne se relit pas dans le monde suivant), la transition l'abandonne.
local Composants = require(script.Parent.Composants)
local Transition = require(script.Parent.Transition)

local COULEURS = Composants.COULEURS
local creer = Composants.creer
local jouer = Composants.jouer

local DUREE_BANDEAU = 3

export type Options = {
	y: number, -- hauteur du centre du bandeau, en proportion de l'écran
	largeur: number, -- largeur en proportion de l'écran
	largeurMax: number, -- largeur maximale en pixels
	perissable: boolean?, -- true : une transition abandonne la ligne au lieu de la remettre après elle
}

local Bandeau = {}

--- Crée le bandeau `nom` dans `gui` et rend la fonction qui affiche une ligne (3 secondes, fondu de 0,15 s).
function Bandeau.creer(gui: ScreenGui, nom: string, options: Options): (string) -> ()
	-- 11 % de la hauteur de l'écran, bornée à 44-60 px.
	local bandeau = creer("Frame", {
		Name = nom,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, options.y),
		Size = UDim2.fromScale(options.largeur, 0.11),
		BackgroundColor3 = COULEURS.fond,
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	Composants.arrondir(bandeau, 14)
	creer(
		"UISizeConstraint",
		{ MinSize = Vector2.new(300, 44), MaxSize = Vector2.new(options.largeurMax, 60) },
		bandeau
	)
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
	local file: { string } = {} -- les lignes à montrer, dans l'ordre, à la fin de la transition
	local perissable = options.perissable == true
	local function apparition(visible: boolean)
		jouer(bandeau, Composants.DUREE_FONDU, { BackgroundTransparency = if visible then 0.12 else 1 })
		jouer(contour, Composants.DUREE_FONDU, { Transparency = if visible then 0 else 1 })
		jouer(texte, Composants.DUREE_FONDU, { TextTransparency = if visible then 0 else 1 })
	end

	local montrer: (string) -> () -- défini ci-dessous : la fin d'une ligne montre la suivante

	--- Montre la prochaine ligne de la file, s'il y en a une et que la transition est finie.
	local function suivante()
		if #file > 0 and not Transition.enCours() then
			montrer(table.remove(file, 1) :: string)
		end
	end

	function montrer(ligne: string)
		texte.Text = ligne
		affichee = ligne
		bandeau.Visible = true
		apparition(true)
		jeton += 1
		local mien = jeton
		task.delay(DUREE_BANDEAU - Composants.DUREE_FONDU, function()
			if mien == jeton then
				apparition(false)
				task.delay(Composants.DUREE_FONDU, function()
					if mien == jeton then
						bandeau.Visible = false
						affichee = nil
						suivante()
					end
				end)
			end
		end)
	end

	Transition.suivre(function(commence: boolean)
		if commence then
			jeton += 1 -- annule l'extinction prévue
			if affichee and not perissable then
				table.insert(file, 1, affichee)
			end
			affichee = nil
			bandeau.Visible = false
		else
			suivante()
		end
	end)

	return function(ligne: string)
		if Transition.enCours() then
			if not perissable then
				table.insert(file, ligne)
			end
		else
			montrer(ligne)
		end
	end
end

return Bandeau
