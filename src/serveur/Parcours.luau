--!strict
-- Le parcours de tous les mondes (src/partage/Mondes.luau : tuto, tour, Ciel, Usine...) : checkpoints, réapparition au
-- dernier checkpoint du monde en cours, chrono du monde, aura (série sans chute), arrivée d'un monde (record, classement,
-- FinMonde), transition vers le monde suivant, « Recommencer » (checkpoint 0 du monde en cours), « Passer l'étape ».
-- Le serveur décide de tout : le client n'envoie que « je veux recommencer ».
--
-- Checkpoints de la carte : tag `Checkpoint` + `Numero` + `Monde` (absent = tuto, docs/contrats-mondes.md). Seul le
-- suivant du monde du joueur compte. La tour a les siens (0 = le pied, 6 = le sommet) ; ce qui lui est propre (hauteur,
-- étages, surveillance, renvoi après une chute sous le pied, EtatAscension) reste dans src/serveur/Ascension.luau, qui
-- s'abonne ici : `apresPlacement`, `conditionClassable`, `apresFinMonde`, `avantRecommencer` (Ascension requiert déjà
-- Parcours : des abonnements plutôt qu'un require).
--
-- Arrivée d'un monde : `FinMonde` (et `Arrivee` pour le tuto, que l'interface lit encore), puis le joueur est placé au
-- checkpoint 0 du monde suivant `Reglages.TRANSITION_MONDE` s plus tard. Pendant l'attente, la sauvegarde reste à
-- l'arrivée : le passage se fait par `Regles.avancerSiArrivee` au placement, à la réapparition (mort pendant le fondu),
-- à « Recommencer » ou au chargement suivant (`Regles.migrer`). Un monde franchi n'est jamais perdu. Dernier monde : pas
-- de suivant, le joueur reste à l'arrivée.
--
-- Anti-triche des classements : une alerte de la surveillance (`Capacites.surAlerte`) marque la course en cours
-- (`Course.suspect`), dans tous les mondes : elle n'est plus classable jusqu'à la course suivante (« Recommencer », monde
-- suivant, retour en jeu). Mourir ne l'efface pas : la course survit à la réapparition. Le temps doit aussi dépasser le
-- plancher du monde (`Regles.tempsMinClassable`).
--
-- Attributs du joueur tenus à jour à chaque envoi d'état : `Monde`, `EtapeMonde`, `DebutMonde` (partage/Mondes).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Capacites = require(script.Parent.Capacites)
local Classement = require(script.Parent.Classement)
local Donnees = require(script.Parent.Donnees)
local Mesures = require(script.Parent.Mesures)
local Mondes = require(ReplicatedStorage.Partage.Mondes)
local Reglages = require(ReplicatedStorage.Partage.Reglages)
local Regles = require(ReplicatedStorage.Partage.Regles)
local Remotes = require(ReplicatedStorage.Partage.Remotes)

-- `pcall` d'une fonction qui ne rend rien : Luau déduit alors `(boolean)` et refuse `local ok, erreur = pcall(...)`, alors
-- qu'à l'exécution le second résultat est bien le message d'erreur. Cast local, sans effet à l'exécution.
local pcallAvecErreur: (...any) -> (boolean, any) = pcall :: any

local TUTO = "tuto"
-- Placement loin du joueur (transition entre mondes, retour en jeu) : on attend au plus ce délai (s) que le client ait
-- chargé les environs de la destination (streaming), pour qu'il n'arrive pas au-dessus du vide.
local DELAI_STREAMING = 3

local etatCourse: RemoteEvent
local arrivee: RemoteEvent
local finMonde: RemoteEvent
local demanderRecommencer: RemoteEvent

local checkpoints: { [string]: { [number]: BasePart } } = {} -- par identifiant de monde, puis par numéro
local absentsSignales: { [string]: boolean } = {} -- checkpoint introuvable au placement : un avertissement chacun
local courses: { [Player]: Regles.Course } = {}
local derniereDemande: { [Player]: number } = {}
local teleportations: { [Player]: boolean } = {} -- téléportation de testeur en cours (le placement attend le streaming)
-- Transition en attente (arrivée d'un monde -> départ du suivant) : le jeton de l'attente, rendu nil quand elle est
-- annulée ou terminée. Un par joueur : une deuxième arrivée pendant l'attente ne programme pas un deuxième placement.
local transitions: { [Player]: {} } = {}
-- Services abonnés (src/serveur/Ascension.luau). Une erreur d'un abonné est journalisée, jamais propagée.
local avantRecommencer: { (Player) -> () } = {}
local apresPlacement: { (Player, Regles.Donnees) -> () } = {}
local apresFinMonde: { (Player, Remotes.FinMonde) -> () } = {}
local conditionsClassable: { (Player, string) -> boolean } = {}

local function maintenant(): number
	return workspace:GetServerTimeNow()
end

local function prevenir(abonnes: { any }, quoi: string, ...: any)
	for _, fonction in abonnes do
		local ok, erreur = pcallAvecErreur(fonction, ...)
		if not ok then
			warn(`[Parcours] {quoi} en échec : {erreur}`)
		end
	end
end

local function envoyerEtat(joueur: Player)
	local donnees = Donnees.obtenir(joueur)
	local course = courses[joueur]
	if not donnees or not course then
		return
	end
	joueur:SetAttribute(Mondes.ATTRIBUT_MONDE, donnees.monde)
	joueur:SetAttribute(Mondes.ATTRIBUT_ETAPE, donnees.etape)
	joueur:SetAttribute(Mondes.ATTRIBUT_DEBUT, course.debut) -- nil retire l'attribut : chrono arrêté
	-- La forme de la charge est tenue par la fonction pure et testée `Remotes.etatCourse`. Les capacités débloquées
	-- en font partie : c'est la seule source du client quand il arrive sur le serveur (le remote CapaciteDebloquee
	-- ne part qu'à l'instant d'un déblocage, un joueur qui revient le lendemain ne le reçoit jamais).
	etatCourse:FireClient(joueur, Remotes.etatCourse(donnees, course, Capacites.debloquees(joueur)))
end

--- Aura du joueur changée : liste des joueurs (leaderstats) et classement mondial (envoyé par lots).
local function majAura(joueur: Player, donnees: Regles.Donnees)
	local stats = joueur:FindFirstChild("leaderstats")
	local valeur = stats and stats:FindFirstChild("Aura")
	if valeur and valeur:IsA("IntValue") then
		valeur.Value = donnees.aura
	end
	Classement.signalerAura(joueur, donnees.aura)
end

local function creerLeaderstats(joueur: Player, donnees: Regles.Donnees)
	if joueur:FindFirstChild("leaderstats") then
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- nom imposé par Roblox : affiché dans la liste des joueurs
	local aura = Instance.new("IntValue")
	aura.Name = "Aura"
	aura.Value = donnees.aura
	aura.Parent = stats
	stats.Parent = joueur
end

--- Le joueur à l'arrivée de son monde passe au départ du suivant (s'il y en a un) : course neuve (un vol le suit
--- jusqu'à « Recommencer »), étape « départ du monde » des mesures.
local function avancer(joueur: Player, donnees: Regles.Donnees)
	local entre = Regles.avancerSiArrivee(donnees)
	if entre then
		local course = Regles.courseSuivante(courses[joueur], maintenant())
		courses[joueur] = course
		Mesures.checkpoint(joueur, entre.id, 0, course.vol)
	end
end

--- Pose le personnage sur son dernier checkpoint du monde en cours, tourné vers +X. `passer` : un joueur à l'arrivée
--- de son monde passe d'abord au départ du suivant (fin de la transition, réapparition) ; pas pour un placement qui
--- l'amène justement à l'arrivée (« Passer l'étape ») ou le reprend où il en est (chute dans la tour).
local function placer(joueur: Player, passer: boolean)
	local donnees = Donnees.obtenir(joueur)
	local personnage = joueur.Character
	if not donnees or not personnage then
		return
	end
	if passer then
		avancer(joueur, donnees)
	end
	local cp = (checkpoints[donnees.monde] or {})[donnees.etape]
	if not cp then
		local cle = `{donnees.monde} {donnees.etape}`
		if not absentsSignales[cle] then
			absentsSignales[cle] = true
			warn(
				`[Parcours] checkpoint {donnees.etape} du monde {donnees.monde} absent de la carte : joueur non placé`
			)
		end
		envoyerEtat(joueur)
		return
	end
	local racine = personnage:WaitForChild("HumanoidRootPart", 5)
	if not racine then
		return
	end
	local position = cp.Position + Vector3.new(0, cp.Size.Y / 2 + 3, 0)
	-- Le client charge les environs de la destination avant d'y être posé (le monde suivant est loin, hors de son
	-- streaming). Un échec ou le délai dépassé n'empêchent pas le placement.
	pcall(joueur.RequestStreamAroundAsync, joueur, position, DELAI_STREAMING)
	if joueur.Character ~= personnage or racine.Parent ~= personnage then
		return -- mort ou parti pendant l'attente : sa réapparition le placera
	end
	-- Monde et EtapeMonde posés dans la même image que la téléportation (l'interface change de monde avec elle).
	envoyerEtat(joueur)
	personnage:PivotTo(CFrame.lookAt(position, position + Vector3.xAxis))
	-- Sans ça, un joueur replacé en pleine chute (renvoi au checkpoint dans la tour) arrive avec sa vitesse de chute.
	if racine:IsA("BasePart") then
		racine.AssemblyLinearVelocity = Vector3.zero
	end
	-- Ce déplacement vient du serveur : la surveillance ne doit pas le prendre pour de la triche. L'appel est ici,
	-- dans la même image que le PivotTo, et pas chez les appelants : plusieurs arrivent après la fenêtre d'apparition
	-- de 3 s (`surChargement` quand le chargement des données a traîné, la transition, le renvoi après une chute), et le
	-- joueur serait alors ramené en arrière et marqué suspect.
	Capacites.autoriserTeleportation(joueur)
	prevenir(apresPlacement, "suite du placement", joueur, donnees)
end

--- Arrivée d'un monde : `TRANSITION_MONDE` s plus tard, le joueur est placé au départ du suivant si la règle pure
--- `Regles.transitionDoitPlacer` le confirme encore. Mort ou réapparu pendant l'attente : sa réapparition l'y a mis (ou
--- l'y mettra), `placer(joueur, true)`. « Recommencer » ou le départ du joueur annulent l'attente.
local function programmerTransition(joueur: Player)
	if transitions[joueur] then
		return -- déjà programmée : pas deux placements
	end
	local jeton = {}
	local personnage = joueur.Character
	transitions[joueur] = jeton
	task.delay(Reglages.TRANSITION_MONDE, function()
		if transitions[joueur] ~= jeton then
			return
		end
		transitions[joueur] = nil
		local humanoide = personnage and personnage:FindFirstChildOfClass("Humanoid")
		local etat: Regles.EtatTransition = {
			enLigne = joueur.Parent == Players,
			personnageIdentique = personnage ~= nil and joueur.Character == personnage,
			vivant = humanoide ~= nil and humanoide.Health > 0,
			racinePresente = personnage ~= nil and personnage:FindFirstChild("HumanoidRootPart") ~= nil,
		}
		if Regles.transitionDoitPlacer(etat) then
			placer(joueur, true)
		end
	end)
end

--- Le joueur atteint l'arrivée de son monde : chrono arrêté, record et classement si la course est classable (du
--- checkpoint 0 au dernier, sans « Passer l'étape », sans vol, sans reprise, pas trop rapide, et ce que disent les
--- services abonnés : la surveillance pour la tour), aura d'arrivée (mondes de type parcours), FinMonde, transition.
local function terminer(joueur: Player)
	local donnees = Donnees.obtenir(joueur)
	local course = courses[joueur]
	if not donnees or not course or course.debut == nil then
		return
	end
	local monde = Regles.monde(donnees)
	local duree = maintenant() - (course.debut :: number)
	course.debut = nil -- le chrono s'arrête
	if monde.id == TUTO then
		donnees.tutoFini = true -- arrivée du tuto atteinte : définitif (« Recommencer » n'y change rien)
	end
	local classable = Regles.estClassable(course, duree, Regles.tempsMinClassable(monde.id, Reglages))
	for _, condition in conditionsClassable do
		local ok, verdict = pcall(condition, joueur, monde.id)
		classable = classable and ok and verdict == true
	end
	local record = classable and Regles.estRecord(Regles.recordMonde(donnees, monde.id), duree)
	if record then
		Regles.noterRecord(donnees, monde.id, duree)
		Classement.soumettreMonde(joueur, monde.id, duree)
	end
	-- Une course où l'on a volé ne rapporte pas d'aura (Regles.auraCompte) : sinon elle partirait au classement. La
	-- tour paie ses étages (serveur/Ascension), pas son arrivée.
	local gain = if monde.type == "parcours" and Regles.auraCompte(course)
		then Regles.gainArrivee(course, Reglages)
		else 0
	if gain > 0 then
		donnees.aura += gain
		majAura(joueur, donnees)
	end
	if monde.id == TUTO then
		arrivee:FireClient(joueur, duree, classable, record, gain) -- l'interface du tuto le lit encore
	end
	local suivant = Mondes.suivant(monde.id)
	local fin = Remotes.finMonde(monde.id, duree, classable, record, if suivant then suivant.id else nil)
	finMonde:FireClient(joueur, fin)
	prevenir(apresFinMonde, "suite de la fin du monde", joueur, fin)
	if suivant then
		programmerTransition(joueur)
	end
end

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

local function surCheckpoint(idMonde: string, numero: number, touche: BasePart)
	local joueur = joueurDepuis(touche)
	local donnees = joueur and Donnees.obtenir(joueur)
	-- Un checkpoint d'un autre monde que celui du joueur ne compte pas, même s'il porte le bon numéro.
	if not joueur or not donnees or donnees.monde ~= idMonde then
		return
	end
	local monde = Regles.monde(donnees)
	if not Regles.peutValider(donnees.etape, numero, monde.nbEtapes) then
		return
	end
	donnees.etape = numero
	local course = courses[joueur]
	if course then
		course.serie += 1
		Mesures.checkpoint(joueur, idMonde, numero, course.vol)
		-- Les checkpoints des mondes de type parcours rapportent de l'aura ; la tour paie ses étages.
		if monde.type == "parcours" and Regles.auraCompte(course) then
			donnees.aura += Regles.gainCheckpoint(course.serie, Reglages)
			majAura(joueur, donnees)
		end
	end
	if numero == monde.nbEtapes then
		terminer(joueur)
	end
	envoyerEtat(joueur)
end

--- Le personnage est mort (vide, jus de poubelle, Vilaine, pelouse…) : la série repart de zéro et l'aura baisse.
local function surChute(joueur: Player)
	local donnees = Donnees.obtenir(joueur)
	local course = courses[joueur]
	if not donnees or not course then
		return
	end
	local monde = Regles.monde(donnees)
	-- Pas de perte d'aura à l'arrivée d'un monde, ni dans la tour (elle paie ses étages et ne reprend rien).
	if monde.type ~= "parcours" or Mondes.estArrivee(monde.id, donnees.etape) then
		return
	end
	course.serie = 0
	course.chutes += 1
	Mesures.mort(joueur, monde.id, donnees.etape, course.vol)
	if Regles.auraCompte(course) then
		donnees.aura = Regles.auraApresChute(donnees.aura, Reglages)
		majAura(joueur, donnees)
	end
	envoyerEtat(joueur)
end

local function surChargement(joueur: Player, donnees: Regles.Donnees)
	local course
	if donnees.etape == 0 then
		course = Regles.nouvelleCourse(maintenant())
	else
		course = Regles.courseReprise(maintenant())
		if Mondes.estArrivee(donnees.monde, donnees.etape) then
			course.debut = nil -- arrivé au bout du dernier monde : pas de chrono tant qu'il ne recommence pas
		end
	end
	courses[joueur] = course
	creerLeaderstats(joueur, donnees)
	Classement.signalerAura(joueur, donnees.aura)
	placer(joueur, true)
	envoyerEtat(joueur)
end

local function recommencer(joueur: Player)
	local donnees = Donnees.obtenir(joueur)
	local instant = os.clock()
	if not donnees or instant - (derniereDemande[joueur] or 0) < Reglages.DELAI_MIN_ENTRE_DEMANDES then
		return
	end
	derniereDemande[joueur] = instant
	-- D'abord les services lâchent le joueur (Ascension ferme la tentative en cours : jamais classée, records acquis).
	prevenir(avantRecommencer, "abandon avant « Recommencer »", joueur)
	transitions[joueur] = nil -- une transition en attente n'a plus lieu : le passage se fait ici
	avancer(joueur, donnees) -- à l'arrivée d'un monde, il est franchi : c'est le suivant qui recommence
	Regles.recommencer(donnees)
	courses[joueur] = Regles.nouvelleCourse(maintenant())
	joueur:LoadCharacter() -- le nouveau personnage est posé au checkpoint 0 du monde par CharacterAdded
	envoyerEtat(joueur)
end

local Parcours = {}

--- Abonne un service à « Recommencer » : `fonction(joueur)` est appelée avant que le joueur soit renvoyé au départ.
function Parcours.avantRecommencer(fonction: (Player) -> ())
	table.insert(avantRecommencer, fonction)
end

--- Abonne un service à chaque placement du joueur sur un checkpoint (apparition, réapparition, transition, renvoi) :
--- `fonction(joueur, donnees)` est appelée juste après le placement, `donnees.monde` étant le monde où il est.
function Parcours.apresPlacement(fonction: (Player, Regles.Donnees) -> ())
	table.insert(apresPlacement, fonction)
end

--- Abonne un service à l'arrivée d'un monde : `fonction(joueur, fin)` est appelée juste après l'envoi de `FinMonde`.
function Parcours.apresFinMonde(fonction: (Player, Remotes.FinMonde) -> ())
	table.insert(apresFinMonde, fonction)
end

--- Ajoute une condition pour qu'une arrivée soit classable : `fonction(joueur, idMonde)` rend false pour la refuser
--- (Ascension : sa tentative). Une erreur vaut un refus.
function Parcours.conditionClassable(fonction: (Player, string) -> boolean)
	table.insert(conditionsClassable, fonction)
end

--- Le joueur va voler (serveur/Vol) : sa course n'est plus classable et son aura est figée, jusqu'à « Recommencer » (qui
--- remplace la course par une neuve). Rend false quand il n'y a pas de course à marquer (données pas chargées, ou course pas
--- encore posée) : l'appelant doit alors REFUSER le vol, on n'accorde pas un vol qu'on ne sait pas marquer.
function Parcours.marquerVol(joueur: Player): boolean
	local course = courses[joueur]
	if course == nil then
		return false
	end
	course.vol = true
	return true
end

--- La course en cours est-elle marquée par la surveillance : vol (depuis le dernier « Recommencer ») ou alerte d'un
--- déplacement impossible (depuis le début de la course) ? Lu par serveur/Ascension (aura des étages, état affiché).
function Parcours.courseMarquee(joueur: Player): boolean
	local course = courses[joueur]
	return course ~= nil and (course.vol or course.suspect)
end

--- Téléporte un testeur au checkpoint 0 du monde `idMonde` (serveur/Vol l'a jugé testeur, vivant, dans la cadence : ici
--- on ne revérifie que le monde et l'état du serveur). Le monde devient le monde en cours, étape 0, sauvegardé avec les
--- autres données ; la course est neuve et marquée comme un vol (non classable jusqu'à « Recommencer »). Une transition
--- d'arrivée en attente est annulée : la téléportation l'emporte, un seul placement. Pas de FinMonde. Rend false, sans
--- rien changer, si le monde est inconnu, les données ou le personnage manquent, ou qu'une téléportation est déjà en cours.
function Parcours.teleporterTesteur(joueur: Player, idMonde: string): boolean
	local donnees = Donnees.obtenir(joueur)
	if not donnees or not courses[joueur] or not joueur.Character or teleportations[joueur] then
		return false
	end
	if not Regles.teleportTesteur(donnees, idMonde) then
		return false
	end
	teleportations[joueur] = true
	-- D'abord les services lâchent le joueur (Ascension ferme sa tentative : jamais classée, une neuve s'ouvre au
	-- placement si le monde est la tour), comme pour « Recommencer ».
	prevenir(avantRecommencer, "abandon avant la téléportation d'un testeur", joueur)
	transitions[joueur] = nil
	local course = Regles.courseTeleportTesteur(maintenant())
	courses[joueur] = course
	Mesures.checkpoint(joueur, donnees.monde, 0, course.vol)
	local ok, erreur = pcallAvecErreur(placer, joueur, false)
	teleportations[joueur] = nil -- jamais bloqué par une erreur du placement
	if not ok then
		warn(`[Parcours] placement de la téléportation de {joueur.Name} en échec : {erreur}`)
	end
	envoyerEtat(joueur) -- aussi quand le placement n'a pas eu lieu (mort pendant l'attente) : sa réapparition le placera
	return true
end

--- Replace le joueur sur son dernier checkpoint du monde en cours, sans le faire passer au monde suivant. Sert à
--- src/serveur/Ascension.luau quand le joueur tombe sous le pied de la tour.
function Parcours.placerAuCheckpoint(joueur: Player)
	placer(joueur, false)
end

--- Ajoute de l'aura au joueur et la fait suivre partout : liste des joueurs, classement (par lots) et état du
--- client. Même chemin que l'aura des checkpoints. Sert aux étages de l'ascension (src/serveur/Ascension.luau).
--- Rend false si les données ne sont pas chargées ou si le gain est nul.
function Parcours.ajouterAura(joueur: Player, gain: number): boolean
	local donnees = Donnees.obtenir(joueur)
	local course = courses[joueur]
	if not donnees or gain <= 0 or (course ~= nil and not Regles.auraCompte(course)) then
		return false -- données pas chargées, gain nul, ou course où l'on a volé (voir Regles.auraCompte)
	end
	donnees.aura += math.floor(gain)
	majAura(joueur, donnees)
	envoyerEtat(joueur)
	return true
end

--- Avance le joueur d'une étape dans son monde (achat Robux, règle `Regles.peutPasserEtape`). Rend false s'il n'y a
--- pas d'étape à passer (arrivée, ou dans la tour).
function Parcours.passerEtape(joueur: Player): boolean
	local donnees = Donnees.obtenir(joueur)
	local course = courses[joueur]
	if not donnees or not course then
		return false
	end
	if not Regles.peutPasserEtape(donnees) then
		return false
	end
	local monde = Regles.monde(donnees)
	donnees.etape += 1
	course.passages += 1
	course.serie = 0 -- une étape achetée ne rapporte pas d'aura et casse la série
	Mesures.checkpoint(joueur, monde.id, donnees.etape, course.vol) -- pour les mesures, un checkpoint fait
	placer(joueur, false) -- prévient la surveillance lui-même ; à l'arrivée, la transition fera le passage
	if donnees.etape == monde.nbEtapes then
		terminer(joueur)
	end
	envoyerEtat(joueur)
	return true
end

local function lireCheckpoints()
	for _, cp in CollectionService:GetTagged("Checkpoint") do
		local numero = cp:GetAttribute("Numero")
		local idMonde = cp:GetAttribute("Monde")
		if idMonde == nil then
			idMonde = TUTO -- sans attribut Monde : un checkpoint du tuto (cartes d'avant les mondes)
		end
		if not cp:IsA("BasePart") or not Mondes.etapeValide(idMonde, numero) then
			warn(`[Parcours] checkpoint ignoré : {cp:GetFullName()} (Numero {numero}, Monde {idMonde})`)
			continue
		end
		local id, n = idMonde :: string, numero :: number
		checkpoints[id] = checkpoints[id] or {}
		checkpoints[id][n] = cp
		cp.Touched:Connect(function(touche)
			surCheckpoint(id, n, touche)
		end)
	end
	-- Un monde dont la carte manque (pas encore construite) : un avertissement, et le jeu tourne quand même.
	for _, monde in Mondes.liste() do
		local liste = checkpoints[monde.id]
		if liste == nil then
			warn(`[Parcours] aucun checkpoint du monde {monde.id} dans la carte : ce monde n'est pas jouable`)
			continue
		end
		for numero = 0, monde.nbEtapes do
			if not liste[numero] then
				warn(`[Parcours] checkpoint {numero} du monde {monde.id} absent de la carte`)
			end
		end
	end
end

function Parcours.demarrer()
	etatCourse = Remotes.obtenir("EtatCourse")
	arrivee = Remotes.obtenir("Arrivee")
	finMonde = Remotes.obtenir("FinMonde")
	demanderRecommencer = Remotes.obtenir("DemanderRecommencer")
	Players.RespawnTime = Reglages.DELAI_REAPPARITION

	lireCheckpoints()

	Donnees.surChargement(surChargement)
	-- Un déblocage change l'état de la course (`capacites`) : on le renvoie, sans attendre le prochain checkpoint.
	Capacites.surDeblocage(function(joueur)
		envoyerEtat(joueur)
	end)
	-- Alerte de la surveillance : la course en cours n'est plus classable, tout de suite et jusqu'à la suivante.
	Capacites.surAlerte(function(joueur)
		local course = courses[joueur]
		if course then
			course.suspect = true
		end
	end)

	local function suivre(joueur: Player)
		joueur.CharacterAdded:Connect(function(personnage)
			-- Réapparition : au dernier checkpoint du monde ; à l'arrivée d'un monde (mort pendant le fondu), au départ
			-- du suivant.
			task.defer(placer, joueur, true)
			local humanoide = personnage:WaitForChild("Humanoid", 10)
			if humanoide and humanoide:IsA("Humanoid") then
				-- Connexion détruite avec le personnage : pas de fuite.
				humanoide.Died:Connect(function()
					surChute(joueur)
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(suivre)
	for _, joueur in Players:GetPlayers() do
		suivre(joueur)
	end
	Players.PlayerRemoving:Connect(function(joueur)
		Classement.envoyerAura(joueur) -- dernière aura connue, sans attendre le prochain lot
		courses[joueur] = nil
		derniereDemande[joueur] = nil
		transitions[joueur] = nil
		teleportations[joueur] = nil
	end)

	-- Aucun argument attendu : ce qu'un client modifié enverrait en plus est ignoré ; la cadence est vérifiée.
	demanderRecommencer.OnServerEvent:Connect(recommencer)
end

return Parcours
