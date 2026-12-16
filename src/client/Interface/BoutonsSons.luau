--!strict
-- Les deux entrées « Musique » et « Effets » du menu en coin (Hud.luau), côte à côte sur une même ligne, sous
-- « Recommencer » et « Passer l'étape ». Un appui coupe ou remet ; le choix vaut pour la partie en cours (rien n'est
-- sauvegardé) et vit dans `Sons` : l'interface le relit, elle n'en garde pas de copie, donc il survit à la
-- réapparition. L'état se lit sans la couleur : deuxième ligne « activée » / « coupée », nom barré quand c'est coupé.
-- Animation courte (couleur, 0,15 s) ; sélectionnables à la manette.
local Composants = require(script.Parent.Composants)
local Sons = require(script.Parent.Parent.Sons)
local Textes = require(script.Parent.Textes)

local COULEURS = Composants.COULEURS
local creer = Composants.creer
local jouer = Composants.jouer

local BoutonsSons = {}

--- Un bouton de coupure : `lireCoupe` donne l'état actuel dans `Sons`, `regler(b)` le change.
local function creerBouton(
	parent: Instance,
	ordre: number,
	textes: Textes.BoutonSon,
	lireCoupe: () -> boolean,
	regler: (boolean) -> ()
)
	local b = Composants.bouton(parent, "", COULEURS.vinci, 8)
	b.Name = textes.nom
	b.LayoutOrder = ordre
	b.SelectionOrder = 3 + ordre -- après Recommencer (1), le menu (2) et Passer l'étape (3)
	b.RichText = true -- le nom barré quand c'est coupé
	b.Size = UDim2.new(0.5, -3, 1, 0) -- la moitié de la ligne, moins la moitié de l'écart

	local function rafraichir()
		local coupe = lireCoupe()
		b.Text = Textes.boutonSon(textes, coupe)
		jouer(b, Composants.DUREE_FONDU, {
			BackgroundColor3 = if coupe then COULEURS.consomme else COULEURS.vinci,
			TextColor3 = if coupe then COULEURS.discret else COULEURS.texte,
		})
	end
	b.Activated:Connect(function()
		regler(not lireCoupe())
		rafraichir()
	end)
	rafraichir()
end

--- Crée la ligne des deux boutons dans `liste` (la liste verticale du menu), à la place `ordre`. Elle prend la hauteur
--- d'une entrée : `Size = (1, 1)` de la liste, comme « Recommencer ».
function BoutonsSons.creer(liste: Instance, ordre: number)
	local ligne = creer("Frame", {
		Name = "Sons",
		LayoutOrder = ordre,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, liste)
	creer("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, ligne)
	creerBouton(ligne, 1, Textes.musique, Sons.musiqueCoupee, Sons.couperMusique)
	creerBouton(ligne, 2, Textes.effets, Sons.effetsCoupes, Sons.couperEffets)
end

return BoutonsSons
