-- Construction « Jungle » : le monde 5 (spec docs/specs/2026-12-15-agrandissement-vague2.md, critères 4 à 8 ; contrats
-- docs/contrats-mondes.md, « Brancher un monde parcours »). `return function(R, biblio) … return modele end`, appelé par
-- outils/monde/generer.luau. Contrôle : outils/monde/verifier-mondes.luau.
--
-- Ambiance : un cénote, gouffre de la jungle au fond duquel dort un lac turquoise, au cœur d'un temple perdu, un
-- après-midi humide. Le chemin part du lac et remonte le gouffre en zigzag, sept étages de ruines suspendues, jusqu'au
-- sanctuaire. Thème Jungle du kit (kit/src/Themes/Jungle/) : palette, ambiance (posée par src/client/Ambiance.luau),
-- décors et obstacles habillés.
-- Palette : grès doré (ce qui se marche), bois orangé (ce qui bouge), carmin (ce qui frappe), verts sourds du
-- feuillage, pierre moussue, eau turquoise ; un accent par étage (jade, orchidée, or, lagon, corail).
-- Matières : grès, pavés, planches et bois (chemin) ; ardoise, roche, herbe, feuilles, boue, verre d'eau (décor).
--
-- Plan de détail (à trois échelles) :
-- - grand : parois du gouffre (110 studs) et leur bord planté de grands arbres, lac, trois fromagers géants et trois
--   tours du temple aux virages, le sanctuaire à l'arrivée, trois cascades, collines et volcan à l'horizon ;
-- - moyen : dessous de chaque dalle (roche renversée et racines, ou pilier noyé), totems, statues, colonnes et ruines
--   noyées, branches tendues au-dessus du vide, braseros des balises ;
-- - petit : lianes, nénuphars, roseaux, troncs flottants, champignons lumineux, fougères, papillons, lucioles, oiseaux.
--
-- Le chemin (pièces « Pas<rang> ») : 24 étapes, 7 étages qui montent de 14 studs (étage 1 au ras du lac, puis demi-tour
-- par les marches d'un fromager ou d'une tour, et retour au-dessus, 36 studs plus au fond). Difficulté en dents de scie
-- (facile en début d'étage, plus dur à la fin ; chaque étage commence plus dur que le précédent).
--   d dalle · l poutre · R radeau qui coule (Coulant) · T dalle balayée par un tronc qui roule (Rouleau) · S dalle sous
--   les lances du temple (Marteau) · P plateforme à lianes (PlateformeMobile) · M roue qui tourne (Helice) · E planches
--   qui s'effondrent (Effondrable) · B pierre qui disparaît (BlocRythme) · ^ demi-tour qui monte à l'étage suivant
-- Checkpoints : tag « Checkpoint », attributs « Numero » (0..24) et « Monde » = « jungle », toujours sur une ligne droite.
-- Tout le décor se traverse (aucune prise hors du chemin : on ne court-circuite rien, une chute ramène au checkpoint) ;
-- rien de ce qui se traverse ne touche une pièce du chemin (1,2 stud de vide au moins, outils/monde/verifier-bords.luau).
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, fantome, boule, cylindre, piece =
		biblio.bloc, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Chaine = biblio.chaine
	local videTenable = Chaine.videTenable

	-- Le thème Jungle du kit, chargé comme le chargent les contrôles (outils/monde/physique.luau).
	local Physique = require("./physique")
	local function kit(nom: string): any
		return Physique.kit("Themes.Jungle." .. nom)
	end
	local Palette = kit("Palette")
	local Pieces = kit("Pieces")
	local Lances, Lianes, Radeau, Tronc =
		kit("Obstacles.LancesTemple"),
		kit("Obstacles.PlateformeLianes"),
		kit("Obstacles.RadeauCoulant"),
		kit("Obstacles.TroncRoulant")

	math.randomseed(20261215)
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

	local ID = "jungle"
	local CX, CZ = 9000, 0 -- loin du Ciel (x 3000), de l'Usine (6000), de la Glace (12000) et du Volcan (15000)
	local EAU = 150 -- surface du lac
	local BASE = EAU + 2.6 -- dessus des dalles de l'étage 1
	local MONTEE_ETAGE, RECUL = 14, 36 -- un étage : 14 studs plus haut, 36 plus au fond (vers -Z)
	local XA, XB = CX - 190, CX + 190 -- bouts des étages
	local Z1 = CZ + 108
	local BORD = EAU + 112 -- haut des parois du gouffre
	local GX, GZ = 300, 232 -- demi-emprise intérieure du gouffre

	local CHEMIN, OBSTACLE, DANGER = Palette.chemin, Palette.obstacle, Palette.danger
	local ACCENTS = Palette.accents
	local OR = ACCENTS[3]

	local jungle = Instance.new("Model")
	jungle.Name = "Jungle"
	jungle:SetAttribute("Monde", ID)
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or jungle
		return f
	end
	local dChemin = dossier("Chemin")
	local dObstacles = dossier("Obstacles")
	local dDecor = dossier("Decor")
	local dDessous = dossier("Dessous", dDecor)
	local dTournants = dossier("Tournants", dDecor)
	local dGouffre = dossier("Gouffre", dDecor)
	local dLac = dossier("Lac", dDecor)
	local dVie = dossier("Vie", dDecor)
	local dHorizon = dossier("Horizon", dDecor)
	local dEclairage = dossier("Eclairage")

	local function lumiere(part, couleur, portee: number, force: number)
		local l = Instance.new("PointLight")
		l.Color = couleur
		l.Range = portee
		l.Brightness = force
		l.Parent = part
		return l
	end

	-- Décor pur : se traverse, ne se touche pas, ne s'interroge pas (rien hors du chemin ne porte le joueur).
	local function inerte(modele)
		for _, d in modele:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
			end
		end
		if modele:IsA("BasePart") then
			modele.CanCollide = false
			modele.CanTouch = false
			modele.CanQuery = false
		end
		return modele
	end
	local function decorKit(nom: string, parent, pose, options)
		return inerte(kit("Decors." .. nom).construire(parent, pose, options))
	end
	local function hasard(x: number, y: number, z: number, n: number)
		return Pieces.hasard(CFrame.new(x, y, z), n)
	end

	-- Les emprises du chemin (pour garder le décor à distance).
	local emprises = {}
	local function loinDuChemin(x: number, y: number, z: number, marge: number): boolean
		for _, e in emprises do
			local gx = math.max(0, math.abs(x - e.x) - e.hx)
			local gz = math.max(0, math.abs(z - e.z) - e.hz)
			if gx * gx + gz * gz < marge * marge and y > e.haut - 40 and y < e.haut + 30 then
				return false
			end
		end
		return true
	end

	---------------------------------------------------------------------------------------------------------------
	-- Habillages du kit : ce qui se traverse et touche une surface marchable doit tenir dans son emprise (bords,
	-- outils/monde/verifier-bords.luau). Ce qui en déborde est ajusté (rondins, lianes) ou retiré (nœuds, mousse).
	local retires = 0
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
	local function conformer(support)
		local smn, smx = boite(support)
		local function touche(mn, mx): boolean
			return mn.X <= smx.X + 1.05
				and mx.X >= smn.X - 1.05
				and mn.Z <= smx.Z + 1.05
				and mx.Z >= smn.Z - 1.05
				and mn.Y <= smx.Y + 1.05
				and mx.Y >= smn.Y - 1.05
		end
		local function tient(mn, mx): boolean
			return mn.X >= smn.X - 0.25
				and mx.X <= smx.X + 0.25
				and mn.Z >= smn.Z - 0.25
				and mx.Z <= smx.Z + 0.25
				and mx.Y <= smx.Y + 0.45
		end
		for _, c in support:GetDescendants() do
			if not c:IsA("BasePart") or c.CanCollide then
				continue
			end
			local mn, mx = boite(c)
			if not touche(mn, mx) or tient(mn, mx) then
				continue
			end
			if c.Name == "Rondin" then
				-- Raccourci à l'emprise et aminci : il borde la pièce sans la prolonger.
				local long = c.Size.X
				local axe = c.CFrame.XVector
				local dans = math.abs(axe.X) * (smx.X - smn.X) + math.abs(axe.Z) * (smx.Z - smn.Z)
				c.Size = Vector3.new(math.min(long, dans - 0.1), math.min(c.Size.Y, 0.5), math.min(c.Size.Z, 0.5))
				mn, mx = boite(c)
				if tient(mn, mx) then
					continue
				end
			elseif c.Name == "Liane" and c.Shape == Enum.PartType.Cylinder then
				-- Liane qui monte de la plateforme : elle part 1,6 stud au-dessus d'elle.
				local seuil = smx.Y + 1.6
				local demi = (c.Size.X - c.Size.Y * 0.3) / 2
				local a = c.CFrame.Position - c.CFrame.XVector * demi
				local b = c.CFrame.Position + c.CFrame.XVector * demi
				local bas, haut = if a.Y < b.Y then a else b, if a.Y < b.Y then b else a
				if haut.Y > seuil + 1 then
					local coupe = bas:Lerp(haut, math.clamp((seuil - bas.Y) / (haut.Y - bas.Y), 0, 1))
					c.Size = Vector3.new((haut - coupe).Magnitude + c.Size.Y * 0.3, c.Size.Y, c.Size.Z)
					c.CFrame = CFrame.new((coupe + haut) / 2) * c.CFrame.Rotation
					continue
				end
			end
			retires += 1
			c:Destroy()
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Étapes : nom (vu par le joueur sur la balise), recette. Étages : nombre d'étapes de chacun.
	local ETAPES = {
		{ "Le gué", "ddddRdd" },
		{ "Troncs à la dérive", "dldTdd" },
		{ "Radeaux", "dRdRRdd" },
		{ "Le grand fromager", "^dPdd" },
		{ "Planches pourries", "dEdSdd" },
		{ "Lianes", "dPdTdd" },
		{ "L'escalier du temple", "^dBBd" },
		{ "La vasque", "dRRRd" },
		{ "Les lances", "dSdESd" },
		{ "Pierres de lune", "dBBdd" },
		{ "Les racines", "^dMdd" },
		{ "Éboulis de troncs", "dTdPdTd" },
		{ "Le pendule", "dSdSdBBd" },
		{ "Le figuier", "^dPd" },
		{ "Les bassins", "dRRd" },
		{ "La roue", "dMEd" },
		{ "Les gardiens", "dSdTSd" },
		{ "La tour des singes", "^dBBBd" },
		{ "Lianes folles", "dPPdEd" },
		{ "Avalanche", "dTdTdTd" },
		{ "Les marches d'or", "^dSd" },
		{ "Radeaux maudits", "dRRPd" },
		{ "Le couloir des lances", "dSdSBBd" },
		{ "Le sanctuaire", "MdTdP" },
	}
	local ETAGES = { 3, 3, 4, 3, 4, 3, 4 }
	local ARRIVEE = "Cœur du temple"
	local NB = #ETAPES -- 24 = Mondes.obtenir("jungle").nbEtapes

	local function zEtage(f: number): number
		return Z1 - (f - 1) * RECUL
	end
	local function yEtage(f: number): number
		return BASE + (f - 1) * MONTEE_ETAGE
	end
	local function sensEtage(f: number): number
		return if f % 2 == 1 then 1 else -1
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le dessous d'une pièce : pilier noyé au ras du lac, sinon roche renversée et racines qui pendent ; toujours
	-- 1,2 stud sous elle.
	local function dessous(x: number, bas: number, z: number, hx: number, hz: number)
		local y = bas - 1.2
		local h = hasard(x, y, z, 7)
		local yr = bas - 1.7 -- la roche penchée garde 1,2 stud de vide même à ses coins
		if y - EAU < 8 then
			local haut = y - EAU + 6
			piece(
				dDessous,
				"Pilier",
				hx * 1.5,
				haut,
				hz * 1.5,
				CFrame.new(x, y - haut / 2, z) * CFrame.Angles(0, entre(-0.1, 0.1), 0),
				nuance(Palette.pierre[1], 0.08),
				Enum.Material.Sandstone
			)
			piece(
				dDessous,
				"Mousse",
				hx * 1.6,
				0.6,
				hz * 1.6,
				CFrame.new(x, EAU - 0.2, z),
				nuance(Palette.mousse, 0.1),
				Enum.Material.Grass
			)
			return
		end
		local l, p = hx * entre(1.4, 1.8), hz * entre(1.4, 1.8)
		piece(
			dDessous,
			"Roche",
			l,
			2.4,
			p,
			CFrame.new(x, yr - 1.2, z) * CFrame.Angles(entre(-0.03, 0.03), entre(0, 6.28), entre(-0.03, 0.03)),
			nuance(choisir(Palette.pierre), 0.08),
			Enum.Material.Slate
		)
		piece(
			dDessous,
			"Roche",
			l * 0.6,
			3,
			p * 0.6,
			CFrame.new(x + entre(-0.5, 0.5), yr - 3.6, z + entre(-0.5, 0.5))
				* CFrame.Angles(entre(-0.15, 0.15), entre(0, 6.28), entre(-0.15, 0.15)),
			nuance(choisir(Palette.pierre), 0.1),
			Enum.Material.Rock
		)
		local pointe = Instance.new("WedgePart")
		pointe.Name = "Pointe"
		pointe.Anchored = true
		pointe.Size = Vector3.new(l * 0.35, 3, p * 0.35)
		pointe.CFrame = CFrame.new(x, yr - 6.4, z) * CFrame.Angles(math.pi, entre(0, 6.28), 0)
		pointe.Color = nuance(Palette.pierre[2], 0.1)
		pointe.Material = Enum.Material.Slate
		pointe.Parent = dDessous
		fantome(pointe)
		for _ = 1, 2 do
			Pieces.liane(
				dDessous,
				Vector3.new(x + entre(-hx, hx) * 0.7, yr - 2, z + entre(-hz, hz) * 0.7),
				entre(5, 11),
				0.25,
				h
			)
		end
	end

	-- Dalle du chemin. `style` : « gres », « pave », « poutre ».
	local accent = ACCENTS[1]
	local function dalle(x: number, haut: number, z: number, hx: number, hz: number, style: string)
		local materiau = if style == "pave"
			then Enum.Material.Cobblestone
			elseif style == "poutre" then Enum.Material.WoodPlanks
			else Enum.Material.Sandstone
		local couleur = if style == "poutre"
			then CHEMIN:Lerp(Palette.ecorce[2], 0.3)
			elseif style == "pave" then nuance(CHEMIN:Lerp(Palette.pierre[3], 0.25), 0.04)
			else nuance(CHEMIN, 0.05)
		local p = bloc(dChemin, "Pas", hx * 2, 1.2, hz * 2, x, haut, z, couleur, materiau)
		contour(p, accent, 0.07)
		dessous(x, haut - 1.2, z, hx, hz)
		return p
	end

	-- Torche : un poteau et sa flamme, hors de la dalle (1,8 stud de vide).
	local function torche(x: number, haut: number, z: number, eclaire: boolean)
		piece(dEclairage, "Poteau", 0.5, 7, 0.5, CFrame.new(x, haut - 0.5, z), Palette.ecorce[1], Enum.Material.Wood)
		piece(dEclairage, "Coupe", 1.2, 0.5, 1.2, CFrame.new(x, haut + 3.1, z), Palette.pierre[2], Enum.Material.Slate)
		local flamme = boule(dEclairage, "Flamme", 1, x, haut + 3.7, z, Palette.flamme, Enum.Material.Neon)
		flamme.CastShadow = false
		if eclaire then
			lumiere(flamme, Palette.flamme, 18, 1.2)
			local feu = Instance.new("Fire")
			feu.Size = 2
			feu.Heat = 4
			feu.Color = Palette.flamme
			feu.SecondaryColor = DANGER
			feu.Parent = flamme
		end
	end

	local function balise(numero: number, x: number, haut: number, z: number, nom: string)
		local final = numero == NB
		local h = if final or numero == 0 then 9 else 6
		local p = bloc(
			dChemin,
			"Pas",
			h * 2,
			1.4,
			h * 2,
			x,
			haut,
			z,
			if final then OR else biblio.couleurs.checkpoint,
			Enum.Material.Sandstone
		)
		p:SetAttribute("Numero", numero)
		p:SetAttribute("Monde", ID)
		etiqueter(p, "Checkpoint")
		contour(p, OR, 0.12)
		local marque =
			fantome(bloc(dChemin, `Marque{numero}`, 4, 0.05, 4, x, haut + 0.05, z, Palette.lueur, Enum.Material.Neon))
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(20, 40, 30), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then nom else `{numero} · {nom}`, OR, 6, 300)
		for k, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			torche(x + c[1] * (h + 1.8), haut, z + c[2] * (h + 1.8), k % 2 == 1)
		end
		-- Socle de temple à gradins, sous la balise.
		for k = 1, 3 do
			piece(
				dDessous,
				"Gradin",
				h * 2 * (1 - k * 0.18),
				2,
				h * 2 * (1 - k * 0.18),
				CFrame.new(x, haut - 1.4 - 1.2 - (k - 0.5) * 2, z),
				nuance(Palette.pierre[3], 0.06),
				Enum.Material.Sandstone
			)
		end
		piece(
			dDessous,
			"Frise",
			h * 2 * 0.83,
			0.5,
			h * 2 * 0.83,
			CFrame.new(x, haut - 1.4 - 1.2 - 1.5, z),
			accent,
			Enum.Material.Sandstone
		)
		Pieces.liane(
			dDessous,
			Vector3.new(x + h * 0.5, haut - 5, z - h * 0.4),
			entre(6, 12),
			0.3,
			hasard(x, haut, z, 3)
		)
		return p
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le chemin.
	local chaine = Chaine.nouvelle()
	local function ajouter(part, emprise: any?)
		chaine.ajouter(part, emprise)
		local e = chaine.prec
		table.insert(emprises, { x = e.x, z = e.z, haut = e.haut, hx = e.hx, hz = e.hz })
	end

	local x0, z0 = XA, Z1
	ajouter(balise(0, x0, yEtage(1), z0, "Jungle"))

	local fC = 1 -- étage courant (direction, hauteur visée)
	local phase = 0 -- instant où la pièce mobile précédente est au bout de sa course
	local precMobile = false
	local precCoule = 0 -- profondeur du radeau précédent (le saut qui en part se juge depuis son fond)
	local decalageBloc = 0
	local nb = { R = 0, T = 0, S = 0, P = 0, M = 0, E = 0, B = 0 }
	local etagesX = {} -- bouts de chaque étage, pour le décor des virages

	local function zCible(x: number, f: number): number
		return zEtage(f) + 3.5 * math.sin((x - CX) * 0.03 + f * 1.7)
	end
	local function cap()
		local s = sensEtage(fC)
		local xs = chaine.prec.x + s * 16
		return s, (zCible(xs, fC) - chaine.prec.z) / 16
	end
	local function monteeVers(): number
		local cible = yEtage(fC) + 1.2 * math.sin((chaine.prec.x - CX) * 0.05 + fC)
		local montee = math.clamp((cible - chaine.prec.haut) * 0.6 + entre(-0.6, 0.6), -1.5, 1.5)
		if fC == 1 then
			-- Au ras du lac, le dessous d'une dalle reste à plus d'un stud de l'eau (bords).
			montee = math.max(montee, EAU + 2.5 - chaine.prec.haut)
		end
		return montee
	end
	local function vide(montee: number, serre: number): number
		return videTenable(montee + precCoule) * serre * entre(0.94, 1.04)
	end

	-- Un tronc qui roule en travers de la dalle `p` (du fond vers l'avant, 12 studs de chaque côté du centre).
	local function poserTronc(p, d: number)
		nb.T += 1
		local c = p.CFrame.Position
		local haut = c.Y + p.Size.Y / 2
		local hz = p.Size.Z / 2
		local depart = Vector3.new(c.X, haut, c.Z - 12)
		local pose = CFrame.lookAt(depart, depart + Vector3.new(0, 0, 1))
		local periode = 5.6 - 1.8 * d
		local f = dossier(`Tronc{nb.T}`, dObstacles)
		local tronc = Tronc.construire(f, pose, {
			variante = if d < 0.5 then 1 else 2,
			attributs = {
				Trajet = Vector3.new(0, 0, 24),
				Periode = periode,
				Preavis = 1.5 - 0.5 * d,
				Decalage = (nb.T * 1.3) % periode,
			},
		})
		tronc.Name = "TroncRoulant"
		-- Glissière du départ (traversable, à 1,5 stud de la dalle) et pile de troncs.
		local long = 12 - hz - 1.5 + 4
		piece(
			f,
			"Glissiere",
			10.5,
			0.6,
			long,
			CFrame.new(c.X, haut - 0.3, c.Z - hz - 1.5 - long / 2),
			Palette.ecorce[2],
			Enum.Material.WoodPlanks
		)
		for _, s in { -1, 1 } do
			piece(
				f,
				"Rebord",
				0.6,
				1.6,
				long,
				CFrame.new(c.X + s * 5.4, haut + 0.2, c.Z - hz - 1.5 - long / 2),
				Palette.ecorce[1],
				Enum.Material.Wood
			)
			piece(
				f,
				"Etai",
				0.8,
				10,
				0.8,
				CFrame.new(c.X + s * 4.6, haut - 5.6, c.Z - 14) * CFrame.Angles(0.25, 0, 0),
				Palette.ecorce[3],
				Enum.Material.Wood
			)
		end
		for k = 1, 2 do
			cylindre(
				f,
				"Reserve",
				10,
				3.2,
				CFrame.new(c.X + entre(-0.4, 0.4), haut + 1.6 + (k - 1) * 3, c.Z - 17 - (k - 1) * 0.6),
				nuance(Palette.ecorce[2], 0.1),
				Enum.Material.Wood
			)
		end
	end

	-- Les lances du temple au-dessus de la dalle `p` (le chemin la traverse dans le sens `s`).
	local function poserLances(p, d: number, s: number)
		nb.S += 1
		local c = p.CFrame.Position
		local haut = c.Y + p.Size.Y / 2
		local top = Vector3.new(c.X, haut, c.Z)
		local pose = CFrame.lookAt(top, top + Vector3.new(s, 0, 0))
		local pierre = d >= 0.45
		local f = dossier(`Lances{nb.S}`, dObstacles)
		local periode = if pierre then 4.4 - 0.8 * d else 4.6 - 0.6 * d
		local ram = Lances.construire(f, pose, {
			variante = if pierre then 2 else 1,
			attributs = { Periode = periode, Decalage = (nb.S * 0.9) % periode },
		})
		ram.Name = "LancesTemple"
		for _, m in f:GetChildren() do
			if m.Name == "PortiqueLances" then
				inerte(m) -- le portique se traverse : son linteau serait une prise au-dessus du chemin
			end
		end
	end

	-- Le demi-tour : une dalle droite (la balise n'est jamais sur un virage), deux marches qui montent vers le fond,
	-- puis la première dalle du nouvel étage.
	local function virage(f: number)
		local sensA = sensEtage(f - 1)
		local p0 = chaine.prec
		local hx, hz = 4, 4
		local x, z = chaine.placer(sensA, 0, videTenable(0) * 0.42, hx, hz)
		local h0 = p0.haut + math.clamp(yEtage(f - 1) - p0.haut, -1, 1)
		ajouter(dalle(x, h0, z, hx, hz, "pave"))
		table.insert(etagesX, { x = x, z = z, haut = h0, sens = sensA, etage = f - 1 })
		local hzU, hxU, hzN = 3, 3.6, 4
		local zArr = zEtage(f)
		local g = (z - zArr - hz - 4 * hzU - hzN) / 3
		local delta = (yEtage(f) - h0) / 3
		local zc, hc = z, h0
		local marches = {}
		for k = 1, 2 do
			zc -= (if k == 1 then hz else hzU) + g + hzU
			hc += delta
			local m = bloc(
				dChemin,
				"Pas",
				hxU * 2,
				1.2,
				hzU * 2,
				x,
				hc,
				zc,
				if f % 2 == 0 then Palette.champignon[2]:Lerp(CHEMIN, 0.4) else nuance(CHEMIN, 0.05),
				if f % 2 == 0 then Enum.Material.Wood else Enum.Material.Sandstone
			)
			contour(m, ACCENTS[(f - 1) % #ACCENTS + 1], 0.07)
			ajouter(m)
			table.insert(marches, m)
		end
		fC = f
		accent = ACCENTS[(f - 1) % #ACCENTS + 1]
		zc -= hzU + g + hzN
		hc += delta
		ajouter(dalle(x, hc, zc, hzN, hzN, "gres"))
		precMobile, precCoule = false, 0
		return marches
	end
	local virages = {}

	local e = 0
	for f, nbEtapes in ETAGES do
		for k = 1, nbEtapes do
			e += 1
			local nom, recette = ETAPES[e][1], ETAPES[e][2]
			local g = (e - 1) / (NB - 1)
			local d = math.clamp(0.55 * g + 0.45 * (k - 1) / math.max(1, nbEtapes - 1), 0, 1)
			accent = ACCENTS[(fC - 1) % #ACCENTS + 1]
			local serre = 0.36 + 0.42 * d
			local demi = 4.4 - 1.5 * d
			local i = 0
			local n = #recette
			while i < n do
				i += 1
				local c = recette:sub(i, i)
				if c == "^" then
					table.insert(virages, { etage = f, marches = virage(f) })
					continue
				end
				local dx, dz = cap()
				local montee = monteeVers()
				local hx, hz = demi * entre(0.9, 1.15), demi * entre(0.9, 1.15)
				local partSerre = if precMobile then 0.5 else serre
				if c == "d" or c == "l" then
					local style = if c == "l" then "poutre" elseif (i + e) % 3 == 0 then "pave" else "gres"
					if c == "l" then
						hx, hz = entre(5.5, 7), entre(1.4, 1.7)
					end
					local x, z = chaine.placer(dx, dz, vide(montee, partSerre), hx, hz)
					ajouter(dalle(x, chaine.prec.haut + montee, z, hx, hz, style))
					precMobile, precCoule = false, 0
				elseif c == "T" or c == "S" then
					-- Dalle étroite sous un obstacle qui balaie en travers : longue dans le sens du chemin.
					local lx, lz = if c == "T" then 5 else 5, if c == "T" then 3.4 else 2.5
					local x, z = chaine.placer(dx, dz, vide(math.min(montee, 0.5), math.min(partSerre, 0.55)), lx, lz)
					local p = dalle(x, chaine.prec.haut + math.min(montee, 0.5), z, lx, lz, "gres")
					ajouter(p)
					precMobile, precCoule = false, 0
					if c == "T" then
						poserTronc(p, d)
					else
						poserLances(p, d, sensEtage(fC))
					end
				elseif c == "R" then
					-- Radeau : au ras de l'eau (le lac, ou une vasque suspendue).
					nb.R += 1
					local haut = if fC == 1 then EAU + 1.6 else chaine.prec.haut + math.min(montee, 0)
					local x, z = chaine.placer(dx, dz, vide(haut - chaine.prec.haut, math.min(partSerre, 0.5)), 4, 4)
					local profondeur = 3 + 1 * d
					local radeau = Radeau.construire(dObstacles, CFrame.new(x, haut, z), {
						variante = 1,
						attributs = {
							Profondeur = profondeur,
							VitesseEnfoncement = 1.5 + 2.5 * d,
							VitesseRemontee = 3,
						},
					})
					conformer(radeau)
					contour(radeau, accent, 0.07)
					if fC > 1 then
						-- Vasque suspendue : l'eau 1,6 stud sous le dessus, le bord à 3 studs du radeau.
						local eau = cylindre(
							dDessous,
							"Eau",
							0.4,
							15,
							CFrame.new(x, haut - 1.8, z) * biblio.DEBOUT,
							Palette.eau,
							Enum.Material.Glass
						)
						eau.Transparency = 0.25
						eau.CastShadow = false
						for b = 0, 9 do
							local a = b * math.pi / 5
							piece(
								dDessous,
								"Bord",
								4.9,
								2.2,
								1.4,
								CFrame.new(x + math.cos(a) * 8, haut - 2.75, z + math.sin(a) * 8)
									* CFrame.Angles(0, -a + math.pi / 2, 0),
								nuance(Palette.pierre[3], 0.06),
								Enum.Material.Sandstone
							)
						end
						cylindre(
							dDessous,
							"Cuve",
							3,
							16,
							CFrame.new(x, haut - 4.3, z) * biblio.DEBOUT,
							nuance(Palette.pierre[1], 0.06),
							Enum.Material.Sandstone
						)
						cylindre(
							dDessous,
							"Pied",
							6,
							7,
							CFrame.new(x, haut - 8.8, z) * biblio.DEBOUT,
							nuance(Palette.pierre[2], 0.06),
							Enum.Material.Slate
						)
						Pieces.liane(
							dDessous,
							Vector3.new(x + 3, haut - 11, z),
							entre(5, 9),
							0.3,
							hasard(x, haut, z, 5)
						)
					end
					ajouter(radeau)
					precMobile, precCoule = false, profondeur
				elseif c == "P" then
					-- Plateforme à lianes : posée à sa pose de repos (bout proche), la pièce suivante part de l'autre bout.
					nb.P += 1
					local genre = ({ "A", "C", "H" })[(nb.P - 1) % 3 + 1]
					local m = math.sqrt(dx * dx + dz * dz)
					local ux, uz = dx / m, dz / m
					local deplacement
					if genre == "A" then
						deplacement = Vector3.new(ux, 0, uz) * (12 + 4 * d)
					elseif genre == "H" then
						deplacement = Vector3.new(0, 8 + 3 * d, 0)
					else
						deplacement = Vector3.new(0, 0, 12 + 3 * d) -- vers l'avant du gouffre, loin de l'étage du dessus
					end
					local periode = 7 - 1.2 * d
					local montee0 = if genre == "H" then math.min(montee, 0.5) else math.min(montee, 1)
					local variante = if nb.P % 2 == 0 then 2 else 1
					local phx, phz = if variante == 2 then 4 else 3.5, if variante == 2 then 3 else 3.5
					local x, z = chaine.placer(dx, dz, videTenable(montee0 + precCoule) * 0.5, phx, phz)
					local haut = chaine.prec.haut + montee0
					local decalage = if precMobile then phase else (e * 1.7 + i) % periode
					local plateforme = Lianes.construire(dObstacles, CFrame.new(x, haut, z), {
						variante = variante,
						attributs = { Deplacement = deplacement, Periode = periode, Decalage = decalage },
					})
					conformer(plateforme)
					contour(plateforme, accent, 0.1)
					ajouter(plateforme, {
						x = x + deplacement.X,
						z = z + deplacement.Z,
						haut = haut + deplacement.Y,
						hx = phx,
						hz = phz,
					})
					phase = decalage + periode / 2
					precMobile, precCoule = true, 0
				elseif c == "M" then
					-- Roue à aubes couchée : une poutre qui tourne sur son axe.
					nb.M += 1
					local montee0 = math.min(montee, 0.5)
					local x, z = chaine.placer(dx, dz, videTenable(montee0 + precCoule) * 0.45, 10, 2.3)
					local haut = chaine.prec.haut + montee0
					local roue = bloc(dChemin, "Pas", 20, 1.2, 4.6, x, haut, z, OBSTACLE, Enum.Material.WoodPlanks)
					contour(roue, accent, 0.09)
					roue:SetAttribute("Vitesse", (if nb.M % 2 == 0 then -1 else 1) * (30 + 20 * d))
					roue:SetAttribute("Decalage", 0)
					etiqueter(roue, "Helice")
					cylindre(
						roue,
						"Moyeu",
						0.3,
						3.2,
						CFrame.new(x, haut + 0.15, z) * biblio.DEBOUT,
						OR,
						Enum.Material.Metal
					)
					for _, s in { -1, 1 } do
						fantome(
							bloc(roue, "Bout", 1.6, 0.05, 4.6, x + s * 9.2, haut + 0.05, z, DANGER, Enum.Material.Neon)
						)
					end
					cylindre(
						dDessous,
						"Axe",
						18,
						2,
						CFrame.new(x, haut - 1.2 - 1.2 - 9, z) * biblio.DEBOUT,
						Palette.ecorce[1],
						Enum.Material.Wood
					)
					cylindre(
						dDessous,
						"Socle",
						3,
						6,
						CFrame.new(x, haut - 1.2 - 1.2 - 19.5, z) * biblio.DEBOUT,
						Palette.pierre[1],
						Enum.Material.Sandstone
					)
					ajouter(roue)
					precMobile, precCoule = false, 0
				elseif c == "B" then
					nb.B += 1
					local x, z = chaine.placer(dx, dz, vide(montee, math.min(partSerre, 0.62)), 2.6, 2.6)
					local haut = chaine.prec.haut + montee
					local pierre = bloc(
						dChemin,
						"Pas",
						5.2,
						1.2,
						5.2,
						x,
						haut,
						z,
						CHEMIN:Lerp(accent, 0.45),
						Enum.Material.Sandstone
					)
					contour(pierre, Palette.lueur, 0.08)
					fantome(
						bloc(pierre, "Glyphe", 2.2, 0.05, 2.2, x, haut + 0.05, z, Palette.lueur, Enum.Material.Neon)
					)
					local precBloc = recette:sub(i - 1, i - 1) == "B"
					decalageBloc = if precBloc then decalageBloc + 1.4 else (e * 0.9) % 4.2
					pierre:SetAttribute("Periode", 4.2)
					pierre:SetAttribute("DureeAbsence", 1.4)
					pierre:SetAttribute("Decalage", decalageBloc)
					etiqueter(pierre, "BlocRythme")
					ajouter(pierre)
					precMobile, precCoule = false, 0
				elseif c == "E" then
					nb.E += 1
					local x, z = chaine.placer(dx, dz, vide(montee, math.min(partSerre, 0.6)), 3.2, 3.2)
					local planches = bloc(
						dChemin,
						"Pas",
						6.4,
						1,
						6.4,
						x,
						chaine.prec.haut + montee,
						z,
						OBSTACLE:Lerp(Palette.ecorce[3], 0.35),
						Enum.Material.WoodPlanks
					)
					contour(planches, DANGER, 0.06)
					planches:SetAttribute("DelaiChute", 0.6 - 0.2 * d)
					planches:SetAttribute("DelaiRetour", 4)
					etiqueter(planches, "Effondrable")
					ajouter(planches)
					precMobile, precCoule = false, 0
				end
			end
			-- Dernière étape d'un étage : le chemin va jusqu'au bout de l'étage.
			if k == nbEtapes then
				local s = sensEtage(fC)
				local bout = if s > 0 then XB - 24 else XA + 24
				while (chaine.prec.x - bout) * s < 0 do
					local dx, dz = cap()
					local montee = monteeVers()
					local hx, hz = 4 * entre(0.9, 1.1), 4 * entre(0.9, 1.1)
					local x, z = chaine.placer(dx, dz, vide(montee, 0.4), hx, hz)
					ajouter(dalle(x, chaine.prec.haut + montee, z, hx, hz, "gres"))
					precMobile, precCoule = false, 0
				end
			end
			-- Le checkpoint de fin d'étape (le dernier : l'arrivée), en ligne droite.
			local dx, dz = cap()
			local hb = if e == NB then 9 else 6
			local montee = math.clamp(yEtage(fC) - chaine.prec.haut, -1, 1.5)
			local x, z = chaine.placer(dx, dz, videTenable(montee + precCoule) * 0.5, hb, hb)
			ajouter(balise(e, x, chaine.prec.haut + montee, z, if e == NB then ARRIVEE else ETAPES[e + 1][1]))
			precMobile, precCoule = false, 0
		end
	end
	local arrivee = chaine.prec
	table.insert(etagesX, { x = arrivee.x, z = arrivee.z, haut = arrivee.haut, sens = 1, etage = #ETAGES })

	---------------------------------------------------------------------------------------------------------------
	-- Le gouffre : lac, zone mortelle, parois, bord planté.
	local fond =
		etiqueter(bloc(jungle, "Vide", GX * 2 + 40, 4, GZ * 2 + 40, CX, EAU - 4, CZ, Color3.fromRGB(0, 0, 0)), "Mortel")
	fond.Transparency = 1
	fond.CanCollide = false
	fond.CanQuery = false
	fond.CastShadow = false

	local lac =
		fantome(bloc(dLac, "Surface", GX * 2 + 20, 1, GZ * 2 + 20, CX, EAU, CZ, Palette.eau, Enum.Material.Glass))
	lac.Transparency = 0.3
	lac.CastShadow = false
	fantome(
		bloc(dLac, "Fond", GX * 2 + 20, 4, GZ * 2 + 20, CX, EAU - 26, CZ, Color3.fromRGB(40, 70, 60), Enum.Material.Mud)
	)
	-- Nénuphars, troncs flottants et roseaux, loin des dalles du premier étage.
	for _ = 1, 70 do
		local x, z = CX + entre(-GX + 10, GX - 10), CZ + entre(-GZ + 10, GZ - 10)
		if not loinDuChemin(x, EAU, z, 7) then
			continue
		end
		for _ = 1, math.random(2, 5) do
			local t = entre(2, 5)
			local px, pz = x + entre(-5, 5), z + entre(-5, 5)
			cylindre(
				dLac,
				"Nenuphar",
				0.2,
				t,
				CFrame.new(px, EAU + 0.55, pz) * biblio.DEBOUT,
				nuance(choisir(Palette.feuillage), 0.1),
				Enum.Material.LeafyGrass
			)
			if math.random() < 0.25 then
				boule(dLac, "Fleur", 0.8, px, EAU + 0.9, pz, choisir(Palette.fleurs), Enum.Material.Fabric)
			end
		end
	end
	for _ = 1, 12 do
		local x, z = CX + entre(-GX + 20, GX - 20), CZ + entre(-GZ + 20, GZ - 20)
		if loinDuChemin(x, EAU, z, 10) then
			cylindre(
				dLac,
				"TroncFlottant",
				entre(8, 16),
				entre(1.6, 2.6),
				CFrame.new(x, EAU + 0.4, z) * CFrame.Angles(0, entre(0, 6.28), 0),
				nuance(choisir(Palette.ecorce), 0.1),
				Enum.Material.Wood
			)
		end
	end

	-- Ruines noyées : colonnes, têtes colossales, pans de mur, à l'écart du premier étage.
	local function poserLoin(nom: string, n: number, marge: number, options)
		local poses = 0
		for _ = 1, n * 6 do
			if poses >= n then
				break
			end
			local x, z = CX + entre(-GX + 25, GX - 25), CZ + entre(-GZ + 25, GZ - 25)
			if loinDuChemin(x, EAU, z, marge) then
				decorKit(nom, dLac, CFrame.new(x, EAU - 1.5, z) * CFrame.Angles(0, entre(0, 6.28), 0), options(poses))
				poses += 1
			end
		end
	end
	poserLoin("ColonneEffondree", 8, 14, function(k)
		return { variante = k % 2 + 1, taille = entre(1.2, 1.9) }
	end)
	poserLoin("StatuePierre", 3, 18, function(k)
		return { variante = k % 2 + 1, taille = entre(1.4, 2) }
	end)
	poserLoin("RuinesTemple", 4, 18, function(k)
		return { variante = k % 3 + 1, taille = entre(1.2, 1.8) }
	end)
	poserLoin("RochersMousses", 10, 10, function(k)
		return { variante = k % 3 + 1, taille = entre(1.2, 2) }
	end)

	-- Parois : une falaise de blocs penchés tout autour, mousse, lianes, corniches plantées, champignons lumineux.
	local function pan(x: number, z: number, nx: number, nz: number, largeur: number)
		local yb = EAU - 24
		local hauteur = BORD - yb
		local rot = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x + nx, 0, z + nz))
		for k = 0, 2 do
			local ht = hauteur / 3 + 6
			local saillie = 6 - k * 5 + entre(-3, 3) -- la base avance dans le gouffre, le haut recule
			local cf = CFrame.new(x, yb + (k + 0.5) * hauteur / 3, z)
				* rot
				* CFrame.new(entre(-3, 3), 0, 15 - saillie)
				* CFrame.Angles(entre(-0.08, 0.08), entre(-0.15, 0.15), entre(-0.06, 0.06))
			piece(
				dGouffre,
				"Falaise",
				largeur * entre(1.05, 1.3),
				ht,
				30,
				cf,
				nuance(choisir(Palette.pierre), 0.1),
				if k % 2 == 0 then Enum.Material.Rock else Enum.Material.Slate
			)
		end
		-- Coulée de mousse sur la face.
		piece(
			dGouffre,
			"Mousse",
			largeur * entre(0.3, 0.6),
			entre(20, 50),
			0.6,
			CFrame.new(x, BORD - entre(15, 35), z) * rot * CFrame.new(entre(-largeur, largeur) * 0.3, 0, -3.5),
			nuance(Palette.mousse, 0.12),
			Enum.Material.Grass
		)
		local h = hasard(x, BORD, z, 11)
		if math.random() < 0.6 then
			local p = CFrame.new(x, BORD - 1, z) * rot * CFrame.new(entre(-largeur, largeur) * 0.4, 0, -6)
			Pieces.liane(dGouffre, p.Position, entre(12, 30), 0.35, h)
		end
		if math.random() < 0.45 then
			-- Corniche avec fougères et champignons.
			local y = EAU + entre(15, 80)
			local c = CFrame.new(x, y, z) * rot * CFrame.new(entre(-largeur, largeur) * 0.25, 0, -10)
			piece(dGouffre, "Corniche", entre(8, 14), 2, 7, c, nuance(Palette.pierre[2], 0.08), Enum.Material.Slate)
			local dessus = c * CFrame.new(0, 1, 0)
			if math.random() < 0.4 then
				decorKit("Fougeres", dGouffre, dessus, { variante = 1, taille = entre(1, 1.4) })
			else
				local ch = decorKit(
					"ChampignonsGeants",
					dGouffre,
					dessus,
					{ variante = math.random(1, 2), taille = entre(0.7, 1) }
				)
				local chapeau = ch:FindFirstChildWhichIsA("BasePart", true)
				if chapeau and math.random() < 0.35 then
					lumiere(chapeau, Palette.lueur, 16, 0.8)
				end
			end
		end
	end
	local PAS_PAN = 34
	for k = 0, math.floor(2 * GX / PAS_PAN) do
		local x = CX - GX + k * PAS_PAN
		pan(x, CZ - GZ, 0, 1, PAS_PAN / 2 + 2)
		pan(x, CZ + GZ, 0, -1, PAS_PAN / 2 + 2)
	end
	for k = 0, math.floor(2 * GZ / PAS_PAN) do
		local z = CZ - GZ + k * PAS_PAN
		pan(CX - GX, z, 1, 0, PAS_PAN / 2 + 2)
		pan(CX + GX, z, -1, 0, PAS_PAN / 2 + 2)
	end

	-- Le bord du gouffre : quatre bandes d'herbe, grands arbres au ras du vide, forêt basse au-delà.
	local LARGE = 220
	for _, b in
		{
			{ CX, CZ - GZ - 12 - LARGE / 2, GX * 2 + 2 * LARGE, LARGE },
			{ CX, CZ + GZ + 12 + LARGE / 2, GX * 2 + 2 * LARGE, LARGE },
			{ CX - GX - 12 - LARGE / 2, CZ, LARGE, GZ * 2 + 30 },
			{ CX + GX + 12 + LARGE / 2, CZ, LARGE, GZ * 2 + 30 },
		}
	do
		fantome(bloc(dGouffre, "Bord", b[3], 6, b[4], b[1], BORD, b[2], Palette.feuillage[2], Enum.Material.Grass))
	end
	local function surLeBord(t: number): (number, number, number, number)
		-- Un point du bord (t de 0 à 1 sur le périmètre), et la normale vers l'extérieur.
		local p = t * 2 * (2 * GX + 2 * GZ)
		if p < 2 * GX then
			return CX - GX + p, CZ - GZ - 14, 0, -1
		end
		p -= 2 * GX
		if p < 2 * GZ then
			return CX + GX + 14, CZ - GZ + p, 1, 0
		end
		p -= 2 * GZ
		if p < 2 * GX then
			return CX + GX - p, CZ + GZ + 14, 0, 1
		end
		p -= 2 * GX
		return CX - GX - 14, CZ + GZ - p, -1, 0
	end
	for k = 1, 16 do
		local x, z, nx, nz = surLeBord((k + entre(-0.3, 0.3)) / 16)
		local ecart = entre(4, 22)
		decorKit(
			"GrandArbre",
			dGouffre,
			CFrame.new(x + nx * ecart, BORD, z + nz * ecart),
			{ variante = k % 3 + 1, taille = entre(1.4, 2) }
		)
	end
	for k = 1, 8 do
		local x, z, nx, nz = surLeBord((k + 0.5) / 8)
		local ecart = entre(2, 10)
		decorKit(
			"Fougeres",
			dGouffre,
			CFrame.new(x + nx * ecart, BORD, z + nz * ecart),
			{ variante = if k % 2 == 0 then 1 else 3, taille = entre(1.2, 1.8) }
		)
	end
	-- Forêt basse au-delà (silhouettes simples) : tronc et trois boules de feuillage.
	for k = 1, 70 do
		local x, z, nx, nz = surLeBord(k / 70 + entre(-0.005, 0.005))
		local ecart = entre(35, 190)
		local px, pz = x + nx * ecart + entre(-10, 10), z + nz * ecart + entre(-10, 10)
		local t = entre(0.8, 1.6)
		piece(
			dHorizon,
			"Tronc",
			2 * t,
			22 * t,
			2 * t,
			CFrame.new(px, BORD + 11 * t, pz),
			choisir(Palette.ecorce),
			Enum.Material.Wood
		)
		for _ = 1, 3 do
			boule(
				dHorizon,
				"Canopee",
				entre(12, 20) * t,
				px + entre(-5, 5) * t,
				BORD + entre(20, 27) * t,
				pz + entre(-5, 5) * t,
				nuance(choisir(Palette.feuillage), 0.1),
				Enum.Material.LeafyGrass
			)
		end
	end

	-- Cascades : de grands rideaux d'eau du bord jusqu'au lac, écume et embruns au pied.
	local function cascade(x: number, z: number, nx: number, nz: number, largeur: number)
		local rot = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x + nx, 0, z + nz))
		local haut = BORD - EAU
		for k = 0, 2 do
			local rideau = piece(
				dGouffre,
				"Cascade",
				largeur * (1 - k * 0.15),
				haut,
				1,
				CFrame.new(x, EAU + haut / 2, z) * rot * CFrame.new(0, 0, -9 - k * 0.6),
				if k == 1 then Palette.ecume else Palette.eau,
				Enum.Material.Glass
			)
			rideau.Transparency = 0.25 + k * 0.15
			rideau.CastShadow = false
		end
		local pied = CFrame.new(x, EAU, z) * rot * CFrame.new(0, 0, -14)
		for _ = 1, 9 do
			local b = boule(
				dGouffre,
				"Ecume",
				entre(4, 9),
				(pied * CFrame.new(entre(-largeur, largeur) * 0.5, 0, entre(-4, 4))).X,
				EAU + entre(0, 1.5),
				(pied * CFrame.new(entre(-largeur, largeur) * 0.5, 0, entre(-4, 4))).Z,
				Palette.ecume,
				Enum.Material.Snow
			)
			b.Transparency = 0.2
			b.CastShadow = false
		end
		local embruns = Instance.new("ParticleEmitter")
		embruns.Name = "Embruns"
		embruns.Texture = "rbxasset://textures/particles/smoke_main.dds"
		embruns.Color = ColorSequence.new(Palette.ecume)
		embruns.Size = NumberSequence.new(6, 14)
		embruns.Transparency = NumberSequence.new(0.6, 1)
		embruns.Rate = 6
		embruns.Lifetime = NumberRange.new(3, 5)
		embruns.Speed = NumberRange.new(2, 5)
		embruns.SpreadAngle = Vector2.new(60, 60)
		embruns.EmissionDirection = Enum.NormalId.Top
		local source = piece(dGouffre, "Embruns", largeur, 1, 6, pied, Palette.ecume, Enum.Material.Glass)
		source.Transparency = 1
		embruns.Parent = source
	end
	cascade(CX - 120, CZ - GZ - 2, 0, 1, 26)
	cascade(CX + 150, CZ - GZ - 2, 0, 1, 18)
	cascade(CX + GX + 2, CZ + 40, -1, 0, 22)
	decorKit("Cascade", dGouffre, CFrame.new(CX - GX + 30, EAU, CZ + 150) * CFrame.Angles(0, math.rad(-120), 0), {
		variante = 1,
		taille = 2,
	})

	---------------------------------------------------------------------------------------------------------------
	-- Les virages : fromager géant (vers +X) ou tour du temple (vers -X), les marches à leur flanc.
	for _, v in virages do
		local marches = v.marches
		local a, b = marches[1].CFrame.Position, marches[2].CFrame.Position
		local x, zm = a.X, (a.Z + b.Z) / 2
		local s = sensEtage(v.etage - 1)
		local h = hasard(x, a.Y, zm, v.etage)
		if s > 0 then
			-- Fromager : tronc, contreforts dans l'eau, canopée au-dessus du bord, consoles de champignons.
			local r = 8
			local tx = x + 3.6 + 1.6 + r
			local haut = BORD + 30 - EAU + 24
			cylindre(
				dTournants,
				"Fromager",
				haut,
				r * 2,
				CFrame.new(tx, EAU - 24 + haut / 2, zm) * biblio.DEBOUT,
				nuance(Palette.ecorce[2], 0.06),
				Enum.Material.Wood
			)
			for k = 1, 5 do
				local y = EAU + k * 22 + entre(-4, 4)
				cylindre(
					dTournants,
					"Ecorce",
					1.2,
					r * 2 + 0.6,
					CFrame.new(tx, y, zm) * biblio.DEBOUT,
					nuance(Palette.ecorce[1], 0.08),
					Enum.Material.Wood
				)
			end
			for k = 1, 5 do
				local ang = (k - 3) * math.pi / 5 + entre(-0.1, 0.1) -- côté extérieur (+X), loin des marches
				local w = Instance.new("WedgePart")
				w.Name = "Contrefort"
				w.Anchored = true
				w.Size = Vector3.new(1.6, 14, 12)
				w.CFrame = CFrame.new(tx + math.cos(ang) * (r + 5), EAU + 2, zm + math.sin(ang) * (r + 5))
					* CFrame.Angles(0, -ang + math.pi / 2, 0)
				w.Color = nuance(Palette.ecorce[2], 0.08)
				w.Material = Enum.Material.Wood
				w.Parent = dTournants
				fantome(w)
			end
			for _ = 1, 14 do
				boule(
					dTournants,
					"Canopee",
					entre(18, 30),
					tx + entre(-22, 22),
					BORD + 30 + entre(-4, 10),
					zm + entre(-22, 22),
					nuance(choisir(Palette.feuillage), 0.1),
					Enum.Material.LeafyGrass
				)
			end
			for _ = 1, 6 do
				local ang = entre(0, 6.28)
				Pieces.liane(
					dTournants,
					Vector3.new(tx + math.cos(ang) * (r + 0.2), BORD + 24, zm + math.sin(ang) * (r + 0.2)),
					entre(20, 45),
					0.35,
					h
				)
			end
			-- Consoles de champignons sur le tronc (décor), loin des marches.
			for _ = 1, 6 do
				local y = EAU + entre(10, 100)
				if math.abs(y - a.Y) > 8 and math.abs(y - b.Y) > 8 then
					local ang = entre(math.pi * 0.2, math.pi * 1.8)
					cylindre(
						dTournants,
						"Console",
						0.8,
						entre(4, 7),
						CFrame.new(tx + math.cos(ang) * (r + 1), y, zm + math.sin(ang) * (r + 1)) * biblio.DEBOUT,
						choisir(Palette.champignon),
						Enum.Material.Fabric
					)
				end
			end
		else
			-- Tour du temple : quatre gradins, frise, escalier, braseros, gardien jaguar au sommet.
			local tx = x - 3.6 - 1.6 - 14
			local base = EAU - 24
			local hautTour = b.Y + 16 - base
			for k = 0, 3 do
				local larg = 28 - k * 5
				local ht = hautTour / 4
				local gradin = piece(
					dTournants,
					"Gradin",
					larg,
					ht,
					larg + 6,
					CFrame.new(tx - k * 1.5, base + (k + 0.5) * ht, zm),
					nuance(Palette.pierre[3], 0.06),
					Enum.Material.Sandstone
				)
				piece(
					dTournants,
					"Frise",
					larg + 0.4,
					1.2,
					larg + 6.4,
					CFrame.new(tx - k * 1.5, base + (k + 1) * ht - 1.5, zm),
					accent:Lerp(Palette.pierre[3], 0.5),
					Enum.Material.Sandstone
				)
				Pieces.mousse(dTournants, gradin, 0.4, h)
			end
			local sommet = base + hautTour
			decorKit("StatuePierre", dTournants, CFrame.new(tx - 6, sommet, zm) * CFrame.Angles(0, math.pi / 2, 0), {
				variante = 2,
				taille = 1.6,
			})
			for _, dz in { -6, 6 } do
				piece(
					dTournants,
					"Brasero",
					2,
					1.2,
					2,
					CFrame.new(tx - 1, sommet + 0.6, zm + dz),
					Palette.pierre[2],
					Enum.Material.Slate
				)
				local flamme =
					boule(dTournants, "Flamme", 1.6, tx - 1, sommet + 1.8, zm + dz, Palette.flamme, Enum.Material.Neon)
				flamme.CastShadow = false
				lumiere(flamme, Palette.flamme, 22, 1.4)
			end
			for _ = 1, 5 do
				Pieces.liane(
					dTournants,
					Vector3.new(tx + entre(-8, 4), sommet - 1, zm + entre(-14, 14)),
					entre(10, 30),
					0.3,
					h
				)
			end
		end
		-- Totem de l'étage, à la couleur de son accent : au sommet de la tour, ou au pied du fromager, dans l'eau.
		local couleur = ACCENTS[(v.etage - 1) % #ACCENTS + 1]
		local poseTotem = if s > 0
			then CFrame.new(x + 13.2, EAU + 0.5, zm + 15) * CFrame.Angles(0, math.pi, 0)
			else CFrame.new(x - 23, b.Y + 16, zm + 7) * CFrame.Angles(0, math.pi / 2, 0)
		decorKit("Totem", dTournants, poseTotem, { variante = 1, taille = if s > 0 then 2 else 1.2, couleur = couleur })
	end

	-- Branches tendues au-dessus du vide entre deux étages, lianes qui pendent (jamais au-dessus d'une dalle).
	for k = 1, 12 do
		local f = (k - 1) % 6 + 1
		local zb = (zEtage(f) + zEtage(f + 1)) / 2 + entre(-3, 3)
		local yb = yEtage(f + 1) + entre(16, 24)
		local xa = CX + entre(-170, 120)
		local long = entre(40, 70)
		local a, b2 =
			Vector3.new(xa, yb, zb + entre(-6, 6)), Vector3.new(xa + long, yb + entre(-4, 4), zb + entre(-6, 6))
		inerte(
			Pieces.entre(dVie, "Branche", a, b2, entre(1.4, 2.2), nuance(Palette.ecorce[1], 0.1), Enum.Material.Wood)
		)
		local h = hasard(xa, yb, zb, k)
		for _ = 1, 4 do
			local p = a:Lerp(b2, entre(0.1, 0.9))
			Pieces.liane(dVie, p, entre(6, 14), 0.25, h)
		end
		Pieces.feuillage(dVie, b2 + Vector3.new(0, 2, 0), 4, 4, h, Palette.feuillage)
	end

	-- Le sanctuaire, derrière l'arrivée : pyramide à degrés, porte du temple, idole d'or.
	do
		local ax, ay, az = arrivee.x, arrivee.haut, arrivee.z
		local sx = ax + 9 + 32
		for k = 0, 4 do
			local larg = 50 - k * 9
			piece(
				dTournants,
				"Pyramide",
				larg,
				14,
				larg,
				CFrame.new(sx, ay - 40 + k * 14 + 7, az),
				nuance(Palette.pierre[3], 0.05),
				Enum.Material.Sandstone
			)
		end
		piece(
			dTournants,
			"Socle",
			34,
			ay - 40 - (EAU - 24),
			34,
			CFrame.new(sx, (ay - 40 + EAU - 24) / 2, az),
			Palette.pierre[1],
			Enum.Material.Sandstone
		)
		local idole = boule(dTournants, "Idole", 5, sx, ay + 34, az, OR, Enum.Material.Neon)
		lumiere(idole, OR, 40, 2)
		decorKit("RuinesTemple", dTournants, CFrame.new(ax + 9 + 14, ay - 3, az) * CFrame.Angles(0, -math.pi / 2, 0), {
			variante = 2,
			taille = 1.4,
		})
		for _, dz in { -16, 16 } do
			decorKit("Totem", dTournants, CFrame.new(ax + 4, ay - 6, az + dz) * CFrame.Angles(0, -math.pi / 2, 0), {
				variante = 2,
				taille = 1.3,
			})
		end
	end

	-- Le départ : un îlot dans le lac, la porte du temple derrière la balise, totem et fougères.
	do
		for k = 1, 4 do
			piece(
				dLac,
				"Ilot",
				entre(18, 26),
				4,
				entre(18, 26),
				CFrame.new(x0 - 6 + entre(-4, 4), EAU - 1.9, z0 + entre(-4, 4)) * CFrame.Angles(0, k * 0.7, 0),
				nuance(Palette.pierre[2], 0.08),
				Enum.Material.Slate
			)
		end
		decorKit("RuinesTemple", dLac, CFrame.new(x0 - 9 - 16, EAU + 0.2, z0) * CFrame.Angles(0, math.pi / 2, 0), {
			variante = 2,
			taille = 1.3,
		})
		decorKit("Totem", dLac, CFrame.new(x0 - 4, EAU + 1, z0 - 15) * CFrame.Angles(0, math.pi, 0), {
			variante = 2,
		})
		decorKit("Fougeres", dLac, CFrame.new(x0 - 14, EAU + 1, z0 - 13), { variante = 2 })
		decorKit("Fougeres", dLac, CFrame.new(x0 - 12, EAU + 1, z0 + 14), { variante = 3 })
		-- Panneau du classement du monde (src/serveur/Classement.luau remplit sa liste), sur deux poteaux.
		biblio.tableau(
			jungle,
			x0 - 1,
			yEtage(1),
			z0 + 15,
			Enum.NormalId.Front,
			"TableauTemps_jungle",
			"MEILLEURS TEMPS · JUNGLE",
			ACCENTS[1],
			true
		)
		for _, dx in { -6, 6 } do
			piece(
				dLac,
				"PoteauTableau",
				0.8,
				yEtage(1) + 16 - EAU,
				0.8,
				CFrame.new(x0 - 1 + dx, (yEtage(1) + 16 + EAU) / 2, z0 + 17.2),
				Palette.ecorce[1],
				Enum.Material.Wood
			)
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- La vie : papillons, lucioles, oiseaux, au large du chemin.
	local function auLarge(marge: number)
		for _ = 1, 20 do
			local x, y, z = CX + entre(-200, 200), EAU + entre(6, 100), CZ + entre(-130, 140)
			if loinDuChemin(x, y, z, marge) then
				return x, y, z
			end
		end
		return nil
	end
	for k = 1, 30 do
		local x, y, z = auLarge(4)
		if x then
			local couleur = choisir(Palette.fleurs)
			local rot = CFrame.new(x, y, z) * CFrame.Angles(0, entre(0, 6.28), 0)
			for _, sn in { -1, 1 } do
				local aile = Instance.new("WedgePart")
				aile.Name = "Papillon"
				aile.Anchored = true
				aile.Size = Vector3.new(0.05, 0.8, 0.7)
				aile.CFrame = rot * CFrame.new(sn * 0.3, 0, 0) * CFrame.Angles(0, 0, sn * 0.5)
				aile.Color = couleur
				aile.Material = Enum.Material.Neon
				aile.Parent = dVie
				fantome(aile)
			end
		end
		local lx, ly, lz = auLarge(3)
		if lx then
			local luciole = boule(dVie, "Luciole", 0.35, lx, ly, lz, Palette.lueur, Enum.Material.Neon)
			luciole.CastShadow = false
			if k % 3 == 0 then
				lumiere(luciole, Palette.lueur, 10, 0.6)
			end
		end
	end
	for _ = 1, 8 do
		local x, y, z = CX + entre(-250, 250), BORD + entre(10, 50), CZ + entre(-200, 200)
		for o = 1, 5 do
			local ox, oy, oz = x + o * 2.4, y + math.abs(o - 3) * 0.8, z + math.abs(o - 3) * 2
			for _, sn in { -1, 1 } do
				piece(
					dVie,
					"Oiseau",
					1.6,
					0.1,
					0.6,
					CFrame.new(ox, oy, oz + sn * 0.7) * CFrame.Angles(sn * 0.3, 0, 0),
					Color3.fromRGB(40, 45, 50),
					Enum.Material.Fabric
				)
			end
		end
	end

	-- Horizon : collines boisées et un volcan lointain qui fume (le monde qui viendra).
	for k = 1, 14 do
		local a = (k / 14) * 2 * math.pi + entre(-0.1, 0.1)
		local r = entre(900, 1300)
		local t = entre(220, 420)
		local colline = boule(
			dHorizon,
			"Colline",
			t,
			CX + r * math.cos(a),
			BORD - t * 0.25,
			CZ + r * math.sin(a),
			nuance(Palette.feuillage[4], 0.1),
			Enum.Material.LeafyGrass
		)
		colline.CastShadow = false
	end
	do
		local vx, vz = CX + 600, CZ - 1500
		for k = 0, 4 do
			local c = cylindre(
				dHorizon,
				"Volcan",
				80,
				700 - k * 130,
				CFrame.new(vx, BORD - 40 + k * 80, vz) * biblio.DEBOUT,
				Color3.fromRGB(78 - k * 4, 66 - k * 4, 60 - k * 3),
				Enum.Material.Basalt
			)
			c.CastShadow = false
		end
		local fumee = Instance.new("ParticleEmitter")
		fumee.Name = "Fumee"
		fumee.Texture = "rbxasset://textures/particles/smoke_main.dds"
		fumee.Color = ColorSequence.new(Color3.fromRGB(120, 115, 110))
		fumee.Size = NumberSequence.new(60, 140)
		fumee.Transparency = NumberSequence.new(0.5, 1)
		fumee.Rate = 2
		fumee.Lifetime = NumberRange.new(14, 20)
		fumee.Speed = NumberRange.new(10, 16)
		fumee.SpreadAngle = Vector2.new(12, 12)
		fumee.EmissionDirection = Enum.NormalId.Top
		local cratere =
			boule(dHorizon, "Cratere", 40, vx, BORD + 340, vz, Color3.fromRGB(255, 110, 40), Enum.Material.Neon)
		fumee.Parent = cratere
	end

	-- Statistiques de construction (lues dans la sortie de generer.luau).
	local parties = 0
	for _, d in jungle:GetDescendants() do
		if d:IsA("BasePart") then
			parties += 1
		end
	end
	local etagesTexte = {}
	for _, b in etagesX do
		table.insert(etagesTexte, string.format("%d:x%.0f", b.etage, b.x - CX))
	end
	print(
		string.format(
			"Jungle : %d pièces, %d pas, radeaux %d, troncs %d, lances %d, plateformes %d, roues %d, effondrables %d, blocs %d, %d ornements retirés ; bouts %s",
			parties,
			chaine.rang,
			nb.R,
			nb.T,
			nb.S,
			nb.P,
			nb.M,
			nb.E,
			nb.B,
			retires,
			table.concat(etagesTexte, " ")
		)
	)

	biblio.calibrerSurfaces(jungle)
	return jungle
end
