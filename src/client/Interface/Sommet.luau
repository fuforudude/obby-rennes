--!strict
-- L'affichage au sommet de la tour : une ligne au centre pendant 3 secondes, « Sommet !  ·  1:23.46  ·  Nouveau
-- record » (ou « non classé » ; rien de plus si la montée est classée sans record). Aucun bouton, rien à fermer. Même
-- bandeau sobre que l'annonce d'un déblocage (Bandeau.luau) : il ne s'affiche pas par-dessus l'écran de transition.
-- Le Hud lui passe chaque EtatAscension reçu (`recevoir`) : un seul abonné au remote, donc la file de messages du
-- démarrage ne se partage pas. Le sommet est détecté par la règle des sons (partage/Sons : `sommetAtteint`).
-- Le temps de la montée vient du champ `duree` de l'état, s'il existe : sans lui, la ligne n'a pas de temps. Le même
-- sommet arrive aussi par FinMonde (`recevoirFin`, avec le temps) : la première des deux annonces s'affiche, l'autre
-- tombe dans la fenêtre `FENETRE` et ne se montre pas (jamais deux bandeaux pour une arrivée).
-- Une transition vers le monde suivant suit le sommet : la ligne est périssable (Bandeau), elle ne revient pas en Ciel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Affichage = require(ReplicatedStorage.Partage.Affichage)
local RegleSons = require(ReplicatedStorage.Partage.Sons)

local Bandeau = require(script.Parent.Bandeau)
local Textes = require(script.Parent.Textes)

local FENETRE = 4 -- secondes : deux annonces de sommet aussi proches ne font qu'un bandeau

local Sommet = {}

local afficher: ((string) -> ())? = nil
local dernier: RegleSons.EtatSommet? = nil -- l'état précédent, nil avant le premier
local derniereAnnonce = -math.huge -- os.clock() du dernier bandeau montré

local function montrer(ligne: string)
	local maintenant = os.clock()
	if not afficher or maintenant - derniereAnnonce < FENETRE then
		return
	end
	derniereAnnonce = maintenant
	afficher(ligne)
end

--- Crée le bandeau dans l'interface `gui` (une seule fois). 80 % de la largeur (300 à 640 px) : la ligne la plus
--- longue (« Sommet !  ·  12:34.56  ·  Nouveau record ») reste lisible à 568 x 320. Un peu sous le centre de l'écran :
--- sous le bandeau des annonces (30 %) et loin du groupe de course du haut.
function Sommet.monter(gui: ScreenGui)
	if afficher then
		return
	end
	afficher = Bandeau.creer(gui, "Sommet", { y = 0.45, largeur = 0.8, largeurMax = 640, perissable = true })
end

--- À appeler à chaque EtatAscension reçu (`recu` vient du réseau : rien n'y est cru sans contrôle de type).
function Sommet.recevoir(recu: any)
	if type(recu) ~= "table" then
		return
	end
	local record: boolean? = if type(recu.recordSommet) == "boolean" then recu.recordSommet else nil
	local courant: RegleSons.EtatSommet = { recordSommet = record }
	local atteint = RegleSons.sommetAtteint(dernier, courant)
	dernier = courant
	if not atteint or record == nil then
		return
	end
	local resume = Affichage.sommet(recu.duree, record, recu.classable == true)
	montrer(Textes.sommet(resume.temps, resume.statut))
end

--- La fin de la tour reçue par FinMonde : même ligne que l'affichage au sommet.
function Sommet.recevoirFin(resume: Affichage.ResumeFinMonde)
	montrer(Textes.sommet(resume.temps, resume.statut))
end

return Sommet
