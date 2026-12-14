--!strict
-- La fin d'un monde (remote `FinMonde`, un par arrivée, tuto et tour compris). Le Hud lui passe chaque charge reçue
-- (`recevoir`) : un seul abonné au remote, donc la file de messages du démarrage ne se partage pas.
--   - Un bandeau de 3 s (Bandeau.luau, comme celui du sommet) : « Ciel terminé !  ·  1:23.46  ·  Nouveau record »
--     (ou « non classé » ; rien de plus si le temps est classé sans record). Pour la tour, c'est le texte du sommet
--     (Sommet.luau), qui ne s'affiche qu'une fois même si l'état de l'ascension annonce lui aussi le sommet.
--   - Puis, s'il y a un monde suivant, l'écran de transition (Transition.luau) : son nom en titre, le temps du monde fini
--     dessous. Le serveur replace le joueur `Reglages.TRANSITION_MONDE` s après l'envoi ; Transition cale son fondu là-dessus.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Affichage = require(ReplicatedStorage.Partage.Affichage)

local Bandeau = require(script.Parent.Bandeau)
local Sommet = require(script.Parent.Sommet)
local Textes = require(script.Parent.Textes)
local Transition = require(script.Parent.Transition)

local FinMonde = {}

local afficher: ((string) -> ())? = nil

--- Crée le bandeau dans l'interface `gui` (une seule fois). Même place et même taille que celui du sommet.
function FinMonde.monter(gui: ScreenGui)
	if afficher then
		return
	end
	afficher = Bandeau.creer(gui, "FinMonde", { y = 0.45, largeur = 0.8, largeurMax = 640, perissable = true })
end

--- Montre la fin du monde décrite par `resume` (Affichage.finMonde) : bandeau, puis transition s'il y a un suivant.
function FinMonde.recevoir(resume: Affichage.ResumeFinMonde)
	local monde = resume.monde
	if monde.type == "tour" then
		Sommet.recevoirFin(resume)
	elseif afficher then
		afficher(Textes.finMonde(monde.id, monde.nom, resume.temps, resume.statut))
	end
	local suivant = resume.suivant
	if suivant then
		Transition.jouer(suivant.nom, Textes.transitionLigne(monde.nom, resume.temps, resume.statut), suivant.id)
	end
end

return FinMonde
