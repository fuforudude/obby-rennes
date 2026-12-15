--!strict
-- Les règles des mesures (src/serveur/Mesures.luau les envoie à AnalyticsService), pures et testées.
-- Entonnoir « première partie » : 1 = arrivée en jeu, 2 à NB_ETAPES + 1 = checkpoints, puis le pied et le sommet de la
-- tour, puis les checkpoints des mondes suivants (Ciel 1..24, Usine 1..24, Jungle, Glace, Volcan...) à la suite
-- (`etapeMonde`). Ne jamais renuméroter : les chiffres déjà enregistrés par Roblox changeraient de sens (d'où l'absence
-- des checkpoints du milieu de la tour, qui se placeraient avant le sommet). Un nouveau monde s'ajoute à la fin.
-- Seule exception, la vague 2 (spec 2026-12-15-agrandissement-vague2) : Ciel et Usine ont été refaits à 24 étapes, leurs
-- anciennes étapes (19 à 42) ne désignaient plus les mêmes endroits ; à partir de sa publication, les étapes 19 à 138
-- suivent la numérotation ci-dessus (lire l'entonnoir sur une période qui commence après elle).
-- Découpe en deux entonnoirs : Roblox limite un entonnoir à 100 étapes (et un jeu à 10 entonnoirs), table « Steps per
-- funnel » de https://create.roblox.com/docs/production/analytics/event-types, et la suite 1 à 138 la dépasse. Les
-- étapes 1 à 66 (jusqu'à l'Usine) restent l'entonnoir d'onboarding, numéros inchangés ; les mondes suivants (Jungle,
-- Glace, Volcan : 72 étapes) forment un second entonnoir, `ENTONNOIR_SUITE`, qui repart de 1 (`entonnoirEtape`).
-- Les « étapes » ailleurs dans ce module (suivi, sauvegarde) restent les numéros globaux 1 à 138.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mondes = require(ReplicatedStorage.Partage.Mondes)
-- Morts : regroupées par étape (dernier checkpoint validé). Au plus un envoi par joueur et par étape et par session,
-- plus un à son départ ; les morts d'une étape rejouée (« Recommencer ») ne repartent donc pas, sauf celles du départ.

export type Suivi = {
	franchies: { [number]: boolean }, -- étapes de l'entonnoir déjà envoyées
	etape: number?, -- étape des morts en attente
	morts: number, -- morts en attente à cette étape
	envoyees: { [number]: boolean }, -- étapes dont les morts sont déjà parties
}

export type Envoi = { etape: number, morts: number }

-- Ce que `dejaAtteinte` lit de la sauvegarde (jamais modifiée).
export type DonneesLues = {
	monde: string?, -- absent : lu comme le tuto ou la tour d'après les records, comme avant les mondes
	etape: number,
	tutoFini: boolean,
	meilleureHauteur: number,
	meilleurTempsAscension: number,
}

local Mesures = {}

Mesures.ARRIVEE_EN_JEU = 1

function Mesures.etapeCheckpoint(numero: number): number
	return Mesures.ARRIVEE_EN_JEU + numero
end

function Mesures.etapePied(nbEtapes: number): number
	return Mesures.etapeCheckpoint(nbEtapes) + 1
end

function Mesures.etapeSommet(nbEtapes: number): number
	return Mesures.etapePied(nbEtapes) + 1
end

-- Les mondes qui suivent la tour, dans l'ordre : leurs checkpoints 1..nbEtapes se suivent après le sommet.
local function mondesApresTour(): { Mondes.Monde }
	local tour = Mondes.obtenir("tour") :: Mondes.Monde
	local apres = {}
	for _, monde in Mondes.liste() do
		if monde.numero > tour.numero then
			table.insert(apres, monde)
		end
	end
	return apres
end

--- L'étape de l'entonnoir d'un checkpoint de ce monde, ou nil s'il n'en a pas : tuto, ses checkpoints ; tour, le pied
--- (0) et le sommet (son dernier) seulement ; mondes suivants, leurs checkpoints 1..nbEtapes, à la suite du sommet (le
--- départ d'un monde est l'arrivée du précédent). `nbEtapesTuto` : Reglages.NB_ETAPES.
function Mesures.etapeMonde(idMonde: string, numero: number, nbEtapesTuto: number): number?
	if idMonde == "tuto" then
		return Mesures.etapeCheckpoint(numero)
	elseif idMonde == "tour" then
		local tour = Mondes.obtenir("tour") :: Mondes.Monde
		return if numero == 0
			then Mesures.etapePied(nbEtapesTuto)
			elseif numero == tour.nbEtapes then Mesures.etapeSommet(nbEtapesTuto)
			else nil
	end
	local etape = Mesures.etapeSommet(nbEtapesTuto)
	for _, monde in mondesApresTour() do
		if monde.id == idMonde then
			return if numero >= 1 and numero <= monde.nbEtapes then etape + numero else nil
		end
		etape += monde.nbEtapes
	end
	return nil
end

--- Le monde et le checkpoint d'une étape de l'entonnoir d'après le sommet, ou nil (étape du tuto ou de la tour, ou
--- au-delà du dernier monde). L'inverse d'`etapeMonde`, pour nommer l'étape dans le tableau de bord.
function Mesures.etapeVersMonde(etape: number, nbEtapesTuto: number): (Mondes.Monde?, number?)
	local reste = etape - Mesures.etapeSommet(nbEtapesTuto)
	for _, monde in mondesApresTour() do
		if reste >= 1 and reste <= monde.nbEtapes then
			return monde, reste
		end
		reste -= monde.nbEtapes
	end
	return nil, nil
end

Mesures.ETAPES_MAX_ENTONNOIR = 100 -- limite Roblox : étapes par entonnoir
Mesures.ENTONNOIR_SUITE = "MondesApresUsine" -- nom du second entonnoir (Jungle et suivants)
local DERNIER_MONDE_PREMIER = "usine" -- le premier entonnoir s'arrête à la dernière étape de ce monde

--- La dernière étape globale du premier entonnoir (onboarding) : le dernier checkpoint de l'Usine (66).
function Mesures.derniereEtapePremier(nbEtapesTuto: number): number
	local usine = Mondes.obtenir(DERNIER_MONDE_PREMIER) :: Mondes.Monde
	return Mesures.etapeMonde(usine.id, usine.nbEtapes, nbEtapesTuto) :: number
end

--- L'entonnoir et le numéro d'une étape globale : nil et la même étape pour l'onboarding (1 à 66), `ENTONNOIR_SUITE` et
--- le rang depuis la Jungle (1 à 72) au-delà.
function Mesures.entonnoirEtape(etape: number, nbEtapesTuto: number): (string?, number)
	local derniere = Mesures.derniereEtapePremier(nbEtapesTuto)
	if etape <= derniere then
		return nil, etape
	end
	return Mesures.ENTONNOIR_SUITE, etape - derniere
end

function Mesures.nouveauSuivi(): Suivi
	return { franchies = {}, etape = nil, morts = 0, envoyees = {} }
end

--- Ce joueur est-il mesuré ? Jamais un testeur, même à pied (son étape sauvegardée a pu être atteinte en vol dans une
--- partie précédente), ni une course où l'on a volé.
function Mesures.estMesure(testeurs: { [number]: boolean }, identifiant: number, vol: boolean): boolean
	return not vol and testeurs[identifiant] ~= true
end

--- Cette étape de l'entonnoir est-elle à envoyer ? Vrai une seule fois par suivi.
function Mesures.franchir(suivi: Suivi, etape: number): boolean
	if suivi.franchies[etape] then
		return false
	end
	suivi.franchies[etape] = true
	return true
end

--- La plus haute étape de l'entonnoir que la sauvegarde prouve. Envoyée au chargement, elle évite qu'un joueur déjà
--- avancé avant les mesures passe pour un abandon à l'arrivée (Roblox tient pour faites les étapes sautées, et ignore
--- les répétées).
--- `anciensRecordsTour` n'est pas lu : les records d'une tour remplacée (Reglages.VERSION_TOUR) ne prouvent rien sur
--- l'actuelle, et les étapes déjà envoyées pour l'ancienne restent acquises chez Roblox.
--- Un joueur dans un monde après la tour en est à son checkpoint (au sommet s'il est au départ) ; dans la tour, au
--- moins au pied.
function Mesures.dejaAtteinte(donnees: DonneesLues, nbEtapes: number): number
	local monde = Mondes.obtenir(donnees.monde)
	local tour = Mondes.obtenir("tour") :: Mondes.Monde
	if monde and monde.numero > tour.numero then
		return Mesures.etapeMonde(monde.id, donnees.etape, nbEtapes) or Mesures.etapeSommet(nbEtapes)
	elseif donnees.meilleurTempsAscension > 0 then
		return Mesures.etapeSommet(nbEtapes)
	elseif donnees.meilleureHauteur > 0 or monde == tour then
		return Mesures.etapePied(nbEtapes)
	end
	return Mesures.etapeCheckpoint(if donnees.tutoFini then nbEtapes else donnees.etape)
end

--- Les morts en attente, remises à zéro ; nil s'il n'y en a pas.
function Mesures.partir(suivi: Suivi): Envoi?
	local etape, morts = suivi.etape, suivi.morts
	suivi.etape, suivi.morts = nil, 0
	return if etape ~= nil and morts > 0 then { etape = etape, morts = morts } else nil
end

--- Le joueur est maintenant à cette étape : les morts d'une autre sont à envoyer, si elles ne l'ont pas déjà été.
function Mesures.changerEtape(suivi: Suivi, etape: number): Envoi?
	if suivi.etape == etape then
		return nil
	end
	local envoi = Mesures.partir(suivi)
	suivi.etape = etape
	if envoi == nil or suivi.envoyees[envoi.etape] then
		return nil
	end
	suivi.envoyees[envoi.etape] = true
	return envoi
end

--- Une mort à cette étape. Rend l'envoi des morts d'une étape quittée sans checkpoint (« Recommencer »), ou nil.
function Mesures.mort(suivi: Suivi, etape: number): Envoi?
	local envoi = Mesures.changerEtape(suivi, etape)
	suivi.morts += 1
	return envoi
end

--- Valeur du champ personnalisé d'une mort : l'étape, sur deux chiffres pour que le tableau de bord la trie.
function Mesures.libelleEtape(etape: number): string
	return string.format("Etape %02d", etape)
end

return Mesures
