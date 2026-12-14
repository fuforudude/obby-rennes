--!strict
-- La tour au-dessus de Sup de Vinci : le monde « tour » (src/partage/Mondes.luau). Depuis la vague 1 des mondes, sa
-- progression est celle de tous les mondes, tenue par src/serveur/Parcours.luau : checkpoints (0 = le pied, 1..5 = le
-- début des tranches 2 à 6, 6 = le sommet), chrono du monde, record et classement du temps (`TempsAscension_v<VERSION_TOUR>`),
-- FinMonde et transition vers le monde suivant, réapparition au dernier checkpoint atteint, « Recommencer » au pied.
-- Ce service garde ce qui est propre à la tour :
--   - la hauteur suivie et son record (classement de hauteur), mesurée depuis le dessus de `PiedAscension` ;
--   - les étages (`EtageAscension` + Numero) qui rapportent de l'aura, chacun une fois par tentative (même si le joueur
--     quitte le serveur et y revient pendant la montée : voir `tentativesQuittees`) ;
--   - la marque de la surveillance sur la course (`Parcours.courseMarquee` : alerte d'un déplacement impossible, posée
--     dès l'alerte par src/serveur/Capacites.luau, ou vol) : elle rend la tentative non classable
--     (`Parcours.conditionClassable`) et coupe l'aura des étages ;
--   - « tomber ramène au dernier checkpoint » : sous la hauteur de garde (juste sous le pied, où se termine une chute,
--     sur le toit de Sup de Vinci), le joueur est reposé à son dernier checkpoint de la tour (`Parcours.placerAuCheckpoint`) ;
--   - l'état envoyé à l'interface (`EtatAscension`) et l'attribut `EnAscension` (vrai tant que le joueur est placé dans
--     la tour ; l'écran de transition du client l'attend pour s'éclaircir).
-- Une tentative = un passage dans la tour : elle s'ouvre au premier placement dans la tour (transition, retour en jeu,
-- « Recommencer ») et dure jusqu'au sommet, à « Recommencer » ou à la sortie de la tour. Mourir ou tomber ne la remet
-- plus à zéro : le joueur reprend à son checkpoint, chrono, étages payés et alertes compris.
--
-- Cohabitation avec la surveillance : les placements passent tous par Parcours, qui appelle
-- `Capacites.autoriserTeleportation` dans la même image que le PivotTo. La marque d'une alerte vit sur la course de
-- Parcours, qui ne repart de zéro qu'avec une course neuve (« Recommencer », monde suivant, retour en jeu) : ni la mort
-- ni le renvoi au checkpoint ne l'effacent.
-- Le client ne demande rien pour la tour. Règles pures et testées : src/partage/Ascension.luau.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Classement = require(script.Parent.Classement)
local Donnees = require(script.Parent.Donnees)
local Parcours = require(script.Parent.Parcours)
local RegleAscension = require(ReplicatedStorage.Partage.Ascension)
local Reglages = require(ReplicatedStorage.Partage.Reglages)
local Regles = require(ReplicatedStorage.Partage.Regles)
local Remotes = require(ReplicatedStorage.Partage.Remotes)

-- `pcall` d'une fonction qui ne rend rien : Luau déduit alors `(boolean)` et refuse `local ok, erreur = pcall(...)`, alors
-- qu'à l'exécution le second résultat est bien le message d'erreur. Cast local, sans effet à l'exécution.
local pcallAvecErreur: (...any) -> (boolean, any) = pcall :: any

local etatAscension: RemoteEvent

local TOUR = "tour" -- identifiant du monde de la tour (partage/Mondes)
-- Attribut posé sur le Player : « ce joueur est placé dans la tour » (lu par l'interface).
local ATTRIBUT_EN_ASCENSION = Regles.ATTRIBUT_EN_ASCENSION
-- Hors tentative, l'état de l'ascension est renvoyé toutes ces secondes : un client qui pose sa connexion après le
-- chargement des données ne rate pas son record de hauteur (voir releverTous).
local PERIODE_ETAT_REPOS = 2

-- Une tentative en cours. Les deux premiers champs sont ceux de la règle pure (RegleAscension.Tentative).
type Tentative = {
	debut: number?, -- heure serveur de l'ouverture de la tentative (chrono affiché) ; nil après le sommet
	alertes: number,
	etages: { [number]: boolean }, -- étages déjà touchés pendant cette tentative (payés ou non)
	hauteur: number, -- dernière hauteur relevée, en studs au-dessus du pied
	hauteurEnvoyee: number, -- hauteur du dernier EtatAscension envoyé (pour ne pas parler à chaque relevé)
	recordSommet: boolean?, -- nil = sommet pas atteint ; sinon : le temps de tour est-il battu ? (son du client)
	duree: number?, -- temps de la montée en secondes, posé au sommet (bandeau du client) ; nil avant
}

local tentatives: { [Player]: Tentative } = {}
local pied: BasePart? = nil
local etagesHauteur: { [number]: number } = {} -- hauteur du dessus de l'étage n (au-dessus du pied)
-- Renvoi au checkpoint en cours (chute sous la hauteur de garde) : pas deux à la fois pour le même joueur.
local renvoiEnCours: { [Player]: boolean } = {}
-- os.clock() du dernier EtatAscension envoyé à un joueur hors tentative (voir releverTous).
local dernierEtatRepos: { [Player]: number } = {}
-- Tentative d'un joueur parti en pleine montée (pas au sommet), par UserId : s'il revient sur ce serveur, sa tentative
-- reprend ses étages déjà touchés et ses alertes (un étage ne se repaie pas en se reconnectant).
-- shortcut: mémoire de ce serveur seulement (un retour sur un autre serveur repaie les étages) et jamais vidée pour un
-- joueur qui ne revient pas (une petite table par joueur) ; à sauvegarder dans le profil si l'abus se voit.
local tentativesQuittees: { [number]: { etages: { [number]: boolean }, alertes: number } } = {}

local function maintenant(): number
	return workspace:GetServerTimeNow()
end

--- La tentative n'est-elle plus classable pour une raison de surveillance ? Soit la surveillance des déplacements a vu
--- quelque chose d'impossible pendant la course, soit le joueur a volé (mode testeur) depuis son dernier « Recommencer » :
--- même chemin, donc `tentative.alertes`.
local function surveillanceAlerte(joueur: Player): boolean
	return Parcours.courseMarquee(joueur)
end

--- Le joueur vivant derrière une pièce touchée, ou nil (même filtre que Parcours.luau).
local function joueurDepuis(touche: BasePart): Player?
	local modele = touche:FindFirstAncestorOfClass("Model")
	local joueur = modele and Players:GetPlayerFromCharacter(modele)
	if not joueur or not modele then
		return nil
	end
	local humanoide = modele:FindFirstChildOfClass("Humanoid")
	if not humanoide or humanoide.Health <= 0 then
		return nil
	end
	return joueur
end

--- Le dessus de la plateforme de départ : l'origine de toutes les hauteurs de l'ascension.
local function sommetDuPied(): number?
	local p = pied
	return if p then p.Position.Y + p.Size.Y / 2 else nil
end

--- Hauteur du joueur au-dessus du pied, ou nil s'il n'y a pas de pied, de personnage vivant, ou de racine.
local function hauteurDe(joueur: Player): number?
	local origine = sommetDuPied()
	local personnage = joueur.Character
	local humanoide = personnage and personnage:FindFirstChildOfClass("Humanoid")
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart")
	if origine == nil or not humanoide or humanoide.Health <= 0 or not racine or not racine:IsA("BasePart") then
		return nil
	end
	return racine.Position.Y - (origine :: number)
end

local function envoyerEtat(joueur: Player)
	local donnees = Donnees.obtenir(joueur)
	if not donnees then
		return
	end
	local tentative = tentatives[joueur]
	local classable = RegleAscension.classableAffiche(tentative)
	etatAscension:FireClient(joueur, Remotes.etatAscension(tentative, donnees.meilleureHauteur, classable))
	if tentative then
		tentative.hauteurEnvoyee = tentative.hauteur
	end
end

--- Nouvelle tentative : chrono affiché à zéro, étages à repayer (sauf ceux d'une tentative quittée sur ce serveur).
local function demarrerTentative(joueur: Player)
	local quittee = tentativesQuittees[joueur.UserId]
	tentativesQuittees[joueur.UserId] = nil
	tentatives[joueur] = {
		debut = maintenant(),
		alertes = if quittee then quittee.alertes else 0,
		etages = if quittee then quittee.etages else {},
		hauteur = 0,
		hauteurEnvoyee = 0,
		recordSommet = nil,
		duree = nil,
	}
end

--- Le joueur n'est plus dans la tour (sortie vers le monde suivant, « Recommencer ») : la tentative est fermée.
local function quitterAscension(joueur: Player)
	tentatives[joueur] = nil
	joueur:SetAttribute(ATTRIBUT_EN_ASCENSION, false)
	envoyerEtat(joueur)
end

--- Après chaque placement par Parcours : dans la tour, la tentative continue (ou s'ouvre si le joueur y entre) ;
--- ailleurs, il n'est plus dans l'ascension.
local function surPlacement(joueur: Player, donnees: Regles.Donnees)
	if donnees.monde ~= TOUR then
		if tentatives[joueur] or joueur:GetAttribute(ATTRIBUT_EN_ASCENSION) == true then
			quitterAscension(joueur)
		end
		return
	end
	if tentatives[joueur] == nil then
		demarrerTentative(joueur)
	end
	joueur:SetAttribute(ATTRIBUT_EN_ASCENSION, true)
	envoyerEtat(joueur)
end

--- Renvoi au dernier checkpoint de la tour après une chute, au plus un à la fois par joueur : le placement attend la
--- racine (jusqu'à 5 s), et le relevé suivant verrait le joueur encore en bas et le renverrait une seconde fois.
local function renvoyerAuCheckpoint(joueur: Player)
	if renvoiEnCours[joueur] then
		return
	end
	renvoiEnCours[joueur] = true
	task.spawn(function()
		local ok, erreur = pcallAvecErreur(Parcours.placerAuCheckpoint, joueur)
		renvoiEnCours[joueur] = nil
		if not ok then
			warn(`[Ascension] renvoi au checkpoint de {joueur.Name} en échec : {erreur}`)
		end
	end)
end

--- Un étage franchi pour la première fois de cette tentative rapporte son aura (croissante avec la hauteur).
--- Qui paie ou non est décidé par la règle pure `etagePaye` : une alerte de la surveillance coupe tout.
--- L'étage est marqué comme franchi dans tous les cas : il ne se repaie pas en retouchant la pièce, ni après une chute.
local function surEtage(numero: number, touche: BasePart)
	local joueur = joueurDepuis(touche)
	local tentative = joueur and tentatives[joueur]
	if not joueur or not tentative or tentative.etages[numero] then
		return
	end
	tentative.etages[numero] = true
	if surveillanceAlerte(joueur) then
		tentative.alertes += 1
	end
	local hauteur = etagesHauteur[numero]
	if hauteur == nil or not RegleAscension.etagePaye(tentative, hauteur) then
		return
	end
	Parcours.ajouterAura(joueur, RegleAscension.auraEtage(numero, Reglages))
end

--- L'arrivée de la tour est-elle classable de notre côté ? Seulement dans une tentative sans alerte de la surveillance
--- (ni vol). Le reste (du pied au sommet, sans « Passer l'étape », pas trop rapide) est jugé par Parcours.
local function classableCoteTour(joueur: Player, idMonde: string): boolean
	if idMonde ~= TOUR then
		return true
	end
	local tentative = tentatives[joueur]
	if tentative == nil then
		return false
	end
	if surveillanceAlerte(joueur) then
		tentative.alertes += 1 -- dernier mot de la surveillance avant de classer
	end
	return RegleAscension.estClassable(tentative)
end

--- Le sommet atteint (Parcours a envoyé FinMonde) : le chrono affiché s'arrête et l'état porte le temps et le record,
--- que l'interface du sommet et les sons lisent encore.
local function surFinMonde(joueur: Player, fin: Remotes.FinMonde)
	local tentative = tentatives[joueur]
	if fin.monde ~= TOUR or tentative == nil then
		return
	end
	tentative.debut = nil
	tentative.recordSommet = fin.record
	tentative.duree = fin.temps
	envoyerEtat(joueur)
end

--- Relevé d'un joueur : hauteur suivie, record sauvegardé, alertes de surveillance, état renvoyé si utile.
local function relever(joueur: Player, tentative: Tentative)
	local hauteur = hauteurDe(joueur)
	local donnees = Donnees.obtenir(joueur)
	if hauteur == nil or donnees == nil then
		return
	end
	-- « Tomber ramène au dernier checkpoint » : en dehors des lasers, rien n'est mortel dans la tour, et une chute se
	-- termine sur le toit de Sup de Vinci (10 studs sous le pied), où le joueur survivrait. Sous la hauteur de garde,
	-- on le repose à son dernier checkpoint de la tour ; la tentative continue.
	if hauteur < Reglages.ASCENSION_HAUTEUR_GARDE then
		renvoyerAuCheckpoint(joueur)
		return
	end
	tentative.hauteur = hauteur
	local etaitClassable = tentative.alertes == 0
	if surveillanceAlerte(joueur) then
		tentative.alertes += 1 -- la tentative n'est plus classable (anti-triche, serveur/Capacites, ou vol)
	end
	-- Une tentative surveillée comme impossible ne monte plus personne au classement de la hauteur.
	local studs = RegleAscension.versStudsEntiers(hauteur)
	if tentative.alertes == 0 and RegleAscension.estRecordHauteur(donnees.meilleureHauteur, studs) then
		donnees.meilleureHauteur = studs
		Classement.signalerHauteur(joueur, studs)
	end
	-- « Non classé » doit s'afficher tout de suite, pas au prochain mouvement de hauteur.
	if
		(etaitClassable and tentative.alertes > 0)
		or math.abs(hauteur - tentative.hauteurEnvoyee) >= Reglages.ASCENSION_PAS_ETAT
	then
		envoyerEtat(joueur)
	end
end

--- Le tour de tous les joueurs. Ceux qui sont dans la tour sont relevés à chaque tour ; les autres reçoivent l'état de
--- l'ascension toutes les PERIODE_ETAT_REPOS secondes, s'ils ont un record de hauteur à montrer (un message envoyé
--- avant que le client ait posé sa connexion serait sinon perdu, et le record n'apparaîtrait jamais).
--- Chacun dans son pcall : une erreur chez l'un n'éteint pas le suivi pour tout le serveur.
local function releverTous()
	for joueur, tentative in tentatives do
		local ok, erreur = pcallAvecErreur(relever, joueur, tentative)
		if not ok then
			warn(`[Ascension] relevé de {joueur.Name} en échec : {erreur}`)
		end
	end
	local instant = os.clock()
	for _, joueur in Players:GetPlayers() do
		if tentatives[joueur] == nil and instant - (dernierEtatRepos[joueur] or -math.huge) >= PERIODE_ETAT_REPOS then
			local donnees = Donnees.obtenir(joueur)
			if donnees and RegleAscension.aQuelqueChoseAMontrer(donnees.meilleureHauteur) then
				dernierEtatRepos[joueur] = instant
				local ok, erreur = pcallAvecErreur(envoyerEtat, joueur)
				if not ok then
					warn(`[Ascension] état hors tentative de {joueur.Name} en échec : {erreur}`)
				end
			end
		end
	end
end

local function lirePied()
	for _, part in CollectionService:GetTagged("PiedAscension") do
		if not part:IsA("BasePart") then
			continue
		end
		if pied then
			-- Une seule plateforme de départ : c'est l'origine des hauteurs, deux donneraient deux repères.
			warn(`[Ascension] plusieurs pièces PiedAscension : {part:GetFullName()} ignorée`)
			continue
		end
		pied = part
	end
	if not pied then
		warn("[Ascension] aucune pièce PiedAscension dans la carte : pas de hauteur suivie (monde/Ascension.rbxm)")
	end
end

local function lireEtages()
	for _, part in CollectionService:GetTagged("EtageAscension") do
		local numero = part:GetAttribute("Numero")
		if part:IsA("BasePart") and typeof(numero) == "number" then
			local n = numero :: number
			-- Dessus de l'étage au-dessus du pied : sert aux contrôles de la carte et au journal.
			etagesHauteur[n] = part.Position.Y + part.Size.Y / 2 - (sommetDuPied() or 0)
			part.Touched:Connect(function(touche)
				surEtage(n, touche)
			end)
		else
			warn(`[Ascension] étage ignoré : {part:GetFullName()} (attribut Numero attendu)`)
		end
	end
end

local Ascension = {}

function Ascension.demarrer()
	etatAscension = Remotes.obtenir("EtatAscension")
	lirePied()
	lireEtages()

	Donnees.surChargement(function(joueur: Player)
		dernierEtatRepos[joueur] = nil -- l'état repart au prochain tour, puis toutes les PERIODE_ETAT_REPOS secondes
		envoyerEtat(joueur)
	end)
	-- « Recommencer » : la tentative est abandonnée (jamais classée), le record de hauteur reste acquis ; si le joueur
	-- recommence la tour, son placement au pied en ouvre une neuve.
	Parcours.avantRecommencer(quitterAscension)
	Parcours.apresPlacement(surPlacement)
	Parcours.conditionClassable(classableCoteTour)
	Parcours.apresFinMonde(surFinMonde)

	local function suivre(joueur: Player)
		joueur.CharacterAdded:Connect(function()
			-- Nouveau personnage : l'interface se reconstruit, l'état doit repartir tout de suite.
			dernierEtatRepos[joueur] = nil
			envoyerEtat(joueur)
		end)
	end
	Players.PlayerAdded:Connect(suivre)
	for _, joueur in Players:GetPlayers() do
		suivre(joueur)
	end
	Players.PlayerRemoving:Connect(function(joueur)
		Classement.envoyerHauteur(joueur) -- dernière hauteur connue, sans attendre le prochain lot
		local tentative = tentatives[joueur]
		if tentative and tentative.debut ~= nil then -- partie en pleine montée : elle reprendra s'il revient
			tentativesQuittees[joueur.UserId] = { etages = tentative.etages, alertes = tentative.alertes }
		end
		tentatives[joueur] = nil
		renvoiEnCours[joueur] = nil
		dernierEtatRepos[joueur] = nil
	end)

	task.spawn(function()
		while true do
			releverTous()
			task.wait(Reglages.ASCENSION_PERIODE_SUIVI)
		end
	end)
end

return Ascension
