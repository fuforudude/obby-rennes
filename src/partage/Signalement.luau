--!strict
-- La validation d'un « j'ai été touché » signalé par un client, en fonction pure : par un événement (RemoteEvent
-- ToucheParEvenement) ou par le rayon d'un laser (ToucheParLaser). Le service serveur (src/serveur/Evenements.luau)
-- rassemble les données, ce module décide. Rien ici ne lit le jeu.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Horaires = require(ReplicatedStorage.Partage.Horaires)
local Pieges = require(ReplicatedStorage.Partage.Pieges)

export type Raison =
	"trop_souvent"
	| "objet_invalide"
	| "pas_un_evenement"
	| "attributs_invalides"
	| "joueur_mort"
	| "danger_inactif"
	| "trop_loin"
	| "pas_un_laser"
	| "arguments_invalides"
	| "heure_invalide"
	| "rayon_absent"

export type Entree = {
	objetValide: boolean, -- le paramètre est une Instance de la carte, Model ou BasePart
	avecTag: boolean, -- elle porte le tag Evenement
	attributs: { [string]: any }, -- ses attributs (GetAttributes)
	heureServeur: number, -- workspace:GetServerTimeNow(), pour savoir si le danger est actif
	tolerance: number, -- Reglages.EVENEMENT_TOLERANCE
	vivant: boolean, -- le personnage existe et son Humanoid a de la vie
	position: Vector3?, -- la position de sa racine ; nil sans personnage
	posee: Vector3, -- le pivot de l'objet tel que posé dans la carte
	demiTaille: number, -- la demi-diagonale de l'objet
	distanceMax: number, -- Reglages.EVENEMENT_DISTANCE_MAX
}

-- Un contact laser signalé : le client dit où (`position`) et quand (`heure`, son GetServerTimeNow()) son personnage
-- est entré dans le rayon qu'il affiche. Ces deux valeurs viennent du client : non vérifiées, d'où `any`.
export type EntreeLaser = {
	objetValide: boolean, -- le paramètre est une BasePart de la carte
	avecTag: boolean, -- elle porte le tag Laser
	attributs: { [string]: any }, -- ses attributs (GetAttributes)
	rotation: CFrame, -- sa rotation (le serveur ne déplace jamais la pièce)
	demi: Vector3, -- sa demi-taille
	position: any, -- signalée par le client
	heure: any, -- signalée par le client
	heureServeur: number, -- workspace:GetServerTimeNow() à la réception
	vivant: boolean,
	positionServeur: Vector3?, -- la racine du personnage telle que le serveur la voit ; nil sans personnage
	marge: Vector3, -- les marges du contact (le corps déborde de son centre)
	toleranceHeure: number, -- Reglages.LASER_TOLERANCE_HEURE
	ecartPosition: number, -- Reglages.LASER_ECART_POSITION
	toleranceRayon: number, -- Reglages.LASER_TOLERANCE_RAYON
}

local function fini(x: any): boolean
	return type(x) == "number" and x == x and x > -math.huge and x < math.huge
end

local Signalement = {}

--- Distance d'un point à un segment [a, b].
function Signalement.distanceAuSegment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local longueur2 = ab:Dot(ab)
	if longueur2 < 1e-9 then
		return (p - a).Magnitude
	end
	local u = math.clamp((p - a):Dot(ab) / longueur2, 0, 1)
	return (p - (a + ab * u)).Magnitude
end

--- Ce joueur signale-t-il trop vite ? (Utilisé par `traiter`, seul endroit qui contrôle la cadence.)
function Signalement.tropSouvent(instant: number, dernierSignalement: number?, delaiMin: number): boolean
	return dernierSignalement ~= nil and instant - dernierSignalement < delaiMin
end

--- Accepte ou refuse un signalement. Rend `true`, ou `false` et la raison du refus (à journaliser si utile).
--- Ne contrôle pas la cadence (c'est `traiter`). L'ordre des vérifications va du moins cher au plus cher.
function Signalement.valider(e: Entree): (boolean, Raison?)
	if not e.objetValide then
		return false, "objet_invalide"
	end
	if not e.avecTag then
		return false, "pas_un_evenement"
	end
	local params = Horaires.depuisAttributs(e.attributs)
	if not params then
		return false, "attributs_invalides"
	end
	local position = e.position
	if not e.vivant or not position then
		return false, "joueur_mort"
	end
	if not Horaires.actifAutour(e.heureServeur, params.periode, params.decalage, params.duree, e.tolerance) then
		return false, "danger_inactif"
	end

	-- Trajectoire telle que posée dans la carte : le segment du passage, ou la colonne de la chute.
	local distance
	if params.type == "Passage" then
		distance = Signalement.distanceAuSegment(position, params.depart :: Vector3, params.arrivee :: Vector3)
	else
		distance =
			Signalement.distanceAuSegment(position, e.posee, e.posee + Vector3.new(0, params.hauteur :: number, 0))
	end
	if distance > e.distanceMax + e.demiTaille then
		return false, "trop_loin"
	end
	return true, nil
end

--- Le point d'entrée du service : contrôle la cadence, note l'heure, puis valide.
--- `derniers` : l'heure du dernier signalement de chaque clé (le joueur), table qui vit entre les appels.
--- L'heure est notée dès que la cadence est passée, que la validation accepte ou non : un client qui spamme des
--- signalements invalides reste limité à un par `delai`. Un refus de cadence ne repousse pas l'heure notée.
--- `entree` est une fonction, appelée seulement si la cadence passe : les rafales sont écartées avant de rassembler
--- quoi que ce soit dans le jeu.
function Signalement.traiter(
	derniers: { [any]: number },
	cle: any,
	instant: number,
	delai: number,
	entree: () -> Entree
): (boolean, Raison?)
	if Signalement.tropSouvent(instant, derniers[cle], delai) then
		return false, "trop_souvent"
	end
	derniers[cle] = instant
	return Signalement.valider(entree())
end

--- Accepte ou refuse un contact laser signalé. Ce n'est pas un anti-triche : un client qui ne signale pas ne meurt
--- pas (accepté par l'utilisateur, rien à y gagner). On vérifie seulement que la mort est plausible : le joueur est
--- vivant, la position signalée est proche de celle que le serveur connaît (en retard de la latence), l'heure
--- signalée proche de la sienne, et le rayon, recalculé à cette heure, touche bien cette position.
function Signalement.validerLaser(e: EntreeLaser): (boolean, Raison?)
	if not e.objetValide then
		return false, "objet_invalide"
	end
	if not e.avecTag then
		return false, "pas_un_laser"
	end
	local params = Pieges.laserDepuisAttributs(e.attributs)
	if not params then
		return false, "attributs_invalides"
	end
	local position, heure = e.position, e.heure
	if
		typeof(position) ~= "Vector3"
		or not fini(position.X)
		or not fini(position.Y)
		or not fini(position.Z)
		or not fini(heure)
	then
		return false, "arguments_invalides"
	end
	local positionServeur = e.positionServeur
	if not e.vivant or not positionServeur then
		return false, "joueur_mort"
	end
	if math.abs(heure - e.heureServeur) > e.toleranceHeure then
		return false, "heure_invalide"
	end
	if (position - positionServeur).Magnitude > e.ecartPosition then
		return false, "trop_loin"
	end
	local pose = CFrame.new(Pieges.positionLaser(heure, params)) * e.rotation
	local marge = e.marge + Vector3.new(e.toleranceRayon, e.toleranceRayon, e.toleranceRayon)
	if not Pieges.dansBoite(pose, e.demi, position, marge) then
		return false, "rayon_absent"
	end
	return true, nil
end

--- Le point d'entrée du service pour un laser : même cadence que `traiter`, puis `validerLaser`.
function Signalement.traiterLaser(
	derniers: { [any]: number },
	cle: any,
	instant: number,
	delai: number,
	entree: () -> EntreeLaser
): (boolean, Raison?)
	if Signalement.tropSouvent(instant, derniers[cle], delai) then
		return false, "trop_souvent"
	end
	derniers[cle] = instant
	return Signalement.validerLaser(entree())
end

return table.freeze(Signalement)
