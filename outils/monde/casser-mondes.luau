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
--   zigzag             Ciel coupé après son checkpoint 10 (4 étages) -> verifier-mondes : « zigzag : 4 étages »
--   checkpoint-sautable Ciel : copie sans tag du checkpoint 3, 0,2 stud sous lui -> verifier-mondes : « checkpoint 3 (…) sautable »
--   helice-large       Usine : une hélice portée à 24 × 24 studs   -> verifier-mondes : « studs de rayon »
--   tapis-vent         Usine : un vent posé sur un tapis roulant   -> verifier-mondes : « tapis roulant sous le vent »
--   course-solide      Ciel : un bloc fixe au bout de la course d'une plateforme mobile -> verifier-mondes : « sa course traverse »
--   mur-mobile         Ciel : un mur en travers du saut vers une plateforme mobile -> verifier-mondes : « couloir rejoué »
-- Mondes refaits avec le catalogue des étages (outils/monde/Etages.luau, spec vague 2b), sur monde/Jungle.rbxm :
--   bifurcation-saut   Bis003 du chemin risqué montée de 20 studs  -> verifier-mondes : « saut Bis002 -> Bis003 »
--   bifurcation-checkpoint la jonction reportée après le checkpoint suivant -> verifier-mondes : « entre la fourche et la jonction »
--   sans-bifurcation   le dossier Bifurcation retiré               -> verifier-mondes : « aucune bifurcation »
--   courte             Jungle coupée après son checkpoint 16       -> verifier-mondes : « longueur du chemin : »
--   formes-affilee     l'étage 7 (couloir) marqué « tour » comme le 6 -> verifier-mondes : « d'affilée »
--   formes-pauvres     les étages marqués couloir, îlots, spirale tour à tour -> verifier-mondes : « 3 formes d'étage »
--   sauts-identiques   Pas009 à Pas012 alignés sur Pas008, même taille, même vide -> verifier-mondes : « sauts identiques »
--   bifurcation-raccourci la dernière pièce Bis posée à la place du checkpoint suivant (0,2 stud dessous) -> verifier-mondes :
--                      « checkpoint 12 (Pas191) sautable »
--   chute-etage        Pas010 (étage 1) déplacée 20 studs sous une dalle de l'étage 3 -> verifier-mondes :
--                      « chute sur un tronçon franchi »
--   bis-vent           un vent de 13 studs/s sur Bis006 du chemin risqué -> verifier-mondes : « vent de 13 studs/s sur »
--   jonction-repliee   la deuxième pièce après la jonction posée sur elle (le défaut corrigé en vague 2c) ->
--                      verifier-mondes : « Pas189 et Pas191, qui ne se suivent pas, se superposent »
-- Étages qui tournent et obstacles variés (spec vague 2c, critères 17 à 19), sur monde/Jungle.rbxm :
--   segment-droit      les pièces de l'étage 1 remises en file (mêmes écarts, tout droit) -> verifier-mondes :
--                      « Etage1 : segment droit de »
--   etage-etire        l'étage 4 (spirale) étiré 8 fois en x       -> verifier-mondes : « Etage4 : étage étiré »
--   obstacles-pauvres  roues et pierres qui disparaissent devenues des dalles fixes -> verifier-mondes :
--                      « 5 types d'obstacles du kit sur le chemin »
-- D'un étage au suivant (relecture du 2026-12-18, décision de Titouan « les casser »), sur monde/Usine.rbxm :
--   entre-etages       les 130 derniers studs de l'étage 1 et les 200 premiers de l'étage 2 remis en file (la fin de
--                      l'un et le début de l'autre alignés, chacun sous 200 studs) -> verifier-mondes :
--                      « chemin entier : segment droit de »
-- Décor principal (QA en jeu du 2026-12-18, décision de Titouan « Déplacer E8-E9 »), sur monde/Volcan.rbxm :
--   massif-vide        le cône (Decor.Massif) vidé, comme à la vague 2c avant correction -> verifier-mondes :
--                      « Volcan.Decor.Massif : décor principal vide »
--   cone-sur-chemin    un rocher solide du cône (copie d'une couronne ; QA du 2026-12-22 : le cône est solide) qui
--                      monte 3 studs au-dessus de la pièce du checkpoint 3 -> verifier-mondes : « solide dans le volume
--                      du joueur »
--   cone-troue         la dixième couronne du cône retirée (QA du 2026-12-22 : une couche manquait) -> verifier-mondes :
--                      « couche manquante »
-- Relecture du 2026-12-22 (diff 8f23470..94d5cb4), contrôles complétés :
--   fourche-loin       Jungle : Bis001 de la première bifurcation reculée de 2 studs -> verifier-mondes :
--                      « studs de vide, 10 au plus (double saut seul, sans tiret) »
--   cone-traversable   Volcan : la dixième couronne et un rempart en CanCollide=false -> verifier-mondes : « se traverse »
--   cone-sans-peau     Volcan : une peau du cône et une peau de rempart retirées -> verifier-mondes :
--                      « marche sans peau mortelle », « dessus sans peau mortelle »
--   cone-sans-bouts    Volcan : la plus basse et la plus haute couronne retirées -> verifier-mondes :
--                      « couche manquante tout en bas », « couche manquante tout en haut »
--   mur-fin            Jungle : un mur de 0,2 stud d'épaisseur sur la pièce du checkpoint 3, entre deux points de l'ancien
--                      échantillonnage d'un stud -> verifier-mondes : « solide dans le volume du joueur : Jungle.MurFin »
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
	["bifurcation-saut"] = "monde/Jungle.rbxm",
	["bifurcation-checkpoint"] = "monde/Jungle.rbxm",
	["sans-bifurcation"] = "monde/Jungle.rbxm",
	courte = "monde/Jungle.rbxm",
	["formes-affilee"] = "monde/Jungle.rbxm",
	["formes-pauvres"] = "monde/Jungle.rbxm",
	["sauts-identiques"] = "monde/Jungle.rbxm",
	["bifurcation-raccourci"] = "monde/Jungle.rbxm",
	["chute-etage"] = "monde/Jungle.rbxm",
	["bis-vent"] = "monde/Jungle.rbxm",
	["jonction-repliee"] = "monde/Jungle.rbxm",
	["segment-droit"] = "monde/Jungle.rbxm",
	["etage-etire"] = "monde/Jungle.rbxm",
	["obstacles-pauvres"] = "monde/Jungle.rbxm",
	["entre-etages"] = "monde/Usine.rbxm",
	["massif-vide"] = "monde/Volcan.rbxm",
	["cone-sur-chemin"] = "monde/Volcan.rbxm",
	["cone-troue"] = "monde/Volcan.rbxm",
	["fourche-loin"] = "monde/Jungle.rbxm",
	["cone-traversable"] = "monde/Volcan.rbxm",
	["cone-sans-peau"] = "monde/Volcan.rbxm",
	["cone-sans-bouts"] = "monde/Volcan.rbxm",
	["mur-fin"] = "monde/Jungle.rbxm",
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
-- La première plateforme mobile dont la pièce d'avant sur le chemin est fixe (et, si `alignee`, à 10° au plus d'un axe
-- d'elle : un mur en travers du saut reste alors hors de la course de la plateforme, boîtes englobantes comprises).
local function plateformeEtAvant(alignee: boolean?)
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
		local d = avant and p.CFrame.Position - avant.CFrame.Position
		local axe = d
			and math.min(math.abs(d.X), math.abs(d.Z))
				<= math.tan(math.rad(10)) * math.max(math.abs(d.X), math.abs(d.Z))
		if p:HasTag("PlateformeMobile") and avant and #avant:GetTags() == 0 and (axe or not alignee) then
			return p, avant
		end
	end
	error(`aucune plateforme mobile précédée d'une pièce fixe dans {source}`)
end

-- Déplace une pièce du chemin et ce qu'elle porte (habillage, enfants).
local function deplacer(p, d)
	for _, x in { p, table.unpack(p:GetDescendants()) } do
		if x:IsA("BasePart") then
			x.CFrame = x.CFrame + d
		end
	end
end
-- Les pièces Pas d'un étage, dans l'ordre du chemin.
local function pasDeLEtage(n: number)
	local e = trouver(function(d)
		return d.Name == `Etage{n}` and d:GetAttribute("Forme") ~= nil
	end, `Etage{n}`)
	local liste = {}
	for _, d in e:GetDescendants() do
		if d.Name:match("^Pas%d+$") then
			table.insert(liste, d)
		end
	end
	table.sort(liste, function(a, b)
		return a.Name < b.Name
	end)
	return liste
end

-- Les couronnes du cône du Volcan, de la plus basse à la plus haute.
local function couronnesDuCone()
	local massif = trouver(function(d)
		return d.Name == "Massif" and d.Parent and d.Parent.Name == "Decor"
	end, "Decor.Massif")
	local couches = {}
	for _, d in massif:GetChildren() do
		if d.Name == "Couronne" then
			table.insert(couches, d)
		end
	end
	table.sort(couches, function(a, b)
		return a.CFrame.Position.Y < b.CFrame.Position.Y
	end)
	assert(#couches >= 10, "moins de 10 couronnes")
	return couches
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
		local p, avant = plateformeEtAvant(true)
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
		-- Il part 9 studs avant le bord du checkpoint et finit 9 studs après : le passage reste libre assez longtemps
		-- (la seule faute est le checkpoint menacé), quelle que soit la taille du checkpoint.
		local depart = cp.CFrame.Position + Vector3.new(-(cp.Size.X / 2 + 9), cp.Size.Y / 2 + 2, 0)
		local r = bloc("Tronc", CFrame.new(Vector3.new(depart.X, haut + 2, depart.Z)), Vector3.new(8, 4, 4))
		r:SetAttribute("Trajet", Vector3.new(cp.Size.X + 18, 0, 0))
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
		-- Le Ciel arrêté au checkpoint 10, au bout de sa bifurcation : 5 étages au sens du zigzag (les îlots, le couloir
		-- prolongé par la 1re branche des épingles, les 2e et 3e branches, la 4e prolongée par la bifurcation), un de moins
		-- que le minimum, et pas d'arrivée.
		local rang = tonumber(checkpoint(10).Name:match("^Pas(%d+)$"))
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
		return "Ciel coupé après son checkpoint 10 (4 étages)"
	end,
	["bifurcation-saut"] = function()
		local p = trouver(function(d)
			return d.Name == "Bis003"
		end, "Bis003")
		p.CFrame = p.CFrame + Vector3.new(0, 20, 0)
		return `{p:GetFullName()} montée de 20 studs`
	end,
	["bifurcation-checkpoint"] = function()
		local f = trouver(function(d)
			return d.Name == "Bifurcation" and d:GetAttribute("Retour") ~= nil
		end, "dossier Bifurcation")
		local apres
		for n = 1, 24 do
			local cp = checkpoint(n)
			local r = tonumber(cp.Name:match("^Pas(%d+)$")) :: number
			if r > f:GetAttribute("Retour") then
				apres = r
				break
			end
		end
		f:SetAttribute("Retour", apres + 1)
		return `jonction de {f:GetFullName()} reportée à Pas{apres + 1}, après un checkpoint`
	end,
	["sans-bifurcation"] = function()
		local f = trouver(function(d)
			return d.Name == "Bifurcation" and d:GetAttribute("Retour") ~= nil
		end, "dossier Bifurcation")
		f:Destroy()
		return "chemin risqué retiré"
	end,
	courte = function()
		local rang = tonumber(checkpoint(16).Name:match("^Pas(%d+)$"))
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
		return "Jungle coupée après son checkpoint 16"
	end,
	["formes-affilee"] = function()
		local e = trouver(function(d)
			return d.Name == "Etage7" and d:GetAttribute("Forme") ~= nil
		end, "Etage7")
		e:SetAttribute("Forme", "tour")
		return "Etage7 marqué « tour », comme Etage6"
	end,
	["formes-pauvres"] = function()
		local cycle = { "couloir", "ilots", "spirale" }
		for _, d in modele:GetDescendants() do
			local n = tonumber(d.Name:match("^Etage(%d+)$") or "")
			if n and d:GetAttribute("Forme") ~= nil then
				d:SetAttribute("Forme", cycle[(n - 1) % 3 + 1])
			end
		end
		return "étages marqués couloir, îlots, spirale tour à tour"
	end,
	["sauts-identiques"] = function()
		local function pas(n: number)
			local nom = string.format("Pas%03d", n)
			return trouver(function(d)
				return d.Name == nom
			end, nom)
		end
		local a, b = pas(8), pas(9)
		-- Dans l'axe (X ou Z) du saut Pas008 -> Pas009.
		local d = b.CFrame.Position - a.CFrame.Position
		local enX = math.abs(d.X) >= math.abs(d.Z)
		local axe = if enX then Vector3.new(math.sign(d.X), 0, 0) else Vector3.new(0, 0, math.sign(d.Z))
		local long = if enX then a.Size.X else a.Size.Z
		local ecart = math.abs(if enX then d.X else d.Z) - long / 2 - (if enX then b.Size.X else b.Size.Z) / 2
		for n = 9, 12 do
			local p = pas(n)
			p.Size = a.Size
			p.CFrame = a.CFrame + axe * ((n - 8) * (long + ecart))
		end
		return string.format("Pas009 à Pas012 alignés sur Pas008, vide %.1f", ecart)
	end,
	["bifurcation-raccourci"] = function()
		-- Le checkpoint qui suit la jonction : sautable si une pièce Bis le double (elles comptent dans le graphe).
		local f = trouver(function(d)
			return d.Name == "Bifurcation" and d:GetAttribute("Retour") ~= nil
		end, "dossier Bifurcation")
		local cp
		for n = 1, 24 do
			cp = checkpoint(n)
			if tonumber(cp.Name:match("^Pas(%d+)$")) :: number > f:GetAttribute("Retour") then
				break
			end
		end
		local dernier
		for _, d in f:GetDescendants() do
			if d.Name:match("^Bis%d+$") and (not dernier or d.Name > dernier.Name) then
				dernier = d
			end
		end
		dernier.Size = cp.Size
		dernier.CFrame = CFrame.new(0, -0.2, 0) * cp.CFrame
		return `{dernier.Name} posée sous {cp.Name} (checkpoint {cp:GetAttribute("Numero")}), 0,2 stud plus bas`
	end,
	["chute-etage"] = function()
		-- Une pièce de l'étage 1 sous une dalle de l'étage 3, sans nappe de garde entre les deux.
		local q = pasDeLEtage(1)[10]
		local p
		for _, d in pasDeLEtage(3) do
			if #d:GetTags() == 0 and not p then
				p = d
			end
		end
		local cq, cp = q.CFrame.Position, p.CFrame.Position
		deplacer(q, Vector3.new(cp.X - cq.X, cp.Y - 20 - cq.Y, cp.Z - cq.Z))
		return `{q.Name} (étage 1) déplacée 20 studs sous {p.Name} (étage 3)`
	end,
	["bis-vent"] = function()
		local p = trouver(function(d)
			return d.Name == "Bis006"
		end, "Bis006")
		local v = bloc("Vent", p.CFrame * CFrame.new(0, p.Size.Y / 2 + 4, 0), Vector3.new(p.Size.X, 8, p.Size.Z))
		v.CanCollide, v.CanTouch, v.CanQuery, v.Transparency = false, false, false, 1
		v:SetAttribute("Direction", Vector3.new(1, 0, 0)) -- dans le sens du chemin risqué
		v:SetAttribute("Vitesse", 13)
		v:AddTag("Vent")
		return `un vent de 13 studs/s sur {p.Name}`
	end,
	["jonction-repliee"] = function()
		-- Comme avant la vague 2c : la pièce d'après la jonction revenait sur elle (centres à 4,5 studs, même hauteur).
		local f = trouver(function(d)
			return d.Name == "Bifurcation" and d:GetAttribute("Retour") ~= nil
		end, "dossier Bifurcation")
		local function pasDeRang(rang: number)
			local nom = string.format("Pas%03d", rang)
			return trouver(function(d)
				return d.Name == nom
			end, nom)
		end
		local j, p = pasDeRang(f:GetAttribute("Retour")), pasDeRang(f:GetAttribute("Retour") + 2)
		local cj, cp = j.CFrame.Position, p.CFrame.Position
		local u = Vector3.new(cp.X - cj.X, 0, cp.Z - cj.Z).Unit
		local dy = (cj.Y + j.Size.Y / 2) - (cp.Y + p.Size.Y / 2)
		deplacer(p, Vector3.new(cj.X + u.X * 4.5 - cp.X, dy, cj.Z + u.Z * 4.5 - cp.Z))
		return `{p.Name} posée à 4,5 studs de la jonction {j.Name}, à sa hauteur`
	end,
	["segment-droit"] = function()
		local liste = pasDeLEtage(1)
		local avant = {}
		for k, p in liste do
			avant[k] = p.CFrame.Position
		end
		local avance = 0
		for k = 2, #liste do
			local a, b = avant[k - 1], avant[k]
			avance += math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
			deplacer(liste[k], Vector3.new(avant[1].X + avance - b.X, 0, avant[1].Z - b.Z))
		end
		return `{#liste} pièces de l'étage 1 remises en file sur {math.floor(avance)} studs`
	end,
	["etage-etire"] = function()
		local liste = pasDeLEtage(4)
		local xc = 0
		for _, p in liste do
			xc += p.CFrame.Position.X / #liste
		end
		for _, p in liste do
			deplacer(p, Vector3.new(7 * (p.CFrame.Position.X - xc), 0, 0))
		end
		return "étage 4 étiré 8 fois en x"
	end,
	["obstacles-pauvres"] = function()
		local n = 0
		for _, d in modele:GetDescendants() do
			for _, tag in { "Helice", "BlocRythme" } do
				if d:HasTag(tag) then
					d:RemoveTag(tag)
					n += 1
				end
			end
		end
		return `{n} roues et pierres qui disparaissent devenues fixes`
	end,
	["massif-vide"] = function()
		local massif = trouver(function(d)
			return d.Name == "Massif" and d.Parent and d.Parent.Name == "Decor"
		end, "Decor.Massif")
		local n = #massif:GetChildren()
		massif:ClearAllChildren()
		return `Decor.Massif vidé ({n} enfants retirés)`
	end,
	["cone-sur-chemin"] = function()
		local couronne = trouver(function(d)
			return d.Name == "Couronne" and d.CanCollide and d.Parent and d.Parent.Name == "Massif"
		end, "Decor.Massif.Couronne solide")
		local cp = checkpoint(3)
		local dessus = cp.CFrame.Position.Y + cp.Size.Y / 2
		local rocher = couronne:Clone()
		-- Pas une couche du cône (« Couronne ») : celle-ci n'aurait pas de peau mortelle, un second défaut.
		rocher.Name = "RocherDuCone"
		rocher.Size = Vector3.new(13, 6, 6) -- cylindre debout : 13 de haut, 6 de diamètre
		rocher.CFrame = CFrame.new(cp.CFrame.Position.X, dessus + 3 - 6.5, cp.CFrame.Position.Z)
			* couronne.CFrame.Rotation
		rocher.Parent = couronne.Parent
		return `un rocher solide du cône, 6 studs de diamètre, monte 3 studs au-dessus de {cp.Name} (checkpoint 3)`
	end,
	["cone-troue"] = function()
		local massif = trouver(function(d)
			return d.Name == "Massif" and d.Parent and d.Parent.Name == "Decor"
		end, "Decor.Massif")
		local couches = {}
		for _, d in massif:GetChildren() do
			if d.Name == "Couronne" then
				table.insert(couches, d)
			end
		end
		table.sort(couches, function(a, b)
			return a.CFrame.Position.Y < b.CFrame.Position.Y
		end)
		local c = assert(couches[10], "moins de 10 couronnes")
		c.Parent = nil
		return string.format("la couronne à y %.0f retirée", c.CFrame.Position.Y)
	end,
	["fourche-loin"] = function()
		local f = trouver(function(d)
			return d.Name == "Bifurcation" and d:GetAttribute("Depart") ~= nil
		end, "dossier Bifurcation")
		local nomFourche = string.format("Pas%03d", f:GetAttribute("Depart"))
		local fourche = trouver(function(d)
			return d.Name == nomFourche
		end, nomFourche)
		local bis = trouver(function(d)
			return d.Name == "Bis001" and d:IsDescendantOf(f)
		end, "Bis001")
		local d = bis.CFrame.Position - fourche.CFrame.Position
		deplacer(bis, Vector3.new(d.X, 0, d.Z).Unit * 2)
		return `{bis:GetFullName()} reculée de 2 studs (fourche {nomFourche})`
	end,
	["cone-traversable"] = function()
		local c = couronnesDuCone()[10]
		c.CanCollide = false
		local r = trouver(function(d)
			return d.Name == "Rempart" and d.Parent and d.Parent.Name == "Cratere"
		end, "Rempart")
		r.CanCollide = false
		return string.format("la couronne à y %.0f et %s traversables", c.CFrame.Position.Y, r:GetFullName())
	end,
	["cone-sans-peau"] = function()
		local n = 0
		for _, nom in { "PeauDuCone", "PeauDuRempart" } do
			local p = trouver(function(d)
				return d.Name == nom and d.Parent and d.Parent.Name == "Peaux"
			end, nom)
			p.Parent = nil
			n += 1
		end
		return `{n} peaux mortelles retirées (une du cône, une d'un rempart)`
	end,
	["cone-sans-bouts"] = function()
		local couches = couronnesDuCone()
		couches[1].Parent = nil
		couches[#couches].Parent = nil
		return `la plus basse et la plus haute des {#couches} couronnes retirées`
	end,
	["mur-fin"] = function()
		-- Entre deux colonnes de l'ancien échantillonnage (un point par stud de l'emprise, au plus) : il passait.
		local cp = checkpoint(3)
		local t = cp.Size
		local nu = math.max(1, math.ceil(t.X))
		local x = -t.X / 2 + t.X * (math.floor(nu / 2) + 0.5) / nu
		local mur = bloc("MurFin", cp.CFrame * CFrame.new(x, t.Y / 2 + 1, 0), Vector3.new(0.2, 4, t.Z * 0.6))
		return `{mur:GetFullName()} : 0,2 stud d'épaisseur, monte 3 studs au-dessus de {cp.Name} (checkpoint 3)`
	end,
	["entre-etages"] = function()
		-- Le virage du passage effacé : les pièces de part et d'autre de la frontière posées sur la corde de leurs deux
		-- bouts, à leur hauteur, dans l'ordre et aux mêmes proportions d'écart.
		local function aPlat(a, b)
			return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
		end
		local fin, debut = pasDeLEtage(1), pasDeLEtage(2)
		local liste = {}
		local s = 0
		for k = #fin, 2, -1 do
			s += aPlat(fin[k].CFrame.Position, fin[k - 1].CFrame.Position)
			if s > 130 then
				break
			end
			table.insert(liste, 1, fin[k - 1])
		end
		table.insert(liste, fin[#fin])
		s = 0
		for k = 1, #debut - 1 do
			table.insert(liste, debut[k])
			s += aPlat(debut[k].CFrame.Position, debut[k + 1].CFrame.Position)
			if s > 200 then
				break
			end
		end
		local avant, cumul = {}, { 0 }
		for k, p in liste do
			avant[k] = p.CFrame.Position
			if k > 1 then
				cumul[k] = cumul[k - 1] + aPlat(avant[k], avant[k - 1])
			end
		end
		local a, b, total = avant[1], avant[#liste], cumul[#liste]
		for k = 2, #liste - 1 do
			local f = cumul[k] / total
			deplacer(liste[k], Vector3.new(a.X + (b.X - a.X) * f - avant[k].X, 0, a.Z + (b.Z - a.Z) * f - avant[k].Z))
		end
		return string.format(
			"%s à %s (fin de l'étage 1, début de l'étage 2) remis en file sur %.0f studs",
			liste[1].Name,
			liste[#liste].Name,
			aPlat(a, b)
		)
	end,
}

local resume = pannes[panne]()
fs.writeFile(sortie, roblox.serializeModel({ modele }))
print(`{source} -> {sortie} : {resume}`)
