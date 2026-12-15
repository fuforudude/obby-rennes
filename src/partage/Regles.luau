--!strict
-- Les règles du parcours, en fonctions pures (sans DataStore ni horloge) : c'est ce que teste tests/partage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mondes = require(ReplicatedStorage.Partage.Mondes)

local TUTO = "tuto"
local TOUR = "tour"

export type Course = {
	debut: number?, -- heure serveur du départ (workspace:GetServerTimeNow()), nil si pas de chrono
	passages: number, -- étapes passées en payant pendant cette course
	reprise: boolean, -- course reprise d'une ancienne session (le chrono n'a pas couru depuis le départ)
	serie: number, -- checkpoints enchaînés depuis la dernière chute (multiplicateur d'aura)
	chutes: number, -- chutes pendant cette course
	vol: boolean, -- le joueur a volé (mode testeur, serveur/Vol) pendant cette course : ni classement, ni aura, jusqu'à « Recommencer »
	suspect: boolean, -- la surveillance (serveur/Capacites) a vu un déplacement impossible pendant cette course : pas classée
}

-- Barème de l'aura (les valeurs du jeu sont dans Reglages ; les tests passent les leurs).
export type Bareme = {
	AURA_BASE: number,
	AURA_SERIE_MAX: number,
	AURA_PERTE_CHUTE: number,
	AURA_ARRIVEE: number,
	AURA_SANS_CHUTE: number,
}

export type Donnees = {
	version: number,
	monde: string, -- identifiant du monde atteint (partage/Mondes) ; « tuto » pour un joueur neuf
	etape: number, -- dernier checkpoint atteint dans `monde` (0..nbEtapes de ce monde)
	tutoFini: boolean, -- le joueur a atteint l'arrivée du tuto au moins une fois : définitif, « Recommencer » ne le retire pas
	meilleurTemps: number, -- en secondes ; 0 = aucun
	aura: number, -- aura totale, cumulée sur toutes les parties
	achats: { string }, -- PurchaseId déjà traités, les plus récents à la fin
	capacites: { [string]: boolean }, -- capacités débloquées dans le tuto (« course », « doubleSaut », « dash »)
	-- Records de tour : ceux de la tour `versionTour` (Reglages.VERSION_TOUR, voir appliquerVersionTour).
	meilleureHauteur: number, -- plus grande hauteur atteinte dans l'ascension, en studs ; 0 = jamais montée
	meilleurTempsAscension: number, -- meilleur chrono du pied de l'ascension au sommet, en secondes ; 0 = aucun
	versionTour: number, -- version de la tour à laquelle appartiennent les deux records ci-dessus
	anciensRecordsTour: { [string]: RecordsTour }, -- records des tours précédentes, rangés sous leur version ("1"...)
	-- Meilleur temps (s) par identifiant de monde, pour les mondes après la tour. Le tuto garde `meilleurTemps`, la tour
	-- `meilleurTempsAscension` (voir recordMonde).
	recordsMondes: { [string]: number },
}

export type RecordsTour = { meilleureHauteur: number, meilleurTempsAscension: number }

-- Ce que le serveur sait d'un joueur au bout de l'attente qui suit l'arrivée d'un monde (voir `transitionDoitPlacer`).
export type EtatTransition = {
	enLigne: boolean, -- le joueur est toujours sur le serveur
	personnageIdentique: boolean, -- c'est encore le personnage qui a franchi l'arrivée
	vivant: boolean, -- son humanoïde existe et a de la vie
	racinePresente: boolean, -- sa HumanoidRootPart existe (sinon le placement attendrait jusqu'à 5 s)
}

-- Version du schéma des données sauvegardées. La changer = ajouter la migration de l'ancienne version dans MIGRATIONS.
local VERSION_DONNEES = 4

-- Ancien dernier checkpoint (arrivée) de Ciel et Usine en v3, et le monde qui suivait chacun dans la v4 : figés ici pour
-- la migration 3 -> 4, quoi que deviennent ces mondes ensuite.
local ARRIVEE_V3 = 12
local SUIVANT_V3: { [string]: string } = { ciel = "usine", usine = "jungle" }

-- Version du classement de chaque monde après la tour (OrderedDataStore « TempsMonde_<id>_v<n> », absent = 1). Elle
-- monte quand un monde change au point que ses temps ne se comparent plus : le nouveau classement part de zéro, l'ancien
-- reste stocké, plus lu. 2 pour Ciel et Usine : doublés en zigzag (spec 2026-12-15-agrandissement-vague2).
local VERSIONS_CLASSEMENT: { [string]: number } = { ciel = 2, usine = 2 }

-- Le tuto est-il fini d'après des données brutes ? Le champ `tutoFini` à true, ou (sauvegarde d'avant le champ) une
-- étape à l'arrivée du tuto. NaN n'est jamais à l'arrivée ; une valeur abîmée ne vaut rien.
local function tutoTermine(brutes: { [any]: any }, nbEtapesTuto: number): boolean
	local etape = brutes.etape
	return brutes.tutoFini == true or (typeof(etape) == "number" and etape >= nbEtapesTuto)
end

-- MIGRATIONS[n] fait passer des données brutes (une copie) de la version n à la version n + 1, en place. Elles
-- s'appliquent dans l'ordre depuis la version lue ; `migrer` remet ensuite tout dans la forme actuelle.
local MIGRATIONS: { [number]: (brutes: { [any]: any }, nbEtapesTuto: number) -> () } = {
	-- 1 -> 2 : apparition de la version de tour. Les records de tour d'une sauvegarde v1 sont ceux de la tour 1.
	[1] = function(brutes)
		brutes.versionTour = 1
		brutes.anciensRecordsTour = {}
	end,
	-- 2 -> 3 : les mondes à la suite (spec 2026-12-14-agrandissement-vague1). Tuto fini : pied de la tour (monde 2,
	-- checkpoint 0), même pour celui qui rejouait le tuto après « Recommencer » ; sinon le tuto, à son étape. Aucun champ
	-- n'est retiré (`tutoFini` reste).
	[2] = function(brutes, nbEtapesTuto)
		if tutoTermine(brutes, nbEtapesTuto) then
			brutes.monde = TOUR
			brutes.etape = 0
		else
			brutes.monde = TUTO
		end
		brutes.recordsMondes = {}
	end,
	-- 3 -> 4 : Ciel et Usine doublés en zigzag, mondes 5 à 7 Jungle, Glace, Volcan (spec 2026-12-15-agrandissement-vague2).
	-- La progression est gardée : même monde, même checkpoint (le nouveau Ciel garde ses numéros : le checkpoint 7 reste
	-- le 7). Un joueur sauvegardé à l'ancienne arrivée de Ciel ou d'Usine (checkpoint 12) a franchi ce monde : il passe au
	-- checkpoint 0 du suivant (l'Usine finie débloque la Jungle). Les records perso de Ciel et Usine repartent de zéro
	-- (temps non comparables, classements _v2) ; ceux des autres mondes ne bougent pas.
	[3] = function(brutes)
		local suivant = if type(brutes.monde) == "string" then SUIVANT_V3[brutes.monde] else nil
		if suivant and typeof(brutes.etape) == "number" and brutes.etape >= ARRIVEE_V3 then
			brutes.monde = suivant
			brutes.etape = 0
		end
		if typeof(brutes.recordsMondes) == "table" then
			local records = table.clone(brutes.recordsMondes) -- copie : `brutes` ne partage pas ses tables avec l'entrée
			records.ciel = nil
			records.usine = nil
			brutes.recordsMondes = records
		end
	end,
}

local Regles = {}

Regles.VERSION_DONNEES = VERSION_DONNEES

-- Attribut posé sur le Player par src/serveur/Ascension.luau : vrai tant que le joueur est placé dans la tour (lu par
-- l'interface, src/client/Interface/Transition.luau).
Regles.ATTRIBUT_EN_ASCENSION = "EnAscension"

--- Un checkpoint touché ne compte que s'il est le suivant, et qu'il existe.
function Regles.peutValider(etapeActuelle: number, etapeTouchee: number, nbEtapes: number): boolean
	return etapeTouchee == etapeActuelle + 1 and etapeTouchee <= nbEtapes
end

--- Le monde du joueur (partage/Mondes). `migrer` garantit un identifiant connu ; une valeur abîmée donne le premier.
function Regles.monde(donnees: Donnees): Mondes.Monde
	return Mondes.obtenir(donnees.monde) or Mondes.premier()
end

--- Le joueur est à l'arrivée de son monde et un monde suit : il y passe, au checkpoint 0. Rend le monde où il entre, ou
--- nil (pas à l'arrivée, ou dernier monde : il reste à l'arrivée). Un monde franchi est acquis, rien ne l'y ramène.
--- Appelée au placement qui suit la transition, à la réapparition, à « Recommencer » et à chaque chargement (`migrer`) :
--- une sauvegarde faite pendant la transition ne perd donc jamais le passage.
function Regles.avancerSiArrivee(donnees: Donnees): Mondes.Monde?
	local suivant = if Mondes.estArrivee(donnees.monde, donnees.etape) then Mondes.suivant(donnees.monde) else nil
	if suivant then
		donnees.monde = suivant.id
		donnees.etape = 0
		donnees.tutoFini = true -- tout monde franchi est après le tuto
	end
	return suivant
end

--- « Recommencer » : retour au checkpoint 0 du monde en cours, rien d'autre ne bouge (aura, tutoFini, records,
--- capacités). À l'arrivée d'un monde (pendant la transition), ce monde est franchi : c'est le suivant qui recommence.
function Regles.recommencer(donnees: Donnees)
	Regles.avancerSiArrivee(donnees)
	donnees.etape = 0
end

--- Téléportation d'un testeur (serveur/Vol, remote DemanderTeleportTesteur) : le monde choisi devient le monde en cours,
--- au checkpoint 0. L'appelant a déjà jugé que le joueur est testeur ; rend false, données intactes, si `idMonde` n'est
--- pas un monde connu. Rien d'autre ne bouge (aura, records, capacités) et `tutoFini` n'est jamais retiré. Pas de passage
--- au monde suivant, même depuis une arrivée : le joueur va où il a demandé.
function Regles.teleportTesteur(donnees: Donnees, idMonde: any): boolean
	local monde = Mondes.obtenir(idMonde)
	if not monde then
		return false
	end
	donnees.monde = monde.id
	donnees.etape = 0
	return true
end

--- Au bout de l'attente qui suit l'arrivée d'un monde, le serveur place-t-il le joueur au départ du suivant ? Oui
--- seulement si tout est resté tel qu'à l'arrivée. Mort ou réapparu entre-temps, c'est sa réapparition qui le fait
--- passer (`avancerSiArrivee` au placement) : aucun placement fantôme, aucun double placement.
function Regles.transitionDoitPlacer(etat: EtatTransition): boolean
	return etat.enLigne and etat.personnageIdentique and etat.vivant and etat.racinePresente
end

--- « Passer l'étape » (achat Robux) est-il possible ? Dans un monde de type parcours (tuto, Ciel, Usine...), tant que
--- l'arrivée n'est pas atteinte : le joueur passe à l'étape suivante de son monde. Jamais dans la tour : on y monte
--- par ses propres moyens (étages, hauteur et surveillance comptent sur une montée réelle).
function Regles.peutPasserEtape(donnees: Donnees): boolean
	local monde = Regles.monde(donnees)
	return monde.type == "parcours" and donnees.etape < monde.nbEtapes
end

--- Meilleur temps du joueur dans ce monde (0 = aucun).
function Regles.recordMonde(donnees: Donnees, idMonde: string): number
	if idMonde == TUTO then
		return donnees.meilleurTemps
	elseif idMonde == TOUR then
		return donnees.meilleurTempsAscension
	end
	return donnees.recordsMondes[idMonde] or 0
end

--- Enregistre le nouveau record du joueur dans ce monde (l'appelant a vérifié que c'en est un).
function Regles.noterRecord(donnees: Donnees, idMonde: string, temps: number)
	if idMonde == TUTO then
		donnees.meilleurTemps = temps
	elseif idMonde == TOUR then
		donnees.meilleurTempsAscension = temps
	else
		donnees.recordsMondes[idMonde] = temps
	end
end

--- Nom du classement (OrderedDataStore) d'un monde après la tour, versionné comme ceux de la tour
--- (VERSIONS_CLASSEMENT : TempsMonde_ciel_v2, TempsMonde_jungle_v1…).
function Regles.nomClassementMonde(idMonde: string): string
	return `TempsMonde_{idMonde}_v{VERSIONS_CLASSEMENT[idMonde] or 1}`
end

--- Les mondes où se trouve au moins un joueur, d'après l'attribut `Monde` de chaque joueur (`valeurs`, lues par le
--- serveur) : toute valeur qui n'est pas une chaîne est ignorée.
function Regles.mondesOccupes(valeurs: { any }): { [string]: boolean }
	local occupes: { [string]: boolean } = {}
	for _, valeur in valeurs do
		if type(valeur) == "string" and Mondes.obtenir(valeur) then
			occupes[valeur] = true
		end
	end
	return occupes
end

--- Ce panneau de classement est-il à relire ce tour-ci ? Un classement général (`monde` nil : aura, hauteur) l'est
--- toujours ; le panneau d'un monde seulement si un joueur s'y trouve. Un panneau de monde vide garde son dernier
--- affichage, et est relu au tour qui suit l'entrée d'un joueur. Quota des lectures `GetSortedAsync` : 5 + 2 x joueurs
--- par minute ; avec 2 classements généraux et au plus un monde par joueur, on lit au plus 2 + joueurs par tour.
function Regles.classementARelire(monde: string?, mondesOccupes: { [string]: boolean }): boolean
	return monde == nil or mondesOccupes[monde] == true
end

--- Temps en dessous duquel un monde est impossible à la main : il n'entre pas au classement. Un monde après la tour
--- sans plancher dans `MONDE_TEMPS_MIN_CLASSABLE` n'est jamais classé (outils/tests/verifier-planchers.luau l'exige).
function Regles.tempsMinClassable(
	idMonde: string,
	reglages: {
		TEMPS_MIN_CLASSABLE: number,
		ASCENSION_TEMPS_MIN_CLASSABLE: number,
		MONDE_TEMPS_MIN_CLASSABLE: { [string]: number },
	}
): number
	if idMonde == TUTO then
		return reglages.TEMPS_MIN_CLASSABLE
	elseif idMonde == TOUR then
		return reglages.ASCENSION_TEMPS_MIN_CLASSABLE
	end
	return reglages.MONDE_TEMPS_MIN_CLASSABLE[idMonde] or math.huge
end

-- Un checkpoint vu d'en haut : centre (x, z) et taille de sa dalle sur le plan.
export type CheckpointPlan = { x: number, z: number, tailleX: number, tailleZ: number }

--- Temps (s) en dessous duquel personne ne relie ces checkpoints, dans l'ordre, sans alerte de la surveillance : la
--- longueur du chemin le plus court sur le plan (de bord de dalle à bord de dalle, moins 4 studs pour la largeur du
--- personnage) à `vitesse` studs/s (Capacites.vitessePlafond, avec une marge). Sert à caler MONDE_TEMPS_MIN_CLASSABLE.
function Regles.plancherMonde(checkpoints: { CheckpointPlan }, vitesse: number): number
	local longueur = 0
	for i = 1, #checkpoints - 1 do
		local a, b = checkpoints[i], checkpoints[i + 1]
		local rayonA = math.sqrt(a.tailleX ^ 2 + a.tailleZ ^ 2) / 2
		local rayonB = math.sqrt(b.tailleX ^ 2 + b.tailleZ ^ 2) / 2
		local ecart = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2) - rayonA - rayonB - 4
		longueur += math.max(0, ecart)
	end
	return longueur / vitesse
end

--- Course qui démarre au départ, chrono lancé.
function Regles.nouvelleCourse(maintenant: number): Course
	return { debut = maintenant, passages = 0, reprise = false, serie = 0, chutes = 0, vol = false, suspect = false }
end

--- Course du monde où le joueur vient d'entrer : chrono lancé maintenant. Un vol de la course précédente suit le joueur
--- (non classable, aura figée) jusqu'à « Recommencer », comme avant les mondes ; pas une alerte de la surveillance, qui
--- ne vaut que pour la course où elle est tombée.
function Regles.courseSuivante(ancienne: Course?, maintenant: number): Course
	local course = Regles.nouvelleCourse(maintenant)
	course.vol = ancienne ~= nil and ancienne.vol
	return course
end

--- Course d'un testeur téléporté au départ d'un monde : chrono lancé, mais marquée comme un vol (non classable, aura
--- figée) jusqu'à « Recommencer », qui la remplace par une course neuve.
function Regles.courseTeleportTesteur(maintenant: number): Course
	local course = Regles.nouvelleCourse(maintenant)
	course.vol = true
	return course
end

--- Course reprise à un checkpoint sauvegardé : le chrono tourne mais le temps ne sera pas classé.
function Regles.courseReprise(maintenant: number): Course
	return { debut = maintenant, passages = 0, reprise = true, serie = 0, chutes = 0, vol = false, suspect = false }
end

--- La course entre-t-elle au classement ? D'une traite, sans passage payant, sans vol, sans alerte de la surveillance,
--- et pas plus rapide que possible.
function Regles.estClassable(course: Course, duree: number, tempsMin: number): boolean
	return course.debut ~= nil
		and course.passages == 0
		and not course.reprise
		and not course.vol
		and not course.suspect
		and duree >= tempsMin
end

--- L'aura de cette course compte-t-elle ? Non dès que le joueur a volé : ni gain ni perte. Le classement de l'aura reçoit
--- l'aura TOTALE du joueur : une aura gagnée en volant, même gardée en local, y serait envoyée au gain suivant.
function Regles.auraCompte(course: Course): boolean
	return not course.vol
end

--- Nouveau record personnel ? (0 = pas encore de temps)
function Regles.estRecord(ancien: number, nouveau: number): boolean
	return nouveau > 0 and (ancien <= 0 or nouveau < ancien)
end

--- « 4:07.25 » : minutes, secondes, centièmes.
function Regles.formaterTemps(secondes: number): string
	local centiemes = math.floor(math.max(0, secondes) * 100 + 0.5)
	local minutes = centiemes // 6000
	local reste = centiemes % 6000
	return string.format("%d:%02d.%02d", minutes, reste // 100, reste % 100)
end

--- Temps en millisecondes entières, pour l'OrderedDataStore (qui ne range que des entiers).
function Regles.versMillisecondes(secondes: number): number
	return math.floor(secondes * 1000 + 0.5)
end

function Regles.donneesNeuves(): Donnees
	return {
		version = VERSION_DONNEES,
		monde = TUTO,
		etape = 0,
		tutoFini = false,
		meilleurTemps = 0,
		aura = 0,
		achats = {},
		capacites = {},
		meilleureHauteur = 0,
		meilleurTempsAscension = 0,
		versionTour = 1,
		anciensRecordsTour = {},
		recordsMondes = {},
	}
end

local function hauteurValide(x: any): number
	return if typeof(x) == "number" and x == x and x > 0 and x < math.huge then math.floor(x) else 0
end

local function tempsValide(x: any): number
	return if typeof(x) == "number" and x == x and x > 0 and x < math.huge then x else 0
end

-- Version de schéma lue dans des données brutes : absente ou abîmée (pas un nombre fini >= 1) vaut 1.
local function lireVersion(brutes: { [any]: any }): number
	local version = brutes.version
	return if typeof(version) == "number" and version >= 1 and version < math.huge then version else 1
end

--- La sauvegarde vient-elle d'un code plus récent que celui-ci ? Arrive pendant un déploiement, quand un ancien serveur
--- charge un joueur déjà passé par un nouveau. `migrer` ne sait pas lire ces données sans jeter les champs qu'il ne
--- connaît pas : src/serveur/Donnees.luau ne les touche pas et renvoie le joueur. Plus récente : `version` >
--- VERSION_DONNEES, ou version actuelle avec un `monde` (chaîne) que ce code ne connaît pas (monde ajouté par un
--- serveur plus récent qui aurait oublié de monter la version, voir src/partage/Mondes.luau) : le redéduire renverrait
--- le joueur en arrière, et la sauvegarde suivante écraserait sa progression.
function Regles.estPlusRecente(entree: any): boolean
	if typeof(entree) ~= "table" then
		return false
	end
	local version = lireVersion(entree)
	return version > VERSION_DONNEES
		or (version == VERSION_DONNEES and type(entree.monde) == "string" and Mondes.obtenir(entree.monde) == nil)
end

--- Remet des données lues (peut-être anciennes ou abîmées) dans la forme actuelle, sans rien perdre d'utile.
--- Lit `version` (absente ou abîmée : 1), applique les MIGRATIONS de cette version à l'actuelle sur une copie, puis
--- valide chaque champ. Ne JAMAIS l'appeler sur une sauvegarde plus récente que le code (`estPlusRecente`) : elle
--- garderait les seuls champs connus et réécrirait la version à la baisse, donc perdrait des données une fois sauvegardée.
--- `nbEtapes` : l'arrivée du tuto (Reglages.NB_ETAPES), pour les sauvegardes d'avant `tutoFini` ; l'étape des autres
--- mondes est bornée par leur propre nombre de checkpoints (partage/Mondes).
function Regles.migrer(entree: any, nbEtapes: number): Donnees
	local d = Regles.donneesNeuves()
	if typeof(entree) ~= "table" then
		return d
	end
	local brutes = table.clone(entree)
	for v = math.floor(lireVersion(brutes)), VERSION_DONNEES - 1 do
		MIGRATIONS[v](brutes, nbEtapes)
	end
	-- Monde abîmé (pas une chaîne ; une v3 ne l'écrit jamais) : redéduit comme la migration 2 -> 3, plutôt que de renvoyer
	-- le joueur au tout début. Un nom inconnu, lui, vient d'un serveur plus récent (`estPlusRecente`) et n'arrive pas ici.
	local monde = Mondes.obtenir(brutes.monde)
	if monde == nil then
		monde = if tutoTermine(brutes, nbEtapes) then Mondes.obtenir(TOUR) else Mondes.premier()
		if (monde :: Mondes.Monde).id ~= TUTO then
			brutes.etape = 0
		end
	end
	local leMonde = monde :: Mondes.Monde
	d.monde = leMonde.id
	local etape = brutes.etape
	if typeof(etape) == "number" and etape == etape then -- etape == etape écarte NaN
		d.etape = math.clamp(math.floor(etape), 0, leMonde.nbEtapes)
	end
	-- Tuto fini : un joueur d'avant le champ l'a fini s'il est à l'arrivée ; un champ déjà sauvegardé à true reste
	-- vrai même quand l'étape est repartie à 0 (« Recommencer ») ; tout monde après le tuto l'implique. Jamais d'autre
	-- valeur que true ou false.
	d.tutoFini = brutes.tutoFini == true or leMonde.id ~= TUTO or d.etape >= leMonde.nbEtapes
	if typeof(brutes.meilleurTemps) == "number" and brutes.meilleurTemps > 0 then
		d.meilleurTemps = brutes.meilleurTemps
	end
	local aura = brutes.aura
	if typeof(aura) == "number" and aura == aura and aura > 0 and aura < math.huge then
		d.aura = math.floor(aura)
	end
	if typeof(brutes.achats) == "table" then
		for _, id in brutes.achats do
			if typeof(id) == "string" then
				table.insert(d.achats, id)
			end
		end
	end
	-- Capacités du tuto : seul un déblocage explicite (true) est gardé ; le nom est celui du contrat (Capacites).
	if typeof(brutes.capacites) == "table" then
		for nom, debloquee in brutes.capacites do
			if typeof(nom) == "string" and debloquee == true then
				d.capacites[nom] = true
			end
		end
	end
	-- `paliers` (sauvegardes d'avant la tour exigeante) : le champ n'existe plus, il est simplement ignoré. Il
	-- n'est pas recopié dans les données actuelles, et sa présence ne doit rien casser au chargement.
	d.meilleureHauteur = hauteurValide(brutes.meilleureHauteur)
	d.meilleurTempsAscension = tempsValide(brutes.meilleurTempsAscension)
	-- Version de tour abîmée : on garde les records en les rangeant dans la tour 1, plutôt que de les effacer.
	local versionTour = brutes.versionTour
	d.versionTour = if typeof(versionTour) == "number"
			and versionTour >= 1
			and versionTour % 1 == 0
		then versionTour
		else 1
	if typeof(brutes.anciensRecordsTour) == "table" then
		for cle, records in brutes.anciensRecordsTour do
			if typeof(cle) == "string" and typeof(records) == "table" then
				d.anciensRecordsTour[cle] = {
					meilleureHauteur = hauteurValide(records.meilleureHauteur),
					meilleurTempsAscension = tempsValide(records.meilleurTempsAscension),
				}
			end
		end
	end
	-- Records des mondes : un identifiant (même d'un monde que ce code ne connaît pas) et un temps valide.
	if typeof(brutes.recordsMondes) == "table" then
		for id, temps in brutes.recordsMondes do
			local valide = tempsValide(temps)
			if typeof(id) == "string" and valide > 0 then
				d.recordsMondes[id] = valide
			end
		end
	end
	-- Sauvegardé à l'arrivée d'un monde (pendant la transition) : le passage au suivant est acquis.
	Regles.avancerSiArrivee(d)
	return d
end

--- Met les records de tour à la version de tour du jeu (Reglages.VERSION_TOUR). Même version : rien ne bouge.
--- Version plus ancienne dans le profil : les records de l'ancienne tour sont rangés dans `anciensRecordsTour` (sous
--- leur version, fusionnés avec une archive déjà présente : plus grande hauteur, meilleur temps), et ceux de la
--- nouvelle tour repartent de 0. Profil d'une tour plus récente que ce serveur (ancien serveur pendant un
--- déploiement) : rien ne bouge, pour ne pas archiver ni effacer des records qui ne sont pas les siens.
--- Parcours, aura et capacités ne sont jamais touchés.
function Regles.appliquerVersionTour(d: Donnees, versionTour: number)
	if d.versionTour >= versionTour then
		return
	end
	if d.meilleureHauteur > 0 or d.meilleurTempsAscension > 0 then
		local cle = tostring(d.versionTour)
		local archive = d.anciensRecordsTour[cle]
		local temps = d.meilleurTempsAscension
		if archive and Regles.estRecord(temps, archive.meilleurTempsAscension) then
			temps = archive.meilleurTempsAscension
		end
		d.anciensRecordsTour[cle] = {
			meilleureHauteur = math.max(d.meilleureHauteur, if archive then archive.meilleureHauteur else 0),
			meilleurTempsAscension = temps,
		}
	end
	d.meilleureHauteur = 0
	d.meilleurTempsAscension = 0
	d.versionTour = versionTour
end

--- Aura d'un checkpoint atteint : la base multipliée par la série (déjà comptée avec ce checkpoint), plafonnée.
function Regles.gainCheckpoint(serie: number, bareme: Bareme): number
	return bareme.AURA_BASE * math.clamp(serie, 1, bareme.AURA_SERIE_MAX)
end

--- Aura après une chute : on perd un peu, jamais en dessous de zéro.
function Regles.auraApresChute(aura: number, bareme: Bareme): number
	return math.max(0, aura - bareme.AURA_PERTE_CHUTE)
end

--- Aura de l'arrivée : un bonus, et le gros bonus pour un parcours entier d'une traite sans tomber ni payer.
function Regles.gainArrivee(course: Course, bareme: Bareme): number
	local sansFaute = course.chutes == 0 and course.passages == 0 and not course.reprise
	return bareme.AURA_ARRIVEE + (if sansFaute then bareme.AURA_SANS_CHUTE else 0)
end

--- « 12 345 » : l'aura avec des espaces entre les milliers.
function Regles.formaterAura(aura: number): string
	local chiffres = tostring(math.max(0, math.floor(aura)))
	local resultat = chiffres:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (resultat:gsub("^ ", ""))
end

export type DecisionAchat = "accorde" | "plusTard"

--- Achat « Passer l'étape » (ProcessReceipt, src/serveur/Boutique.luau) : « accorde » seulement quand l'étape est
--- donnée ET sauvegardée. `passer()` donne l'étape et rend false s'il n'y en a pas à passer (tour, arrivée, données ou
--- course pas prêtes) : l'achat n'est alors ni mémorisé ni accordé, Roblox le représentera (à la connexion suivante),
--- jamais perdu. Un achat déjà traité (même identifiant) n'est jamais redonné, seulement sauvegardé s'il ne l'était pas.
function Regles.traiterAchat(
	donnees: Donnees,
	idAchat: string,
	max: number,
	passer: () -> boolean,
	sauvegarder: () -> boolean
): DecisionAchat
	if not Regles.achatDejaTraite(donnees.achats, idAchat) then
		if not passer() then
			return "plusTard"
		end
		Regles.memoriserAchat(donnees.achats, idAchat, max)
	end
	return if sauvegarder() then "accorde" else "plusTard"
end

function Regles.achatDejaTraite(achats: { string }, idAchat: string): boolean
	return table.find(achats, idAchat) ~= nil
end

--- Mémorise un achat traité ; garde seulement les `max` plus récents.
function Regles.memoriserAchat(achats: { string }, idAchat: string, max: number)
	table.insert(achats, idAchat)
	while #achats > max do
		table.remove(achats, 1)
	end
end

return Regles
