--!strict
-- Tous les RemoteEvent du jeu, créés par le serveur et retrouvés par le client. Aucun n'est créé ailleurs.
--
-- Serveur → client
--   EtatCourse(etat: EtatCourse)      à chaque changement : étape, chrono, passages, record, aura, série, capacités
--                                     débloquées. La charge se construit par `Remotes.etatCourse`, fonction pure
--                                     dont la forme est testée (tests/partage/Remotes.spec.luau) : un champ oublié
--                                     ne casse aucune règle mais rend une information invisible au client.
--   Arrivee(temps: number, classable: boolean, record: boolean, gainAura: number)
--   CapaciteDebloquee(capacite: string)  une capacité vient d'être débloquée ("course", "doubleSaut" ou "dash")
--   EtatAscension(etat: EtatAscension)  à chaque changement utile de l'ascension (pas à chaque image) : départ du
--                                     pied, étage, sommet, hauteur qui bouge
--   EffetCapacite(joueur: Player, capacite: string)  « ce joueur vient de faire un dash ou un double saut » : les
--                                     autres clients jouent l'effet (vrille, traînée, onde) sur son personnage.
--                                     Envoyé à tous les joueurs SAUF celui d'origine ; capacite = "dash" ou "doubleSaut"
--   EtatVol(actif: boolean)           la réponse qui fait foi à DemanderVol : « tu voles » (true) ou « tu ne voles plus »
--                                     (false). Envoyée aussi quand le serveur arrête le vol (mort, réapparition). Le client
--                                     n'active JAMAIS le vol avant de l'avoir reçue avec true. Jamais envoyée à un joueur hors
--                                     liste : rien ne lui laisse deviner que le mode existe (serveur/Vol, partage/Vol).
--   FinMonde(fin: FinMonde)           le joueur vient d'atteindre l'arrivée d'un monde (tous, tuto et tour compris) :
--                                     bandeau de fin (« Ciel terminé ! », temps, « Nouveau record » ou « non classé »),
--                                     puis transition vers `suivant` (son nom : partage/Mondes) au bout de
--                                     Reglages.TRANSITION_MONDE s. Charge construite par `Remotes.finMonde` (testée).
--                                     Le monde, l'étape et le chrono en cours passent par les attributs du joueur
--                                     Monde / EtapeMonde / DebutMonde (partage/Mondes, docs/contrats-mondes.md).
-- Client → serveur
--   DemanderRecommencer()             repartir de la coloc, chrono à zéro (vague 1 des mondes : repartir du premier
--                                     checkpoint du monde en cours ; aucun argument, le serveur sait le monde)
--   ToucheParEvenement(objet: Instance)  « cet événement (tag Evenement) m'a touché » : le serveur vérifie que le
--                                     danger est actif et que le joueur est près, puis le tue (serveur/Evenements)
--   ToucheParLaser(laser: Instance, position: Vector3, heure: number)  « le rayon de ce laser (tag Laser) m'a touché
--                                     ici, à cette heure serveur » (contact vu par le client sur sa position et son rayon
--                                     affiché). Le serveur vérifie : BasePart taguée, attributs, position et heure finies,
--                                     joueur vivant, heure proche de la sienne, position proche de celle qu'il connaît,
--                                     rayon à cette heure sur cette position, cadence ; puis le tue (serveur/Evenements,
--                                     règle pure dans partage/Signalement.validerLaser)
--   SignalerEffet(capacite: string)    « j'ai fait un dash / un double saut » (effet déjà joué chez moi) : le serveur
--                                     vérifie le type, la capacité (débloquée), que le joueur est vivant et la cadence
--                                     (au plus un par capacité toutes les EFFET_DELAI_MIN s), puis relaie EffetCapacite
--                                     (serveur/Capacites, règle pure dans partage/EffetsCapacites)
--   DemanderVol()                     « je veux basculer mon vol » (touche F). Aucun argument. Le serveur vérifie l'identifiant
--                                     contre Reglages.TESTEURS, le personnage vivant et une cadence minimale (VOL_DELAI_MIN),
--                                     puis répond par EtatVol. Hors liste : ignoré, sans réponse (serveur/Vol).
--   DemanderTeleportTesteur(idMonde: string)  « téléporte-moi au départ de ce monde » (panneau Testeur, un bouton par monde
--                                     de partage/Mondes). Le serveur vérifie l'identifiant du joueur contre Reglages.TESTEURS
--                                     (jamais une valeur du client), `idMonde` (chaîne d'un monde connu), le personnage vivant
--                                     et une cadence minimale (VOL_DELAI_MIN) ; hors liste ou refus : ignoré, sans réponse.
--                                     Effet : le monde devient le monde en cours, étape 0, sauvegardé ; course marquée comme
--                                     un vol (« non classé » jusqu'à « Recommencer ») ; placement au checkpoint 0. Le résultat
--                                     se lit dans les attributs du joueur Monde / EtapeMonde / DebutMonde (serveur/Vol,
--                                     serveur/Parcours.teleporterTesteur).
-- (« Passer l'étape » passe par MarketplaceService : le client affiche l'achat, le serveur le traite.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Capacites = require(ReplicatedStorage.Partage.Capacites)

export type EtatCourse = {
	etape: number,
	debut: number?,
	passages: number,
	reprise: boolean,
	meilleurTemps: number,
	aura: number,
	serie: number,
	capacites: { [string]: boolean }, -- capacités débloquées : seule source du client quand il arrive sur le serveur
}

-- Ce que `etatCourse` lit : les données sauvegardées du joueur (partage/Regles.Donnees) et sa course en cours
-- (Regles.Course). Décrits par leur forme pour que ce module ne dépende de rien.
export type DonneesCourse = { etape: number, meilleurTemps: number, aura: number }
export type CourseEnCours = { debut: number?, passages: number, reprise: boolean, serie: number }

export type EtatAscension = {
	enAscension: boolean, -- le joueur est dans une tentative d'ascension (parti du pied)
	hauteur: number, -- hauteur actuelle au-dessus du pied, en studs (0 hors ascension)
	meilleureHauteur: number, -- record personnel sauvegardé, en studs
	debut: number?, -- heure serveur du départ au pied ; nil = pas de chrono (sommet atteint, ou hors ascension)
	classable: boolean, -- aucune alerte de surveillance pendant cette tentative
	recordSommet: boolean?, -- nil = sommet pas atteint dans cette tentative ; sinon : le temps de tour est-il battu ?
	duree: number?, -- temps de la montée, en secondes ; nil tant que le sommet n'est pas atteint
}

-- Ce que `etatAscension` lit d'une tentative (serveur/Ascension).
export type TentativeEnCours = { debut: number?, hauteur: number, recordSommet: boolean?, duree: number? }

export type FinMonde = {
	monde: string, -- identifiant du monde terminé (partage/Mondes)
	temps: number, -- secondes, du premier au dernier checkpoint du monde
	classable: boolean, -- false = « non classé » (étape passée en Robux, vol, reprise, trop rapide)
	record: boolean, -- nouveau record personnel du monde ; toujours false quand non classable
	suivant: string?, -- identifiant du monde suivant (titre de la transition) ; nil = dernier monde
}

local NOMS = {
	"EtatCourse",
	"Arrivee",
	"CapaciteDebloquee",
	"EtatAscension",
	"DemanderRecommencer",
	"ToucheParEvenement",
	"ToucheParLaser",
	"EffetCapacite",
	"SignalerEffet",
	"DemanderVol",
	"EtatVol",
	"FinMonde",
	"DemanderTeleportTesteur",
}
local NOM_DOSSIER = "Remotes"

local function dossier(): Instance
	if RunService:IsServer() then
		local existant = ReplicatedStorage:FindFirstChild(NOM_DOSSIER)
		if existant then
			return existant
		end
		local d = Instance.new("Folder")
		d.Name = NOM_DOSSIER
		for _, nom in NOMS do
			local r = Instance.new("RemoteEvent")
			r.Name = nom
			r.Parent = d
		end
		d.Parent = ReplicatedStorage
		return d
	end
	return ReplicatedStorage:WaitForChild(NOM_DOSSIER)
end

local Remotes = {}

--- Construit la charge du remote EtatCourse. Pure et testée : c'est le contrat entre le serveur et le client, et
--- un champ oublié ne se voit dans aucun test de règle (c'est comme ça que `capacites` en avait disparu, laissant
--- un joueur de retour avec ses capacités sauvegardées mais inutilisables jusqu'à son prochain déblocage).
--- `capacites` est recopié : seules les capacités connues et vraiment débloquées partent, et le client ne reçoit
--- jamais la table du serveur.
function Remotes.etatCourse(
	donnees: DonneesCourse,
	course: CourseEnCours,
	capacites: { [string]: boolean }?
): EtatCourse
	local debloquees: { [string]: boolean } = {}
	if typeof(capacites) == "table" then
		for nom, valeur in capacites :: { [string]: boolean } do
			if valeur == true and Capacites.estCapacite(nom) then
				debloquees[nom] = true
			end
		end
	end
	return {
		etape = donnees.etape,
		debut = course.debut,
		passages = course.passages,
		reprise = course.reprise,
		meilleurTemps = donnees.meilleurTemps,
		aura = donnees.aura,
		serie = course.serie,
		capacites = debloquees,
	}
end

--- Construit la charge du remote EtatAscension (`tentative` nil : hors ascension). Pure et testée, comme `etatCourse`.
function Remotes.etatAscension(
	tentative: TentativeEnCours?,
	meilleureHauteur: number,
	classable: boolean
): EtatAscension
	return {
		enAscension = tentative ~= nil,
		hauteur = if tentative then tentative.hauteur else 0,
		meilleureHauteur = meilleureHauteur,
		debut = if tentative then tentative.debut else nil,
		classable = classable,
		recordSommet = if tentative then tentative.recordSommet else nil,
		duree = if tentative then tentative.duree else nil,
	}
end

--- Construit la charge du remote FinMonde. Pure et testée, comme `etatCourse`. Un temps non classable n'est jamais
--- un record, même si l'appelant le croit.
function Remotes.finMonde(monde: string, temps: number, classable: boolean, record: boolean, suivant: string?): FinMonde
	return { monde = monde, temps = temps, classable = classable, record = classable and record, suivant = suivant }
end

function Remotes.obtenir(nom: string): RemoteEvent
	assert(table.find(NOMS, nom), `Remote inconnu : {nom}`)
	return dossier():WaitForChild(nom) :: RemoteEvent
end

return Remotes
