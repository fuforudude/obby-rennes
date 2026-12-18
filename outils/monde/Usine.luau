-- Construction « Usine » : le monde 4 (spec docs/specs/2026-12-15-agrandissement-vague2.md, critères 4 à 16 ; contrats
-- docs/contrats-mondes.md, « Brancher un monde parcours »). `return function(R, biblio) … return modele end`, appelé par
-- outils/monde/generer.luau. Le chemin est posé par le catalogue des formes d'étage (outils/monde/Etages.luau).
-- Contrôle : outils/monde/verifier-mondes.luau.
--
-- Ambiance : une aciérie de nuit en pleine coulée. Une halle immense, lampes au sodium, vapeur, et au milieu le
-- haut-fourneau qui rougeoie ; on la traverse de quai en passerelle jusqu'aux combles, où finit le service.
-- Palette : gris acier (ce qui se marche), jaune sécurité (ce qui bouge, les cages), rouge alarme (ce qui frappe),
-- orange de la fonte (ce qui brûle), cyan des balises ; brique et béton pour la halle.
-- Matières : tôle à pastilles, métal, métal rouillé, béton, planches des caisses (chemin) ; brique, tôle, verre (halle).
--
-- Plan de détail (à trois échelles) :
-- - grand : la halle (murs de brique et tôle, piliers, fermes, verrières), LE HAUT-FOURNEAU (passage marquant : on
--   monte en spirale dans sa cuve, autour du creuset), la tour de refroidissement, la grande cheminée qui perce le toit,
--   la presse géante de l'aiguillage, les ponts roulants, les cheminées et tours de refroidissement au-dehors ;
-- - moyen : ce qui porte chaque pièce (poteau jusqu'au sol, console sous les passerelles hautes, caisses sous les
--   palettes, corbeaux de brique dans le fourneau), portiques des presses, souffleries, glissières des bobines,
--   bassins de fonte, machines, camions du quai, cuves ;
-- - petit : fûts, palettes, caisses, chevrons des tapis, gyrophares, lampes, panneaux de sécurité, vapeur, étincelles.
--
-- Les étages (24 étapes, Etages.luau ; « forme » = attribut Forme du dossier Etage<n>) font le tour de la halle en
-- montant (spec vague 2c : chaque étage long tourne, plan « S » ou en Z, aucune ligne droite de plus de 200 studs) :
--   1 couloir      le quai de chargement, au ras du sol, mur sud (tapis, palettes, chacun seul) étapes 1-3
--   2 îlots        le parc à bobines, mur sud (chariots, plaques rouillées, le pilon seul)      4-6
--   3 tour         la tour de refroidissement, coin sud-est, sauts courts                      7-8
--   4 bifurcation  l'aiguillage, mur est : tour long et sûr, ou tout droit sous la presse géante 9-10
--   5 spirale      LE HAUT-FOURNEAU, coin nord-est, passage marquant : coulée, creuset, gueulard 11-13
--   6 couloir      la chaîne de montage, mur nord (soudeuses, laminoir)                        14-16
--   7 îlots        l'entrepôt suspendu, mur nord (monte-charge, souffleries)                   17-19
--   8 tour         la grande cheminée, coin nord-ouest                                          20-21
--   9 épingles     DÉFI FINAL : les combles, mur ouest, tout combiné et durci                  22-24
-- Lettres des recettes : d dalle · p poutrelle · T tapis dans le sens · R tapis à contre-sens (TapisRoulant) · H hélice
-- (Helice) · A chariot (PlateformeMobile) · U monte-charge (PlateformeMobile vertical) · M presse qui balaie
-- (Marteau) · Z laser des soudeuses (Laser) · E plaque rouillée (Effondrable) · B trappe (BlocRythme) · V soufflerie
-- (Vent) · K bobine qui roule (Rouleau) · L pierre de coulée dans la fonte qui monte (NiveauLave).
-- Chaque obstacle paraît d'abord seul et facile (T 1, B 2, R 3, A 4, E 5, M 6, H 9, K 10, L 11, Z 15, U 17, V 18),
-- puis combiné, puis durci.
-- Checkpoints : zones de repos (14 studs, sans obstacle), tag « Checkpoint », attributs « Numero » (0..24) et
-- « Monde » = « usine ». Chutes : une zone mortelle (« Vide ») au-dessus du sol de la halle, et des nappes mortelles
-- invisibles (« Palier », dossier Paliers) sous les pièces d'où l'on tomberait sur un étage déjà franchi (avant le
-- dernier checkpoint touché) : la chute renvoie au checkpoint. Chaque nappe passe à plus de HAUTEUR_LIBRE_NAPPE
-- au-dessus de tout le chemin qu'elle couvre (double saut compris) et sous tout ce qui s'en approche (vérifié à la
-- génération). Tout le décor se traverse (aucune prise hors du chemin) ; rien de ce qui se traverse ne touche une
-- pièce du chemin (1,2 stud de vide au moins, outils/monde/verifier-bords.luau).
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, fantome, boule, cylindre, piece =
		biblio.bloc, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Etages = require("./Etages")(R, biblio)
	local Physique = require("./physique")
	-- La nappe de fonte qui monte : l'obstacle « lave qui monte » du kit (thème Volcan), teinte de fonte.
	local LaveMontante = Physique.kit("Themes.Volcan.Obstacles.LaveMontante")

	math.randomseed(20261217)
	local function entre(a: number, b: number): number
		return a + (b - a) * math.random()
	end
	local function choisir(liste)
		return liste[math.random(1, #liste)]
	end
	local function nuance(c, ecart: number)
		local f = 1 + entre(-ecart, ecart)
		return Color3.new(math.clamp(c.R * f, 0, 1), math.clamp(c.G * f, 0, 1), math.clamp(c.B * f, 0, 1))
	end

	local ID = "usine"
	local CX, CZ = 6000, 0 -- loin du Ciel (x 3000), de la Jungle (9000), de la Glace (12000) et du Volcan (15000)
	local SOL = 40 -- sol de la halle (décor, sous la zone mortelle)
	local BASE = 58 -- dessus du checkpoint de départ
	-- Nappe mortelle d'une chute : sous elle, le chemin couvert garde HAUTEUR_LIBRE_NAPPE de vide (double saut,
	-- 2 × 7,2 studs, src/partage/Capacites.luau, + corps + marge) ; au-dessus, ce qui s'en approche garde NAPPE_DESSUS.
	local HAUTEUR_LIBRE_NAPPE, NAPPE_DESSUS, NAPPE_SOUS = 20, 2, 2.5
	local PORTEE_CHUTE = 20 -- studs à plat : on tombe d'une pièce jusqu'à cette distance
	local CHUTE_MIN = 6 -- une marche plus basse que ça ne compte pas comme une chute
	local RETOMBEE_TOLEREE = 10 -- retomber sur le même étage à moins de 10 pièces du checkpoint (un tour de tour) coûte peu

	local ACIER = Color3.fromRGB(120, 128, 140)
	local ACIER_CLAIR = Color3.fromRGB(165, 172, 182)
	local ACIER_SOMBRE = Color3.fromRGB(62, 66, 74)
	local JAUNE = Color3.fromRGB(255, 196, 30)
	local NOIR = Color3.fromRGB(30, 30, 34)
	local SODIUM = Color3.fromRGB(255, 176, 92)
	local ROUGE = Color3.fromRGB(235, 50, 45)
	local CYAN = biblio.couleurs.checkpoint
	local OR = biblio.couleurs.or_
	local ROUILLE = Color3.fromRGB(150, 85, 50)
	local CAISSE = Color3.fromRGB(176, 130, 80)
	local BETON = Color3.fromRGB(150, 150, 155)
	local BRIQUE = Color3.fromRGB(150, 70, 55)
	local REFRACTAIRE = Color3.fromRGB(120, 62, 48)
	local FONTE = Color3.fromRGB(255, 118, 32) -- orange incandescent (spec vague 2b, critère 15 : pas de rouge pur)
	local BLEU = Color3.fromRGB(40, 110, 180)
	local ACCENTS = {
		JAUNE,
		Color3.fromRGB(255, 120, 40),
		Color3.fromRGB(90, 200, 255),
		Color3.fromRGB(130, 230, 90),
		Color3.fromRGB(230, 100, 210),
	}
	local function accentDe(etage: number?)
		return ACCENTS[((etage or 1) - 1) % #ACCENTS + 1]
	end

	local usine = Instance.new("Model")
	usine.Name = "Usine"
	usine:SetAttribute("Monde", ID)
	-- La zone mortelle du sol, première de la carte (la carte cassée « sans-vide », outils/monde/casser-mondes.luau,
	-- retire la première qu'elle trouve) ; mise à la taille de la halle plus bas.
	local vide = etiqueter(bloc(usine, "Vide", 1, 2, 1, CX, SOL + 4, CZ, Color3.fromRGB(0, 0, 0)), "Mortel")
	vide.Transparency = 1
	vide.CanCollide = false
	vide.CanQuery = false
	vide.CastShadow = false
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or usine
		return f
	end
	local dChemin = dossier("Chemin") -- les étages (Etage<n>) et leurs pièces
	local dDecor = dossier("Decor")
	local dDessous = dossier("Dessous", dDecor)
	local dFormes = dossier("Formes", dDecor)
	local dHalle = dossier("Halle", dDecor)
	local dSol = dossier("Sol", dDecor)
	local dHorizon = dossier("Horizon", dDecor)
	local dEclairage = dossier("Eclairage")
	-- Ce qui est accroché sous les pièces du chemin et les tient (consoles radiales du fourneau et des tours) : posé
	-- à 1,2 stud sous sa pièce, loin des autres, hors du dégagement final.
	local dStructure = dossier("Structure")

	local function lumiere(part, couleur, portee: number, force: number)
		local l = Instance.new("PointLight")
		l.Color = couleur
		l.Range = portee
		l.Brightness = force
		l.Parent = part
		return l
	end
	local function vapeur(part, debit: number?, couleur: any?)
		local v = Instance.new("ParticleEmitter")
		v.Name = "Vapeur"
		v.Rate = debit or 5
		v.Lifetime = NumberRange.new(3, 5)
		v.Speed = NumberRange.new(3, 6)
		v.SpreadAngle = Vector2.new(12, 12)
		v.Size = NumberSequence.new(1.5, 7)
		v.Transparency = NumberSequence.new(0.55, 1)
		v.Color = ColorSequence.new(couleur or Color3.fromRGB(225, 225, 230))
		v.EmissionDirection = Enum.NormalId.Top
		v.Parent = part
		return v
	end
	local function etincelles(part, debit: number?)
		local e = Instance.new("ParticleEmitter")
		e.Name = "Etincelles"
		e.Rate = debit or 12
		e.Lifetime = NumberRange.new(0.4, 0.9)
		e.Speed = NumberRange.new(8, 16)
		e.SpreadAngle = Vector2.new(45, 45)
		e.Size = NumberSequence.new(0.25, 0.05)
		e.LightEmission = 1
		e.Acceleration = Vector3.new(0, -60, 0)
		e.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), FONTE)
		e.Parent = part
		return e
	end
	-- Un tube entre deux points (cylindre fantôme).
	local function tube(parent, nom: string, a, b, diametre: number, couleur, materiau)
		local l = (b - a).Magnitude
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
		return cylindre(parent, nom, l, diametre, cf, couleur, materiau)
	end
	local function boite(p)
		local cf, t = p.CFrame, p.Size
		local r, u, l = cf.XVector, cf.YVector, cf.ZVector
		local e = Vector3.new(
			math.abs(r.X) * t.X / 2 + math.abs(u.X) * t.Y / 2 + math.abs(l.X) * t.Z / 2,
			math.abs(r.Y) * t.X / 2 + math.abs(u.Y) * t.Y / 2 + math.abs(l.Y) * t.Z / 2,
			math.abs(r.Z) * t.X / 2 + math.abs(u.Z) * t.Y / 2 + math.abs(l.Z) * t.Z / 2
		)
		return cf.Position - e, cf.Position + e
	end
	-- Le vecteur `v` ramené à l'axe X ou Z le plus proche.
	local function aligner(v)
		if math.abs(v.X) >= math.abs(v.Z) then
			return Vector3.new(if v.X >= 0 then 1 else -1, 0, 0)
		end
		return Vector3.new(0, 0, if v.Z >= 0 then 1 else -1)
	end
	local function travers(axe)
		return Vector3.new(math.abs(axe.Z), 0, math.abs(axe.X))
	end

	---------------------------------------------------------------------------------------------------------------
	-- Ce qui porte une pièce, toujours 1,2 stud sous elle : poteau jusqu'au sol près du sol, console sous les
	-- passerelles hautes, caisses sous les palettes des îlots, corbeau de brique dans le fourneau.
	local function dessous(x: number, bas: number, z: number, hx: number, hz: number, style: string?)
		local y = bas - 1.2
		piece(
			dDessous,
			"Gousset",
			hx * 1.5,
			0.4,
			hz * 1.5,
			CFrame.new(x, y - 0.2, z),
			if style == "ilots" then CAISSE:Lerp(NOIR, 0.3) else ACIER_SOMBRE,
			Enum.Material.Metal
		)
		if style == "ilots" then
			-- Pile de caisses cerclées, un peu de travers : la palette suspendue au pont roulant.
			local h = y - 0.4
			for k = 1, math.random(2, 3) do
				local t = entre(3, 5)
				local c = piece(
					dDessous,
					"Caisse",
					hx * entre(1.5, 1.8),
					t,
					hz * entre(1.5, 1.8),
					CFrame.new(x + entre(-0.3, 0.3), h - t / 2, z + entre(-0.3, 0.3))
						* CFrame.Angles(0, math.rad(entre(-8, 8)), 0),
					nuance(CAISSE, 0.12),
					Enum.Material.WoodPlanks
				)
				if k == 1 then
					piece(c, "Cerclage", c.Size.X + 0.1, 0.3, c.Size.Z + 0.1, c.CFrame, NOIR, Enum.Material.Metal)
				end
				h -= t + 0.1
			end
			return
		end
		if style == "spirale" then
			-- Corbeau de brique réfractaire, dans l'aplomb de la marche.
			piece(
				dDessous,
				"Corbeau",
				hx * 1.6,
				2.4,
				hz * 1.6,
				CFrame.new(x, y - 1.6, z),
				nuance(REFRACTAIRE, 0.06),
				Enum.Material.Brick
			)
			local pointe = Instance.new("WedgePart")
			pointe.Name = "Pointe"
			pointe.Anchored = true
			pointe.Size = Vector3.new(hx * 1.2, 3, hz * 1.2)
			pointe.CFrame = CFrame.new(x, y - 4.3, z) * CFrame.Angles(math.pi, entre(0, 6.28), 0)
			pointe.Color = nuance(REFRACTAIRE, 0.1)
			pointe.Material = Enum.Material.Brick
			pointe.Parent = dDessous
			fantome(pointe)
			return
		end
		if y - SOL < 70 and style ~= "tour" then
			-- Poteau en I jusqu'au sol, semelle de béton.
			piece(
				dDessous,
				"Poteau",
				1.2,
				y - SOL - 0.4,
				1.2,
				CFrame.new(x, (y - 0.4 + SOL) / 2, z),
				ACIER,
				Enum.Material.Metal
			)
			piece(dDessous, "Semelle", 3.4, 0.8, 3.4, CFrame.new(x, SOL + 0.4, z), BETON, Enum.Material.Concrete)
			return
		end
		-- Console : un profilé sous la pièce, deux jambes de force qui convergent plus bas, une platine.
		piece(
			dDessous,
			"Profile",
			hx * 1.4,
			1.4,
			hz * 1.4,
			CFrame.new(x, y - 1.1, z),
			nuance(ACIER_SOMBRE, 0.08),
			Enum.Material.Metal
		)
		local bout = Vector3.new(x + entre(-0.5, 0.5), y - 9, z + entre(-0.5, 0.5))
		for _, s in { -1, 1 } do
			local a = if hx >= hz
				then Vector3.new(x + s * hx * 0.6, y - 1.6, z)
				else Vector3.new(x, y - 1.6, z + s * hz * 0.6)
			tube(dDessous, "Jambe", a, bout, 0.6, ACIER, Enum.Material.Metal)
		end
		piece(dDessous, "Platine", 1.6, 0.4, 1.6, CFrame.new(bout), JAUNE, Enum.Material.Metal)
	end

	-- Dalle du chemin, au centre (ctx.x, ctx.z), dessus à ctx.haut, demi-tailles ctx.hx, ctx.hz. Matière selon la forme.
	local function dalle(ctx, style: string?)
		style = style or ctx.style
		local materiau, couleur = Enum.Material.DiamondPlate, nuance(ACIER, 0.05)
		if style == "poutre" then
			materiau, couleur = Enum.Material.Metal, nuance(JAUNE:Lerp(ACIER, 0.55), 0.04)
		elseif style == "ilots" then
			materiau, couleur = Enum.Material.WoodPlanks, nuance(CAISSE:Lerp(ACIER, 0.25), 0.06)
		elseif style == "spirale" then
			materiau, couleur = Enum.Material.Metal, nuance(ACIER_SOMBRE:Lerp(ROUILLE, 0.35), 0.05)
		elseif style == "tour" then
			materiau, couleur = Enum.Material.Concrete, nuance(BETON, 0.04)
		elseif style == "epingles" then
			materiau, couleur = Enum.Material.DiamondPlate, nuance(ACIER_CLAIR, 0.04)
		elseif style == "carrefour" or style == "jonction" or (ctx.indice or 0) % 3 == 0 then
			materiau, couleur = Enum.Material.Metal, nuance(ACIER:Lerp(ACIER_SOMBRE, 0.35), 0.04)
		end
		local p = bloc(ctx.dossier, "Pas", ctx.hx * 2, 1.2, ctx.hz * 2, ctx.x, ctx.haut, ctx.z, couleur, materiau)
		contour(p, accentDe(ctx.etage), 0.07)
		dessous(ctx.x, ctx.haut - 1.2, ctx.z, ctx.hx, ctx.hz, if style == "poutre" then ctx.forme else style)
		return p
	end

	-- Checkpoint : zone de repos large, sans obstacle, plaque cyan cerclée de jaune, bandes de sécurité dessous et un
	-- gyrophare sur son mât à un coin.
	local gyrophares = {}
	local function balise(ctx)
		local numero, h, x, haut, z = ctx.numero, ctx.hx, ctx.x, ctx.haut, ctx.z
		local p =
			bloc(ctx.dossier, "Pas", h * 2, 1.4, h * 2, x, haut, z, if ctx.final then OR else CYAN, Enum.Material.Metal)
		contour(p, JAUNE, 0.12)
		local marque = fantome(
			bloc(
				p,
				`Marque{numero}`,
				4,
				0.05,
				4,
				x,
				haut + 0.05,
				z,
				p.Color:Lerp(Color3.new(1, 1, 1), 0.3),
				Enum.Material.Neon
			)
		)
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(20, 30, 40), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then ctx.nom else `{numero} · {ctx.nom}`, JAUNE, 6, 300)
		-- Bandes jaunes et noires sous la plaque (sans la toucher), socle.
		local axeX = math.abs(ctx.dir.X) >= math.abs(ctx.dir.Z)
		for k = -2, 2 do
			piece(
				dDessous,
				"Bande",
				if axeX then 2.4 else h * 2,
				0.8,
				if axeX then h * 2 else 2.4,
				CFrame.new(x + (if axeX then k * 2.4 else 0), haut - 1.4 - 1.2 - 0.4, z + (if axeX then 0 else k * 2.4)),
				if k % 2 == 0 then JAUNE else NOIR,
				Enum.Material.Metal
			)
		end
		piece(
			dDessous,
			"Socle",
			h * 1.6,
			5,
			h * 1.6,
			CFrame.new(x, haut - 1.4 - 1.2 - 0.8 - 2.5, z),
			nuance(ACIER_SOMBRE, 0.05),
			Enum.Material.Metal
		)
		for k, c in { { -1, -1 }, { 1, 1 } } do
			-- Posés après le chemin, là où ils ne frôlent aucune autre pièce.
			table.insert(
				gyrophares,
				{ x = x + c[1] * (h + 1.8), haut = haut, z = z + c[2] * (h + 1.8), eclaire = k == 1 }
			)
		end
		return p
	end

	---------------------------------------------------------------------------------------------------------------
	-- Les obstacles (Etages.luau : taille, poser, réglages du saut).
	local nb = { T = 0, R = 0, H = 0, A = 0, U = 0, M = 0, Z = 0, E = 0, B = 0, V = 0, K = 0, L = 0 }

	-- Tapis roulant : dans le sens du chemin (T) ou à contre-sens (R). Chevrons et rouleaux dessous.
	local function poserTapis(ctx, contre: boolean)
		local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
		local axe = aligner(ctx.dir)
		local p = bloc(
			ctx.dossier,
			"Pas",
			ctx.hx * 2,
			1.2,
			ctx.hz * 2,
			x,
			haut,
			z,
			Color3.fromRGB(45, 45, 50),
			Enum.Material.Asphalt
		)
		contour(p, if contre then ROUGE else accentDe(ctx.etage), 0.08)
		local direction = if contre then -axe else axe
		p:SetAttribute("Direction", direction)
		p:SetAttribute("Vitesse", if contre then 8 + 3 * d else 8 + 4 * d)
		etiqueter(p, "TapisRoulant")
		local rot = CFrame.lookAt(Vector3.zero, direction).Rotation
		for k = -3, 3 do
			local c = Vector3.new(x, haut + 0.05, z) + axe * (k * 2.4)
			fantome(
				bloc(p, "Chevron", 2.4, 0.05, 0.6, c.X, c.Y, c.Z, if contre then ROUGE else JAUNE, Enum.Material.Neon)
			).CFrame = CFrame.new(
				c - Vector3.new(0, 0.025, 0)
			) * rot
		end
		for k = -4, 4 do
			local c = Vector3.new(x, haut - 1.2 - 1.2 - 0.5, z) + axe * (k * 2)
			cylindre(dDessous, "Rouleau", ctx.large * 2 - 0.4, 1, CFrame.new(c) * rot, ACIER, Enum.Material.Metal)
		end
		dessous(x, haut - 3.4, z, ctx.hx, ctx.hz, ctx.style)
		return p
	end

	-- Une bobine d'acier qui roule en travers de la dalle `p`, de 12 studs d'un côté à 12 de l'autre (vers ctx.exterieur).
	local function poserBobine(p, ctx)
		nb.K += 1
		local d = ctx.d
		local ext = ctx.exterieur
		local tr = if ctx.axe == "X"
			then Vector3.new(0, 0, if ext.Z >= 0 then 1 else -1)
			else Vector3.new(if ext.X >= 0 then 1 else -1, 0, 0)
		local c = p.CFrame.Position
		local haut = c.Y + p.Size.Y / 2
		local largeur = ctx.large -- demi-largeur de la dalle en travers
		local depart = Vector3.new(c.X, haut, c.Z) - tr * 12
		local pose = CFrame.lookAt(depart, depart + tr)
		local periode = 5.6 - 1.8 * d
		local f = dossier(`Bobine{nb.K}`, ctx.dossier)
		local rayon = 1.75
		local bobine = Instance.new("Part")
		bobine.Name = "BobineRoulante"
		bobine.Shape = Enum.PartType.Cylinder
		bobine.Anchored = true
		bobine.Size = Vector3.new(10, rayon * 2, rayon * 2)
		bobine.CFrame = pose * CFrame.new(0, rayon, 0)
		bobine.Color = nuance(ACIER_CLAIR:Lerp(ROUILLE, 0.2), 0.05)
		bobine.Material = Enum.Material.Metal
		bobine:SetAttribute("Trajet", tr * 24)
		bobine:SetAttribute("Periode", periode)
		bobine:SetAttribute("Preavis", 1.5 - 0.5 * d)
		bobine:SetAttribute("Decalage", (nb.K * 1.3) % periode)
		etiqueter(bobine, "Rouleau")
		bobine.Parent = f
		for _, s in { -1, 1 } do
			-- Flasques et cerclage : ils roulent avec elle.
			cylindre(
				bobine,
				"Flasque",
				0.3,
				rayon * 2 + 0.3,
				bobine.CFrame * CFrame.new(s * 4.9, 0, 0),
				JAUNE,
				Enum.Material.Metal
			)
		end
		cylindre(bobine, "Coeur", 10.2, rayon * 0.8, bobine.CFrame, NOIR, Enum.Material.Metal)
		local alerte = etincelles(bobine, 30)
		alerte.Name = "Preavis"
		alerte.Enabled = false
		-- Glissière du départ (traversable, à 1,5 stud de la dalle), butoirs, réserve de bobines.
		local long = 12 - largeur - 1.5 + 4
		local rot = CFrame.lookAt(Vector3.zero, tr).Rotation
		local cg = Vector3.new(c.X, haut, c.Z) - tr * (largeur + 1.5 + long / 2)
		piece(
			f,
			"Glissiere",
			10.5,
			0.6,
			long,
			CFrame.new(cg.X, haut - 0.3, cg.Z) * rot,
			ACIER_SOMBRE,
			Enum.Material.Metal
		)
		local cote = rot.RightVector
		for _, s in { -1, 1 } do
			local cr = cg + cote * (s * 5.4)
			piece(f, "Rebord", 0.6, 1.6, long, CFrame.new(cr.X, haut + 0.2, cr.Z) * rot, JAUNE, Enum.Material.Metal)
			local ce = Vector3.new(c.X, haut, c.Z) - tr * 14 + cote * (s * 4.6)
			piece(
				f,
				"Etai",
				0.8,
				10,
				0.8,
				CFrame.new(ce.X, haut - 5.6, ce.Z) * rot * CFrame.Angles(-0.25, 0, 0),
				ACIER,
				Enum.Material.Metal
			)
		end
		for k = 1, 2 do
			local cr = Vector3.new(c.X, haut, c.Z) - tr * (17 + (k - 1) * 0.6) + cote * entre(-0.4, 0.4)
			cylindre(
				f,
				"Reserve",
				10,
				3.4,
				CFrame.new(cr.X, haut + 1.7 + (k - 1) * 3.2, cr.Z) * rot * CFrame.Angles(0, math.pi / 2, 0),
				nuance(ACIER_CLAIR, 0.1),
				Enum.Material.Metal
			)
		end
	end

	-- La presse qui balaie la passerelle `p` en travers (axe dans le sens du chemin), sous son portique.
	local function poserPresse(p, ctx)
		nb.M += 1
		local d = ctx.d
		local c = p.CFrame.Position
		local x, haut, z = c.X, c.Y + p.Size.Y / 2, c.Z
		local axe = aligner(ctx.dir)
		local tv = travers(axe)
		local pivot = Vector3.new(x, haut + 17, z)
		-- La tête (bloc posé par son dessus) passe de 2 à 7 studs au-dessus de la passerelle : elle balaie le joueur.
		local sx, sz = if axe.X ~= 0 then 4 else 5, if axe.X ~= 0 then 5 else 4
		local tete = bloc(ctx.dossier, "Marteau", sx, 5, sz, x, haut + 7, z, ACIER_SOMBRE, Enum.Material.Metal)
		tete:SetAttribute("Pivot", pivot)
		tete:SetAttribute("Axe", axe)
		tete:SetAttribute("Amplitude", 80)
		tete:SetAttribute("Periode", 4.2 - 0.4 * d)
		tete:SetAttribute("Decalage", (nb.M * 0.83 + ctx.etape * 0.37) % 4)
		etiqueter(tete, "Marteau")
		for _, s in { -1, 1 } do
			local b = Vector3.new(x, haut + 6.8, z) + axe * (s * 2.05)
			fantome(
				bloc(
					tete,
					"Bande",
					if axe.X ~= 0 then 0.2 else 5.2,
					4.6,
					if axe.X ~= 0 then 5.2 else 0.2,
					b.X,
					b.Y,
					b.Z,
					JAUNE,
					Enum.Material.Metal
				)
			)
		end
		piece(tete, "Bras", 1, 10, 1, CFrame.new(x, haut + 12, z), ACIER, Enum.Material.Metal)
		-- Portique fixe, hors du plan de balayage.
		for _, sa in { -1, 1 } do
			for _, st in { -1, 1 } do
				local m = Vector3.new(x, 0, z) + axe * (sa * 4.5) + tv * (st * 8)
				local bas = haut - 14
				piece(
					dDecor,
					"Montant",
					1,
					haut + 18 - bas,
					1,
					CFrame.new(m.X, (haut + 18 + bas) / 2, m.Z),
					JAUNE,
					Enum.Material.Metal
				)
			end
			local t = Vector3.new(x, haut + 18.5, z) + axe * (sa * 4.5)
			piece(
				dDecor,
				"Traverse",
				if axe.X ~= 0 then 1 else 17,
				1,
				if axe.X ~= 0 then 17 else 1,
				CFrame.new(t),
				JAUNE,
				Enum.Material.Metal
			)
		end
		cylindre(
			dDecor,
			"Axe",
			9,
			1.2,
			CFrame.new(pivot) * (if axe.X ~= 0 then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)),
			ACIER,
			Enum.Material.Metal
		)
	end

	-- Les lasers des soudeuses au-dessus de la dalle `p` : une barre en travers qui monte et descend.
	local function poserLaser(p, ctx)
		nb.Z += 1
		local d = ctx.d
		local c = p.CFrame.Position
		local x, haut, z = c.X, c.Y + p.Size.Y / 2, c.Z
		local axe = aligner(ctx.dir)
		local tv = travers(axe)
		local laser = fantome(
			bloc(
				ctx.dossier,
				"Laser",
				if axe.X ~= 0 then 0.4 else 7,
				0.4,
				if axe.X ~= 0 then 7 else 0.4,
				x,
				haut + 11.2,
				z,
				ROUGE,
				Enum.Material.Neon
			)
		)
		laser.CanCollide = false
		laser:SetAttribute("Depart", Vector3.new(x, haut + 1, z))
		laser:SetAttribute("Arrivee", Vector3.new(x, haut + 11, z))
		laser:SetAttribute("Periode", 3.2 - 0.4 * d)
		laser:SetAttribute("Decalage", (nb.Z * 1.1 + ctx.etape * 0.5) % 3)
		etiqueter(laser, "Laser")
		for _, s in { -1, 1 } do
			local b = Vector3.new(x, haut + 6, z) + tv * (s * 5.2)
			local borne = piece(dDecor, "Emetteur", 0.8, 12, 0.8, CFrame.new(b), NOIR, Enum.Material.Metal)
			lumiere(borne, ROUGE, 10, 0.8)
			if s == 1 and nb.Z % 2 == 0 then
				etincelles(borne, 8)
			end
		end
	end

	-- Soufflerie : la passerelle `p` et la zone de vent qui la balaie en travers ; le ventilateur à l'amont.
	local function poserSoufflerie(p, ctx)
		nb.V += 1
		local d = ctx.d
		local c = p.CFrame.Position
		local x, haut, z = c.X, c.Y + p.Size.Y / 2, c.Z
		local axe = aligner(ctx.dir)
		local tv = travers(axe)
		local sens = if nb.V % 2 == 0 then -1 else 1
		local dir = tv * sens
		local long, large = ctx.long * 2, ctx.large * 2 -- longueur et largeur de la passerelle
		local zone = fantome(
			bloc(
				ctx.dossier,
				"Vent",
				if axe.X ~= 0 then long * 2 else large * 2,
				9,
				if axe.X ~= 0 then large * 2 else long * 2,
				x,
				haut + 9.5,
				z,
				Color3.fromRGB(235, 245, 255)
			)
		)
		zone.Transparency = 1
		zone.CastShadow = false
		zone:SetAttribute("Direction", dir)
		zone:SetAttribute("Vitesse", 7 + 4 * d)
		etiqueter(zone, "Vent")
		local souffle = Instance.new("ParticleEmitter")
		souffle.Name = "Souffle"
		souffle.Rate = 30
		souffle.Lifetime = NumberRange.new(0.8, 1.4)
		souffle.Speed = NumberRange.new(18, 26)
		souffle.SpreadAngle = Vector2.new(4, 10)
		souffle.Size = NumberSequence.new(0.18)
		souffle.Transparency = NumberSequence.new(0.35)
		souffle.LightEmission = 0.6
		souffle.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
		souffle.EmissionDirection = if axe.X ~= 0
			then (if dir.Z > 0 then Enum.NormalId.Back else Enum.NormalId.Front)
			else (if dir.X > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
		souffle.Parent = zone
		-- Le ventilateur, à l'amont, loin de la passerelle : carter, pales, grille.
		local f = Vector3.new(x, haut + 4, z) - dir * (large + 7)
		local rot = CFrame.lookAt(f, f + dir)
		cylindre(dDecor, "Carter", 2.4, 9, rot * CFrame.Angles(0, math.pi / 2, 0), ACIER_SOMBRE, Enum.Material.Metal)
		for k = 0, 2 do
			piece(
				dDecor,
				"Pale",
				0.3,
				7.6,
				1.6,
				rot * CFrame.new(0, 0, 1.3) * CFrame.Angles(0, 0, k * math.pi * 2 / 3) * CFrame.Angles(0, 0.4, 0),
				JAUNE,
				Enum.Material.Metal
			)
		end
		piece(dDecor, "Pied", 1, haut + 4 - (haut - 12), 1, CFrame.new(f.X, haut - 4, f.Z), ACIER, Enum.Material.Metal)
	end

	-- Plateforme mobile : genre « A » (chariot sur rail, dans le sens du chemin) ou « U » (monte-charge).
	local function poserPlateforme(ctx, vertical: boolean)
		local d = ctx.d
		local deplacement
		local periode = 7 - 1.2 * d
		if vertical then
			nb.U += 1
			deplacement = Vector3.new(0, 9 + 3 * d, 0)
		else
			nb.A += 1
			deplacement = ctx.dir * (12 + 4 * d)
		end
		local decalage = if ctx.prec.mobile and ctx.prec.phase
			then ctx.prec.phase
			else (ctx.etape * 1.7 + ctx.indice) % periode
		local p = bloc(
			ctx.dossier,
			"Pas",
			ctx.hx * 2,
			1.2,
			ctx.hz * 2,
			ctx.x,
			ctx.haut,
			ctx.z,
			if vertical then JAUNE:Lerp(ACIER, 0.25) else JAUNE,
			Enum.Material.DiamondPlate
		)
		contour(p, NOIR, 0.1)
		p:SetAttribute("Deplacement", deplacement)
		p:SetAttribute("Periode", periode)
		p:SetAttribute("Decalage", decalage)
		etiqueter(p, "PlateformeMobile")
		-- Bandes de danger au bord (sur la plateforme, plates).
		for _, s in { -1, 1 } do
			local b = Vector3.new(ctx.x, ctx.haut + 0.03, ctx.z) + aligner(ctx.dir) * (s * (ctx.long - 0.4))
			fantome(
				bloc(
					p,
					"Bord",
					if math.abs(ctx.dir.X) >= math.abs(ctx.dir.Z) then 0.6 else ctx.hx * 2 - 0.4,
					0.05,
					if math.abs(ctx.dir.X) >= math.abs(ctx.dir.Z) then ctx.hz * 2 - 0.4 else 0.6,
					b.X,
					b.Y,
					b.Z,
					NOIR,
					Enum.Material.Metal
				)
			)
		end
		if vertical then
			-- Le mât du monte-charge, à côté de la course, et son contrepoids.
			local m = Vector3.new(ctx.x, 0, ctx.z) + ctx.exterieur * (math.max(ctx.hx, ctx.hz) + 3)
			local bas, sommet = ctx.haut - 12, ctx.haut + deplacement.Y + 8
			piece(
				dDecor,
				"Mat",
				1.2,
				sommet - bas,
				1.2,
				CFrame.new(m.X, (sommet + bas) / 2, m.Z),
				JAUNE,
				Enum.Material.Metal
			)
			piece(dDecor, "Contrepoids", 1.8, 3, 1.8, CFrame.new(m.X, sommet - 4, m.Z), NOIR, Enum.Material.Metal)
		else
			-- Rail fixe dessous, sur toute la course.
			local a = Vector3.new(ctx.x, ctx.haut - 1.2 - 1.5, ctx.z)
			tube(dDecor, "Rail", a, a + deplacement, 0.8, ACIER_SOMBRE, Enum.Material.Metal)
		end
		local emprise = {
			x = ctx.x + deplacement.X,
			z = ctx.z + deplacement.Z,
			haut = ctx.haut + deplacement.Y,
			hx = ctx.hx,
			hz = ctx.hz,
		}
		return p, emprise, { mobile = true, coule = 0, phase = decalage + periode / 2 }
	end

	local dernierBloc = { etape = -1, indice = -1, decalage = 0 }
	local OBSTACLES = {
		p = {
			taille = function()
				return entre(5.5, 7), entre(1.4, 1.7)
			end,
			poser = function(ctx)
				return dalle(ctx, "poutre")
			end,
		},
		T = {
			taille = function()
				return 9, 2.8
			end,
			monteeMax = 0.5,
			serreMax = 0.6,
			aligne = true,
			poser = function(ctx)
				nb.T += 1
				return poserTapis(ctx, false), nil, { mobile = true, coule = 0, phase = 0 }
			end,
		},
		R = {
			taille = function()
				return 9, 2.8
			end,
			monteeMax = 0.5,
			serreMax = 0.6,
			aligne = true,
			poser = function(ctx)
				nb.R += 1
				-- On part d'un tapis qui ramène en arrière : le saut suivant est raccourci.
				return poserTapis(ctx, true), nil, { mobile = true, coule = 2, phase = 0 }
			end,
		},
		H = {
			-- Hélice : une passerelle qui tourne sur son axe.
			taille = function()
				return 11, 2.6
			end,
			monteeMax = 0.5,
			-- Assez de vide autour pour que le balayage d'une hélice élargie (carte cassée « helice-large ») ne heurte
			-- que la règle du rayon, pas les pièces voisines.
			serreFixe = 0.6,
			poser = function(ctx)
				nb.H += 1
				local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
				local p = bloc(
					ctx.dossier,
					"Pas",
					ctx.hx * 2,
					1.2,
					ctx.hz * 2,
					x,
					haut,
					z,
					Color3.fromRGB(200, 205, 215),
					Enum.Material.DiamondPlate
				)
				contour(p, accentDe(ctx.etage), 0.09)
				p:SetAttribute("Vitesse", (if nb.H % 2 == 0 then -1 else 1) * (36 + 24 * d))
				p:SetAttribute("Decalage", 0)
				etiqueter(p, "Helice")
				cylindre(p, "Moyeu", 0.3, 3, CFrame.new(x, haut + 0.15, z) * biblio.DEBOUT, JAUNE, Enum.Material.Metal)
				for _, s in { -1, 1 } do
					local b = Vector3.new(x, 0, z) + aligner(ctx.dir) * (s * 10)
					local bx = if ctx.axe == "X" then 2 else 2 * ctx.hx
					local bz = if ctx.axe == "X" then 2 * ctx.hz else 2
					fantome(bloc(p, "Bout", bx, 0.05, bz, b.X, haut + 0.05, b.Z, JAUNE, Enum.Material.Neon))
				end
				-- L'axe descend dans le vide (court dans les formes empilées : la spire du dessous n'est pas loin).
				local empile = ctx.forme == "spirale" or ctx.forme == "tour"
				local longAxe = if empile then 6 else 18
				cylindre(
					dDessous,
					"Axe",
					longAxe,
					2.2,
					CFrame.new(x, haut - 2.4 - longAxe / 2, z) * biblio.DEBOUT,
					ACIER_SOMBRE,
					Enum.Material.Metal
				)
				if not empile then
					cylindre(
						dDessous,
						"Carter",
						3,
						6,
						CFrame.new(x, haut - 2.4 - 19.5, z) * biblio.DEBOUT,
						JAUNE,
						Enum.Material.Metal
					)
				end
				return p
			end,
		},
		A = {
			taille = function(ctx)
				if math.abs(ctx.dir.X) >= math.abs(ctx.dir.Z) then
					return 4, 4
				end
				return 4, 4
			end,
			bouge = true,
			monteeMax = 0.5,
			serreFixe = 0.5,
			poser = function(ctx)
				return poserPlateforme(ctx, false)
			end,
		},
		U = {
			taille = function()
				return 4, 4
			end,
			bouge = true,
			monteeMax = 0.5,
			serreFixe = 0.5,
			poser = function(ctx)
				return poserPlateforme(ctx, true)
			end,
		},
		M = {
			taille = function()
				return 10, 3.5
			end,
			monteeMax = 0.5,
			serreMax = 0.55,
			aligne = true,
			poser = function(ctx)
				local p = bloc(
					ctx.dossier,
					"Pas",
					ctx.hx * 2,
					1.2,
					ctx.hz * 2,
					ctx.x,
					ctx.haut,
					ctx.z,
					nuance(ACIER, 0.04),
					Enum.Material.Metal
				)
				contour(p, ROUGE, 0.07)
				dessous(ctx.x, ctx.haut - 1.2, ctx.z, ctx.hx, ctx.hz, ctx.forme)
				poserPresse(p, ctx)
				return p
			end,
		},
		Z = {
			taille = function()
				return 4, 3.5
			end,
			monteeMax = 0.5,
			serreMax = 0.6,
			aligne = true,
			poser = function(ctx)
				local p = bloc(
					ctx.dossier,
					"Pas",
					ctx.hx * 2,
					1.2,
					ctx.hz * 2,
					ctx.x,
					ctx.haut,
					ctx.z,
					nuance(ACIER, 0.04),
					Enum.Material.Metal
				)
				contour(p, ROUGE, 0.07)
				dessous(ctx.x, ctx.haut - 1.2, ctx.z, ctx.hx, ctx.hz, ctx.forme)
				poserLaser(p, ctx)
				return p
			end,
		},
		K = {
			taille = function()
				return 5, 3.4
			end,
			monteeMax = 0.5,
			serreMax = 0.55,
			aligne = true,
			poser = function(ctx)
				local p = dalle(ctx)
				poserBobine(p, ctx)
				return p
			end,
		},
		V = {
			taille = function(ctx)
				return 6.5 + 1.5 * (ctx.d or 0.5), 2.1
			end,
			monteeMax = 0.5,
			serreMax = 0.55,
			aligne = true,
			poser = function(ctx)
				local p = bloc(
					ctx.dossier,
					"Pas",
					ctx.hx * 2,
					1.2,
					ctx.hz * 2,
					ctx.x,
					ctx.haut,
					ctx.z,
					nuance(ACIER_CLAIR, 0.04),
					Enum.Material.DiamondPlate
				)
				contour(p, Color3.fromRGB(200, 235, 255), 0.07)
				dessous(ctx.x, ctx.haut - 1.2, ctx.z, ctx.hx, ctx.hz, ctx.forme)
				poserSoufflerie(p, ctx)
				-- Le vent dévie le saut qui en part : il est raccourci.
				return p, nil, { mobile = true, coule = 0, phase = 0 }
			end,
		},
		B = {
			taille = function()
				return 2.6, 2.6
			end,
			serreMax = 0.62,
			poser = function(ctx)
				nb.B += 1
				local x, haut, z = ctx.x, ctx.haut, ctx.z
				local accent = accentDe(ctx.etage)
				local trappe = bloc(
					ctx.dossier,
					"Pas",
					5.2,
					1.2,
					5.2,
					x,
					haut,
					z,
					ACIER:Lerp(accent, 0.4),
					Enum.Material.DiamondPlate
				)
				contour(trappe, JAUNE, 0.08)
				for _, s in { -1, 1 } do
					fantome(
						bloc(trappe, "Hachure", 5, 0.05, 0.5, x, haut + 0.05, z + s * 2.2, NOIR, Enum.Material.Metal)
					)
				end
				local suite = dernierBloc.etape == ctx.etape and dernierBloc.indice == ctx.indice - 1
				local decalage = if suite then dernierBloc.decalage + 1.4 else (ctx.etape * 0.9) % 4.2
				dernierBloc = { etape = ctx.etape, indice = ctx.indice, decalage = decalage }
				trappe:SetAttribute("Periode", 4.2)
				trappe:SetAttribute("DureeAbsence", 1.4)
				trappe:SetAttribute("Decalage", decalage)
				etiqueter(trappe, "BlocRythme")
				dessous(x, haut - 1.2, z, 2.6, 2.6, ctx.style)
				return trappe
			end,
		},
		E = {
			taille = function()
				return 3.2, 3.2
			end,
			serreMax = 0.6,
			poser = function(ctx)
				nb.E += 1
				local plaque = bloc(
					ctx.dossier,
					"Pas",
					6.4,
					1,
					6.4,
					ctx.x,
					ctx.haut,
					ctx.z,
					nuance(ROUILLE, 0.08),
					Enum.Material.CorrodedMetal
				)
				contour(plaque, ROUGE, 0.06)
				plaque:SetAttribute("DelaiChute", 0.6 - 0.2 * ctx.d)
				plaque:SetAttribute("DelaiRetour", 4)
				etiqueter(plaque, "Effondrable")
				return plaque
			end,
		},
		L = {
			-- Pierre de coulée : un plot de fonte refroidie dans la nappe qui monte.
			taille = function()
				return 2.8, 2.8
			end,
			monteeMax = 0,
			serreMax = 0.62,
			poser = function(ctx)
				nb.L += 1
				local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
				local p = bloc(
					ctx.dossier,
					"Pas",
					ctx.hx * 2,
					1.2,
					ctx.hz * 2,
					x,
					haut,
					z,
					nuance(Color3.fromRGB(70, 62, 60), 0.08),
					Enum.Material.Basalt
				)
				contour(p, FONTE, 0.07)
				local periode = 8 - 2 * d
				local nappe = LaveMontante.construire(ctx.dossier, CFrame.new(x, haut - 0.6, z), {
					taille = 0.5,
					variante = if nb.L % 3 == 0 then 2 else 1,
					couleur = FONTE,
					attributs = { Periode = periode, Decalage = (nb.L * 2.3) % periode },
				})
				nappe.Name = "Fonte"
				-- Une zone qui tue, pas un bord : le contrôle des bords ne la prend pas pour un sol traversable.
				etiqueter(nappe, "Mortel")
				for _, enfant in nappe:GetDescendants() do
					if enfant:IsA("BasePart") then
						etiqueter(enfant, "Mortel")
					end
				end
				-- La lingotière : un bac d'acier sous la nappe.
				local fond = haut - 0.6 - nappe.Size.Y - 0.6
				piece(dDessous, "Lingotiere", 13, 1.2, 13, CFrame.new(x, fond, z), ACIER_SOMBRE, Enum.Material.Metal)
				-- Ses parois montent jusqu'à 1,8 stud sous la pierre : la fonte au repos affleure dans le bac.
				local hp = haut - 1.8 - fond
				for _, s in { -1, 1 } do
					piece(
						dDessous,
						"Paroi",
						13,
						hp,
						0.8,
						CFrame.new(x, fond + hp / 2, z + s * 6.6),
						ROUILLE,
						Enum.Material.CorrodedMetal
					)
					piece(
						dDessous,
						"Paroi",
						0.8,
						hp,
						13,
						CFrame.new(x + s * 6.6, fond + hp / 2, z),
						ROUILLE,
						Enum.Material.CorrodedMetal
					)
				end
				return p
			end,
		},
	}

	---------------------------------------------------------------------------------------------------------------
	-- Le chemin : neuf étages, 24 étapes (Mondes.obtenir("usine").nbEtapes).
	-- Le tour de la halle (spec vague 2c) : les étages longs serpentent (plan « S » ou en Z) le long des murs, les formes
	-- compactes tiennent les coins. Quai et parc à bobines vers +X le long du mur sud, tour de refroidissement au coin
	-- sud-est, aiguillage vers +Z le long du mur est, haut-fourneau au coin nord-est, chaîne de montage et entrepôt vers
	-- -X le long du mur nord, grande cheminée au coin nord-ouest, combles en épingles qui redescendent le mur ouest. On
	-- voit à travers la halle les étages déjà faits, sans jamais passer au-dessus d'eux.
	local X, NX, Z, NZ = Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1)
	local ETAGES = {
		{
			forme = "couloir",
			cap = Z,
			-- Serpentin (nord, est, sud, est, nord, est) qui avance vers +X ; le dernier tronçon court (les deux autres
			-- de côté allongés : même sortie) : la file qui entre dans l'étage 2 reste sous les 200 studs.
			plan = { 117, -90, 130, -90, 117, 90, 130, 90, 117, -90, 90 },
			montee = 8,
			etapes = {
				{ nom = "Quai de chargement", recette = "ddTddpd", d = 0.05 },
				{ nom = "Palettes", recette = "dpdBddp", d = 0.1 },
				{ nom = "Tapis roulants", recette = "dTdRdTd", d = 0.15 },
			},
		},
		{
			forme = "ilots",
			cap = NZ,
			plan = { 117, 90, 130, 90, 117, -90, 130, -90, 117, 90, 90 }, -- avance vers +X, dernier tronçon court
			largeur = 28,
			pas = 26,
			relief = 3,
			montee = 12,
			etapes = {
				{ nom = "Le parc à bobines", recette = "ddAdd", d = 0.2 },
				{ nom = "Plaques rouillées", recette = "dEdBdd", d = 0.24 },
				{ nom = "Le pilon", recette = "ddMdd", d = 0.28 },
			},
		},
		{
			forme = "tour",
			cap = NZ, -- on y entre par un virage (l'étage 2 finit vers l'est)
			approche = 34,
			rayon = 15,
			tours = 2.25,
			sens = 1, -- ressort vers +Z
			montee = 44,
			etapes = {
				{ nom = "Le pied de la tour", recette = "dBdEd", d = 0.31 },
				{ nom = "La tour de refroidissement", recette = "dEdBBdEd", d = 0.34 },
			},
		},
		{
			forme = "bifurcation",
			cap = Z,
			plan = { 200, 90, 100, -90, 80 }, -- en Z : décalé vers l'intérieur de la halle après l'aiguillage
			corde = 150,
			ampleur = 60,
			sens = -1, -- la boucle sûre passe côté +X, le long du mur
			montee = 10,
			risque = "MBMBM",
			etapes = {
				{ nom = "L'aiguillage", recette = "ddHddd", d = 0.38 },
				{ nom = "Le triage", recette = "dKdAdd", d = 0.42 },
			},
		},
		{
			forme = "spirale",
			role = "PassageMarquant",
			cap = NX,
			virage = 8, -- virage serré à l'entrée : la file de l'aiguillage ne se prolonge pas dans la spirale
			rayon = 34,
			tours = 3,
			sens = -1, -- autour d'un creuset au coin nord-est, hors de l'anneau
			montee = 105, -- 35 studs par tour : une nappe tient entre deux spires
			etapes = {
				{ nom = "Le haut-fourneau", recette = "ddLLdd", d = 0.45 },
				{ nom = "Le creuset", recette = "dLdHdLd", d = 0.49 },
				{ nom = "Le gueulard", recette = "dEdLLdBd", d = 0.53 },
			},
		},
		{
			forme = "couloir",
			cap = NZ,
			plan = { 117, -90, 130, -90, 117, 90, 130, 90, 117, -90, 90 }, -- avance vers -X, dernier tronçon court
			montee = 14,
			etapes = {
				{ nom = "La chaîne de montage", recette = "dTdMdTd", d = 0.56 },
				{ nom = "Les soudeuses", recette = "dZddZd", d = 0.59 },
				{ nom = "Le laminoir", recette = "dRdKdRd", d = 0.62 },
			},
		},
		{
			forme = "ilots",
			cap = Z,
			plan = { 110, 90, 130, 90, 110, -90, 130, -90, 110, 90, 70 }, -- avance vers -X, dernier tronçon court
			largeur = 30,
			pas = 24,
			relief = 3,
			montee = 20,
			etapes = {
				{ nom = "Le monte-charge", recette = "ddUdd", d = 0.65 },
				{ nom = "Les souffleries", recette = "dVddVd", d = 0.68 },
				{ nom = "L'entrepôt suspendu", recette = "dAdVdEdKd", d = 0.72 },
			},
		},
		{
			forme = "tour",
			cap = Z, -- on y entre par un virage (l'étage 7 finit vers l'ouest)
			approche = 64,
			rayon = 15,
			tours = 2.25,
			sens = 1, -- ressort vers -Z
			montee = 46,
			etapes = {
				{ nom = "Le pied de la cheminée", recette = "dEdBd", d = 0.76 },
				{ nom = "La grande cheminée", recette = "dBdEdBBdEd", d = 0.8 },
			},
		},
		{
			forme = "epingles",
			role = "DefiFinal",
			cap = NZ,
			largeur = 96,
			branches = 6,
			ecart = 24,
			sens = -1, -- les branches s'empilent vers -X, hors de l'anneau
			montee = 70,
			etapes = {
				{ nom = "Les combles", recette = "dMdZdHdVd", d = 0.86 },
				{ nom = "La dernière ronde", recette = "dKdUdEdRLLd", d = 0.92 },
				{ nom = "Le dernier quart", recette = "dBBdMdZdAdHd", d = 0.98 },
			},
		},
	}
	local ARRIVEE = "Fin de service"

	local x0, z0 = CX - 380, CZ - 200
	local res = Etages.construire({
		racine = dChemin,
		monde = ID,
		nomDepart = "Usine",
		arrivee = ARRIVEE,
		depart = Vector3.new(x0, BASE, z0),
		cap = X,
		theme = {
			dalle = dalle,
			balise = balise,
			obstacles = OBSTACLES,
		},
		etages = ETAGES,
	})
	local emprises = res.emprises
	local cheminProche = emprises
	local arrivee = res.arrivee

	-- Les pièces du chemin (Pas et Bis), boîtes alignées, pour le décor et les nappes.
	local marches = {}
	for _, d in dChemin:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:match("^Pas%d+$") or d.Name:match("^Bis%d+$")) then
			local mn, mx = boite(d)
			table.insert(marches, { mn = mn, mx = mx, part = d })
		end
	end

	local function loinDe(liste, x: number, y: number, z: number, marge: number, bas: number?, haut: number?): boolean
		for _, e in liste do
			local gx = math.max(0, math.abs(x - e.x) - e.hx)
			local gz = math.max(0, math.abs(z - e.z) - e.hz)
			if gx * gx + gz * gz < marge * marge and y > e.haut - (bas or 40) and y < e.haut + (haut or 30) then
				return false
			end
		end
		return true
	end
	local function loinDuChemin(x: number, y: number, z: number, marge: number, bas: number?, haut: number?): boolean
		return loinDe(cheminProche, x, y, z, marge, bas, haut)
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le décor propre à chaque forme d'étage.
	local function fut(m, c, bas: number, sommet: number, rayon: number, couleur, materiau, bandes, couleurBande)
		local n = math.max(1, math.ceil((sommet - bas) / 30))
		local ht = (sommet - bas) / n
		for k = 0, n - 1 do
			cylindre(
				m,
				"Fut",
				ht,
				rayon * 2,
				CFrame.new(c.X, bas + (k + 0.5) * ht, c.Z) * biblio.DEBOUT,
				nuance(couleur, 0.04),
				materiau
			)
			if bandes then
				cylindre(
					m,
					"Bande",
					2,
					rayon * 2 + 0.4,
					CFrame.new(c.X, bas + (k + 1) * ht - 2, c.Z) * biblio.DEBOUT,
					if k % 2 == 0 then couleurBande else Color3.fromRGB(240, 240, 240),
					Enum.Material.Metal
				)
			end
		end
	end
	-- Consoles radiales : de chaque pièce d'un étage en spirale vers le fût du milieu, 1,2 stud sous elle.
	local function consoles(info, rayonFut: number)
		local c = info.centre
		for _, e in info.pieces do
			local v = Vector3.new(e.x - c.X, 0, e.z - c.Z)
			local r = v.Magnitude
			if r > rayonFut + 3 then
				local u = v.Unit
				local y = e.haut - 1.2 - 2.4 - 0.4
				local a = Vector3.new(c.X, y, c.Z) + u * (rayonFut - 0.5)
				local b = Vector3.new(c.X, y, c.Z) + u * (r - 1)
				-- Pas de console dont la boîte frôle une autre pièce (elle semblerait en prolonger le bord) : retirée.
				local console = tube(dStructure, "Console", a, b, 0.8, ACIER_SOMBRE, Enum.Material.Metal)
				local mn, mx = boite(console)
				for _, o in marches do
					local sienne = e.x > o.mn.X
						and e.x < o.mx.X
						and e.z > o.mn.Z
						and e.z < o.mx.Z
						and math.abs(e.haut - o.mx.Y) < 0.3
					local gx = math.max(0, o.mn.X - mx.X, mn.X - o.mx.X)
					local gz = math.max(0, o.mn.Z - mx.Z, mn.Z - o.mx.Z)
					if
						not sienne
						and gx * gx + gz * gz <= 1.5 * 1.5
						and mx.Y >= o.mx.Y - 3.2
						and mn.Y <= o.mx.Y + 6
					then
						console.Parent = nil
						break
					end
				end
			end
		end
	end

	local function decorEtage(info)
		local f = info.forme
		local accent = accentDe(info.numero)
		if f == "spirale" then
			-- LE HAUT-FOURNEAU (passage marquant) : on monte en spirale dans sa cuve de brique réfractaire cerclée
			-- d'acier, autour du creuset de fonte qui rougeoie ; portes là où le chemin entre et sort ; tuyères,
			-- gueulard qui crache, rigole de coulée au pied.
			local m = Instance.new("Model")
			m.Name = "PassageMarquant_HautFourneau"
			m.Parent = dFormes
			local c = info.centre
			local rayonMur = info.rayon + 11
			local bas, haut = SOL, info.haut + 26
			local bandes = math.ceil((haut - bas) / 18)
			local secteurs = 32
			local hb = (haut - bas) / bandes
			for k = 0, secteurs - 1 do
				local a = (k + 0.5) / secteurs * 2 * math.pi
				local px, pz = c.X + math.cos(a) * rayonMur, c.Z + math.sin(a) * rayonMur
				for b = 0, bandes - 1 do
					local y = bas + (b + 0.5) * hb
					if loinDuChemin(px, y, pz, 8, hb / 2 + 3.2, hb / 2 + 9) then
						local cercle = b % 3 == 2
						piece(
							m,
							if cercle then "Cerclage" else "Cuve",
							2 * math.pi * rayonMur / secteurs + 1.2,
							hb + 0.6,
							if cercle then 4 else 3.2,
							CFrame.lookAt(Vector3.new(px, y, pz), Vector3.new(c.X, y, c.Z)),
							if cercle then ACIER_SOMBRE else nuance(REFRACTAIRE, 0.07),
							if cercle then Enum.Material.Metal else Enum.Material.Brick
						)
					end
				end
			end
			-- Le creuset : une colonne de fonte qui rougeoie au milieu, fendue de lueurs.
			local rayonCreuset = 11
			for k = 0, 5 do
				local y1 = bas + k * (info.haut + 10 - bas) / 6
				local y2 = bas + (k + 1) * (info.haut + 10 - bas) / 6
				local seg = cylindre(
					m,
					"Creuset",
					y2 - y1,
					rayonCreuset * 2,
					CFrame.new(c.X, (y1 + y2) / 2, c.Z) * biblio.DEBOUT * CFrame.Angles(k * 0.7, 0, 0),
					if k % 2 == 0 then Color3.fromRGB(90, 40, 25) else Color3.fromRGB(110, 50, 30),
					Enum.Material.CrackedLava
				)
				seg.CastShadow = false
				if k % 2 == 1 then
					lumiere(seg, FONTE, 60, 2.2)
				end
			end
			for k = 1, 12 do
				local y = bas + k * (info.haut - bas) / 13
				local veine = boule(
					m,
					"Lueur",
					entre(1.6, 2.6),
					c.X + math.cos(k * 2.3) * (rayonCreuset + 0.2),
					y,
					c.Z + math.sin(k * 2.3) * (rayonCreuset + 0.2),
					FONTE,
					Enum.Material.Neon
				)
				veine.CastShadow = false
			end
			consoles(info, rayonCreuset)
			-- Tuyères : une couronne de buses bleuies au pied de la cuve, et la ceinture de vent chaud.
			for k = 0, 15 do
				local a = k * 2 * math.pi / 16
				local p0 =
					Vector3.new(c.X + math.cos(a) * (rayonMur + 1.5), bas + 14, c.Z + math.sin(a) * (rayonMur + 1.5))
				local p1 = Vector3.new(c.X + math.cos(a) * (rayonMur + 7), bas + 20, c.Z + math.sin(a) * (rayonMur + 7))
				tube(m, "Tuyere", p0, p1, 1.4, ACIER, Enum.Material.Metal)
				boule(m, "Regard", 1, p0.X, p0.Y, p0.Z, Color3.fromRGB(190, 230, 255), Enum.Material.Neon).CastShadow =
					false
			end
			for k = 0, 23 do
				local a1, a2 = k * 2 * math.pi / 24, (k + 1) * 2 * math.pi / 24
				local r = rayonMur + 7
				tube(
					m,
					"CeintureDeVent",
					Vector3.new(c.X + math.cos(a1) * r, bas + 20, c.Z + math.sin(a1) * r),
					Vector3.new(c.X + math.cos(a2) * r, bas + 20, c.Z + math.sin(a2) * r),
					3.2,
					ROUILLE,
					Enum.Material.CorrodedMetal
				)
			end
			-- Le gueulard : un chapeau conique au-dessus de la cuve, deux conduites de gaz, flammes et fumée.
			for k = 0, 3 do
				cylindre(
					m,
					"Gueulard",
					6,
					(rayonMur + 2) * 2 * (1 - k * 0.2),
					CFrame.new(c.X, haut + 3 + k * 6, c.Z) * biblio.DEBOUT,
					nuance(ACIER_SOMBRE, 0.05),
					Enum.Material.Metal
				)
			end
			local bouche = boule(m, "Bouche", 10, c.X, haut + 28, c.Z, FONTE, Enum.Material.Neon)
			lumiere(bouche, FONTE, 80, 2)
			local feu = Instance.new("Fire")
			feu.Size = 16
			feu.Heat = 20
			feu.Color = FONTE
			feu.SecondaryColor = Color3.fromRGB(255, 220, 120)
			feu.Parent = bouche
			vapeur(bouche, 6, Color3.fromRGB(120, 110, 105))
			for _, s in { -1, 1 } do
				local a = Vector3.new(c.X + s * 14, haut + 26, c.Z)
				tube(m, "Conduite", a, a + Vector3.new(s * 30, 30, 0), 5, ROUILLE, Enum.Material.CorrodedMetal)
			end
			-- La rigole de coulée au pied, qui file vers la poche sur son wagon.
			local dirRigole = Vector3.new(0, 0, -1)
			local d0 = Vector3.new(c.X, SOL + 0.4, c.Z) + dirRigole * (rayonMur + 1)
			local d1 = d0 + dirRigole * 46
			local rigole = tube(m, "Rigole", d0, d1, 3, FONTE, Enum.Material.Neon)
			rigole.CastShadow = false
			lumiere(rigole, FONTE, 30, 1.6)
			for _, s in { -1, 1 } do
				tube(
					m,
					"Berge",
					d0 + Vector3.new(s * 2.6, 0.6, 0),
					d1 + Vector3.new(s * 2.6, 0.6, 0),
					1.8,
					REFRACTAIRE,
					Enum.Material.Brick
				)
			end
			cylindre(
				m,
				"Poche",
				10,
				12,
				CFrame.new(d1.X, SOL + 8, d1.Z - 8) * biblio.DEBOUT,
				ACIER_SOMBRE,
				Enum.Material.Metal
			)
			local bain = cylindre(
				m,
				"Bain",
				0.4,
				10.4,
				CFrame.new(d1.X, SOL + 13, d1.Z - 8) * biblio.DEBOUT,
				FONTE,
				Enum.Material.Neon
			)
			lumiere(bain, FONTE, 26, 1.4)
			vapeur(bain, 4)
			piece(m, "Wagon", 14, 3, 16, CFrame.new(d1.X, SOL + 1.5, d1.Z - 8), ACIER_SOMBRE, Enum.Material.Metal)
			-- Enseigne de la cuve.
			local enseigne = piece(
				m,
				"Enseigne",
				16,
				4,
				0.4,
				CFrame.lookAt(
					Vector3.new(c.X, bas + 30, c.Z - rayonMur - 2.2),
					Vector3.new(c.X, bas + 30, c.Z - rayonMur - 10)
				),
				JAUNE,
				Enum.Material.Metal
			)
			texte(Enum.NormalId.Front, "HAUT-FOURNEAU N° 2", NOIR, JAUNE).Parent = enseigne
		elseif f == "tour" then
			local premier = info.numero <= 4
			local m = Instance.new("Model")
			m.Name = if premier then "TourDeRefroidissement" else "GrandeCheminee"
			m.Parent = dFormes
			local c = info.centre
			local rayon = info.rayon - 3.6 * 1.45 - 1.6
			if premier then
				-- Tour de refroidissement : un fût de béton évasé en bas, des tuyaux, la buée au sommet.
				fut(m, c, SOL, info.haut + 4, rayon, BETON, Enum.Material.Concrete, false)
				cylindre(
					m,
					"Couronne",
					2,
					rayon * 2 + 1,
					CFrame.new(c.X, info.haut + 5, c.Z) * biblio.DEBOUT,
					accent,
					Enum.Material.Metal
				)
				local sommet =
					boule(m, "Buee", 4, c.X, info.haut + 6, c.Z, Color3.fromRGB(230, 235, 240), Enum.Material.Glass)
				sommet.Transparency = 0.6
				vapeur(sommet, 10)
				for k = 0, 3 do
					local a = k * math.pi / 2 + 0.4
					local p0 =
						Vector3.new(c.X + math.cos(a) * (rayon - 0.5), SOL + 30, c.Z + math.sin(a) * (rayon - 0.5))
					tube(
						m,
						"Tuyau",
						p0,
						p0 + Vector3.new(math.cos(a) * 30, -30, math.sin(a) * 30),
						2.4,
						BLEU,
						Enum.Material.Metal
					)
				end
			else
				-- La grande cheminée : brique, bagues rouges et blanches, elle perce le toit et fume.
				fut(m, c, SOL, info.haut + 120, rayon, BRIQUE, Enum.Material.Brick, true, ROUGE)
				local f2 = boule(m, "Fumee", 3, c.X, info.haut + 121, c.Z, ACIER_SOMBRE, Enum.Material.Metal)
				vapeur(f2, 10, Color3.fromRGB(110, 105, 100))
				local feu = boule(m, "Balise", 1.6, c.X + rayon, info.haut + 110, c.Z, ROUGE, Enum.Material.Neon)
				lumiere(feu, ROUGE, 30, 1.5)
			end
			consoles(info, rayon)
		elseif f == "bifurcation" then
			-- LA PRESSE GÉANTE : le chemin court et risqué de l'aiguillage passe tout droit sous elle (ses presses
			-- « M » balaient la passerelle) ; le chemin sûr la contourne. Colonnes de part et d'autre, sommier jaune
			-- et noir, coulisseau au-dessus des portiques, table et socle sous la passerelle.
			local branche = info.dossier:FindFirstChild("Bifurcation")
			local bis = {}
			if branche then
				for _, d in branche:GetChildren() do
					if d:IsA("BasePart") and d.Name:match("^Bis%d+$") then
						table.insert(bis, d)
					end
				end
			end
			if #bis >= 2 then
				local sx, sz, hb = 0, 0, math.huge
				local mnx, mxx, mnz, mxz = math.huge, -math.huge, math.huge, -math.huge
				for _, d in bis do
					local c = d.CFrame.Position
					sx += c.X
					sz += c.Z
					hb = math.min(hb, c.Y + d.Size.Y / 2)
					mnx, mxx = math.min(mnx, c.X), math.max(mxx, c.X)
					mnz, mxz = math.min(mnz, c.Z), math.max(mxz, c.Z)
				end
				sx, sz = sx / #bis, sz / #bis
				local axeX = (mxx - mnx) >= (mxz - mnz) -- axe du chemin risqué
				local longueur = math.max(mxx - mnx, mxz - mnz) * 0.55
				local m = Instance.new("Model")
				m.Name = "PresseGeante"
				m.Parent = dFormes
				local L, T = if axeX then longueur else 26, if axeX then 26 else longueur
				for _, a in { -1, 1 } do
					for _, b in { -1, 1 } do
						local cx = sx + (if axeX then a * L / 2 else b * 13)
						local cz = sz + (if axeX then b * 13 else a * L / 2)
						piece(
							m,
							"Colonne",
							3.5,
							hb + 44 - SOL,
							3.5,
							CFrame.new(cx, (hb + 44 + SOL) / 2, cz),
							ACIER_SOMBRE,
							Enum.Material.Metal
						)
						piece(m, "Embase", 6, 3, 6, CFrame.new(cx, SOL + 1.5, cz), BETON, Enum.Material.Concrete)
					end
				end
				piece(m, "Sommier", L + 6, 9, T + 6, CFrame.new(sx, hb + 46, sz), JAUNE, Enum.Material.Metal)
				for k = -3, 3 do
					local o = k * (if axeX then L else T) / 7
					piece(
						m,
						"Hachure",
						if axeX then 3 else T + 6.2,
						9.2,
						if axeX then T + 6.2 else 3,
						CFrame.new(sx + (if axeX then o else 0), hb + 46, sz + (if axeX then 0 else o)),
						if k % 2 == 0 then NOIR else JAUNE,
						Enum.Material.Metal
					)
				end
				piece(
					m,
					"Coulisseau",
					L - 4,
					8,
					T - 8,
					CFrame.new(sx, hb + 28, sz),
					nuance(ACIER, 0.04),
					Enum.Material.DiamondPlate
				)
				for _, a in { -1, 1 } do
					local v = Vector3.new(sx, hb + 37, sz)
						+ (if axeX then Vector3.new(a * L / 4, 0, 0) else Vector3.new(0, 0, a * T / 4))
					cylindre(m, "Verin", 10, 4, CFrame.new(v) * biblio.DEBOUT, ACIER_CLAIR, Enum.Material.Metal)
				end
				piece(m, "Table", L + 2, 5, T, CFrame.new(sx, hb - 16, sz), ACIER_SOMBRE, Enum.Material.Metal)
				piece(
					m,
					"Socle",
					L + 8,
					hb - 18.5 - SOL,
					T + 8,
					CFrame.new(sx, (hb - 18.5 + SOL) / 2, sz),
					BETON,
					Enum.Material.Concrete
				)
				local voyant = boule(m, "Voyant", 2.4, sx, hb + 52, sz, ROUGE, Enum.Material.Neon)
				lumiere(voyant, ROUGE, 40, 1.5)
				local enseigne = piece(
					m,
					"Plaque",
					if axeX then 0.4 else 18,
					3.5,
					if axeX then 18 else 0.4,
					CFrame.new(
						sx + (if axeX then -(L / 2 + 3.3) else 0),
						hb + 46,
						sz + (if axeX then 0 else -(T / 2 + 3.3))
					),
					NOIR,
					Enum.Material.Metal
				)
				texte(if axeX then Enum.NormalId.Left else Enum.NormalId.Front, "PRESSE 3000 T", JAUNE, NOIR).Parent =
					enseigne
			end
		elseif f == "epingles" then
			-- Les combles : un poteau de charpente monte du sol sous chaque épingle (au centre du virage, là où il n'y
			-- a pas de dalle).
			local pts = info.pieces
			for k = 2, #pts - 1 do
				local a, b, c = pts[k - 1], pts[k], pts[k + 1]
				local u1 = Vector3.new(b.x - a.x, 0, b.z - a.z)
				local u2 = Vector3.new(c.x - b.x, 0, c.z - b.z)
				if u1.Magnitude > 0 and u2.Magnitude > 0 and u1.Unit:Dot(u2.Unit) < -0.2 then
					local centre = Vector3.new((a.x + c.x) / 2, b.haut - 8, (a.z + c.z) / 2)
					if loinDe(pts, centre.X, centre.Y, centre.Z, 3, 400, 10) then
						piece(
							dFormes,
							"PoteauDeCharpente",
							2.4,
							centre.Y - SOL,
							2.4,
							CFrame.new(centre.X, (centre.Y + SOL) / 2, centre.Z),
							ACIER_SOMBRE,
							Enum.Material.Metal
						)
						local l = piece(
							dFormes,
							"Lanterne",
							2,
							1,
							2,
							CFrame.new(centre.X, centre.Y + 0.5, centre.Z),
							SODIUM,
							Enum.Material.Neon
						)
						lumiere(l, SODIUM, 26, 1.2)
					end
				end
			end
		end
	end
	for _, info in res.etages do
		decorEtage(info)
	end
	for _, g in gyrophares do
		local voisins = 0
		for _, e in emprises do
			local gx = math.max(0, math.abs(g.x - e.x) - e.hx)
			local gz = math.max(0, math.abs(g.z - e.z) - e.hz)
			if gx * gx + gz * gz < 2.6 * 2.6 and math.abs(e.haut - g.haut) < 12 then
				voisins += 1
			end
		end
		if voisins <= 1 then -- sa balise seulement
			piece(dEclairage, "MatGyro", 0.5, 7, 0.5, CFrame.new(g.x, g.haut - 0.5, g.z), JAUNE, Enum.Material.Metal)
			local gyro = boule(dEclairage, "Gyrophare", 1.2, g.x, g.haut + 3.6, g.z, CYAN, Enum.Material.Neon)
			gyro.CastShadow = false
			if g.eclaire then
				lumiere(gyro, CYAN, 18, 1.2)
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- La halle, autour du chemin.
	local minX, maxX, minZ, maxZ, plusHaut = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	for _, e in emprises do
		minX, maxX = math.min(minX, e.x - e.hx), math.max(maxX, e.x + e.hx)
		minZ, maxZ = math.min(minZ, e.z - e.hz), math.max(maxZ, e.z + e.hz)
		plusHaut = math.max(plusHaut, e.haut)
	end
	for _, info in res.etages do
		if info.centre then
			local r = info.rayon + 24
			minX, maxX = math.min(minX, info.centre.X - r), math.max(maxX, info.centre.X + r)
			minZ, maxZ = math.min(minZ, info.centre.Z - r), math.max(maxZ, info.centre.Z + r)
		end
	end
	local x1, x2, z1, z2 = minX - 50, maxX + 50, minZ - 50, maxZ + 50
	local mx, mz = (x1 + x2) / 2, (z1 + z2) / 2
	local HAUT = plusHaut + 50 -- le toit, au-dessus des combles
	vide.Size = Vector3.new(x2 - x1, 2, z2 - z1)
	vide.CFrame = CFrame.new(mx, SOL + 3, mz)
	-- Sol de décor (sous la zone mortelle : on n'y marche jamais), lignes jaunes.
	biblio.decor(
		biblio.boite(dHalle, "Sol", x1, x2, SOL - 2, SOL, z1, z2, Color3.fromRGB(88, 88, 92), Enum.Material.Concrete)
	)
	for z = z1 + 30, z2 - 30, 60 do
		piece(dSol, "LigneSol", x2 - x1 - 40, 0.05, 0.8, CFrame.new(mx, SOL + 0.03, z), JAUNE, Enum.Material.Neon).Transparency =
			0.35
	end
	-- Murs : soubassement de brique, tôle, lisses, deux rangs de fenêtres, piliers ; lampes au sodium aux piliers.
	local nbLampes = 0
	local function mur(nom: string, ax: number, az: number, bx: number, bz: number, nx: number, nz: number)
		local cx, cz = (ax + bx) / 2, (az + bz) / 2
		local l = math.max(math.abs(bx - ax), math.abs(bz - az))
		local enX = math.abs(bx - ax) > math.abs(bz - az)
		local sx, sz = if enX then l else 2, if enX then 2 else l
		piece(dHalle, nom .. "Brique", sx, 24, sz, CFrame.new(cx, SOL + 12, cz), BRIQUE, Enum.Material.Brick)
		piece(
			dHalle,
			nom .. "Tole",
			sx,
			HAUT - SOL - 24,
			sz,
			CFrame.new(cx, (HAUT + SOL + 24) / 2, cz),
			Color3.fromRGB(150, 158, 165),
			Enum.Material.CorrodedMetal
		)
		for y = SOL + 60, HAUT - 20, 60 do
			piece(
				dHalle,
				"Lisse",
				if enX then l else 2.6,
				1.2,
				if enX then 2.6 else l,
				CFrame.new(cx, y, cz),
				ACIER_SOMBRE,
				Enum.Material.Metal
			)
		end
		local nbTravees = math.floor(l / 30)
		for k = 0, nbTravees - 1 do
			local t = -l / 2 + 15 + k * 30
			local fx, fz = if enX then cx + t else cx, if enX then cz else cz + t
			for _, hf in { 0.45, 0.8 } do
				local f = piece(
					dHalle,
					"Fenetre",
					if enX then 16 else 2.4,
					22,
					if enX then 2.4 else 16,
					CFrame.new(fx, SOL + (HAUT - SOL) * hf, fz),
					Color3.fromRGB(150, 180, 215),
					Enum.Material.Glass
				)
				f.Transparency = 0.45
			end
			local px, pz = if enX then fx + 15 else fx, if enX then fz else fz + 15
			piece(
				dHalle,
				"Pilier",
				if enX then 3 else 4,
				HAUT - SOL,
				if enX then 4 else 3,
				CFrame.new(px + nx * 1.5, (HAUT + SOL) / 2, pz + nz * 1.5),
				ACIER_SOMBRE,
				Enum.Material.Metal
			)
			if k % 3 == 1 then
				for _, hl in { 0.3, 0.62 } do
					local y = SOL + (HAUT - SOL) * hl
					local lampe = piece(
						dEclairage,
						"Lampe",
						3,
						1,
						3,
						CFrame.new(px + nx * 4, y, pz + nz * 4),
						SODIUM,
						Enum.Material.Neon
					)
					local spot = Instance.new("SpotLight")
					spot.Face = Enum.NormalId.Bottom
					spot.Angle = 80
					spot.Range = 60
					spot.Brightness = 1.4
					spot.Color = SODIUM
					spot.Parent = lampe
					nbLampes += 1
				end
			end
		end
	end
	mur("MurNord", x1, z1, x2, z1, 0, 1)
	mur("MurSud", x1, z2, x2, z2, 0, -1)
	mur("MurOuest", x1, z1, x1, z2, 1, 0)
	mur("MurEst", x2, z1, x2, z2, -1, 0)
	-- Toit : fermes métalliques en travers, toiture et verrières en bandes.
	for x = x1 + 25, x2 - 10, 50 do
		piece(dHalle, "Ferme", 2, 2, z2 - z1, CFrame.new(x, HAUT - 4, mz), ACIER_SOMBRE, Enum.Material.Metal)
		piece(dHalle, "Entrait", 1.4, 1.4, z2 - z1, CFrame.new(x, HAUT - 16, mz), ACIER_SOMBRE, Enum.Material.Metal)
		for z = z1 + 20, z2 - 20, 40 do
			piece(dHalle, "Montant", 0.8, 12, 0.8, CFrame.new(x, HAUT - 10, z), ACIER_SOMBRE, Enum.Material.Metal)
		end
	end
	for x = x1, x2 - 50, 50 do
		piece(
			dHalle,
			"Toiture",
			30,
			2,
			z2 - z1,
			CFrame.new(x + 15, HAUT, mz),
			Color3.fromRGB(105, 110, 120),
			Enum.Material.CorrodedMetal
		)
		local verriere = piece(
			dHalle,
			"Verriere",
			20,
			1,
			z2 - z1,
			CFrame.new(x + 40, HAUT + 2, mz),
			Color3.fromRGB(190, 210, 235),
			Enum.Material.Glass
		)
		verriere.Transparency = 0.55
		verriere.CastShadow = false
	end
	-- Ponts roulants sous la toiture : chemins de roulement le long des murs nord et sud, poutres en travers, chariot,
	-- câble et crochet qui descend tant qu'il reste loin du chemin.
	local hRoulement = HAUT - 22
	for _, z in { z1 + 6, z2 - 6 } do
		piece(dHalle, "CheminDeRoulement", x2 - x1, 3, 2.4, CFrame.new(mx, hRoulement, z), JAUNE, Enum.Material.Metal)
		for x = x1 + 20, x2 - 20, 40 do
			piece(dHalle, "Corbeau", 2, 4, 3, CFrame.new(x, hRoulement - 3.5, z), ACIER_SOMBRE, Enum.Material.Metal)
		end
	end
	local ponts = 0
	for k = 1, 40 do
		if ponts >= 5 then
			break
		end
		local x = x1 + 40 + (x2 - x1 - 80) * ((k * 0.381966) % 1)
		local libre = true
		for z = z1 + 6, z2 - 6, 4 do
			libre = libre and loinDuChemin(x, hRoulement, z, 10, 12, 24)
		end
		if libre then
			ponts += 1
			piece(
				dHalle,
				"PontRoulant",
				4,
				4,
				z2 - z1 - 12,
				CFrame.new(x, hRoulement - 2, mz),
				JAUNE,
				Enum.Material.Metal
			)
			piece(
				dHalle,
				"PontRoulant",
				4,
				4,
				z2 - z1 - 12,
				CFrame.new(x + 6, hRoulement - 2, mz),
				JAUNE,
				Enum.Material.Metal
			)
			for _, s in { -1, 1 } do
				piece(
					dHalle,
					"Sommier",
					10,
					3,
					3,
					CFrame.new(x + 3, hRoulement + 1.5, mz + s * ((z2 - z1) / 2 - 6)),
					NOIR,
					Enum.Material.Metal
				)
			end
			local zc = z1 + 40 + (z2 - z1 - 80) * entre(0.1, 0.9)
			piece(dHalle, "Chariot", 9, 3, 7, CFrame.new(x + 3, hRoulement - 5.5, zc), NOIR, Enum.Material.Metal)
			local bas = hRoulement - 7
			while bas > SOL + 20 and loinDuChemin(x + 3, bas - 4, zc, 8, 12, 24) do
				bas -= 4
			end
			if bas < hRoulement - 11 then
				piece(
					dHalle,
					"Cable",
					0.3,
					hRoulement - 7 - bas,
					0.3,
					CFrame.new(x + 3, (hRoulement - 7 + bas) / 2, zc),
					ACIER,
					Enum.Material.Metal
				)
				cylindre(
					dHalle,
					"Moufle",
					2,
					2.4,
					CFrame.new(x + 3, bas, zc) * CFrame.Angles(0, math.pi / 2, 0),
					JAUNE,
					Enum.Material.Metal
				)
				piece(
					dHalle,
					"Crochet",
					0.8,
					2.6,
					1.6,
					CFrame.new(x + 3, bas - 2, zc),
					ACIER_SOMBRE,
					Enum.Material.Metal
				)
				if k % 2 == 0 and bas > SOL + 40 then
					-- Une charge suspendue : une bobine, ou une poutrelle élinguée.
					if loinDuChemin(x + 3, bas - 6, zc, 10, 14, 24) then
						cylindre(
							dHalle,
							"Charge",
							5,
							6,
							CFrame.new(x + 3, bas - 6, zc),
							nuance(ACIER_CLAIR, 0.08),
							Enum.Material.Metal
						)
					end
				end
			end
		end
	end

	-- Conduites aériennes : de longues tuyauteries en travers de la halle à plusieurs hauteurs, coupées là où elles
	-- passeraient près du chemin, colliers et suspentes, vannes, et le long des murs des faisceaux de câbles.
	local nbConduites = 0
	local function conduite(a, b, diametre: number, couleur, materiau)
		local l = (b - a).Magnitude
		local u = (b - a).Unit
		local debut = nil
		local pas = 4
		local n = math.floor(l / pas)
		for k = 0, n do
			local q = a + u * (k * pas)
			local libre = loinDuChemin(q.X, q.Y, q.Z, 7 + diametre / 2, 12 + diametre / 2, 22 + diametre / 2)
			if libre and not debut then
				debut = k
			end
			if (not libre or k == n) and debut then
				local fin = if libre then k else k - 1
				if fin - debut >= 4 then
					local qa, qb = a + u * (debut * pas), a + u * (fin * pas)
					tube(dHalle, "Conduite", qa, qb, diametre, couleur, materiau)
					nbConduites += 1
					for c = debut, fin, 5 do
						local qc = a + u * (c * pas)
						cylindre(
							dHalle,
							"Collier",
							0.6,
							diametre + 0.5,
							CFrame.lookAt(qc, qc + u) * CFrame.Angles(0, math.pi / 2, 0),
							ACIER_SOMBRE,
							Enum.Material.Metal
						)
						if c % 10 == 0 and loinDuChemin(qc.X, (qc.Y + HAUT) / 2, qc.Z, 7, 12, 22) then
							piece(
								dHalle,
								"Suspente",
								0.3,
								HAUT - 4 - qc.Y,
								0.3,
								CFrame.new(qc.X, (qc.Y + HAUT - 4) / 2, qc.Z),
								ACIER,
								Enum.Material.Metal
							)
						end
					end
					if math.random() < 0.5 then
						local qv = (qa + qb) / 2
						local volant = cylindre(
							dHalle,
							"Vanne",
							0.4,
							diametre + 2,
							CFrame.lookAt(qv, qv + u) * CFrame.Angles(0, math.pi / 2, 0),
							ROUGE,
							Enum.Material.Metal
						)
						if math.random() < 0.4 then
							vapeur(volant, 2)
						end
					end
				end
				debut = nil
			end
		end
	end
	local TEINTES =
		{ ROUILLE, Color3.fromRGB(60, 110, 160), Color3.fromRGB(70, 120, 70), ACIER, JAUNE:Lerp(ACIER, 0.4) }
	for k = 1, 26 do
		local y = SOL + 30 + (HAUT - SOL - 60) * ((k * 0.618034) % 1)
		local diametre = choisir({ 1.6, 2.4, 3.2, 4.5 })
		local couleur = choisir(TEINTES)
		local materiau = if couleur == ROUILLE then Enum.Material.CorrodedMetal else Enum.Material.Metal
		if k % 2 == 0 then
			local z = z1 + 20 + (z2 - z1 - 40) * ((k * 0.414) % 1)
			conduite(Vector3.new(x1 + 3, y, z), Vector3.new(x2 - 3, y, z), diametre, couleur, materiau)
		else
			local x = x1 + 20 + (x2 - x1 - 40) * ((k * 0.414) % 1)
			conduite(Vector3.new(x, y, z1 + 3), Vector3.new(x, y, z2 - 3), diametre, couleur, materiau)
		end
	end
	-- Faisceaux de conduites le long des murs (le chemin en est loin), avec leurs coudes qui descendent au sol.
	for _, z in { z1 + 3.5, z2 - 3.5 } do
		for h, y in { SOL + 26, SOL + 28.5, SOL + 31 } do
			tube(
				dHalle,
				"Faisceau",
				Vector3.new(x1 + 4, y, z),
				Vector3.new(x2 - 4, y, z),
				1.6 + h * 0.3,
				TEINTES[h],
				Enum.Material.Metal
			)
		end
		for x = x1 + 60, x2 - 60, 90 do
			tube(
				dHalle,
				"Descente",
				Vector3.new(x, SOL + 28.5, z),
				Vector3.new(x, SOL, z),
				2,
				ROUILLE,
				Enum.Material.CorrodedMetal
			)
		end
	end
	-- Passerelles de service le long des murs (décor : on ne les atteint pas), garde-corps, échelles.
	for _, cote in { { z1 + 9, 1 }, { z2 - 9, -1 } } do
		local z = cote[1]
		for _, y in { SOL + 70, SOL + 140 } do
			if y < HAUT - 30 then
				piece(
					dHalle,
					"Coursive",
					x2 - x1 - 10,
					0.6,
					4,
					CFrame.new(mx, y, z),
					ACIER_SOMBRE,
					Enum.Material.DiamondPlate
				)
				piece(
					dHalle,
					"GardeCorps",
					x2 - x1 - 10,
					0.3,
					0.3,
					CFrame.new(mx, y + 3.5, z + cote[2] * 2),
					JAUNE,
					Enum.Material.Metal
				)
				for x = x1 + 10, x2 - 10, 6 do
					piece(
						dHalle,
						"Barreau",
						0.25,
						3.5,
						0.25,
						CFrame.new(x, y + 1.75, z + cote[2] * 2),
						JAUNE,
						Enum.Material.Metal
					)
				end
				for x = x1 + 40, x2 - 40, 120 do
					piece(
						dHalle,
						"Echelle",
						1.6,
						y - SOL,
						0.3,
						CFrame.new(x, (y + SOL) / 2, z - cote[2] * 4.5),
						ACIER,
						Enum.Material.Metal
					)
				end
			end
		end
	end
	-- Lustres d'atelier : des lampes au sodium pendues aux fermes, au-dessus de chaque étage (loin du chemin).
	local suspendues = 0
	for x = x1 + 25, x2 - 10, 50 do
		for z = z1 + 40, z2 - 40, 90 do
			local bas = HAUT - 20 - entre(0, 60)
			if loinDuChemin(x, bas, z, 8, 12, 24) and loinDuChemin(x, (bas + HAUT) / 2, z, 8, 12, 24) then
				piece(
					dEclairage,
					"Suspente",
					0.2,
					HAUT - 16 - bas,
					0.2,
					CFrame.new(x, (HAUT - 16 + bas) / 2, z),
					NOIR,
					Enum.Material.Metal
				)
				local abat = cylindre(
					dEclairage,
					"AbatJour",
					1.2,
					4,
					CFrame.new(x, bas, z) * biblio.DEBOUT,
					ACIER_SOMBRE,
					Enum.Material.Metal
				)
				local ampoule = boule(dEclairage, "Ampoule", 1.4, x, bas - 0.8, z, SODIUM, Enum.Material.Neon)
				ampoule.CastShadow = false
				abat.CastShadow = false
				if suspendues % 4 == 0 then
					local spot = Instance.new("SpotLight")
					spot.Face = Enum.NormalId.Bottom
					spot.Angle = 70
					spot.Range = 50
					spot.Brightness = 1.2
					spot.Color = SODIUM
					spot.Parent = ampoule
				end
				suspendues += 1
			end
		end
	end

	-- Au sol : îlots de travail loin des poteaux (machines, cuves, piles de caisses, fûts, palettes, chariots
	-- élévateurs), vapeur et étincelles, panneaux de sécurité.
	local function auSol(marge: number)
		for _ = 1, 30 do
			local x, z = entre(x1 + 15, x2 - 15), entre(z1 + 15, z2 - 15)
			if loinDuChemin(x, SOL + 4, z, marge, 30, 30) then
				return x, z
			end
		end
		return nil
	end
	local function machine(x: number, z: number)
		local a = entre(0, 6.28)
		local cf = CFrame.new(x, SOL, z) * CFrame.Angles(0, a, 0)
		local l, p, h = entre(8, 14), entre(5, 8), entre(5, 9)
		piece(
			dSol,
			"Bati",
			l,
			h,
			p,
			cf * CFrame.new(0, h / 2, 0),
			nuance(choisir({ ACIER_SOMBRE, BLEU, Color3.fromRGB(70, 110, 80) }), 0.08),
			Enum.Material.Metal
		)
		piece(dSol, "Capot", l * 0.6, 2, p * 0.8, cf * CFrame.new(-l * 0.15, h + 1, 0), JAUNE, Enum.Material.Metal)
		cylindre(dSol, "Volant", 0.8, h * 0.6, cf * CFrame.new(l / 2 + 0.4, h * 0.5, 0), ACIER, Enum.Material.Metal)
		local voyant = boule(
			dSol,
			"Voyant",
			0.6,
			(cf * CFrame.new(l / 2, h * 0.8, p / 2)).X,
			SOL + h * 0.8,
			(cf * CFrame.new(l / 2, h * 0.8, p / 2)).Z,
			choisir({ ROUGE, Color3.fromRGB(80, 230, 90) }),
			Enum.Material.Neon
		)
		voyant.CastShadow = false
		if math.random() < 0.35 then
			vapeur(
				cylindre(
					dSol,
					"Echappement",
					h,
					0.8,
					cf * CFrame.new(-l / 2 + 1, h, p / 2 - 1) * biblio.DEBOUT,
					ROUILLE,
					Enum.Material.CorrodedMetal
				),
				3
			)
		elseif math.random() < 0.3 then
			etincelles(
				piece(dSol, "Meule", 1, 1, 1, cf * CFrame.new(l / 2, h * 0.5, 0), ACIER, Enum.Material.Metal),
				10
			)
		end
	end
	local function pileCaisses(x: number, z: number)
		for k = 1, math.random(2, 5) do
			local t = entre(3.5, 6)
			local c = piece(
				dSol,
				"Caisse",
				t,
				t * entre(0.7, 1),
				t,
				CFrame.new(x + entre(-4, 4), SOL + t * 0.45 + (if k > 3 then t else 0), z + entre(-4, 4))
					* CFrame.Angles(0, entre(-0.4, 0.4), 0),
				nuance(CAISSE, 0.12),
				Enum.Material.WoodPlanks
			)
			c.CastShadow = true
		end
		piece(
			dSol,
			"Palette",
			7,
			0.5,
			7,
			CFrame.new(x + entre(-6, 6), SOL + 0.25, z + entre(-6, 6)) * CFrame.Angles(0, entre(0, 3), 0),
			CAISSE,
			Enum.Material.WoodPlanks
		)
	end
	local function futs(x: number, z: number)
		for _ = 1, math.random(3, 7) do
			cylindre(
				dSol,
				"Fut",
				3,
				2.2,
				CFrame.new(x + entre(-3, 3), SOL + 1.5, z + entre(-3, 3)) * biblio.DEBOUT,
				choisir({ ROUGE, BLEU, JAUNE, Color3.fromRGB(60, 120, 70) }),
				Enum.Material.Metal
			)
		end
	end
	local function cuve(x: number, z: number)
		cylindre(
			dSol,
			"Cuve",
			18,
			10,
			CFrame.new(x, SOL + 9, z) * biblio.DEBOUT,
			Color3.fromRGB(190, 195, 200),
			Enum.Material.Metal
		)
		cylindre(dSol, "Cerclage", 0.6, 10.4, CFrame.new(x, SOL + 14, z) * biblio.DEBOUT, JAUNE, Enum.Material.Metal)
		tube(
			dSol,
			"Tuyau",
			Vector3.new(x + 5, SOL + 16, z),
			Vector3.new(x + 5, SOL + 16, z + 20),
			1.2,
			ROUILLE,
			Enum.Material.CorrodedMetal
		)
	end
	local function bobines(x: number, z: number)
		local a = entre(0, 3)
		for k = -2, 2 do
			local cf = CFrame.new(x, SOL + 2, z) * CFrame.Angles(0, a, 0) * CFrame.new(k * 4.4, 0, 0)
			cylindre(
				dSol,
				"Bobine",
				3.4,
				4,
				cf * CFrame.Angles(0, math.pi / 2, 0),
				nuance(ACIER_CLAIR, 0.08),
				Enum.Material.Metal
			)
		end
	end
	for k = 1, 90 do
		local x, z = auSol(10)
		if x then
			local genre = k % 5
			if genre == 0 then
				machine(x, z)
			elseif genre == 1 then
				pileCaisses(x, z)
			elseif genre == 2 then
				futs(x, z)
			elseif genre == 3 then
				bobines(x, z)
			else
				cuve(x, z)
			end
		end
	end
	-- Panneaux de sécurité aux murs.
	for k, message in
		{
			"PORT DU CASQUE OBLIGATOIRE",
			"DANGER · FONTE EN FUSION",
			"ATTENTION · CHARGES SUSPENDUES",
			"PASSERELLES : TENEZ LA RAMPE",
			"ZONE DE LAMINAGE",
			"SORTIE DE SECOURS",
		}
	do
		local z = z1 + 2
		local x = x1 + (x2 - x1) * k / 7
		local panneau = piece(
			dHalle,
			"Panneau",
			14,
			4,
			0.3,
			CFrame.new(x, SOL + 32, z) * CFrame.Angles(0, math.pi, 0),
			JAUNE,
			Enum.Material.Metal
		)
		texte(Enum.NormalId.Front, message, NOIR, JAUNE).Parent = panneau
	end
	-- Clins d'œil rennais : une caisse « La Janais » près du départ et une affiche de galette sur le mur nord.
	local caisse = piece(
		dSol,
		"CaisseJanais",
		6,
		5,
		6,
		CFrame.new(x0 - 14, SOL + 2.5, z0 - 16) * CFrame.Angles(0, 0.3, 0),
		CAISSE,
		Enum.Material.WoodPlanks
	)
	texte(Enum.NormalId.Front, "LA JANAIS · PIÈCES", Color3.fromRGB(40, 30, 20), Color3.fromRGB(200, 160, 105)).Parent =
		caisse
	local affiche = piece(
		dHalle,
		"Affiche",
		10,
		7,
		0.2,
		CFrame.new(x0 + 40, SOL + 30, z1 + 1.2),
		Color3.fromRGB(250, 240, 210),
		Enum.Material.Fabric
	)
	texte(Enum.NormalId.Back, "PAUSE GALETTE-SAUCISSE\n12 h 30", ROUGE, Color3.fromRGB(250, 240, 210)).Parent = affiche

	-- Le quai, au départ : camion à quai, sa remorque, des palettes.
	do
		local cx, cz = x0 + 60, z0 - 26
		if loinDuChemin(cx, SOL + 6, cz, 12, 30, 30) then
			piece(
				dSol,
				"Remorque",
				40,
				12,
				10,
				CFrame.new(cx, SOL + 8, cz),
				Color3.fromRGB(220, 220, 225),
				Enum.Material.Metal
			)
			piece(dSol, "Tracteur", 10, 11, 10, CFrame.new(cx + 26, SOL + 6.5, cz), ROUGE, Enum.Material.Metal)
			for _, dx in { -14, 12, 22, 30 } do
				cylindre(dSol, "Roue", 2, 4, CFrame.new(cx + dx, SOL + 2, cz + 5.2), NOIR, Enum.Material.Fabric)
				cylindre(dSol, "Roue", 2, 4, CFrame.new(cx + dx, SOL + 2, cz - 5.2), NOIR, Enum.Material.Fabric)
			end
		end
		-- Panneau du classement du monde (src/serveur/Classement.luau remplit sa liste), sur deux poteaux.
		biblio.tableau(
			usine,
			x0 - 1,
			BASE,
			z0 - 15,
			Enum.NormalId.Back,
			"TableauTemps_usine",
			"MEILLEURS TEMPS · USINE",
			JAUNE,
			true
		)
		for _, dx in { -6, 6 } do
			piece(
				dSol,
				"PoteauTableau",
				0.8,
				BASE + 16 - SOL,
				0.8,
				CFrame.new(x0 - 1 + dx, (BASE + 16 + SOL) / 2, z0 - 17.2),
				ACIER_SOMBRE,
				Enum.Material.Metal
			)
		end
	end

	-- L'arrivée : la cabine de fin de service, au-delà de la balise d'arrivée, avec la pointeuse.
	do
		local ax, ay, az = arrivee.x, arrivee.haut, arrivee.z
		local cabine = Instance.new("Model")
		cabine.Name = "FinDeService"
		cabine.Parent = dFormes
		local cx, cz = ax, az + 9 + 16
		if not loinDuChemin(cx, ay, cz, 10, 20, 20) then
			cx, cz = ax - 9 - 16, az
		end
		piece(
			cabine,
			"Cabine",
			18,
			12,
			14,
			CFrame.new(cx, ay + 6 - 1, cz),
			Color3.fromRGB(225, 225, 230),
			Enum.Material.Metal
		)
		piece(cabine, "Toit", 20, 1, 16, CFrame.new(cx, ay + 11.5, cz), ACIER_SOMBRE, Enum.Material.Metal)
		local vitre = piece(
			cabine,
			"Vitre",
			12,
			5,
			14.2,
			CFrame.new(cx, ay + 6, cz),
			Color3.fromRGB(255, 230, 160),
			Enum.Material.Glass
		)
		vitre.Transparency = 0.3
		lumiere(vitre, SODIUM, 30, 1.4)
		local enseigne = piece(
			cabine,
			"Enseigne",
			16,
			3,
			0.4,
			CFrame.new(cx, ay + 14, cz) * CFrame.Angles(0, if cz > az then 0 else math.pi / 2, 0),
			OR,
			Enum.Material.Metal
		)
		texte(Enum.NormalId.Front, "FIN DE SERVICE", NOIR, OR).Parent = enseigne
		texte(Enum.NormalId.Back, "FIN DE SERVICE", NOIR, OR).Parent = enseigne
		piece(
			cabine,
			"Pilotis",
			2,
			ay - 1 - SOL,
			2,
			CFrame.new(cx, (ay - 1 + SOL) / 2, cz),
			ACIER_SOMBRE,
			Enum.Material.Metal
		)
	end

	-- Au-dehors, au-dessus du toit et par les fenêtres : cheminées qui fument, tours de refroidissement, gazomètre.
	for k = 1, 6 do
		local x = x1 + (x2 - x1) * k / 7
		local z = if k % 2 == 0 then z1 - 40 else z2 + 40
		local longueur = HAUT - SOL + 80
		cylindre(
			dHorizon,
			"Cheminee",
			longueur,
			14,
			CFrame.new(x, SOL + longueur / 2, z) * biblio.DEBOUT,
			BRIQUE,
			Enum.Material.Brick
		)
		for b = 0, 1 do
			cylindre(
				dHorizon,
				"Bague",
				3,
				14.6,
				CFrame.new(x, SOL + longueur - 40 + b * 22, z) * biblio.DEBOUT,
				if b == 0 then ROUGE else Color3.fromRGB(240, 240, 240),
				Enum.Material.Metal
			)
		end
		vapeur(boule(dHorizon, "Fumee", 2, x, SOL + longueur + 2, z, ACIER, Enum.Material.Metal), 8)
	end
	for _, t in { { x1 - 160, mz - 120, 1 }, { x2 + 170, mz + 90, 1.2 }, { mx + 120, z2 + 220, 0.9 } } do
		local tx, tz, s = t[1], t[2], t[3]
		for k = 0, 5 do
			local r = (60 - math.abs(k - 3.5) * 9) * s
			local c = cylindre(
				dHorizon,
				"TourDeRefroidissement",
				40 * s,
				r * 2,
				CFrame.new(tx, SOL + (k + 0.5) * 40 * s, tz) * biblio.DEBOUT,
				Color3.fromRGB(200, 198, 192),
				Enum.Material.Concrete
			)
			c.CastShadow = false
		end
		local buee = boule(
			dHorizon,
			"Panache",
			30 * s,
			tx,
			SOL + 250 * s,
			tz,
			Color3.fromRGB(230, 230, 235),
			Enum.Material.Glass
		)
		buee.Transparency = 0.7
		vapeur(buee, 4)
	end
	cylindre(
		dHorizon,
		"Gazometre",
		120,
		140,
		CFrame.new(x1 - 140, SOL + 60, z2 + 100) * biblio.DEBOUT,
		Color3.fromRGB(110, 120, 110),
		Enum.Material.Metal
	).CastShadow =
		false

	---------------------------------------------------------------------------------------------------------------
	-- Les nappes des chutes (voir l'en-tête) : sous chaque pièce d'où l'on tomberait sur une pièce d'avant le dernier
	-- checkpoint touché, une nappe mortelle invisible 2,5 studs sous elle. Elle couvre la pièce et ses abords, reste
	-- sous tout ce qui en approche à hauteur de saut et à HAUTEUR_LIBRE_NAPPE au-dessus de tout le reste.
	local dPaliers = dossier("Paliers")
	local pieces = {}
	local cps = {}
	for _, b in marches do
		local d = b.part
		local rang = tonumber(d.Name:match("^Pas(%d+)$") or "")
		if not rang then
			local f = d.Parent
			while f and f:GetAttribute("Depart") == nil do
				f = f.Parent
			end
			rang = (f :: any):GetAttribute("Depart") + 0.5
		end
		local c, s = d.CFrame.Position, d.Size
		local hx, hz = s.X / 2, s.Z / 2
		if d:HasTag("Helice") then
			local r = math.sqrt(hx * hx + hz * hz)
			hx, hz = r, r
		end
		local haut = c.Y + s.Y / 2
		local et = d.Parent
		while et and et:GetAttribute("Forme") == nil do
			et = et.Parent
		end
		local q = {
			x1 = c.X - hx,
			x2 = c.X + hx,
			z1 = c.Z - hz,
			z2 = c.Z + hz,
			bas = haut,
			haut = haut,
			rang = rang,
			etage = if et then et:GetAttribute("Numero") else 0,
			forme = if et then et:GetAttribute("Forme") else nil,
		}
		local dep = d:GetAttribute("Deplacement")
		if dep and d:HasTag("PlateformeMobile") then
			q.x1, q.x2 = math.min(q.x1, q.x1 + dep.X), math.max(q.x2, q.x2 + dep.X)
			q.z1, q.z2 = math.min(q.z1, q.z1 + dep.Z), math.max(q.z2, q.z2 + dep.Z)
			q.bas, q.haut = math.min(haut, haut + dep.Y), math.max(haut, haut + dep.Y)
		end
		table.insert(pieces, q)
		if d:HasTag("Checkpoint") then
			table.insert(cps, rang)
		end
	end
	table.sort(cps)
	local function dernierCheckpoint(rang: number): number
		local r = cps[1]
		for _, c in cps do
			if c <= rang then
				r = c
			end
		end
		return r
	end
	local function ecart(a, b): number
		local gx = math.max(0, a.x1 - b.x2, b.x1 - a.x2)
		local gz = math.max(0, a.z1 - b.z2, b.z1 - a.z2)
		return math.sqrt(gx * gx + gz * gz)
	end
	local nbNappes, nonProtegees = 0, {}
	for _, u in pieces do
		local cp = dernierCheckpoint(u.rang)
		local danger = nil
		for _, l in pieces do
			-- Une chute qui coûte : plus de RETOMBEE_TOLEREE pièces avant le checkpoint. Dans une tour, retomber d'une
			-- spire sur la précédente fait partie de la forme (elle monte de moins de HAUTEUR_LIBRE_NAPPE par tour :
			-- la nappe y est impossible).
			local loin = l.rang < cp - RETOMBEE_TOLEREE and not (u.forme == "tour" and l.etage == u.etage)
			if l.rang < cp and loin and ecart(u, l) < PORTEE_CHUTE and u.bas - l.haut >= CHUTE_MIN then
				danger = l
				break
			end
		end
		if not danger then
			continue
		end
		local posee, gene = false, nil
		for _, marge in { 7, 4, 2 } do
			local f = { x1 = u.x1 - marge, x2 = u.x2 + marge, z1 = u.z1 - marge, z2 = u.z2 + marge }
			-- Le dessus : sous la pièce et sous tout ce qui en approche à hauteur de saut (on y saute, on en part).
			local dessus = u.bas - NAPPE_SOUS
			for _, q in pieces do
				-- (les pièces voisines diffèrent au plus de la montée d'un saut : 4 studs ; on part d'elles ou on y arrive)
				-- (et sous ce qui est dans l'emprise de la nappe à moins de 9 studs plus bas)
				local e = ecart(q, f)
				if q ~= u and ((e < 13 and q.bas >= u.bas - 5) or (e < 1.5 and q.bas >= u.bas - 9)) then
					dessus = math.min(dessus, q.bas - NAPPE_SOUS)
				end
			end
			local ok = true
			for _, q in pieces do
				if
					ecart(q, f) < 1.5
					and not (q.bas >= dessus + NAPPE_DESSUS or q.haut <= dessus - 1 - HAUTEUR_LIBRE_NAPPE)
				then
					ok = false
					gene = string.format("%.0f/%.0f→%.1f", q.rang, q.haut - BASE, dessus - BASE)
					break
				end
			end
			if ok then
				local n = etiqueter(
					bloc(
						dPaliers,
						"Palier",
						f.x2 - f.x1,
						1,
						f.z2 - f.z1,
						(f.x1 + f.x2) / 2,
						dessus,
						(f.z1 + f.z2) / 2,
						NOIR
					),
					"Mortel"
				)
				n.Transparency = 1
				n.CanCollide = false
				n.CanQuery = false
				n.CastShadow = false
				nbNappes += 1
				posee = true
				break
			end
		end
		if not posee then
			table.insert(
				nonProtegees,
				string.format(
					"rang %.1f à %.0f (vers %.0f à %.0f ; gêne %s)",
					u.rang,
					u.haut - BASE,
					danger.rang,
					danger.haut - BASE,
					gene or "?"
				)
			)
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Dernier dégagement : un ornement traversable du décor qui frôle une pièce du chemin autre que la sienne (celle
	-- sous laquelle il est) semblerait en prolonger le bord sans porter (verifier-bords) : il est retiré.
	local retires = 0
	local degages = {}
	for _, racineDecor in { dDecor, dEclairage, dChemin } do
		for _, c in racineDecor:GetDescendants() do
			if
				not c:IsA("BasePart")
				or c.CanCollide
				or c.Transparency >= 0.95
				or c.Name:match("^Pas%d+$")
				or c.Name:match("^Bis%d+$")
			then
				continue
			end
			-- Les obstacles (pièces taguées et leurs enfants) ont leurs propres règles.
			local a, tague = c, false
			while a and a ~= usine do
				tague = tague or #a:GetTags() > 0
				a = a.Parent
			end
			if tague or (racineDecor == dChemin and c.Name ~= "Rebord" and c.Name ~= "Glissiere") then
				continue
			end
			local mn, mx = boite(c)
			local cc = c.CFrame.Position
			for _, b in marches do
				local sienne = c:IsDescendantOf(dDessous)
					and cc.X >= b.mn.X - 0.5
					and cc.X <= b.mx.X + 0.5
					and cc.Z >= b.mn.Z - 0.5
					and cc.Z <= b.mx.Z + 0.5
					and mx.Y <= b.mx.Y + 0.45
				local gx = math.max(0, b.mn.X - mx.X, mn.X - b.mx.X)
				local gz = math.max(0, b.mn.Z - mx.Z, mn.Z - b.mx.Z)
				if
					not sienne
					and gx * gx + gz * gz <= 1.4 * 1.4
					and mx.Y >= b.mx.Y - 3
					and mn.Y <= b.mx.Y + 6
					and not (racineDecor == dChemin and gx + gz < 0.05)
				then
					table.insert(degages, c)
					break
				end
			end
		end
	end
	for _, c in degages do
		if c.Parent then
			c.Parent = nil
			retires += 1
		end
	end

	-- Nappes de garde communes là où les protections du monde ne couvrent pas une chute sur un tronçon déjà
	-- franchi (Etages.garder, même règle que verifier-mondes.luau).
	print(`Usine : {Etages.garder(usine, dPaliers)} nappes de garde communes`)

	-- Statistiques de construction (lues dans la sortie de generer.luau).
	local parties = 0
	for _, d in usine:GetDescendants() do
		if d:IsA("BasePart") then
			parties += 1
		end
	end
	local formes = {}
	for _, info in res.etages do
		table.insert(
			formes,
			string.format("%d:%s(%.0f-%.0f)", info.numero, info.forme, info.bas - BASE, info.haut - BASE)
		)
	end
	print(
		string.format(
			"Usine : %d pièces, %d pas, chemin %.0f studs, halle %.0f × %.0f × %.0f ; %d ponts roulants, %d conduites, %d lampes pendues, %d consoles ; tapis %d+%d, hélices %d, chariots %d, monte-charges %d, presses %d, lasers %d, effondrables %d, trappes %d, souffleries %d, bobines %d, fonte %d ; %d nappes de chute, %d lampes, %d ornements retirés ; étages %s",
			parties,
			res.rang,
			res.longueur,
			x2 - x1,
			z2 - z1,
			HAUT - SOL,
			ponts,
			nbConduites,
			suspendues,
			#dStructure:GetChildren(),
			nb.T,
			nb.R,
			nb.H,
			nb.A,
			nb.U,
			nb.M,
			nb.Z,
			nb.E,
			nb.B,
			nb.V,
			nb.K,
			nb.L,
			nbNappes,
			nbLampes,
			retires,
			table.concat(formes, " ")
		)
	)
	assert(#nonProtegees == 0, `chutes sur un étage déjà franchi sans nappe : {table.concat(nonProtegees, ", ")}`)

	biblio.calibrerSurfaces(usine)
	return usine
end
