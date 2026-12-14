-- Usage : lune run outils/monde/casser-mondes.luau <panne> [sortie.rbxm]
--
-- Fabrique un monde « parcours » volontairement cassé (monde/Ciel.rbxm ou monde/Usine.rbxm), pour prouver que les
-- contrôles des mondes 3 et 4 voient ce qu'ils doivent refuser (spec 2026-12-14-agrandissement-vague1) :
--   ecart              Ciel : Pas010 reculé de 30 studs           -> verifier-mondes : « Pas009 -> Pas010 impossible »
--   checkpoint-fragile Ciel : le checkpoint 3 s'effondre           -> verifier-mondes : « checkpoint sur une pièce qui bouge »
--   marteau            Usine : un marteau à 1,6 s de période       -> verifier-mondes : « passage libre »
--   sans-vide          Usine : la zone mortelle retirée            -> verifier-mondes : « aucune zone mortelle dessous »
--   sans-checkpoint-5  Ciel : le checkpoint 5 retiré               -> verifier-contrats : « monde ciel : aucun checkpoint de Numero 5 »
-- Le fichier écrit est jetable ; on le passe en premier argument au contrôle.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local panne = process.args[1]
local sortie = process.args[2] or "monde-casse.rbxm"
assert(panne, "panne attendue (voir l'en-tête de ce fichier)")

local SOURCES = {
	ecart = "monde/Ciel.rbxm",
	["checkpoint-fragile"] = "monde/Ciel.rbxm",
	["sans-checkpoint-5"] = "monde/Ciel.rbxm",
	marteau = "monde/Usine.rbxm",
	["sans-vide"] = "monde/Usine.rbxm",
}
local source = SOURCES[panne]
assert(source, `panne « {panne} » inconnue (ecart, checkpoint-fragile, marteau, sans-vide ou sans-checkpoint-5)`)
local modele = roblox.deserializeModel(fs.readFile(source))[1]

local function trouver(test: (any) -> boolean, quoi: string)
	for _, d in modele:GetDescendants() do
		if test(d) then
			return d
		end
	end
	error(`{quoi} introuvable dans {source}`)
end
local function checkpoint(n: number)
	return trouver(function(d)
		return d:HasTag("Checkpoint") and d:GetAttribute("Numero") == n
	end, `checkpoint {n}`)
end

local pannes: { [string]: () -> string } = {
	ecart = function()
		local p = trouver(function(d)
			return d.Name == "Pas010"
		end, "Pas010")
		local recul = roblox.CFrame.new(0, 0, -30)
		for _, d in { p, table.unpack(p:GetDescendants()) } do
			if d:IsA("BasePart") then
				d.CFrame = recul * d.CFrame
			end
		end
		return "Pas010 reculé de 30 studs"
	end,
	["checkpoint-fragile"] = function()
		local cp = checkpoint(3)
		cp:SetAttribute("DelaiChute", 0.5)
		cp:SetAttribute("DelaiRetour", 4)
		cp:AddTag("Effondrable")
		return `{cp.Name} (checkpoint 3) s'effondre`
	end,
	marteau = function()
		local m = trouver(function(d)
			return d:HasTag("Marteau")
		end, "marteau")
		m:SetAttribute("Periode", 1.6)
		return "un marteau à 1,6 s de période"
	end,
	["sans-vide"] = function()
		trouver(function(d)
			return d:HasTag("Mortel")
		end, "zone mortelle"):Destroy()
		return "zone mortelle retirée"
	end,
	["sans-checkpoint-5"] = function()
		local cp = checkpoint(5)
		cp:RemoveTag("Checkpoint")
		return `{cp.Name} n'est plus un checkpoint`
	end,
}

local resume = pannes[panne]()
fs.writeFile(sortie, roblox.serializeModel({ modele }))
print(`{source} -> {sortie} : {resume}`)
