--!strict
-- Le panneau « Testeur » (testeurs seulement, `Reglages.TESTEURS`, spec 2026-12-14-agrandissement-vague1, critère 18) :
-- une entrée « Testeur » à la fin du menu en coin (Hud.luau) qui déplie, à sa droite, un bouton par monde
-- (`Mondes.liste()` : Tuto, L'Ascension, Ciel, Usine, Jungle, Glace, Volcan). Un appui envoie l'intention
-- `DemanderTeleportTesteur(idMonde)` et referme le menu ; le serveur
-- revérifie tout (testeur, monde, personnage vivant, cadence) et décide : l'interface ne déplace personne. Pour un joueur hors liste, rien n'est créé (ni caché, ni vide). Si le remote n'est pas encore
-- déclaré (branche serveur pas fusionnée), les boutons sont là mais ne font rien.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mondes = require(ReplicatedStorage.Partage.Mondes)
local Reglages = require(ReplicatedStorage.Partage.Reglages)

local Composants = require(script.Parent.Composants)
local ListeTesteur = require(script.Parent.ListeTesteur)
local Textes = require(script.Parent.Textes)

local COULEURS = Composants.COULEURS
local creer = Composants.creer

local HAUTEUR_BOUTON = 44 -- px : la taille minimale d'un bouton tactile

local Testeur = {}

--- Ajoute l'entrée « Testeur » à `liste` (la liste verticale du menu), à la place `ordre`, avec son panneau de mondes.
--- `apresClic` referme le menu. Ne fait rien (rend `nil`) pour un joueur hors de `Reglages.TESTEURS`.
function Testeur.creer(liste: Frame, ordre: number, apresClic: () -> ()): TextButton?
	if not ListeTesteur.visible(Reglages.TESTEURS, Players.LocalPlayer.UserId) then
		return nil
	end
	local remote = Composants.remote("DemanderTeleportTesteur") -- nil tant que le serveur ne le déclare pas

	local entree = Composants.bouton(liste, Textes.testeur, COULEURS.consomme, 8)
	entree.Name = "Testeur"
	entree.LayoutOrder = ordre
	entree.Size = UDim2.fromScale(1, 1)
	entree.SelectionOrder = 10

	-- Le panneau des mondes : à droite de l'entrée, aligné sur son haut ; il prend la hauteur de ses boutons.
	local panneau = creer("Frame", {
		Name = "Mondes",
		Position = UDim2.new(1, 6, 0, 0),
		Size = UDim2.fromScale(0.8, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COULEURS.fond,
		BackgroundTransparency = 0.15,
		Visible = false,
	}, entree)
	Composants.arrondir(panneau, 10)
	creer("UIStroke", { Color = COULEURS.or_, Thickness = 1.5, Transparency = 0.5 }, panneau)
	creer("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
	}, panneau)
	creer("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, panneau)

	for rang, e in ListeTesteur.entrees(Mondes.liste()) do
		local b = Composants.bouton(panneau, e.nom, COULEURS.vinci, 8)
		b.Name = e.id
		b.LayoutOrder = rang
		b.Size = UDim2.new(1, 0, 0, HAUTEUR_BOUTON)
		b.SelectionOrder = 10 + rang
		b.Activated:Connect(function()
			panneau.Visible = false
			if remote then
				remote:FireServer(e.id)
			end
			apresClic()
		end)
	end

	entree.Activated:Connect(function()
		panneau.Visible = not panneau.Visible
	end)
	-- Le menu qui se referme emporte le panneau : à la réouverture, il repart replié.
	liste:GetPropertyChangedSignal("Visible"):Connect(function()
		if not liste.Visible then
			panneau.Visible = false
		end
	end)
	return entree
end

return Testeur
