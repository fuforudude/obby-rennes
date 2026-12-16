--!strict
-- L'interface du parcours, réduite à l'essentiel : un seul petit groupe en haut au centre. Dans un monde « parcours »
-- (tuto, Ciel, Usine…), le nom du monde et l'étape (« Ciel · 4/12 ») et le chrono du monde. Dans la tour (monde de type
-- « tour »), la hauteur (« 182 m ») et le chrono de l'ascension. Le monde, l'étape et le début du chrono viennent des
-- attributs du joueur `Monde`, `EtapeMonde` et `DebutMonde` (partage/Mondes) ; tant que le serveur ne les pose pas
-- (pas de `Monde`), le HUD reste celui d'avant : « 7/15 » et le chrono de EtatCourse, ou la hauteur pendant
-- l'ascension. S'y ajoutent, montés ici et dans le même écran : les capacités débloquées (IconesCapacites, en bas au
-- centre), l'annonce d'un déblocage (AnnonceCapacite), l'affichage au sommet (Sommet) et la fin d'un monde (FinMonde).
-- Le petit menu en coin (icône à gauche, sous la barre de Roblox) contient « Recommencer » (avec sa confirmation),
-- « Passer l'étape » et, sur une ligne, les deux coupures du son « Musique » et « Effets » (BoutonsSons).
-- Pour un testeur (Reglages.TESTEURS) s'y ajoute « Testeur », qui déplie un bouton par monde (Testeur.luau).
-- Plus d'aura, de nom de zone, de vanne de chute ni de ligne record à l'écran : l'aura reste comptée par le serveur
-- (liste des joueurs de Roblox). À la fin d'un monde (remote FinMonde), un bandeau puis l'écran de transition
-- (Transition.luau) vers le monde suivant.
-- Tout ce qui s'affiche vient de l'état envoyé par le serveur ; le serveur seul décide (le bouton envoie une demande).
-- Tailles en proportions de l'écran, bornées par des contraintes ; boutons d'au moins 44 px ; animations < 0,3 s.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Affichage = require(ReplicatedStorage.Partage.Affichage)
local Mondes = require(ReplicatedStorage.Partage.Mondes)
local Reglages = require(ReplicatedStorage.Partage.Reglages)
local Remotes = require(ReplicatedStorage.Partage.Remotes)

local AnnonceCapacite = require(script.Parent.AnnonceCapacite)
local BoutonsSons = require(script.Parent.BoutonsSons)
local Composants = require(script.Parent.Composants)
local FinMonde = require(script.Parent.FinMonde)
local IconesCapacites = require(script.Parent.IconesCapacites)
local Panneaux = require(script.Parent.Panneaux)
local Sommet = require(script.Parent.Sommet)
local Testeur = require(script.Parent.Testeur)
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

	-- Le groupe de course, en haut au centre : 240 à 340 px de large, 44 à 56 px de haut. L'étape à gauche (« Usine ·
	-- 12/12 » y tient d'un trait, même à 568 x 320), le chrono à droite, rien d'autre.
	local groupe = creer("Frame", {
		Name = "Groupe",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromScale(0.3, 0.12),
		BackgroundColor3 = COULEURS.fond,
		BackgroundTransparency = 0.15,
	}, gui)
	arrondir(groupe)
	creer("UISizeConstraint", { MinSize = Vector2.new(240, 44), MaxSize = Vector2.new(340, 56) }, groupe)
	creer("UIStroke", { Color = COULEURS.or_, Thickness = 1.5, Transparency = 0.5 }, groupe)
	creer("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
	}, groupe)
	local texteEtape = libelle(groupe, {
		Name = "Etape",
		Size = UDim2.fromScale(0.54, 1), -- « Ciel · 4/12 », « 7/15 », ou la hauteur « 182 m » dans la tour
		Text = Textes.chargement,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COULEURS.or_,
		TailleMax = 28,
	})
	local texteChrono = libelle(groupe, {
		Name = "Chrono",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.44, 1),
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
	FinMonde.monter(gui)
	Vol.monter(gui) -- n'écoute que EtatVol : rien n'est créé tant que le serveur n'envoie pas `true`

	gui.Parent = joueur:WaitForChild("PlayerGui")

	-- État reçu du serveur.
	local etat: Remotes.EtatCourse? = nil
	local ascension: Affichage.EtatAscension? = nil -- nil tant que le serveur n'a rien envoyé
	local dernierChronoAscension: number? = nil -- le chrono de l'ascension s'arrête au sommet
	local dernierTemps: number? = nil

	-- Le monde en cours d'après l'attribut du joueur ; nil tant que le serveur ne le pose pas (repli sur l'ancien HUD).
	local function mondeCourant(): Mondes.Monde?
		return Mondes.obtenir(joueur:GetAttribute(Mondes.ATTRIBUT_MONDE))
	end
	-- Dans la tour : hauteur et chrono de l'ascension. Sans attribut `Monde`, c'est la tentative d'ascension qui le dit.
	local function dansLaTour(): boolean
		local monde = mondeCourant()
		if monde then
			return monde.type == "tour"
		end
		return ascension ~= nil and ascension.enAscension
	end
	-- Le dernier checkpoint atteint dans le monde en cours (0 si le serveur ne le dit pas).
	local function etapeActuelle(): number
		local attribut = joueur:GetAttribute(Mondes.ATTRIBUT_ETAPE)
		if type(attribut) == "number" then
			return attribut
		end
		local monde = mondeCourant()
		return if etat and (monde == nil or monde == Mondes.premier()) then etat.etape else 0
	end

	-- Le chrono : celui du monde (`DebutMonde`, ou à défaut celui de EtatCourse), ou celui de l'ascension dans la tour
	-- (il garde sa dernière valeur quand le serveur arrête la tentative au sommet). Arrêté, il garde le dernier temps.
	local function afficherChrono()
		local maintenant = workspace:GetServerTimeNow()
		if ascension and ascension.enAscension and dansLaTour() then
			if ascension.debut then
				dernierChronoAscension = maintenant - ascension.debut
			end
			texteChrono.Text = Affichage.chrono(ascension.debut, maintenant, dernierChronoAscension)
			return
		end
		local debut: number?
		if dernierTemps then
			debut = nil -- un monde fini : son temps reste affiché, même si le serveur n'a pas encore retiré `DebutMonde`
		elseif mondeCourant() then
			debut = Affichage.debutMonde(joueur:GetAttribute(Mondes.ATTRIBUT_DEBUT))
		else
			debut = if etat then etat.debut else nil
		end
		texteChrono.Text = Affichage.chrono(debut, maintenant, dernierTemps)
	end

	-- « Passer l'étape » : visible si le produit existe et que le serveur l'accepterait (Regles.peutPasserEtape : monde
	-- parcours, arrivée pas atteinte). Sans attribut `Monde`, c'est le tuto.
	local function majBoutonPasser()
		boutonPasser.Visible = Affichage.passerVisible(
			Reglages.PRODUIT_PASSER_ETAPE,
			joueur:GetAttribute(Mondes.ATTRIBUT_MONDE),
			etapeActuelle()
		)
	end

	-- À gauche du groupe : « Ciel · 4/12 » dans un monde « parcours » ; dans la tour, la hauteur « 182 m » ; sans
	-- attribut `Monde`, « 7/15 » comme avant.
	local function afficherEtape()
		majBoutonPasser() -- appelée à chaque changement de monde, d'étape ou d'état de la course
		if dansLaTour() then
			texteEtape.Text = Affichage.hauteur(if ascension then ascension.hauteur else 0, Composants.formaterHauteur)
			return
		end
		local monde = Affichage.etapeMonde(joueur:GetAttribute(Mondes.ATTRIBUT_MONDE), etapeActuelle())
		if monde then
			texteEtape.Text = Textes.etapeMonde(monde.nom, monde.etape)
		elseif etat then
			texteEtape.Text = Affichage.etape(etat.etape, Reglages.NB_ETAPES)
		end
	end

	-- Un premier clic sur « Recommencer ce monde » demande confirmation : on ne perd pas sa progression par erreur.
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
	-- Testeurs seulement : une 4e entrée « Testeur » qui déplie un bouton par monde (rien n'est créé pour les autres).
	Testeur.creer(liste, 4, fermerMenu)

	Remotes.obtenir("EtatCourse").OnClientEvent:Connect(function(nouvel: Remotes.EtatCourse)
		etat = nouvel
		-- Les capacités débloquées : champ `capacites` d'EtatCourse.
		IconesCapacites.definir(nouvel.capacites)
		afficherEtape()
		if nouvel.debut then
			dernierTemps = nil
		end
		icone.Visible = true
		afficherChrono()
	end)

	-- Le serveur change de monde ou d'étape, ou relance le chrono : le HUD suit (aucun travail à chaque image). Un
	-- nouveau monde repart d'un chrono à zéro ; le temps gardé d'un monde fini ne reste pas affiché dans le suivant.
	joueur:GetAttributeChangedSignal(Mondes.ATTRIBUT_MONDE):Connect(function()
		dernierTemps = nil
		dernierChronoAscension = nil
		afficherEtape()
		afficherChrono()
	end)
	joueur:GetAttributeChangedSignal(Mondes.ATTRIBUT_ETAPE):Connect(afficherEtape)
	joueur:GetAttributeChangedSignal(Mondes.ATTRIBUT_DEBUT):Connect(function()
		if Affichage.debutMonde(joueur:GetAttribute(Mondes.ATTRIBUT_DEBUT)) then
			dernierTemps = nil -- une nouvelle course repart de zéro
		end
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

	-- Fin d'un monde (tous, tuto et tour compris) : le bandeau, puis l'écran de transition (fondu, nom du monde suivant,
	-- temps du monde fini) pendant que le serveur replace le joueur au départ du monde suivant. Le chrono garde le temps
	-- du monde fini. Si le remote manquait quand même, le HUD reste muet à la fin d'un monde.
	local remoteFin = Composants.remote("FinMonde")
	if remoteFin then
		remoteFin.OnClientEvent:Connect(function(recu: any)
			local resume = Affichage.finMonde(recu)
			if not resume then
				return -- une charge abîmée du réseau n'affiche rien
			end
			dernierTemps = resume.secondes
			fermerMenu()
			FinMonde.recevoir(resume)
			afficherChrono()
		end)
	end

	--- Rend `true` si la demande a été prise en compte ; `false` (sans rien faire) quand Recommencer n'a pas de sens :
	--- interface cachée, écran de transition ou état de la course pas encore reçu. Le raccourci laisse alors passer
	--- la touche.
	local function demanderRecommencer(): boolean
		if not (ecran and ecran.Enabled) or etat == nil or Transition.enCours() then
			return false
		end
		local debut = if mondeCourant() then joueur:GetAttribute(Mondes.ATTRIBUT_DEBUT) else etat.debut
		if Affichage.recommencerDemandeConfirmation(debut, etapeActuelle()) and confirmation == 0 then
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
