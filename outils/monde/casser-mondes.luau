-- Usage : lune run outils/monde/casser-mondes.luau <panne> [sortie.rbxm]
--
-- Fabrique un monde « parcours » volontairement cassé (monde/Ciel.rbxm ou monde/Usine.rbxm), pour prouver que les
-- contrôles des mondes 3 et 4 voient ce qu'ils doivent refuser (spec 2026-12-14-agrandissement-vague1) :
--   ecart              Ciel : Pas010 reculé de 30 studs           -> verifier-mondes : « Pas009 -> Pas010 impossible »
--   checkpoint-fragile Ciel : le checkpoint 3 s'effondre           -> verifier-mondes : « checkpoint sur une pièce qui bouge »
--   marteau            Usine : un marteau à 1,6 s de période       -> verifier-mondes : « passage libre »
--   sans-vide          Usine : la zone mortelle retirée            -> verifier-mondes : « aucune zone mortelle dessous »
--   sans-checkpoint-5  Ciel : le checkpoint 5 retiré               -> verifier-contrats : « monde ciel : aucun checkpoint de Numero 5 »
-- Mécaniques du kit et forme des mondes (spec 2026-12-15-agrandissement-vague2, critère 5) :
--   chute-checkpoint   Ciel : une stalactite au-dessus du checkpoint 3 -> verifier-mondes : « checkpoint menacé par »
--   rouleau-checkpoint Usine : un tronc qui roule sur le checkpoint 3  -> verifier-mondes : « checkpoint menacé par »
--   lave-haute         Usine : une nappe de lave qui recouvre le checkpoint 4 -> verifier-mondes : « checkpoint menacé par »
--   preavis-court      Ciel : un geyser au préavis de 0,3 s         -> verifier-mondes : « Geyser aux attributs refusés »
--   coulant-checkpoint Ciel : le checkpoint 3 coule                  -> verifier-mondes : « checkpoint sur une pièce qui bouge »
--   coulant-profond    Ciel : Pas010 coule de 12 studs, le saut suivant part du fond -> verifier-mondes : « impossible »
--   glace-courte       Ciel : Pas010 glissante, inertie 3            -> verifier-mondes : « sol glissant de »
--   zigzag             Ciel coupé après son checkpoint 14 (5 étages) -> verifier-mondes : « zigzag : 5 étages »
--   checkpoint-sautable Ciel : copie sans tag du checkpoint 3, 0,2 stud sous lui -> verifier-mondes : « checkpoint 3 (…) sautable »
--   helice-large       Usine : une hélice portée à 24 × 24 studs   -> verifier-mondes : « studs de rayon »
--   tapis-vent         Usine : un vent posé sur un tapis roulant   -> verifier-mondes : « tapis roulant sous le vent »
--   course-solide      Ciel : un bloc fixe au bout de la course d'une plateforme mobile -> verifier-mondes : « sa course traverse »
--   mur-mobile         Ciel : un mur en travers du saut vers une plateforme mobile -> verifier-mondes : « couloir rejoué »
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
	["checkpoint-sautable"] = "monde/Ciel.rbxm",
	["helice-large"] = "monde/Usine.rbxm",
	["tapis-vent"] = "monde/Usine.rbxm",
	["course-solide"] = "monde/Ciel.rbxm",
	["mur-mobile"] = "monde/Ciel.rbxm",
	["chute-checkpoint"] = "monde/Ciel.rbxm",
	["rouleau-checkpoint"] = "monde/Usine.rbxm",
	["lave-haute"] = "monde/Usine.rbxm",
	["preavis-court"] = "monde/Ciel.rbxm",
	["coulant-checkpoint"] = "monde/Ciel.rbxm",
	["coulant-profond"] = "monde/Ciel.rbxm",
	["glace-courte"] = "monde/Ciel.rbxm",
	zigzag = "monde/Ciel.rbxm",
}
local source = SOURCES[panne]
assert(source, `panne « {panne} » inconnue (voir l'en-tête de ce fichier)`)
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

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local function bloc(nom: string, cf, taille)
	local p = roblox.Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = nom, true, taille, cf
	p.Parent = modele
	return p
end
-- La première plateforme mobile dont la pièce d'avant sur le chemin est fixe.
local function plateformeEtAvant()
	local parNom = {}
	for _, d in modele:GetDescendants() do
		if d.Name:match("^Pas%d+$") then
			parNom[d.Name] = d
		end
	end
	for rang = 2, 999 do
		local p, avant = parNom[string.format("Pas%03d", rang)], parNom[string.format("Pas%03d", rang - 1)]
		if not p then
			break
		end
		if p:HasTag("PlateformeMobile") and avant and #avant:GetTags() == 0 then
			return p, avant
		end
	end
	error(`aucune plateforme mobile précédée d'une pièce fixe dans {source}`)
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
	["checkpoint-sautable"] = function()
		local cp = checkpoint(3)
		local copie = cp:Clone()
		for _, tag in copie:GetTags() do
			copie:RemoveTag(tag)
		end
		for nom in copie:GetAttributes() do
			copie:SetAttribute(nom, nil)
		end
		copie:ClearAllChildren()
		copie.Name = "Raccourci"
		copie.CFrame = CFrame.new(0, -0.2, 0) * cp.CFrame
		copie.Parent = cp.Parent
		return `Raccourci, copie sans tag de {cp.Name} (checkpoint 3), 0,2 stud sous lui`
	end,
	["helice-large"] = function()
		local h = trouver(function(d)
			return d:HasTag("Helice")
		end, "hélice")
		h.Size = Vector3.new(24, h.Size.Y, 24)
		return `{h.Name} portée à 24 × 24 studs`
	end,
	["tapis-vent"] = function()
		local t = trouver(function(d)
			return d:HasTag("TapisRoulant")
		end, "tapis roulant")
		local v = bloc("Vent", t.CFrame * CFrame.new(0, 5, 0), Vector3.new(t.Size.X, 8, t.Size.Z))
		v.CanCollide, v.CanTouch, v.CanQuery, v.Transparency = false, false, false, 1
		v:SetAttribute("Direction", Vector3.new(0, 0, 1))
		v:SetAttribute("Vitesse", 10)
		v:AddTag("Vent")
		return `un vent posé sur {t.Name}`
	end,
	["course-solide"] = function()
		local p = plateformeEtAvant()
		local bout = p.CFrame.Position + p:GetAttribute("Deplacement")
		bloc("Pilier", CFrame.new(bout + Vector3.new(0, p.Size.Y / 2 + 1, 0)), Vector3.new(3, 3, 3))
		return `un pilier fixe au bout de la course de {p.Name}`
	end,
	["mur-mobile"] = function()
		local p, avant = plateformeEtAvant()
		local a, b = avant.CFrame.Position, p.CFrame.Position
		local haut = math.max(a.Y + avant.Size.Y / 2, b.Y + p.Size.Y / 2)
		local milieu = Vector3.new((a.X + b.X) / 2, haut + 13, (a.Z + b.Z) / 2)
		bloc("Mur", CFrame.lookAt(milieu, Vector3.new(b.X, milieu.Y, b.Z)), Vector3.new(14, 30, 0.5))
		return `un mur entre {avant.Name} et {p.Name}`
	end,
	["sans-checkpoint-5"] = function()
		local cp = checkpoint(5)
		cp:RemoveTag("Checkpoint")
		return `{cp.Name} n'est plus un checkpoint`
	end,
	["chute-checkpoint"] = function()
		local cp = checkpoint(3)
		local haut = cp.CFrame.Position.Y + cp.Size.Y / 2
		local s =
			bloc("Stalactite", CFrame.new(cp.CFrame.Position.X, haut + 20, cp.CFrame.Position.Z), Vector3.new(2, 4, 2))
		s:SetAttribute("Hauteur", 20)
		s:AddTag("Chute")
		return `une stalactite au-dessus de {cp.Name} (checkpoint 3)`
	end,
	["rouleau-checkpoint"] = function()
		local cp = checkpoint(3)
		local haut = cp.CFrame.Position.Y + cp.Size.Y / 2
		local depart = cp.CFrame.Position + Vector3.new(-12, cp.Size.Y / 2 + 2, 0)
		local r = bloc("Tronc", CFrame.new(Vector3.new(depart.X, haut + 2, depart.Z)), Vector3.new(8, 4, 4))
		r:SetAttribute("Trajet", Vector3.new(24, 0, 0))
		r:AddTag("Rouleau")
		return `un tronc qui roule sur {cp.Name} (checkpoint 3)`
	end,
	["lave-haute"] = function()
		local cp = checkpoint(4)
		local haut = cp.CFrame.Position.Y + cp.Size.Y / 2
		local l = bloc(
			"Lave",
			CFrame.new(Vector3.new(cp.CFrame.Position.X, haut - 6, cp.CFrame.Position.Z)),
			Vector3.new(cp.Size.X + 4, 1, cp.Size.Z + 4)
		)
		l.CanCollide = false
		l:SetAttribute("Amplitude", 10)
		l:AddTag("NiveauLave")
		return `une nappe de lave qui monte au-dessus de {cp.Name} (checkpoint 4)`
	end,
	["preavis-court"] = function()
		local cp = checkpoint(3)
		local g = bloc("Geyser", cp.CFrame * CFrame.new(0, cp.Size.Y / 2 + 4, 0), Vector3.new(3, 8, 3))
		g.CanCollide = false
		g:SetAttribute("Preavis", 0.3)
		g:AddTag("Geyser")
		return `un geyser au préavis de 0,3 s sur {cp.Name}`
	end,
	["coulant-checkpoint"] = function()
		local cp = checkpoint(3)
		cp:AddTag("Coulant")
		return `{cp.Name} (checkpoint 3) coule`
	end,
	["coulant-profond"] = function()
		local p = trouver(function(d)
			return d.Name == "Pas010"
		end, "Pas010")
		p:SetAttribute("Profondeur", 12)
		p:SetAttribute("VitesseEnfoncement", 6)
		p:AddTag("Coulant")
		return `{p.Name} coule de 12 studs`
	end,
	["glace-courte"] = function()
		local p = trouver(function(d)
			return d.Name == "Pas010"
		end, "Pas010")
		p:SetAttribute("Inertie", 3)
		p:AddTag("SolGlissant")
		return `{p.Name} glissante (inertie 3)`
	end,
	zigzag = function()
		-- Le Ciel arrêté au checkpoint 14, sur son 5e étage : un étage de moins que le minimum, et pas d'arrivée.
		local rang = tonumber(checkpoint(14).Name:match("^Pas(%d+)$"))
		local apres = {}
		for _, d in modele:GetDescendants() do
			local r = tonumber(d.Name:match("^Pas(%d+)$") or "")
			if r and r > rang then
				table.insert(apres, d)
			end
		end
		for _, d in apres do
			d:Destroy()
		end
		return "Ciel coupé après son checkpoint 14 (5 étages)"
	end,
}

local resume = pannes[panne]()
fs.writeFile(sortie, roblox.serializeModel({ modele }))
print(`{source} -> {sortie} : {resume}`)
