--!strict
-- L'interface du parcours, réduite à l'essentiel. En tuto, un seul petit groupe en haut au centre : l'étape (7/15) et le
-- chrono. Pendant l'ascension, « 7/15 » devient la hauteur (« 182 m ») et le chrono est celui de l'ascension. S'y
-- ajoutent, montés ici et dans le même écran : les capacités débloquées (IconesCapacites, en bas au centre), l'annonce
-- d'un déblocage (AnnonceCapacite) et l'affichage au sommet (Sommet).
-- Le petit menu en coin (icône à gauche, sous la barre de Roblox) contient « Recommencer » (avec sa confirmation),
-- « Passer l'étape » et, sur une ligne, les deux coupures du son « Musique » et « Effets » (BoutonsSons).
-- Plus d'aura, de nom de zone, de vanne de chute ni de ligne record à l'écran : l'aura reste comptée par le serveur
-- (liste des joueurs de Roblox). À la fin du tuto, l'écran de transition (Transition.luau) remplace l'ancien panneau
-- d'arrivée.
-- Tout ce qui s'affiche vient de l'état envoyé par le serveur ; le serveur seul décide (le bouton envoie une demande).
-- Tailles en proportions de l'écran, bornées par des contraintes ; boutons d'au moins 44 px ; animations < 0,3 s.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Affichage = require(ReplicatedStorage.Partage.Affichage)
local Reglages = require(ReplicatedStorage.Partage.Reglages)
local Remotes = require(ReplicatedStorage.Partage.Remotes)

local AnnonceCapacite = require(script.Parent.AnnonceCapacite)
local BoutonsSons = require(script.Parent.BoutonsSons)
local Composants = require(script.Parent.Composants)
local IconesCapacites = require(script.Parent.IconesCapacites)
local Panneaux = require(script.Parent.Panneaux)
local Sommet = require(script.Parent.Sommet)
local Textes = require(script.Parent.Textes)
local Transition = require(script.Parent.Transition)
local Vol = require(script.Parent.Vol)

local joueur = Players.LocalPlayer

local COULEURS = Composants.COULEURS
local creer = Composants.creer
local arrondir = Composants.arrondir
local libelle = Composants.libelle
local bouton = Composants.bouton
local DUREE_CONFIRMATION = 3

local Hud = {}

local ecran: ScreenGui? = nil

function Hud.monter()
	if ecran then
		return
	end
	local gui = creer("ScreenGui", {
		Name = "Hud",
		ResetOnSpawn = false,
		-- ScreenInsets reste à sa valeur par défaut (CoreUISafe) : rien du HUD ne passe sous la barre de Roblox
		-- (menu en haut à gauche) ni sous l'encoche des téléphones.
	}, nil)
	ecran = gui

	-- Le groupe de course, en haut au centre : 200 à 320 px de large, 44 à 56 px de haut. L'étape à gauche, le chrono
	-- à droite, rien d'autre.
	local groupe = creer("Frame", {
		Name = "Groupe",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromScale(0.3, 0.12),
		BackgroundColor3 = COULEURS.fond,
		BackgroundTransparency = 0.15,
	}, gui)
	arrondir(groupe)
	creer("UISizeConstraint", { MinSize = Vector2.new(200, 44), MaxSize = Vector2.new(320, 56) }, groupe)
	creer("UIStroke", { Color = COULEURS.or_, Thickness = 1.5, Transparency = 0.5 }, groupe)
	creer("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
	}, groupe)
	local texteEtape = libelle(groupe, {
		Name = "Etape",
		Size = UDim2.fromScale(0.4, 1), -- « 7/15 », ou la hauteur « 182 m » pendant l'ascension
		Text = Textes.chargement,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COULEURS.or_,
		TailleMax = 28,
	})
	local texteChrono = libelle(groupe, {
		Name = "Chrono",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.58, 1),
		Text = Affichage.chrono(nil, 0, nil),
		Font = Enum.Font.Code,
		TextXAlignment = Enum.TextXAlignment.Right,
		TailleMax = 28,
	})

	-- Le menu en coin : une icône (trois barres) au bord gauche, à 30 % de la hauteur, sous la barre de Roblox.
	-- Elle ouvre un petit panneau avec « Recommencer », s'il existe « Passer l'étape », et « Musique » / « Effets ». Cachée tant que le serveur
	-- n'a pas envoyé l'état de la course.
	local icone = creer("TextButton", {
		Name = "Menu",
		Position = UDim2.new(0, 8, 0.3, 0),
		Size = UDim2.fromScale(0.05, 0.09),
		BackgroundColor3 = COULEURS.fond,
		BackgroundTransparency = 0.15,
		Text = "",
		AutoButtonColor = true,
		Selectable = true,
		SelectionOrder = 2,
		Visible = false,
	}, gui)
	arrondir(icone, 10)
	creer("UIAspectRatioConstraint", { AspectRatio = 1 }, icone)
	creer("UISizeConstraint", { MinSize = Vector2.new(44, 44), MaxSize = Vector2.new(56, 56) }, icone)
	for i = 0, 2 do
		local barre = creer("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.32 + i * 0.18),
			Size = UDim2.fromScale(0.5, 0.08),
			BackgroundColor3 = COULEURS.texte,
			BorderSizePixel = 0,
		}, icone)
		arrondir(barre, 4)
	end
	-- La liste du menu, à droite de l'icône : 4,2 fois sa largeur (185 à 235 px), une entrée de la hauteur de l'icône
	-- (44 à 56 px), les entrées l'une sous l'autre : « Recommencer », puis « Passer l'étape » (s'il existe), puis la ligne
	-- « Musique » / « Effets » (3 entrées : 144 à 180 px de haut, qui tiennent sous l'icône à 568 x 320).
	local liste = creer("Frame", {
		Name = "Liste",
		Position = UDim2.new(1, 6, 0, 0),
		Size = UDim2.fromScale(4.2, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, icone)
	creer("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, liste)
	local boutonRecommencer = bouton(liste, Textes.recommencer, COULEURS.alerte, 8)
	boutonRecommencer.Name = "Recommencer"
	boutonRecommencer.LayoutOrder = 1
	boutonRecommencer.Size = UDim2.fromScale(1, 1)
	boutonRecommencer.SelectionOrder = 1
	local boutonPasser = bouton(liste, Textes.passerEtape, COULEURS.vinci, 8)
	boutonPasser.Name = "PasserEtape"
	boutonPasser.LayoutOrder = 2
	boutonPasser.Size = UDim2.fromScale(1, 1)
	boutonPasser.Visible = false
	boutonPasser.SelectionOrder = 3
	BoutonsSons.creer(liste, 3)

	-- Les composants de l'ascension, dans le même écran : capacités, annonce de déblocage.
	Transition.monter() -- son propre écran, au-dessus de celui-ci
	IconesCapacites.monter(gui)
	AnnonceCapacite.monter(gui)
	Sommet.monter(gui)
	Vol.monter(gui) -- n'écoute que EtatVol : rien n'est créé tant que le serveur n'envoie pas `true`

	gui.Parent = joueur:WaitForChild("PlayerGui")

	-- État reçu du serveur.
	local etat: Remotes.EtatCourse? = nil
	local ascension: Affichage.EtatAscension? = nil -- nil tant que le serveur n'a rien envoyé
	local dernierChronoAscension: number? = nil -- le chrono de l'ascension s'arrête au sommet
	local dernierTemps: number? = nil

	-- Le chrono : celui de la course, ou celui de l'ascension pendant une tentative (il garde sa dernière valeur
	-- quand le serveur arrête la tentative au sommet).
	local function afficherChrono()
		local maintenant = workspace:GetServerTimeNow()
		if ascension and ascension.enAscension then
			if ascension.debut then
				dernierChronoAscension = maintenant - ascension.debut
			end
			texteChrono.Text = Affichage.chrono(ascension.debut, maintenant, dernierChronoAscension)
			return
		end
		local debut = if etat then etat.debut else nil
		texteChrono.Text = Affichage.chrono(debut, maintenant, dernierTemps)
	end

	-- À gauche du groupe : l'étape « 7/15 » ; pendant l'ascension, la hauteur « 182 m ».
	local function afficherEtape()
		if ascension and ascension.enAscension then
			texteEtape.Text = Affichage.hauteur(ascension.hauteur, Composants.formaterHauteur)
		elseif etat then
			texteEtape.Text = Affichage.etape(etat.etape, Reglages.NB_ETAPES)
		end
	end

	-- Un premier clic sur « Recommencer » demande confirmation : on ne perd pas sa progression par erreur.
	local confirmation = 0
	local function reinitialiserConfirmation()
		confirmation = 0
		boutonRecommencer.Text = Textes.recommencer
	end

	-- Le menu en coin. « Passer l'étape » n'y figure que si le produit existe et qu'il reste une étape.
	local function fermerMenu()
		reinitialiserConfirmation()
		if liste.Visible then
			liste.Visible = false
			local selection = GuiService.SelectedObject
			if selection ~= nil and selection:IsDescendantOf(liste) then
				GuiService.SelectedObject = icone -- à la manette, on ne perd pas le curseur
			end
		end
	end
	--- Ouvre le menu. Rend `false` (sans rien faire) quand il n'existe pas : état de la course pas encore reçu,
	--- interface cachée ou écran de transition.
	local function ouvrirMenu(): boolean
		if not icone.Visible or not (ecran and ecran.Enabled) or Transition.enCours() then
			return false
		end
		if not liste.Visible then
			liste.Visible = true
			if GuiService.SelectedObject == icone then
				GuiService.SelectedObject = boutonRecommencer
			end
		end
		return true
	end
	local function basculerMenu(): boolean
		if liste.Visible then
			fermerMenu()
			return true
		end
		return ouvrirMenu()
	end
	icone.Activated:Connect(function()
		basculerMenu()
	end)

	Remotes.obtenir("EtatCourse").OnClientEvent:Connect(function(nouvel: Remotes.EtatCourse)
		etat = nouvel
		-- Les capacités débloquées : champ `capacites` d'EtatCourse.
		IconesCapacites.definir(nouvel.capacites)
		afficherEtape()
		if nouvel.debut then
			dernierTemps = nil
		end
		boutonPasser.Visible = Affichage.passerVisible(Reglages.PRODUIT_PASSER_ETAPE, nouvel.etape, Reglages.NB_ETAPES)
		icone.Visible = true
		afficherChrono()
	end)

	-- L'état de l'ascension : hauteur, début du chrono. Si le remote manquait quand même (`Composants.remote` renvoie
	-- nil), le HUD de la course reste tel quel.
	local remoteAscension = Composants.remote("EtatAscension")
	if remoteAscension then
		remoteAscension.OnClientEvent:Connect(function(recu: any)
			if type(recu) ~= "table" then
				return
			end
			local nouvel: Affichage.EtatAscension = {
				enAscension = recu.enAscension == true,
				hauteur = if type(recu.hauteur) == "number" then recu.hauteur else 0,
				debut = if type(recu.debut) == "number" then recu.debut else nil,
			}
			if not nouvel.enAscension or not (ascension and ascension.enAscension) then
				dernierChronoAscension = nil -- une nouvelle tentative repart de zéro
			end
			ascension = nouvel
			Sommet.recevoir(recu)
			afficherEtape()
			afficherChrono()
		end)
	end

	-- Fin du tuto : l'écran de transition (fondu, « L'Ascension », le temps du tuto), puis le serveur replace le joueur
	-- au pied de la tour.
	Remotes.obtenir("Arrivee").OnClientEvent:Connect(function(temps: number, _classable: boolean, record: boolean)
		dernierTemps = temps
		local resume = Affichage.arrivee(temps, record)
		fermerMenu()
		Transition.jouer(resume.temps, resume.nouveauRecord)
		afficherChrono()
	end)

	--- Rend `true` si la demande a été prise en compte ; `false` (sans rien faire) quand Recommencer n'a pas de sens :
	--- interface cachée, écran de transition ou état de la course pas encore reçu. Le raccourci laisse alors passer
	--- la touche.
	local function demanderRecommencer(): boolean
		if not (ecran and ecran.Enabled) or etat == nil or Transition.enCours() then
			return false
		end
		if etat.etape > 0 and confirmation == 0 then
			confirmation += 1
			local jeton = confirmation
			boutonRecommencer.Text = Textes.recommencerConfirmer
			task.delay(DUREE_CONFIRMATION, function()
				if confirmation == jeton then
					reinitialiserConfirmation()
				end
			end)
			return true
		end
		fermerMenu()
		Remotes.obtenir("DemanderRecommencer"):FireServer()
		return true
	end
	boutonRecommencer.Activated:Connect(function()
		demanderRecommencer()
	end)

	boutonPasser.Activated:Connect(function()
		if Reglages.PRODUIT_PASSER_ETAPE ~= 0 then
			MarketplaceService:PromptProductPurchase(joueur, Reglages.PRODUIT_PASSER_ETAPE)
		end
		fermerMenu()
	end)

	-- Raccourcis par ContextActionService (clavier et manette) ; pas de bouton tactile : l'écran a déjà les siens.
	-- R / Y : ouvre le menu et lance Recommencer (avec la même double confirmation : un second appui confirme).
	-- M / X : ouvre ou ferme le menu en coin.
	-- La fonction rend `true` quand elle a agi. Sinon (menu absent, Recommencer sans objet), la touche est laissée
	-- passer : elle ne doit pas être confisquée à un autre usage (X et Y de la manette, M).
	local function raccourciRecommencer(): boolean
		return etat ~= nil and ouvrirMenu() and demanderRecommencer()
	end
	local function action(
		fonction: () -> boolean
	): (string, Enum.UserInputState, InputObject) -> Enum.ContextActionResult
		return function(_nom, etatEntree, _entree)
			if etatEntree == Enum.UserInputState.Begin and fonction() then
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end
	end
	ContextActionService:BindAction(
		"HudRecommencer",
		action(raccourciRecommencer),
		false,
		Enum.KeyCode.R,
		Enum.KeyCode.ButtonY
	)
	ContextActionService:BindAction("HudMenu", action(basculerMenu), false, Enum.KeyCode.M, Enum.KeyCode.ButtonX)

	-- Le chrono s'affiche dix fois par seconde : assez fluide, sans travail à chaque image.
	local cumul = 0
	RunService.Heartbeat:Connect(function(dt)
		cumul += dt
		if cumul >= 0.1 then
			cumul = 0
			afficherChrono()
		end
	end)
end

function Hud.afficher()
	if ecran then
		ecran.Enabled = true
	end
end

function Hud.cacher()
	if ecran then
		ecran.Enabled = false
	end
end

--- Monte et affiche l'interface du parcours, et écrit le nom du lieu sur les panneaux du décor.
function Hud.demarrer()
	Hud.monter()
	Hud.afficher()
	Panneaux.monter()
end

return Hud
