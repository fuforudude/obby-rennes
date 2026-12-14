--!strict
-- Les obstacles des nouveaux mondes (spec 2026-12-14-agrandissement-vague1, critères 7 à 12), en fonctions pures :
-- lecture des attributs posés par la carte, et position / rotation / état à l'instant t (heure serveur,
-- `workspace:GetServerTimeNow()`). Les mêmes fonctions servent au client (il anime chaque image), au serveur (il juge)
-- et aux contrôles de carte (fenêtres de passage) : tous voient le même obstacle au même instant.
-- Contrat complet (tags, attributs, unités, bornes, exemples) : docs/contrats-mondes.md.
--
-- Tags (CollectionService), chacun sur une BasePart ancrée posée au repos (sa pose « à l'instant Decalage ») ; ses
-- BasePart enfants suivent le même déplacement rigide :
--   Helice           tourne sur elle-même autour de la verticale passant par son centre.
--                    Vitesse (degrés/s, signe = sens : positif = anti-horaire vu de dessus ; facultatif), Decalage (s).
--   PlateformeMobile va-et-vient de sa pose à pose + Deplacement, en douceur (sinusoïde).
--                    Deplacement (Vector3, studs, obligatoire), Periode (s, aller-retour ; facultatif), Decalage (s).
--   TapisRoulant     entraîne le joueur posé dessus. Direction (Vector3, ramenée à l'horizontale ; obligatoire),
--                    Vitesse (studs/s, facultatif).
--   Vent             zone traversable (CanCollide false) qui pousse le joueur qui la traverse. Direction (Vector3,
--                    ramenée à l'horizontale ; obligatoire), Vitesse (studs/s, facultatif).
--   BlocRythme       présent, clignote, disparaît, revient, en boucle. Periode (s), DureeAbsence (s), Decalage (s :
--                    l'instant où il disparaît), tous facultatifs ; le clignotement dure Reglages.BLOC_CLIGNOTEMENT.
--   Marteau          balancier qui balaie le passage et pousse (comme les poussoirs), sans tuer. Pivot (Vector3
--                    absolu), Axe (Vector3, ramené à l'unité), Amplitude (degrés, ]0, 180]), Periode (s) obligatoires ;
--                    Decalage (s), Poussee (studs/s, plafonnée par Reglages.PIEGE_POUSSEE_MAX) facultatifs.
-- Variante « s'effondre quand on marche dessus » : le tag existant Effondrable (src/partage/Pieges.luau), inchangé.
--
-- Lecture des attributs, même règle que Pieges.luau : un attribut facultatif absent prend la valeur par défaut ;
-- présent mais absurde (pas un nombre, NaN, 0, négatif, hors bornes), l'obstacle est refusé (nil) : une carte mal
-- réglée se signale, elle ne se devine pas. Seule la poussée du marteau est plafonnée au lieu d'être refusée, comme
-- celle des poussoirs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Horaires = require(ReplicatedStorage.Partage.Horaires)
local Pieges = require(ReplicatedStorage.Partage.Pieges)
local Reglages = require(ReplicatedStorage.Partage.Reglages)

export type ParametresHelice = {
	vitesse: number, -- degrés/s, signée (positif = anti-horaire vu de dessus)
	decalage: number, -- instant où l'hélice est à sa pose
}

export type ParametresPlateforme = {
	deplacement: Vector3, -- de la pose à l'autre bout, en studs
	periode: number, -- un aller-retour complet, en secondes
	decalage: number, -- instant où elle est à sa pose
}

export type ParametresPoussant = {
	direction: Vector3, -- unitaire et horizontale
	vitesse: number, -- studs/s
}

export type ParametresBloc = {
	periode: number, -- un cycle complet, en secondes
	absence: number, -- temps disparu, en secondes
	clignotement: number, -- temps de clignotement juste avant de disparaître, en secondes
	decalage: number, -- instant où il disparaît
}

export type ParametresMarteau = {
	pivot: Vector3,
	axe: Vector3, -- unitaire
	amplitude: number, -- degrés, de part et d'autre de la pose
	periode: number, -- un aller-retour complet, en secondes
	decalage: number, -- instant où il est à sa pose et part vers l'angle positif
	poussee: number, -- vitesse horizontale imposée au joueur touché, en studs/s
}

export type EtatBloc = "present" | "clignote" | "absent"

-- Valeurs par défaut et bornes, prises dans Reglages par `defauts()` ; les tests passent les leurs.
export type Defauts = {
	heliceVitesse: number,
	heliceVitesseMax: number,
	plateformePeriode: number,
	plateformeVitesseMax: number,
	tapisVitesse: number,
	tapisVitesseMax: number,
	ventVitesse: number,
	ventVitesseMax: number,
	blocPeriode: number,
	blocAbsence: number,
	blocClignotement: number,
	marteauPoussee: number,
	marteauPousseeMax: number,
}

local function fini(x: any): boolean
	return type(x) == "number" and x == x and x > -math.huge and x < math.huge
end

--- Un nombre fini > 0, la valeur par défaut s'il est absent, nil s'il est absurde.
local function positif(valeur: any, defaut: number): number?
	if valeur == nil then
		return defaut
	end
	return if fini(valeur) and valeur > 0 then valeur else nil
end

--- Un nombre fini (le décalage), 0 s'il est absent, nil s'il est absurde.
local function decalageDe(valeur: any): number?
	if valeur == nil then
		return 0
	end
	return if fini(valeur) then valeur else nil
end

--- Une direction horizontale unitaire, ou nil (pas un Vector3, nulle, verticale, abîmée).
local function horizontale(valeur: any): Vector3?
	if typeof(valeur) ~= "Vector3" then
		return nil
	end
	local plat = Vector3.new((valeur :: Vector3).X, 0, (valeur :: Vector3).Z)
	if not fini(plat.Magnitude) or plat.Magnitude < 1e-4 then
		return nil
	end
	return plat.Unit
end

local ObstaclesMondes = {}

ObstaclesMondes.TAG_HELICE = "Helice"
ObstaclesMondes.TAG_PLATEFORME = "PlateformeMobile"
ObstaclesMondes.TAG_TAPIS = "TapisRoulant"
ObstaclesMondes.TAG_VENT = "Vent"
ObstaclesMondes.TAG_BLOC = "BlocRythme"
ObstaclesMondes.TAG_MARTEAU = "Marteau"

-- Bloc qui clignote : part de la transparence perdue pendant les temps « éteints » (0 rien, 1 invisible).
ObstaclesMondes.ESTOMPE_CLIGNOTEMENT = 0.6

--- Les défauts et bornes du jeu (Reglages). C'est LA table que passent le service, le client et les contrôles.
function ObstaclesMondes.defauts(): Defauts
	return {
		heliceVitesse = Reglages.HELICE_VITESSE,
		heliceVitesseMax = Reglages.HELICE_VITESSE_MAX,
		plateformePeriode = Reglages.PLATEFORME_PERIODE,
		plateformeVitesseMax = Reglages.PLATEFORME_VITESSE_MAX,
		tapisVitesse = Reglages.TAPIS_VITESSE,
		tapisVitesseMax = Reglages.TAPIS_VITESSE_MAX,
		ventVitesse = Reglages.VENT_VITESSE,
		ventVitesseMax = Reglages.VENT_VITESSE_MAX,
		blocPeriode = Reglages.BLOC_PERIODE,
		blocAbsence = Reglages.BLOC_ABSENCE,
		blocClignotement = Reglages.BLOC_CLIGNOTEMENT,
		marteauPoussee = Reglages.PIEGE_POUSSEE,
		marteauPousseeMax = Reglages.PIEGE_POUSSEE_MAX,
	}
end

-- Hélice ---------------------------------------------------------------------------------------------------------

function ObstaclesMondes.heliceDepuisAttributs(attributs: { [string]: any }, d: Defauts): ParametresHelice?
	local vitesse = attributs.Vitesse
	if vitesse == nil then
		vitesse = d.heliceVitesse
	end
	local decalage = decalageDe(attributs.Decalage)
	if not fini(vitesse) or vitesse == 0 or math.abs(vitesse) > d.heliceVitesseMax or decalage == nil then
		return nil
	end
	return { vitesse = vitesse, decalage = decalage :: number }
end

--- L'angle de l'hélice à l'instant t, en degrés dans [0, 360) : 0 à l'instant Decalage (sa pose).
function ObstaclesMondes.angleHelice(t: number, p: ParametresHelice): number
	return (p.vitesse * (t - p.decalage)) % 360
end

--- Où est l'hélice à l'instant t : sa pose tournée autour de la verticale passant par son centre.
function ObstaclesMondes.poseHelice(pose: CFrame, t: number, p: ParametresHelice): CFrame
	return CFrame.new(pose.Position) * CFrame.Angles(0, math.rad(ObstaclesMondes.angleHelice(t, p)), 0) * pose.Rotation
end

--- Sa vitesse angulaire (rad/s, autour de la verticale), constante : de quoi emporter le joueur posé dessus.
function ObstaclesMondes.vitesseAngulaireHelice(p: ParametresHelice): Vector3
	return Vector3.new(0, math.rad(p.vitesse), 0)
end

--- Le rayon de l'hélice (studs) : la demi-diagonale horizontale de sa taille, la distance de son centre au point le
--- plus éloigné qui tourne. Borné par Reglages.HELICE_RAYON_MAX pour rester sous la surveillance anti-triche.
function ObstaclesMondes.rayonHelice(taille: Vector3): number
	return Vector3.new(taille.X, 0, taille.Z).Magnitude / 2
end

--- Transport par script (repli, voir Reglages.TRANSPORT_SCRIPT_*) : où mettre le joueur posé sur une pièce qui vient
--- de passer de `ancienne` à `nouvelle`. Il suit le déplacement rigide de la pièce (translation et rotation autour de
--- son centre) : il garde sa place et son orientation par rapport à elle.
function ObstaclesMondes.emporter(ancienne: CFrame, nouvelle: CFrame, joueur: CFrame): CFrame
	return nouvelle * ancienne:ToObjectSpace(joueur)
end

-- Plateforme mobile ----------------------------------------------------------------------------------------------

function ObstaclesMondes.plateformeDepuisAttributs(attributs: { [string]: any }, d: Defauts): ParametresPlateforme?
	local deplacement = attributs.Deplacement
	local periode = positif(attributs.Periode, d.plateformePeriode)
	local decalage = decalageDe(attributs.Decalage)
	if typeof(deplacement) ~= "Vector3" or periode == nil or decalage == nil then
		return nil
	end
	local longueur = (deplacement :: Vector3).Magnitude
	-- Vitesse de pointe de la sinusoïde : longueur × π / période (au milieu du trajet).
	if not fini(longueur) or longueur < 1e-4 or longueur * math.pi / periode > d.plateformeVitesseMax then
		return nil
	end
	return { deplacement = deplacement :: Vector3, periode = periode :: number, decalage = decalage :: number }
end

--- Où en est la plateforme à l'instant t : 0 à sa pose, 1 à l'autre bout ; douce aux deux bouts (pas d'à-coup).
function ObstaclesMondes.fractionPlateforme(t: number, p: ParametresPlateforme): number
	local phase = ((t - p.decalage) % p.periode) / p.periode
	return (1 - math.cos(2 * math.pi * phase)) / 2
end

function ObstaclesMondes.posePlateforme(pose: CFrame, t: number, p: ParametresPlateforme): CFrame
	return pose + p.deplacement * ObstaclesMondes.fractionPlateforme(t, p)
end

--- Sa vitesse à l'instant t (studs/s) : la dérivée de `posePlateforme`, de quoi emporter le joueur posé dessus.
function ObstaclesMondes.vitessePlateforme(t: number, p: ParametresPlateforme): Vector3
	local phase = ((t - p.decalage) % p.periode) / p.periode
	return p.deplacement * (math.pi / p.periode * math.sin(2 * math.pi * phase))
end

-- Tapis roulant et vent ------------------------------------------------------------------------------------------

local function poussant(attributs: { [string]: any }, defaut: number, maximum: number): ParametresPoussant?
	local direction = horizontale(attributs.Direction)
	local vitesse = positif(attributs.Vitesse, defaut)
	if direction == nil or vitesse == nil or vitesse > maximum then
		return nil
	end
	return { direction = direction :: Vector3, vitesse = vitesse :: number }
end

--- Tapis roulant : la vitesse qu'il donne au joueur posé dessus est direction × vitesse.
function ObstaclesMondes.tapisDepuisAttributs(attributs: { [string]: any }, d: Defauts): ParametresPoussant?
	return poussant(attributs, d.tapisVitesse, d.tapisVitesseMax)
end

--- Vent : la vitesse horizontale qu'il ajoute au joueur dans la zone est direction × vitesse.
function ObstaclesMondes.ventDepuisAttributs(attributs: { [string]: any }, d: Defauts): ParametresPoussant?
	return poussant(attributs, d.ventVitesse, d.ventVitesseMax)
end

-- Bloc qui disparaît ---------------------------------------------------------------------------------------------

function ObstaclesMondes.blocDepuisAttributs(attributs: { [string]: any }, d: Defauts): ParametresBloc?
	local periode = positif(attributs.Periode, d.blocPeriode)
	local absence = positif(attributs.DureeAbsence, d.blocAbsence)
	local decalage = decalageDe(attributs.Decalage)
	if periode == nil or absence == nil or decalage == nil then
		return nil
	end
	-- Le clignotement et l'absence tiennent dans la période (sinon il clignoterait pendant qu'il est absent).
	if not Horaires.valide(periode, d.blocClignotement, absence) or absence + d.blocClignotement >= periode then
		return nil
	end
	return {
		periode = periode :: number,
		absence = absence :: number,
		clignotement = d.blocClignotement,
		decalage = decalage :: number,
	}
end

--- L'état du bloc à l'instant t et la progression (0 à 1) dans cet état : « absent » pendant `absence` à partir de
--- Decalage, « clignote » pendant les `clignotement` secondes qui précèdent, « present » le reste (progression 0).
--- Même cycle que les événements de la ville (Horaires.etat) : l'absence est le « danger », le clignotement le préavis.
function ObstaclesMondes.etatBloc(t: number, p: ParametresBloc): (EtatBloc, number)
	local etat, progression = Horaires.etat(t, p.periode, p.decalage, p.clignotement, p.absence)
	if etat == "actif" then
		return "absent", progression
	elseif etat == "preavis" then
		return "clignote", progression
	end
	return "present", 0
end

--- Ce que montre le bloc à l'instant t : solide ou non, et à quel point il est estompé (0 normal, 1 invisible,
--- ESTOMPE_CLIGNOTEMENT pendant les temps « éteints » du clignotement, au rythme de Horaires.preavisAllume). Il reste
--- solide pendant qu'il clignote : seul « absent » se traverse.
function ObstaclesMondes.apparenceBloc(t: number, p: ParametresBloc, frequence: number): (boolean, number)
	local etat, progression = ObstaclesMondes.etatBloc(t, p)
	if etat == "absent" then
		return false, 1
	elseif etat == "clignote" and not Horaires.preavisAllume(progression, p.clignotement, frequence) then
		return true, ObstaclesMondes.ESTOMPE_CLIGNOTEMENT
	end
	return true, 0
end

-- Marteau --------------------------------------------------------------------------------------------------------

function ObstaclesMondes.marteauDepuisAttributs(attributs: { [string]: any }, d: Defauts): ParametresMarteau?
	local pivot, axe = attributs.Pivot, attributs.Axe
	local amplitude, periode = attributs.Amplitude, attributs.Periode
	local decalage = decalageDe(attributs.Decalage)
	local poussee = positif(attributs.Poussee, d.marteauPoussee)
	if typeof(pivot) ~= "Vector3" or typeof(axe) ~= "Vector3" or decalage == nil or poussee == nil then
		return nil
	end
	if
		not fini((pivot :: Vector3).Magnitude)
		or not fini((axe :: Vector3).Magnitude)
		or (axe :: Vector3).Magnitude < 1e-4
	then
		return nil
	end
	if not fini(amplitude) or amplitude <= 0 or amplitude > 180 or not fini(periode) or periode <= 0 then
		return nil
	end
	return {
		pivot = pivot :: Vector3,
		axe = (axe :: Vector3).Unit,
		amplitude = amplitude,
		periode = periode,
		decalage = decalage :: number,
		poussee = math.min(poussee :: number, d.marteauPousseeMax), -- jamais au-dessus du dash : voir PIEGE_POUSSEE_MAX
	}
end

--- L'angle du marteau à l'instant t (degrés) : même sinusoïde que les balanciers de la ville (Horaires.angleBalancier).
function ObstaclesMondes.angleMarteau(t: number, p: ParametresMarteau): number
	return Horaires.angleBalancier(t, p.amplitude, p.periode, p.decalage)
end

--- Où est le marteau à l'instant t : sa pose tournée de `angleMarteau` autour de l'axe passant par le pivot (sens
--- direct : main droite autour de Axe).
function ObstaclesMondes.poseMarteau(pose: CFrame, t: number, p: ParametresMarteau): CFrame
	local rotation = CFrame.fromAxisAngle(p.axe, math.rad(ObstaclesMondes.angleMarteau(t, p)))
	return CFrame.new(p.pivot) * rotation * CFrame.new(-p.pivot) * pose
end

--- Dans quel sens le marteau pousse un joueur touché en `point` à l'instant t : la direction horizontale (unitaire)
--- de la vitesse du marteau en ce point. Au bout de sa course (vitesse nulle), le sens où il repart. nil si le
--- mouvement en ce point n'a rien d'horizontal (point sur l'axe). La poussée elle-même : Pieges.vitesseApresPoussee
--- avec `p.poussee`, le mécanisme des poussoirs.
function ObstaclesMondes.directionPoussee(t: number, p: ParametresMarteau, point: Vector3): Vector3?
	local w = 2 * math.pi / p.periode
	local vitesseAngle = p.amplitude * w * math.cos(w * (t - p.decalage)) -- degrés/s
	if math.abs(vitesseAngle) < 1e-3 * p.amplitude * w then
		-- Au bout de sa course : il repart vers l'angle opposé.
		vitesseAngle = if ObstaclesMondes.angleMarteau(t, p) > 0 then -1 else 1
	end
	local vitesse = (p.axe * vitesseAngle):Cross(point - p.pivot)
	return horizontale(vitesse)
end

--- Le jugement du serveur : le joueur dont le centre est en `point` est-il touché par le marteau, qui est en
--- `courante` (sa pose à l'instant t, `poseMarteau`) avec la demi-taille `demi` ? La boîte est agrandie de `marge`
--- (le corps déborde de son centre, mêmes marges que les pointes). Rend la vitesse horizontale à imposer au joueur
--- (mécanisme des poussoirs, `p.poussee` dans le sens du passage), ou nil s'il n'est pas touché.
function ObstaclesMondes.pousseeMarteau(
	courante: CFrame,
	demi: Vector3,
	t: number,
	p: ParametresMarteau,
	point: Vector3,
	marge: Vector3
): Vector3?
	if not Pieges.dansBoite(courante, demi, point, marge) then
		return nil
	end
	local direction = ObstaclesMondes.directionPoussee(t, p, point)
	if direction == nil then
		return nil
	end
	return Pieges.vitesseApresPoussee(Vector3.zero, direction, p.poussee)
end

return table.freeze(ObstaclesMondes)
