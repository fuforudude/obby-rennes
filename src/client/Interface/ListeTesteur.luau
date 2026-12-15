--!strict
-- Ce que montre le panneau « Testeur » (Testeur.luau), en fonctions pures sans Roblox : tests/partage/Testeur.spec.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mondes = require(ReplicatedStorage.Partage.Mondes)
local Vol = require(ReplicatedStorage.Partage.Vol)

export type Entree = { id: string, nom: string }

local ListeTesteur = {}

--- Ce joueur voit-il le panneau ? Même règle que le mode vol (`Vol.estTesteur`) ; le serveur la revérifie.
function ListeTesteur.visible(liste: { [number]: boolean }?, identifiant: any): boolean
	return Vol.estTesteur(liste, identifiant)
end

--- Un bouton par monde, dans l'ordre de traversée : identifiant (envoyé au serveur) et nom affiché.
function ListeTesteur.entrees(mondes: { Mondes.Monde }): { Entree }
	local entrees: { Entree } = {}
	for _, monde in mondes do
		table.insert(entrees, { id = monde.id, nom = monde.nom })
	end
	return entrees
end

return ListeTesteur
