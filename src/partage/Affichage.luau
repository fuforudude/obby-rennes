--!strict
-- Ce que l'interface affiche, en fonctions pures (testées) : l'étape (celle du tuto, et celle d'un monde « Ciel · 4/12 »),
-- le chrono, le résumé de la fin d'un monde (bandeau et écran de transition), et pour l'ascension : les capacités à
-- montrer, l'annonce d'un déblocage et la hauteur. Aucune phrase
-- française ici : elles sont dans src/client/Interface/Textes.luau ; ce module ne rend que des nombres mis en forme,
-- des noms de touche et des états. La mise en forme d'une hauteur (« 182 m ») appartient à Ascension.formaterHauteur : l'appelant la passe en
-- paramètre (`formater`), ce qui garde ce module sans dépendance et testable.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mondes = require(ReplicatedStorage.Partage.Mondes)
local Regles = require(ReplicatedStorage.Partage.Regles)

-- Ce que montre le HUD dans un monde « parcours » : son nom et « 4/12 » (Textes.etapeMonde les assemble).
export type EtapeMonde = {
	nom: string,
	etape: string,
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

--- L'entrée « Passer l'étape » du menu n'existe que si le produit est créé et que le serveur accepterait l'achat : c'est
--- la règle `Regles.peutPasserEtape` (monde de type parcours, arrivée pas atteinte), lue sur l'identifiant du monde
--- (attribut `Monde`, absent = le tuto) et l'étape du joueur.
function Affichage.passerVisible(produit: number, idMonde: any, etape: number): boolean
	if produit == 0 then
		return false
	end
	local donnees = Regles.donneesNeuves()
	donnees.monde = if Mondes.obtenir(idMonde) then idMonde else donnees.monde
	donnees.etape = etape
	return Regles.peutPasserEtape(donnees)
end

--- « Recommencer ce monde » demande une seconde confirmation dès qu'il y a une progression à perdre : le chrono du monde
--- tourne (`DebutMonde` présent), ou l'étape dépasse le départ. Sinon (au départ, chrono arrêté) un seul appui suffit.
function Affichage.recommencerDemandeConfirmation(debutMonde: any, etape: number): boolean
	return Affichage.debutMonde(debutMonde) ~= nil or etape > 0
end

--- Le HUD d'un monde « parcours » (« Ciel », « 4/12 ») ; `nil` pour la tour (hauteur et chrono à la place), pour un
--- identifiant inconnu et pour tout ce qui n'est pas une chaîne. `etape` vient d'un attribut du joueur : absent ou
--- abîmé (pas un nombre, NaN), il vaut 0 ; hors bornes, il est ramené entre 0 et le dernier checkpoint du monde.
function Affichage.etapeMonde(id: any, etape: any): EtapeMonde?
	local monde = Mondes.obtenir(id)
	if not monde or monde.type ~= "parcours" then
		return nil
	end
	local numero = if type(etape) == "number" and etape == etape then etape else 0
	return { nom = monde.nom, etape = Affichage.etape(numero, monde.nbEtapes) }
end

--- Le début du chrono du monde, lu sur l'attribut `DebutMonde` du joueur : `nil` (chrono arrêté) s'il est absent ou
--- abîmé (pas un nombre fini).
function Affichage.debutMonde(valeur: any): number?
	if type(valeur) == "number" and math.abs(valeur) < math.huge then -- NaN échoue aussi la comparaison
		return valeur
	end
	return nil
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

--- Ce que disent le bandeau et la transition à la fin d'un monde.
export type ResumeFinMonde = {
	monde: Mondes.Monde, -- le monde terminé
	secondes: number?, -- son temps ; absent si le serveur n'en envoie pas de valide
	temps: string?, -- « 1:23.46 »
	statut: "record" | "nonClasse" | nil, -- rien : classé, sans record
	suivant: Mondes.Monde?, -- le monde dont le nom est le titre de la transition ; absent : dernier monde, pas de transition
}

--- Le résumé de la charge du remote FinMonde (`fin` vient du réseau : rien n'y est cru sans contrôle de type). `nil`
--- si le monde est inconnu. Il y a une transition quand le serveur annonce un monde suivant (`fin.suivant`) ; son titre
--- est `Mondes.suivant`, comme l'écrit le contrat.
function Affichage.finMonde(fin: any): ResumeFinMonde?
	if type(fin) ~= "table" then
		return nil
	end
	local monde = Mondes.obtenir(fin.monde)
	if not monde then
		return nil
	end
	local classable = fin.classable == true
	local resume = Affichage.sommet(fin.temps, classable and fin.record == true, classable) -- jamais de record non classé
	return {
		monde = monde,
		secondes = if resume.temps then fin.temps else nil,
		temps = resume.temps,
		statut = resume.statut,
		suivant = if fin.suivant ~= nil then Mondes.suivant(monde.id) else nil,
	}
end

--- La hauteur du joueur, mise en forme par `formater` (Ascension.formaterHauteur) ; jamais négative.
function Affichage.hauteur(hauteur: number, formater: (number) -> string): string
	return formater(math.max(0, hauteur))
end

return Affichage
