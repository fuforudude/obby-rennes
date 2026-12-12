--!strict
-- Ce que l'interface affiche, en fonctions pures (testées) : l'étape, le chrono, le résumé de l'écran de transition de
-- la fin du tuto, et pour l'ascension : les capacités à montrer, l'annonce d'un déblocage et la hauteur. Aucune phrase
-- française ici : elles sont dans src/client/Interface/Textes.luau ; ce module ne rend que des nombres mis en forme,
-- des noms de touche et des états. La mise en forme d'une hauteur (« 182 m ») appartient à Ascension.formaterHauteur : l'appelant la passe en
-- paramètre (`formater`), ce qui garde ce module sans dépendance et testable.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Regles = require(ReplicatedStorage.Partage.Regles)

export type ResumeArrivee = {
	temps: string, -- « 1:23.46 »
	nouveauRecord: boolean,
}

-- Les capacités de déplacement (mêmes noms que src/partage/Capacites.luau).
export type Capacite = "course" | "doubleSaut" | "dash"

export type IconeCapacite = {
	capacite: Capacite,
	disponible: boolean, -- false : consommée (double saut ou dash déjà utilisé), revient au contact du sol
}

export type Annonce = {
	capacite: Capacite,
	touche: string?, -- « Maj », « Espace », « A » ; absent sur mobile (on parle alors du bouton)
}

--- L'état d'ascension envoyé par le serveur (remote EtatAscension).
export type EtatAscension = {
	enAscension: boolean,
	hauteur: number, -- studs
	debut: number?, -- horloge du serveur ; absent hors tentative
}

local ORDRE_CAPACITES: { Capacite } = { "course", "doubleSaut", "dash" }
-- Les touches clavier de chaque capacité (le dash est sur la touche marquée A, soit KeyCode.Q).
local TOUCHES: { [Capacite]: string } = { course = "Maj", doubleSaut = "Espace", dash = "A" }

local Affichage = {}

--- « 7/15 » : le numéro de l'étape sur le total, toujours entre 0 et le total.
function Affichage.etape(numero: number, total: number): string
	return `{math.clamp(math.floor(numero), 0, total)}/{total}`
end

--- Le chrono : depuis `debut` (horloge du serveur) en course, sinon le dernier temps de la course finie, sinon zéro.
function Affichage.chrono(debut: number?, maintenant: number, dernierTemps: number?): string
	if debut then
		return Regles.formaterTemps(maintenant - debut)
	end
	return Regles.formaterTemps(dernierTemps or 0)
end

--- L'entrée « Passer l'étape » du menu n'existe que si le produit est créé et qu'il reste une étape à passer.
function Affichage.passerVisible(produit: number, etape: number, total: number): boolean
	return produit ~= 0 and etape < total
end

--- Résumé de l'écran de transition : le temps du tuto, mis en forme, et s'il bat le record.
function Affichage.arrivee(temps: number, record: boolean): ResumeArrivee
	return { temps = Regles.formaterTemps(temps), nouveauRecord = record }
end

--- Une capacité reconnue (ou `nil` pour toute autre valeur : une donnée reçue du réseau n'est jamais crue).
function Affichage.capacite(valeur: any): Capacite?
	if type(valeur) ~= "string" then
		return nil
	end
	for _, capacite: Capacite in ORDRE_CAPACITES do
		if capacite == valeur then
			return capacite
		end
	end
	return nil
end

--- Les capacités à montrer, dans l'ordre course, double saut, dash : seulement les débloquées (`capacites` vient de
--- EtatCourse). `doubleSautPret` et `dashPret` viennent des attributs du joueur posés par le contrôleur des capacités ;
--- absents (`nil`), la capacité est montrée disponible. La course ne se consomme jamais.
function Affichage.icones(capacites: any, doubleSautPret: boolean?, dashPret: boolean?): { IconeCapacite }
	local resultat: { IconeCapacite } = {}
	if type(capacites) ~= "table" then
		return resultat
	end
	for _, capacite: Capacite in ORDRE_CAPACITES do
		if capacites[capacite] == true then
			local consommee = (capacite == "doubleSaut" and doubleSautPret == false)
				or (capacite == "dash" and dashPret == false)
			table.insert(resultat, { capacite = capacite, disponible = not consommee })
		end
	end
	return resultat
end

--- L'annonce d'un déblocage : la capacité et la touche (rien sur mobile, où l'on parle du bouton). `nil` si la
--- capacité reçue n'existe pas.
function Affichage.annonce(capacite: any, tactile: boolean): Annonce?
	local connue: Capacite? = Affichage.capacite(capacite)
	if not connue then
		return nil
	end
	return { capacite = connue, touche = if tactile then nil else TOUCHES[connue] }
end

--- Ce que dit l'affichage du sommet : le temps de la montée (absent si le serveur ne l'envoie pas) et le statut.
export type ResumeSommet = {
	temps: string?, -- « 1:23.46 »
	statut: "record" | "nonClasse" | nil, -- rien : classé, sans record
}

--- L'affichage au sommet, d'après l'état reçu du serveur : `duree` (secondes de la montée, `nil` ou valeur abîmée :
--- pas de temps), `record` (recordSommet), `classable`. Un record est toujours classé ; sinon « non classé » si la
--- tentative ne l'était pas.
function Affichage.sommet(duree: any, record: boolean, classable: boolean): ResumeSommet
	local temps: string? = nil
	if type(duree) == "number" and duree > 0 and duree < math.huge then -- NaN échoue aussi `duree > 0`
		temps = Regles.formaterTemps(duree)
	end
	local statut: "record" | "nonClasse" | nil = if record then "record" elseif not classable then "nonClasse" else nil
	return { temps = temps, statut = statut }
end

--- La hauteur du joueur, mise en forme par `formater` (Ascension.formaterHauteur) ; jamais négative.
function Affichage.hauteur(hauteur: number, formater: (number) -> string): string
	return formater(math.max(0, hauteur))
end

return Affichage
