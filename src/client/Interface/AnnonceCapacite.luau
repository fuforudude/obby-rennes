--!strict
-- L'annonce d'un déblocage : un petit bandeau d'une seule ligne, « Double saut débloqué !  ·  Espace » (ou « le bouton »
-- sur mobile), au tiers haut de l'écran pendant 3 secondes, à la réception du remote `CapaciteDebloquee(capacite)`. Il
-- ne bloque rien (aucun bouton, aucun focus) et ne clignote pas. Pendant l'écran de transition (Transition.luau), rien
-- ne s'affiche : les annonces reçues alors attendent la fin du fondu (une petite file, aucune n'est perdue), une annonce
-- déjà à l'écran s'efface et revient en premier.
-- Le bandeau lui-même (apparition, durée, transition) est celui de Bandeau.luau, partagé avec Sommet.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Affichage = require(ReplicatedStorage.Partage.Affichage)

local Bandeau = require(script.Parent.Bandeau)
local Composants = require(script.Parent.Composants)
local Textes = require(script.Parent.Textes)

local AnnonceCapacite = {}

local monte = false

--- Crée le bandeau dans l'interface `gui` (une seule fois) et écoute le serveur.
function AnnonceCapacite.monter(gui: ScreenGui)
	if monte then
		return
	end
	monte = true

	-- 60 % de la largeur (300 à 520 px), au tiers haut de l'écran (hors du personnage).
	local annoncer = Bandeau.creer(gui, "AnnonceCapacite", { y = 0.3, largeur = 0.6, largeurMax = 520 })

	local remote = Composants.remote("CapaciteDebloquee")
	if not remote then
		return
	end
	remote.OnClientEvent:Connect(function(capacite: any)
		local annonce = Affichage.annonce(capacite, UserInputService.TouchEnabled)
		if not annonce then
			return -- une valeur inconnue du réseau n'affiche rien
		end
		annoncer(Textes.annonce(annonce.capacite, annonce.touche))
	end)
end

return AnnonceCapacite
