--!strict
-- Achats Robux : le produit développeur « Passer l'étape ». Un achat n'est confirmé à Roblox (PurchaseGranted)
-- qu'une fois l'étape donnée ET sauvegardée ; un achat déjà traité (même PurchaseId) n'est jamais redonné. Sans étape à
-- passer (tour, arrivée d'un monde), l'achat n'est pas consommé : NotProcessedYet, Roblox le représentera plus tard.
-- La décision est la règle pure et testée Regles.traiterAchat.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Donnees = require(script.Parent.Donnees)
local Parcours = require(script.Parent.Parcours)
local Reglages = require(ReplicatedStorage.Partage.Reglages)
local Regles = require(ReplicatedStorage.Partage.Regles)

local function traiterAchat(recu): Enum.ProductPurchaseDecision
	local joueur = Players:GetPlayerByUserId(recu.PlayerId)
	local donnees = joueur and Donnees.obtenir(joueur)
	if not joueur or not donnees then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox redemandera à sa prochaine connexion
	end
	if Reglages.PRODUIT_PASSER_ETAPE == 0 or recu.ProductId ~= Reglages.PRODUIT_PASSER_ETAPE then
		warn(`[Boutique] produit inconnu : {recu.ProductId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local decision = Regles.traiterAchat(donnees, recu.PurchaseId, Reglages.MAX_ACHATS_MEMORISES, function()
		return Parcours.passerEtape(joueur)
	end, function()
		return Donnees.sauvegarderMaintenant(joueur)
	end)
	return if decision == "accorde"
		then Enum.ProductPurchaseDecision.PurchaseGranted
		else Enum.ProductPurchaseDecision.NotProcessedYet
end

local Boutique = {}

function Boutique.demarrer()
	MarketplaceService.ProcessReceipt = traiterAchat
end

return Boutique
