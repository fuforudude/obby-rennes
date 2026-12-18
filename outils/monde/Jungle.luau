-- Construction « Jungle » : le monde 5 (spec docs/specs/2026-12-15-agrandissement-vague2.md, critères 4 à 16 ; contrats
-- docs/contrats-mondes.md, « Brancher un monde parcours »). `return function(R, biblio) … return modele end`, appelé par
-- outils/monde/generer.luau. Le chemin est posé par le catalogue des formes d'étage (outils/monde/Etages.luau).
-- Contrôle : outils/monde/verifier-mondes.luau.
--
-- Ambiance : un cénote, gouffre de la jungle au fond duquel dort un lac turquoise, au cœur d'un temple perdu, un
-- après-midi humide. Le chemin part du lac et remonte le gouffre en dix étages de formes différentes jusqu'au
-- sanctuaire, au ras de la canopée. Thème Jungle du kit (kit/src/Themes/Jungle/) : palette, ambiance (posée par
-- src/client/Ambiance.luau), décors et obstacles habillés.
-- Palette : grès doré (ce qui se marche), bois orangé (ce qui bouge), carmin (ce qui frappe), verts sourds du
-- feuillage, pierre moussue, eau turquoise ; un accent par étage (jade, orchidée, or, lagon, corail).
-- Matières : grès, pavés, planches, bois, herbe des îlots (chemin) ; ardoise, roche, herbe, feuilles, boue, verre d'eau.
--
-- Plan de détail (à trois échelles) :
-- - grand : parois du gouffre et leur bord planté de grands arbres, lac, le fromager creux (passage marquant), deux tours
--   du temple, deux rampes de racines, la statue colossale de la fourche, le sanctuaire à l'arrivée, trois cascades,
--   collines et volcan à l'horizon ;
-- - moyen : dessous de chaque dalle (roche renversée et racines, ou pilier noyé), totems, statues, colonnes et ruines
--   noyées, branches tendues au-dessus du vide, braseros des balises, vasques des radeaux suspendus ;
-- - petit : lianes, nénuphars, roseaux, troncs flottants, champignons lumineux, fougères, papillons, lucioles, oiseaux.
--
-- Les étages (24 étapes, Etages.luau ; « forme » = attribut Forme du dossier Etage<n>). Vague 2c : les étages longs
-- tournent (plan « S » serpentin, ou L de la bifurcation : aucune ligne droite de plus de 200 studs), et les dix étages
-- font le tour du gouffre en montant, autour du lac (vue d'en haut : un anneau, sud, est, nord, puis ouest) :
--   1 couloir      le lac, au ras de l'eau (radeau puis tronc, chacun seul)        serpentin  étapes 1-3
--   2 épingles     la rampe des racines (planches qui s'effondrent, pierres de lune)            4-5
--   3 îlots        les îlots suspendus (plateformes à lianes, combinaisons)       serpentin        6-8
--   4 spirale      LE FROMAGER CREUX, passage marquant : on monte dans l'arbre                  9-11
--   5 bifurcation  la statue : tour long et sûr, ou tout droit sous les lances   en L            12-13
--   6 tour         la première tour du temple, sauts courts                                     14-15
--   7 couloir      la galerie des gardiens (lances et troncs combinés)            serpentin       16-18
--   8 épingles     les marches d'or                                                             19-20
--   9 tour         la tour des singes                                                           21-22
--  10 îlots        DÉFI FINAL : les jardins du sanctuaire, tout combiné et durci serpentin       23-24
-- Lettres des recettes : d dalle · l poutre · R radeau qui coule (Coulant) · T dalle balayée par un tronc qui roule
-- (Rouleau) · S dalle sous les lances du temple (Marteau) · P plateforme à lianes (PlateformeMobile) · M roue qui tourne
-- (Helice) · E planches qui s'effondrent (Effondrable) · B pierre qui disparaît (BlocRythme).
-- Chaque obstacle paraît d'abord seul et facile (R 1, T 2, E 4, B 5, P 6, M 9, S 11), puis combiné, puis durci.
-- Checkpoints : zones de repos (14 studs, sans obstacle), tag « Checkpoint », attributs « Numero » (0..24) et
-- « Monde » = « jungle ». Tout le décor se traverse (aucune prise hors du chemin) ; rien de ce qui se traverse ne touche
-- une pièce du chemin (1,2 stud de vide au moins, outils/monde/verifier-bords.luau).
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, fantome, boule, cylindre, piece =
		biblio.bloc, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Etages = require("./Etages")(R, biblio)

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

	math.randomseed(20261216)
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
	local BASE = EAU + 2.6 -- dessus des dalles du premier étage

	local CHEMIN, OBSTACLE, DANGER = Palette.chemin, Palette.obstacle, Palette.danger
	local ACCENTS = Palette.accents
	local OR = ACCENTS[3]
	local function accentDe(etage: number?)
		return ACCENTS[((etage or 1) - 1) % #ACCENTS + 1]
	end

	local jungle = Instance.new("Model")
	jungle.Name = "Jungle"
	jungle:SetAttribute("Monde", ID)
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or jungle
		return f
	end
	local dChemin = dossier("Chemin") -- les étages (Etage<n>) et leurs pièces
	local dDecor = dossier("Decor")
	local dDessous = dossier("Dessous", dDecor)
	local dFormes = dossier("Formes", dDecor)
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
	-- Le dessous d'une pièce : pilier noyé au ras du lac, sinon roche renversée et racines qui pendent (console de
	-- champignon dans le fromager creux) ; toujours 1,2 stud sous elle.
	local function dessous(x: number, bas: number, z: number, hx: number, hz: number, style: string?)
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
		if style == "tour" then
			-- Corbeau de pierre sous la marche, dans son aplomb (les marches de la tour sont serrées).
			piece(
				dDessous,
				"Corbeau",
				hx * 1.6,
				2.4,
				hz * 1.6,
				CFrame.new(x, yr - 1.2, z),
				nuance(Palette.pierre[3], 0.06),
				Enum.Material.Sandstone
			)
			return
		end
		if style == "spirale" then
			-- Console de champignon géant, accrochée sous la marche.
			cylindre(
				dDessous,
				"Console",
				1.6,
				math.max(hx, hz) * 2.2,
				CFrame.new(x, yr - 0.6, z) * biblio.DEBOUT,
				nuance(choisir(Palette.champignon), 0.08),
				Enum.Material.Fabric
			)
			cylindre(
				dDessous,
				"Pied",
				4,
				1.4,
				CFrame.new(x, yr - 3.2, z) * biblio.DEBOUT,
				nuance(Palette.champignon[2], 0.06),
				Enum.Material.Fabric
			)
			return
		end
		local l, p = hx * entre(1.4, 1.8), hz * entre(1.4, 1.8)
		if style == "ilots" then
			l, p = hx * entre(1.9, 2.3), hz * entre(1.9, 2.3) -- l'îlot : un gros rocher flottant
		end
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

	-- Dalle du chemin, au centre (ctx.x, ctx.z), dessus à ctx.haut, demi-tailles ctx.hx, ctx.hz. Matière selon la forme.
	local function dalle(ctx, style: string?)
		style = style or ctx.style
		local materiau, couleur = Enum.Material.Sandstone, nuance(CHEMIN, 0.05)
		if style == "poutre" then
			materiau, couleur = Enum.Material.WoodPlanks, CHEMIN:Lerp(Palette.ecorce[2], 0.3)
		elseif style == "ilots" then
			materiau, couleur = Enum.Material.LeafyGrass, nuance(Palette.mousse:Lerp(CHEMIN, 0.35), 0.06)
		elseif style == "spirale" then
			materiau, couleur = Enum.Material.Wood, nuance(Palette.champignon[2]:Lerp(CHEMIN, 0.4), 0.05)
		elseif style == "tour" then
			materiau, couleur = Enum.Material.Slate, nuance(CHEMIN:Lerp(Palette.pierre[3], 0.45), 0.04)
		elseif style == "epingles" then
			materiau, couleur = Enum.Material.Wood, nuance(CHEMIN:Lerp(Palette.ecorce[2], 0.45), 0.05)
		elseif style == "carrefour" or style == "jonction" or (ctx.indice or 0) % 3 == 0 then
			materiau, couleur = Enum.Material.Cobblestone, nuance(CHEMIN:Lerp(Palette.pierre[3], 0.25), 0.04)
		end
		local p = bloc(ctx.dossier, "Pas", ctx.hx * 2, 1.2, ctx.hz * 2, ctx.x, ctx.haut, ctx.z, couleur, materiau)
		contour(p, accentDe(ctx.etage), 0.07)
		dessous(ctx.x, ctx.haut - 1.2, ctx.z, ctx.hx, ctx.hz, style)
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

	-- Checkpoint : zone de repos large, sans obstacle, socle de temple à gradins, quatre torches.
	local torches = {}
	local function balise(ctx)
		local numero, h, x, haut, z = ctx.numero, ctx.hx, ctx.x, ctx.haut, ctx.z
		local accent = accentDe(ctx.etage)
		local p = bloc(
			ctx.dossier,
			"Pas",
			h * 2,
			1.4,
			h * 2,
			x,
			haut,
			z,
			if ctx.final then OR else biblio.couleurs.checkpoint,
			Enum.Material.Sandstone
		)
		contour(p, OR, 0.12)
		local marque =
			fantome(bloc(p, `Marque{numero}`, 4, 0.05, 4, x, haut + 0.05, z, Palette.lueur, Enum.Material.Neon))
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(20, 40, 30), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then ctx.nom else `{numero} · {ctx.nom}`, OR, 6, 300)
		for k, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			-- Posées après le chemin, là où elles ne frôlent aucune autre pièce.
			table.insert(
				torches,
				{ x = x + c[1] * (h + 1.8), haut = haut, z = z + c[2] * (h + 1.8), eclaire = k % 2 == 1 }
			)
		end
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
		if ctx.forme ~= "spirale" and ctx.forme ~= "tour" then
			Pieces.liane(
				dDessous,
				Vector3.new(x + h * 0.5, haut - 5, z - h * 0.4),
				entre(6, 12),
				0.3,
				hasard(x, haut, z, 3)
			)
		end
		return p
	end

	---------------------------------------------------------------------------------------------------------------
	-- Les obstacles (Etages.luau : taille, poser, réglages du saut).
	local nb = { R = 0, T = 0, S = 0, P = 0, M = 0, E = 0, B = 0 }
	-- Le vecteur `v` ramené à l'axe X ou Z le plus proche (les dalles sont alignées sur les axes : ce qui les balaie
	-- aussi, sinon il en couvre la diagonale et laisse moins de temps pour passer).
	local function aligner(v)
		if math.abs(v.X) >= math.abs(v.Z) then
			return Vector3.new(if v.X >= 0 then 1 else -1, 0, 0)
		end
		return Vector3.new(0, 0, if v.Z >= 0 then 1 else -1)
	end

	-- Un tronc qui roule en travers de la dalle `p`, de 12 studs d'un côté à 12 de l'autre (vers ctx.exterieur).
	local function poserTronc(p, ctx)
		nb.T += 1
		local d = ctx.d
		local ext = ctx.exterieur
		local tr = if ctx.axe == "X"
			then Vector3.new(0, 0, if ext.Z >= 0 then 1 else -1)
			else Vector3.new(if ext.X >= 0 then 1 else -1, 0, 0)
		local c = p.CFrame.Position
		local haut = c.Y + p.Size.Y / 2
		local travers = ctx.large -- demi-largeur de la dalle en travers
		local depart = Vector3.new(c.X, haut, c.Z) - tr * 12
		local pose = CFrame.lookAt(depart, depart + tr)
		local periode = 5.6 - 1.8 * d
		local f = dossier(`Tronc{nb.T}`, ctx.dossier)
		local tronc = Tronc.construire(f, pose, {
			variante = if d < 0.5 then 1 else 2,
			attributs = {
				Trajet = tr * 24,
				Periode = periode,
				Preavis = 1.5 - 0.5 * d,
				Decalage = (nb.T * 1.3) % periode,
			},
		})
		tronc.Name = "TroncRoulant"
		-- Glissière du départ (traversable, à 1,5 stud de la dalle) et pile de troncs.
		local long = 12 - travers - 1.5 + 4
		local rot = CFrame.lookAt(Vector3.zero, tr).Rotation
		local cg = Vector3.new(c.X, haut, c.Z) - tr * (travers + 1.5 + long / 2)
		piece(
			f,
			"Glissiere",
			10.5,
			0.6,
			long,
			CFrame.new(cg.X, haut - 0.3, cg.Z) * rot,
			Palette.ecorce[2],
			Enum.Material.WoodPlanks
		)
		local cote = rot.RightVector
		for _, s in { -1, 1 } do
			local cr = cg + cote * (s * 5.4)
			piece(
				f,
				"Rebord",
				0.6,
				1.6,
				long,
				CFrame.new(cr.X, haut + 0.2, cr.Z) * rot,
				Palette.ecorce[1],
				Enum.Material.Wood
			)
			local ce = Vector3.new(c.X, haut, c.Z) - tr * 14 + cote * (s * 4.6)
			piece(
				f,
				"Etai",
				0.8,
				10,
				0.8,
				CFrame.new(ce.X, haut - 5.6, ce.Z) * rot * CFrame.Angles(-0.25, 0, 0),
				Palette.ecorce[3],
				Enum.Material.Wood
			)
		end
		for k = 1, 2 do
			local cr = Vector3.new(c.X, haut, c.Z) - tr * (17 + (k - 1) * 0.6) + cote * entre(-0.4, 0.4)
			cylindre(
				f,
				"Reserve",
				10,
				3.2,
				CFrame.new(cr.X, haut + 1.6 + (k - 1) * 3, cr.Z) * rot * CFrame.Angles(0, math.pi / 2, 0),
				nuance(Palette.ecorce[2], 0.1),
				Enum.Material.Wood
			)
		end
	end

	-- Les lances du temple au-dessus de la dalle `p` (le chemin la traverse dans le sens `dir`).
	local function poserLances(p, ctx)
		nb.S += 1
		local d = ctx.d
		local c = p.CFrame.Position
		local haut = c.Y + p.Size.Y / 2
		local top = Vector3.new(c.X, haut, c.Z)
		local pose = CFrame.lookAt(top, top + aligner(ctx.dir))
		local pierre = d >= 0.45
		local f = dossier(`Lances{nb.S}`, ctx.dossier)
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

	-- Plateforme à lianes : genre et variante de la prochaine (la taille est demandée avant la pose).
	local function prochaineLiane(ctx)
		local k = nb.P + 1
		-- Un va-et-vient en travers (C) seulement en couloir : ailleurs, la pièce suivante change de direction.
		local genres = if ctx.forme == "couloir" then { "A", "C", "H" } else { "A", "H" }
		local genre = genres[(k - 1) % #genres + 1]
		local variante = if k % 2 == 0 then 2 else 1
		local phx, phz = if variante == 2 then 4 else 3.5, if variante == 2 then 3 else 3.5
		return genre, variante, phx, phz
	end

	local dernierBloc = { etape = -1, indice = -1, decalage = 0 }
	local OBSTACLES = {
		l = {
			taille = function()
				return entre(5.5, 7), entre(1.4, 1.7)
			end,
			poser = function(ctx)
				return dalle(ctx, "poutre")
			end,
		},
		T = {
			taille = function()
				return 5, 3.4
			end,
			monteeMax = 0.5,
			serreMax = 0.55,
			aligne = true,
			poser = function(ctx)
				local p = dalle(ctx)
				poserTronc(p, ctx)
				return p
			end,
		},
		S = {
			taille = function()
				return 5, 2.5
			end,
			monteeMax = 0.5,
			serreMax = 0.55,
			aligne = true,
			poser = function(ctx)
				local p = dalle(ctx)
				poserLances(p, ctx)
				return p
			end,
		},
		R = {
			-- Radeau : au ras de l'eau (le lac, ou une vasque suspendue).
			taille = function()
				return 4, 4
			end,
			bouge = true,
			monteeMax = 0,
			serreMax = 0.5,
			hauteur = function(_, haut)
				return if haut - EAU < 7 then EAU + 1.6 else haut
			end,
			poser = function(ctx)
				nb.R += 1
				local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
				local profondeur = 3 + 1 * d
				local radeau = Radeau.construire(ctx.dossier, CFrame.new(x, haut, z), {
					variante = 1,
					attributs = {
						Profondeur = profondeur,
						VitesseEnfoncement = 1.5 + 2.5 * d,
						VitesseRemontee = 3,
					},
				})
				conformer(radeau)
				contour(radeau, accentDe(ctx.etage), 0.07)
				if haut - EAU > 5 then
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
					Pieces.liane(dDessous, Vector3.new(x + 3, haut - 11, z), entre(5, 9), 0.3, hasard(x, haut, z, 5))
				end
				return radeau, nil, { mobile = false, coule = profondeur, phase = 0 }
			end,
		},
		P = {
			-- Plateforme à lianes : posée à sa pose de repos (bout proche), la pièce suivante part de l'autre bout.
			taille = function(ctx)
				local _, _, phx, phz = prochaineLiane(ctx)
				if math.abs(ctx.dir.X) >= math.abs(ctx.dir.Z) then
					return phx, phz
				end
				return phz, phx
			end,
			bouge = true,
			monteeMax = 0.5,
			serreFixe = 0.5,
			poser = function(ctx)
				local genre, variante = prochaineLiane(ctx)
				nb.P += 1
				local d = ctx.d
				local deplacement
				if genre == "A" then
					deplacement = ctx.dir * (12 + 4 * d)
				elseif genre == "H" then
					deplacement = Vector3.new(0, 8 + 3 * d, 0)
				else
					deplacement = ctx.exterieur * (12 + 3 * d)
				end
				local periode = 7 - 1.2 * d
				local decalage = if ctx.prec.mobile then ctx.prec.phase else (ctx.etape * 1.7 + ctx.indice) % periode
				local plateforme = Lianes.construire(ctx.dossier, CFrame.new(ctx.x, ctx.haut, ctx.z), {
					variante = variante,
					attributs = { Deplacement = deplacement, Periode = periode, Decalage = decalage },
				})
				conformer(plateforme)
				contour(plateforme, accentDe(ctx.etage), 0.1)
				local emprise = {
					x = ctx.x + deplacement.X,
					z = ctx.z + deplacement.Z,
					haut = ctx.haut + deplacement.Y,
					hx = ctx.hx,
					hz = ctx.hz,
				}
				return plateforme, emprise, { mobile = true, coule = 0, phase = decalage + periode / 2 }
			end,
		},
		M = {
			-- Roue à aubes couchée : une poutre qui tourne sur son axe.
			taille = function()
				return 10, 2.3
			end,
			monteeMax = 0.5,
			serreFixe = 0.45,
			poser = function(ctx)
				nb.M += 1
				local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
				local roue = bloc(
					ctx.dossier,
					"Pas",
					ctx.hx * 2,
					1.2,
					ctx.hz * 2,
					x,
					haut,
					z,
					OBSTACLE,
					Enum.Material.WoodPlanks
				)
				contour(roue, accentDe(ctx.etage), 0.09)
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
					local bout = Vector3.new(x, 0, z) + aligner(ctx.dir) * (s * 9.2)
					local bx = if ctx.axe == "X" then 1.6 else 2 * ctx.hx
					local bz = if ctx.axe == "X" then 2 * ctx.hz else 1.6
					fantome(bloc(roue, "Bout", bx, 0.05, bz, bout.X, haut + 0.05, bout.Z, DANGER, Enum.Material.Neon))
				end
				-- L'axe descend dans le vide (court dans les formes empilées : la spire du dessous n'est pas loin).
				local empile = ctx.forme == "spirale" or ctx.forme == "tour"
				local longAxe = if empile then 6 else 18
				cylindre(
					dDessous,
					"Axe",
					longAxe,
					2,
					CFrame.new(x, haut - 2.4 - longAxe / 2, z) * biblio.DEBOUT,
					Palette.ecorce[1],
					Enum.Material.Wood
				)
				if not empile then
					cylindre(
						dDessous,
						"Socle",
						3,
						6,
						CFrame.new(x, haut - 2.4 - 19.5, z) * biblio.DEBOUT,
						Palette.pierre[1],
						Enum.Material.Sandstone
					)
				end
				return roue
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
				local pierre = bloc(
					ctx.dossier,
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
				fantome(bloc(pierre, "Glyphe", 2.2, 0.05, 2.2, x, haut + 0.05, z, Palette.lueur, Enum.Material.Neon))
				local suite = dernierBloc.etape == ctx.etape and dernierBloc.indice == ctx.indice - 1
				local decalage = if suite then dernierBloc.decalage + 1.4 else (ctx.etape * 0.9) % 4.2
				dernierBloc = { etape = ctx.etape, indice = ctx.indice, decalage = decalage }
				pierre:SetAttribute("Periode", 4.2)
				pierre:SetAttribute("DureeAbsence", 1.4)
				pierre:SetAttribute("Decalage", decalage)
				etiqueter(pierre, "BlocRythme")
				dessous(x, haut - 1.2, z, 2.6, 2.6, ctx.style)
				return pierre
			end,
		},
		E = {
			taille = function()
				return 3.2, 3.2
			end,
			serreMax = 0.6,
			poser = function(ctx)
				nb.E += 1
				local planches = bloc(
					ctx.dossier,
					"Pas",
					6.4,
					1,
					6.4,
					ctx.x,
					ctx.haut,
					ctx.z,
					OBSTACLE:Lerp(Palette.ecorce[3], 0.35),
					Enum.Material.WoodPlanks
				)
				contour(planches, DANGER, 0.06)
				planches:SetAttribute("DelaiChute", 0.6 - 0.2 * ctx.d)
				planches:SetAttribute("DelaiRetour", 4)
				etiqueter(planches, "Effondrable")
				return planches
			end,
		},
	}

	---------------------------------------------------------------------------------------------------------------
	-- Le décor propre à chaque forme d'étage (appelé par Etages après l'étage).
	local etagesConstruits = {}
	local cheminProche = {} -- emprises du chemin, mises à jour après la construction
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

	local function decorEtage(info)
		table.insert(etagesConstruits, info)
		local f = info.forme
		local accent = accentDe(info.numero)
		if f == "spirale" then
			-- LE FROMAGER CREUX (passage marquant) : un tronc géant évidé, on monte en spirale sur ses consoles,
			-- autour d'un cœur de racines lumineuses ; deux portes là où le chemin entre et sort.
			local m = Instance.new("Model")
			m.Name = "PassageMarquant_FromagerCreux"
			m.Parent = dFormes
			local c = info.centre
			local rayonMur = info.rayon + 13
			local bas, haut = EAU - 2, info.haut + 26
			local bandes = math.ceil((haut - bas) / 18)
			local secteurs = 32
			for k = 0, secteurs - 1 do
				local a = (k + 0.5) / secteurs * 2 * math.pi
				local radial = Vector3.new(math.cos(a), 0, math.sin(a))
				local px, pz = c.X + radial.X * rayonMur, c.Z + radial.Z * rayonMur
				for b = 0, bandes - 1 do
					local y = bas + (b + 0.5) * (haut - bas) / bandes
					-- Porte : pas de mur là où passe le chemin.
					local hb = (haut - bas) / bandes
					if loinDe(cheminProche, px, y, pz, 7, hb / 2 + 3.2, hb / 2 + 8) then
						piece(
							m,
							"Ecorce",
							2 * math.pi * rayonMur / secteurs + 1.2,
							(haut - bas) / bandes + 0.6,
							3.2,
							CFrame.lookAt(Vector3.new(px, y, pz), Vector3.new(c.X, y, c.Z))
								* CFrame.Angles(0, 0, entre(-0.02, 0.02)),
							nuance(Palette.ecorce[(k + b) % 3 + 1], 0.06),
							Enum.Material.Wood
						)
					end
				end
			end
			-- Le cœur : racines tressées qui montent au milieu, veinées de lueur.
			for k = 1, 5 do
				local a = k * 2 * math.pi / 5
				local pied = Vector3.new(c.X + math.cos(a) * 6, EAU - 2, c.Z + math.sin(a) * 6)
				local tete = Vector3.new(c.X + math.cos(a + 1.2) * 4, haut - 8, c.Z + math.sin(a + 1.2) * 4)
				Pieces.entre(
					m,
					"Racine",
					pied,
					tete,
					entre(3.2, 4.2),
					nuance(Palette.ecorce[2], 0.08),
					Enum.Material.Wood
				)
			end
			for k = 1, 10 do
				local y = EAU + k * (haut - EAU) / 11
				local veine = boule(
					m,
					"Lueur",
					entre(1.2, 2),
					c.X + math.cos(k * 2.3) * 5.5,
					y,
					c.Z + math.sin(k * 2.3) * 5.5,
					Palette.lueur,
					Enum.Material.Neon
				)
				veine.CastShadow = false
				if k % 3 == 0 then
					lumiere(veine, Palette.lueur, 24, 1)
				end
			end
			-- Champignons lumineux sur la paroi intérieure, loin du chemin ; puits de lumière depuis le sommet.
			for _ = 1, 16 do
				local a = entre(0, 6.28)
				local y = entre(EAU + 10, haut - 6)
				local x, z = c.X + math.cos(a) * (rayonMur - 2.6), c.Z + math.sin(a) * (rayonMur - 2.6)
				if loinDe(info.pieces, x, y, z, 5, 8, 8) then
					local ch = cylindre(
						m,
						"Champignon",
						0.8,
						entre(3, 5),
						CFrame.new(x, y, z) * biblio.DEBOUT,
						Palette.champignon[3],
						Enum.Material.Neon
					)
					ch.CastShadow = false
					if math.random() < 0.4 then
						lumiere(ch, Palette.champignon[3], 14, 0.7)
					end
				end
			end
			for k = 1, 3 do
				local faisceau = piece(
					m,
					"Faisceau",
					4,
					haut - EAU,
					4,
					CFrame.new(c.X + math.cos(k * 2.1) * 12, (haut + EAU) / 2, c.Z + math.sin(k * 2.1) * 12)
						* CFrame.Angles(0.06, k, 0),
					Color3.fromRGB(255, 244, 200),
					Enum.Material.Neon
				)
				faisceau.Transparency = 0.88
				faisceau.CastShadow = false
			end
			-- La couronne au-dessus du tronc.
			for _ = 1, 18 do
				boule(
					m,
					"Canopee",
					entre(22, 36),
					c.X + entre(-30, 30),
					haut + entre(6, 22),
					c.Z + entre(-30, 30),
					nuance(choisir(Palette.feuillage), 0.1),
					Enum.Material.LeafyGrass
				)
			end
			for _ = 1, 8 do
				local a = entre(0, 6.28)
				Pieces.liane(
					m,
					Vector3.new(c.X + math.cos(a) * (rayonMur + 2), haut, c.Z + math.sin(a) * (rayonMur + 2)),
					entre(20, 50),
					0.4,
					hasard(c.X, haut, c.Z, 13)
				)
			end
		elseif f == "tour" then
			-- Tour du temple : un fût à gradins au milieu de la spirale, braseros et gardien au sommet.
			local m = Instance.new("Model")
			m.Name = `TourDuTemple{info.numero}`
			m.Parent = dFormes
			local c = info.centre
			local rayon = info.rayon - 3.6 * 1.45 - 1.6
			local bas, sommet = EAU - 24, info.haut + 4
			local etages = 6
			for k = 0, etages - 1 do
				local ht = (sommet - bas) / etages
				local r = rayon * (1 - k * 0.04)
				cylindre(
					m,
					"Fut",
					ht,
					r * 2,
					CFrame.new(c.X, bas + (k + 0.5) * ht, c.Z) * biblio.DEBOUT,
					nuance(Palette.pierre[3], 0.05),
					Enum.Material.Sandstone
				)
				cylindre(
					m,
					"Frise",
					1.2,
					r * 2 + 0.4,
					CFrame.new(c.X, bas + (k + 1) * ht - 1.2, c.Z) * biblio.DEBOUT,
					accent:Lerp(Palette.pierre[3], 0.5),
					Enum.Material.Sandstone
				)
			end
			decorKit("StatuePierre", m, CFrame.new(c.X, sommet, c.Z) * CFrame.Angles(0, entre(0, 6.28), 0), {
				variante = 2,
				taille = 1.2,
			})
			for _, a in { 0, math.pi } do
				local bx, bz = c.X + math.cos(a) * (rayon - 2), c.Z + math.sin(a) * (rayon - 2)
				local flamme = boule(m, "Flamme", 1.6, bx, sommet + 1.2, bz, Palette.flamme, Enum.Material.Neon)
				flamme.CastShadow = false
				lumiere(flamme, Palette.flamme, 24, 1.4)
			end
			-- (pas de lianes sur le fût : elles pendraient contre les marches)
		elseif f == "epingles" then
			-- Rampe des racines : de grosses racines qui plongent au lac depuis chaque épingle (au centre du virage, là
			-- où il n'y a pas de dalle).
			local m = Instance.new("Model")
			m.Name = `Racines{info.numero}`
			m.Parent = dFormes
			local pts = info.pieces
			for k = 2, #pts - 1 do
				local a, b, c = pts[k - 1], pts[k], pts[k + 1]
				local u1 = Vector3.new(b.x - a.x, 0, b.z - a.z)
				local u2 = Vector3.new(c.x - b.x, 0, c.z - b.z)
				if u1.Magnitude > 0 and u2.Magnitude > 0 and u1.Unit:Dot(u2.Unit) < -0.2 then
					-- Un demi-tour : la racine descend du centre du virage.
					local centre = Vector3.new((a.x + c.x) / 2, b.haut - 6, (a.z + c.z) / 2)
					-- 7 studs de marge : la roche sous une dalle déborde de son emprise, et la racine a son épaisseur.
					if loinDe(pts, centre.X, centre.Y, centre.Z, 7, 30, 10) then
						Pieces.entre(
							m,
							"Racine",
							Vector3.new(centre.X + entre(-2, 2), EAU - 3, centre.Z + entre(-2, 2)),
							centre,
							entre(3.5, 5),
							nuance(Palette.ecorce[2], 0.08),
							Enum.Material.Wood
						)
					end
				end
			end
			-- Des feuilles et des fleurs aux branches (au-dessus du vide, loin des dalles).
			for _ = 1, 8 do
				local e = choisir(pts)
				local x, y, z = e.x + entre(-30, 30), e.haut + entre(10, 20), e.z + entre(-30, 30)
				if loinDe(pts, x, y, z, 8, 30, 30) then
					Pieces.feuillage(m, Vector3.new(x, y, z), 4, 4, hasard(x, y, z, 2), Palette.feuillage)
				end
			end
		elseif f == "bifurcation" then
			-- La statue colossale de la fourche, dans la boucle du chemin sûr ; le chemin risqué passe à son pied.
			local pts = info.pieces
			local cx, cz, n = 0, 0, 0
			for _, e in pts do
				cx += e.x
				cz += e.z
				n += 1
			end
			local mx, mz = 0, 0
			local loin = -1
			for _, e in pts do
				local dd = (e.x - cx / n) ^ 2 + (e.z - cz / n) ^ 2
				if dd > loin then
					loin, mx, mz = dd, e.x, e.z
				end
			end
			local sx, sz = (mx + cx / n) / 2, (mz + cz / n) / 2
			local m = Instance.new("Model")
			m.Name = "StatueDeLaFourche"
			m.Parent = dFormes
			piece(
				m,
				"Socle",
				22,
				info.bas - 14 - (EAU - 4),
				22,
				CFrame.new(sx, (info.bas - 14 + EAU - 4) / 2, sz),
				nuance(Palette.pierre[1], 0.05),
				Enum.Material.Sandstone
			)
			decorKit("StatuePierre", m, CFrame.new(sx, info.bas - 14, sz) * CFrame.Angles(0, math.pi / 2, 0), {
				variante = 1,
				taille = 2,
			})
			for _ = 1, 4 do
				Pieces.liane(
					m,
					Vector3.new(sx + entre(-8, 8), info.bas - 16, sz + entre(-8, 8)),
					entre(12, 30),
					0.35,
					hasard(sx, info.bas, sz, 4)
				)
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le chemin : dix étages, 24 étapes (Mondes.obtenir("jungle").nbEtapes).
	local X, Z = Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)
	local ETAGES = {
		{
			forme = "couloir",
			cap = -Z,
			-- Serpentin qui finit de côté (vers l'est) : les épingles (cap sud) partent par un virage.
			plan = { 110, 90, 50, 90, 70, -90, 50, -90, 100, 90, 70 },
			montee = 40,
			etapes = {
				{ nom = "Le gué", recette = "ddRddl", d = 0.05 },
				{ nom = "Troncs à la dérive", recette = "dldTdd", d = 0.1 },
				{ nom = "Radeaux", recette = "dRdldRd", d = 0.18 },
			},
		},
		{
			forme = "epingles",
			cap = -Z, -- on y entre par un virage (l'étage 1 finit vers l'est)
			largeur = 58,
			branches = 4,
			ecart = 24,
			sens = 1,
			montee = 50,
			etapes = {
				{ nom = "La rampe des racines", recette = "ddEdd", d = 0.2 },
				{ nom = "Pierres de lune", recette = "dBddEd", d = 0.26 },
			},
		},
		{
			forme = "ilots",
			cap = X,
			-- Serpentin aux deux derniers tronçons raccourcis : même sortie, la spirale part d'un virage.
			plan = { 120, -90, 120, -90, 80, 90, 120, 90, 80 },
			largeur = 28,
			pas = 26,
			relief = 3,
			montee = 40,
			etapes = {
				{ nom = "Les îlots", recette = "ddPdd", d = 0.3 },
				{ nom = "Lianes", recette = "dBdPdBd", d = 0.34 },
				{ nom = "Le saut du singe", recette = "dPdEdRd", d = 0.38 },
			},
		},
		{
			forme = "spirale",
			role = "PassageMarquant",
			cap = -Z,
			rayon = 34,
			tours = 4,
			sens = 1,
			montee = 76,
			etapes = {
				{ nom = "Le fromager creux", recette = "ddMdd", d = 0.4 },
				{ nom = "Le cœur de l'arbre", recette = "dEdBdMd", d = 0.45 },
				{ nom = "La couronne", recette = "dSdTdMd", d = 0.5 },
			},
		},
		{
			forme = "bifurcation",
			cap = -Z,
			plan = { 200, -90, 90 }, -- dernier tronçon court : la tour part d'un virage
			corde = 150,
			ampleur = 80,
			sens = -1,
			montee = 30,
			risque = "SBSBS",
			etapes = {
				{ nom = "La fourche", recette = "dRdPd", d = 0.5 },
				{ nom = "Les gardiens", recette = "dSdTdSd", d = 0.55 },
			},
		},
		{
			forme = "tour",
			cap = -Z, -- on y entre par un virage
			approche = 34,
			rayon = 15,
			tours = 2.25,
			sens = -1,
			montee = 42,
			etapes = {
				{ nom = "Le pied de la tour", recette = "dSd", d = 0.56 },
				{ nom = "La tour du jaguar", recette = "dBdEdBd", d = 0.6 },
			},
		},
		{
			forme = "couloir",
			cap = Z,
			-- Serpentin (nord, ouest, sud, ouest, nord) aux deux derniers tronçons raccourcis : même sortie.
			plan = { 120, 90, 120, 90, 60, -90, 120, -90, 60 },
			montee = 40,
			etapes = {
				{ nom = "La galerie des gardiens", recette = "dSdTdS", d = 0.62 },
				{ nom = "Éboulis de troncs", recette = "dTdPdTd", d = 0.66 },
				{ nom = "Le pendule", recette = "dSdBBdM", d = 0.7 },
			},
		},
		{
			forme = "epingles",
			cap = X, -- de travers : virage à l'entrée (la galerie finit vers le nord) et à la sortie
			largeur = 58,
			branches = 4,
			ecart = 24,
			sens = 1,
			montee = 50,
			etapes = {
				{ nom = "Les marches d'or", recette = "dSdEdBd", d = 0.72 },
				{ nom = "Lianes folles", recette = "dPdEdP", d = 0.76 },
			},
		},
		{
			forme = "tour",
			cap = -Z, -- on y entre par un virage
			approche = 34,
			rayon = 15,
			tours = 2.25,
			sens = -1,
			montee = 42,
			etapes = {
				{ nom = "La tour des singes", recette = "dTdS", d = 0.8 },
				{ nom = "Les remparts", recette = "dBdEdBBd", d = 0.84 },
			},
		},
		{
			forme = "ilots",
			role = "DefiFinal",
			cap = -X,
			plan = "S",
			sensPlan = -1,
			longueur = 640,
			largeur = 30,
			pas = 24,
			relief = 3,
			montee = 40,
			etapes = {
				{ nom = "Les jardins du sanctuaire", recette = "dRRPdSdMddT", d = 0.9 },
				{ nom = "Le dernier gardien", recette = "dBBdSdPdTdMdS", d = 0.97 },
			},
		},
	}
	local ARRIVEE = "Cœur du temple"

	local x0, z0 = CX - 300, CZ + 250
	local res = Etages.construire({
		racine = dChemin,
		monde = ID,
		nomDepart = "Jungle",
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
	cheminProche = emprises
	-- Portiques des lances : dans les formes serrées, un pilier frôle parfois une autre pièce du chemin, dont il
	-- semblerait prolonger le bord sans porter. Il est retiré (le portique reste lisible avec l'autre).
	local marches = {}
	for _, d in dChemin:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:match("^Pas%d+$") or d.Name:match("^Bis%d+$")) then
			local mn, mx = boite(d)
			table.insert(marches, { mn = mn, mx = mx })
		end
	end
	local aRetirer = {}
	for _, portique in dChemin:GetDescendants() do
		if portique.Name ~= "PortiqueLances" then
			continue
		end
		for _, c in portique:GetDescendants() do
			if not c:IsA("BasePart") then
				continue
			end
			local mn, mx = boite(c)
			for _, b in marches do
				if
					mn.X <= b.mx.X + 3.5
					and mx.X >= b.mn.X - 3.5
					and mn.Z <= b.mx.Z + 3.5
					and mx.Z >= b.mn.Z - 3.5
					and mn.Y <= b.mx.Y + 6
					and mx.Y >= b.mn.Y - 3
				then
					table.insert(aRetirer, c)
					break
				end
			end
		end
	end
	for _, c in aRetirer do
		c.Parent = nil -- (ses enfants partent avec lui)
		retires += 1
	end
	for _, info in res.etages do
		decorEtage(info)
	end
	for _, t in torches do
		local voisins = 0
		for _, e in emprises do
			local gx = math.max(0, math.abs(t.x - e.x) - e.hx)
			local gz = math.max(0, math.abs(t.z - e.z) - e.hz)
			if gx * gx + gz * gz < 2.6 * 2.6 and math.abs(e.haut - t.haut) < 12 then
				voisins += 1
			end
		end
		if voisins <= 1 then -- sa balise seulement
			torche(t.x, t.haut, t.z, t.eclaire)
		end
	end
	local arrivee = res.arrivee
	local function loinDuChemin(x: number, y: number, z: number, marge: number): boolean
		return loinDe(cheminProche, x, y, z, marge)
	end

	-- L'emprise du gouffre : celle du chemin, avec du jeu.
	local minX, maxX, minZ, maxZ, plusHaut = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	for _, e in emprises do
		minX, maxX = math.min(minX, e.x - e.hx), math.max(maxX, e.x + e.hx)
		minZ, maxZ = math.min(minZ, e.z - e.hz), math.max(maxZ, e.z + e.hz)
		plusHaut = math.max(plusHaut, e.haut)
	end
	for _, info in res.etages do
		if info.centre then
			local r = info.rayon + 18
			minX, maxX = math.min(minX, info.centre.X - r), math.max(maxX, info.centre.X + r)
			minZ, maxZ = math.min(minZ, info.centre.Z - r), math.max(maxZ, info.centre.Z + r)
		end
	end
	local GCX, GCZ = (minX + maxX) / 2, (minZ + maxZ) / 2
	local GX, GZ = (maxX - minX) / 2 + 40, (maxZ - minZ) / 2 + 40
	local BORD = arrivee.haut + 2 -- le sanctuaire est au ras du bord du gouffre

	---------------------------------------------------------------------------------------------------------------
	-- Le gouffre : lac, zone mortelle, parois, bord planté.
	local fond = etiqueter(
		bloc(jungle, "Vide", GX * 2 + 40, 4, GZ * 2 + 40, GCX, EAU - 4, GCZ, Color3.fromRGB(0, 0, 0)),
		"Mortel"
	)
	fond.Transparency = 1
	fond.CanCollide = false
	fond.CanQuery = false
	fond.CastShadow = false

	local lac =
		fantome(bloc(dLac, "Surface", GX * 2 + 20, 1, GZ * 2 + 20, GCX, EAU, GCZ, Palette.eau, Enum.Material.Glass))
	lac.Transparency = 0.3
	lac.CastShadow = false
	fantome(
		bloc(
			dLac,
			"Fond",
			GX * 2 + 20,
			4,
			GZ * 2 + 20,
			GCX,
			EAU - 26,
			GCZ,
			Color3.fromRGB(40, 70, 60),
			Enum.Material.Mud
		)
	)
	-- Nénuphars, troncs flottants et roseaux, loin des dalles du premier étage.
	for _ = 1, 110 do
		local x, z = GCX + entre(-GX + 10, GX - 10), GCZ + entre(-GZ + 10, GZ - 10)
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
	for _ = 1, 18 do
		local x, z = GCX + entre(-GX + 20, GX - 20), GCZ + entre(-GZ + 20, GZ - 20)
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

	-- Ruines noyées : colonnes, têtes colossales, pans de mur, à l'écart du chemin.
	local function poserLoin(nom: string, n: number, marge: number, options)
		local poses = 0
		for _ = 1, n * 6 do
			if poses >= n then
				break
			end
			local x, z = GCX + entre(-GX + 25, GX - 25), GCZ + entre(-GZ + 25, GZ - 25)
			if loinDuChemin(x, EAU, z, marge) then
				decorKit(nom, dLac, CFrame.new(x, EAU - 1.5, z) * CFrame.Angles(0, entre(0, 6.28), 0), options(poses))
				poses += 1
			end
		end
	end
	poserLoin("ColonneEffondree", 12, 14, function(k)
		return { variante = k % 2 + 1, taille = entre(1.2, 1.9) }
	end)
	poserLoin("StatuePierre", 4, 18, function(k)
		return { variante = k % 2 + 1, taille = entre(1.4, 2) }
	end)
	poserLoin("RuinesTemple", 6, 18, function(k)
		return { variante = k % 3 + 1, taille = entre(1.2, 1.8) }
	end)
	poserLoin("RochersMousses", 14, 10, function(k)
		return { variante = k % 3 + 1, taille = entre(1.2, 2) }
	end)

	-- Parois : une falaise de blocs penchés tout autour, mousse, lianes, corniches plantées, champignons lumineux.
	local function pan(x: number, z: number, nx: number, nz: number, largeur: number)
		local yb = EAU - 24
		local hauteur = BORD - yb
		local rot = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x + nx, 0, z + nz))
		local couches = math.max(3, math.ceil(hauteur / 60))
		for k = 0, couches - 1 do
			local ht = hauteur / couches + 6
			local saillie = 6 - k * 10 / couches + entre(-3, 3) -- la base avance dans le gouffre, le haut recule
			local cf = CFrame.new(x, yb + (k + 0.5) * hauteur / couches, z)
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
			entre(30, 80),
			0.6,
			CFrame.new(x, BORD - entre(20, 60), z) * rot * CFrame.new(entre(-largeur, largeur) * 0.3, 0, -3.5),
			nuance(Palette.mousse, 0.12),
			Enum.Material.Grass
		)
		local h = hasard(x, BORD, z, 11)
		if math.random() < 0.6 then
			local p = CFrame.new(x, BORD - 1, z) * rot * CFrame.new(entre(-largeur, largeur) * 0.4, 0, -6)
			Pieces.liane(dGouffre, p.Position, entre(14, 40), 0.35, h)
		end
		if math.random() < 0.45 then
			-- Corniche avec fougères et champignons.
			local y = EAU + entre(15, BORD - EAU - 20)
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
	local PAS_PAN = 40
	for k = 0, math.floor(2 * GX / PAS_PAN) do
		local x = GCX - GX + k * PAS_PAN
		pan(x, GCZ - GZ, 0, 1, PAS_PAN / 2 + 2)
		pan(x, GCZ + GZ, 0, -1, PAS_PAN / 2 + 2)
	end
	for k = 0, math.floor(2 * GZ / PAS_PAN) do
		local z = GCZ - GZ + k * PAS_PAN
		pan(GCX - GX, z, 1, 0, PAS_PAN / 2 + 2)
		pan(GCX + GX, z, -1, 0, PAS_PAN / 2 + 2)
	end

	-- Le bord du gouffre : quatre bandes d'herbe, grands arbres au ras du vide, forêt basse au-delà.
	local LARGE = 240
	for _, b in
		{
			{ GCX, GCZ - GZ - 12 - LARGE / 2, GX * 2 + 2 * LARGE, LARGE },
			{ GCX, GCZ + GZ + 12 + LARGE / 2, GX * 2 + 2 * LARGE, LARGE },
			{ GCX - GX - 12 - LARGE / 2, GCZ, LARGE, GZ * 2 + 30 },
			{ GCX + GX + 12 + LARGE / 2, GCZ, LARGE, GZ * 2 + 30 },
		}
	do
		fantome(bloc(dGouffre, "Bord", b[3], 6, b[4], b[1], BORD, b[2], Palette.feuillage[2], Enum.Material.Grass))
	end
	local function surLeBord(t: number): (number, number, number, number)
		-- Un point du bord (t de 0 à 1 sur le périmètre), et la normale vers l'extérieur.
		local p = t * 2 * (2 * GX + 2 * GZ)
		if p < 2 * GX then
			return GCX - GX + p, GCZ - GZ - 14, 0, -1
		end
		p -= 2 * GX
		if p < 2 * GZ then
			return GCX + GX + 14, GCZ - GZ + p, 1, 0
		end
		p -= 2 * GZ
		if p < 2 * GX then
			return GCX + GX - p, GCZ + GZ + 14, 0, 1
		end
		p -= 2 * GX
		return GCX - GX - 14, GCZ + GZ - p, -1, 0
	end
	for k = 1, 24 do
		local x, z, nx, nz = surLeBord((k + entre(-0.3, 0.3)) / 24)
		local ecart = entre(4, 22)
		decorKit(
			"GrandArbre",
			dGouffre,
			CFrame.new(x + nx * ecart, BORD, z + nz * ecart),
			{ variante = k % 3 + 1, taille = entre(1.4, 2) }
		)
	end
	for k = 1, 12 do
		local x, z, nx, nz = surLeBord((k + 0.5) / 12)
		local ecart = entre(2, 10)
		decorKit(
			"Fougeres",
			dGouffre,
			CFrame.new(x + nx * ecart, BORD, z + nz * ecart),
			{ variante = if k % 2 == 0 then 1 else 3, taille = entre(1.2, 1.8) }
		)
	end
	-- Forêt basse au-delà (silhouettes simples) : tronc et trois boules de feuillage.
	for k = 1, 90 do
		local x, z, nx, nz = surLeBord(k / 90 + entre(-0.005, 0.005))
		local ecart = entre(35, 210)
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
	cascade(GCX - GX * 0.3, GCZ - GZ - 2, 0, 1, 30)
	cascade(GCX + GX * 0.35, GCZ - GZ - 2, 0, 1, 22)
	cascade(GCX + GX * 0.1, GCZ + GZ + 2, 0, -1, 26)
	for _ = 1, 20 do
		local x, z = GCX + entre(-GX + 40, GX - 40), GCZ - GZ + 30
		if loinDuChemin(x, EAU, z, 40) then
			decorKit("Cascade", dGouffre, CFrame.new(x, EAU, z) * CFrame.Angles(0, math.rad(entre(-20, 20)), 0), {
				variante = 1,
				taille = 2,
			})
			break
		end
	end

	-- Branches tendues au-dessus du vide, lianes qui pendent (jamais près d'une dalle).
	local posees = 0
	for _ = 1, 120 do
		if posees >= 16 then
			break
		end
		local xa, za = GCX + entre(-GX + 30, GX - 90), GCZ + entre(-GZ + 20, GZ - 20)
		local yb = EAU + entre(30, BORD - EAU - 10)
		local long = entre(40, 70)
		local a, b2 = Vector3.new(xa, yb, za), Vector3.new(xa + long, yb + entre(-4, 4), za + entre(-8, 8))
		local libre = true
		for k = 0, 8 do
			local p = a:Lerp(b2, k / 8)
			libre = libre and loinDe(cheminProche, p.X, p.Y, p.Z, 10, 22, 12)
		end
		if libre then
			posees += 1
			inerte(
				Pieces.entre(
					dVie,
					"Branche",
					a,
					b2,
					entre(1.4, 2.2),
					nuance(Palette.ecorce[1], 0.1),
					Enum.Material.Wood
				)
			)
			local h = hasard(xa, yb, za, posees)
			for _ = 1, 4 do
				Pieces.liane(dVie, a:Lerp(b2, entre(0.1, 0.9)), entre(6, 14), 0.25, h)
			end
			Pieces.feuillage(dVie, b2 + Vector3.new(0, 2, 0), 4, 4, h, Palette.feuillage)
		end
	end

	-- Le sanctuaire, derrière l'arrivée, sur le bord : pyramide à degrés, porte du temple, idole d'or.
	do
		local ax, ay, az = arrivee.x, arrivee.haut, arrivee.z
		local sx = math.max(ax + 9 + 32, GCX + GX + 40)
		for k = 0, 4 do
			local larg = 56 - k * 10
			piece(
				dFormes,
				"Pyramide",
				larg,
				10,
				larg,
				CFrame.new(sx, BORD + k * 10 + 5, az),
				nuance(Palette.pierre[3], 0.05),
				Enum.Material.Sandstone
			)
		end
		local idole = boule(dFormes, "Idole", 5, sx, BORD + 56, az, OR, Enum.Material.Neon)
		lumiere(idole, OR, 40, 2)
		decorKit("RuinesTemple", dFormes, CFrame.new(ax + 9 + 14, ay - 3, az) * CFrame.Angles(0, -math.pi / 2, 0), {
			variante = 2,
			taille = 1.4,
		})
		for _, dz in { -16, 16 } do
			decorKit("Totem", dFormes, CFrame.new(ax + 4, ay - 6, az + dz) * CFrame.Angles(0, -math.pi / 2, 0), {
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
			BASE,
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
				BASE + 16 - EAU,
				0.8,
				CFrame.new(x0 - 1 + dx, (BASE + 16 + EAU) / 2, z0 + 17.2),
				Palette.ecorce[1],
				Enum.Material.Wood
			)
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- La vie : papillons, lucioles, oiseaux, au large du chemin.
	local function auLarge(marge: number)
		for _ = 1, 20 do
			local x, y, z = GCX + entre(-GX + 20, GX - 20), EAU + entre(6, BORD - EAU), GCZ + entre(-GZ + 20, GZ - 20)
			if loinDuChemin(x, y, z, marge) then
				return x, y, z
			end
		end
		return nil
	end
	for k = 1, 40 do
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
	for _ = 1, 10 do
		local x, y, z = GCX + entre(-GX, GX), BORD + entre(10, 50), GCZ + entre(-GZ, GZ)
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
	for k = 1, 16 do
		local a = (k / 16) * 2 * math.pi + entre(-0.1, 0.1)
		local r = entre(1100, 1500)
		local t = entre(240, 440)
		local colline = boule(
			dHorizon,
			"Colline",
			t,
			GCX + r * math.cos(a),
			BORD - t * 0.25,
			GCZ + r * math.sin(a),
			nuance(Palette.feuillage[4], 0.1),
			Enum.Material.LeafyGrass
		)
		colline.CastShadow = false
	end
	do
		local vx, vz = GCX + 600, GCZ - 1700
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

	-- Dernier dégagement : un ornement traversable du décor qui frôle une pièce du chemin autre que la sienne (celle
	-- sous laquelle il est) semblerait en prolonger le bord sans porter (verifier-bords) : il est retiré. Les formes
	-- empilées (spirale, tour, épingles) rapprochent des pièces qui ne se suivent pas, d'où ce contrôle d'ensemble.
	local degages = {}
	for _, racineDecor in { dDecor, dChemin } do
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
			-- Les obstacles du kit (modèles tagués) ont leurs propres règles.
			local a, kit = c.Parent, false
			while a and a ~= jungle do
				kit = kit or #a:GetTags() > 0
				a = a.Parent
			end
			if kit or (racineDecor == dChemin and c.Name ~= "Rebord") then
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
	print(`Jungle : {Etages.garder(jungle, dossier("Gardes"))} nappes de garde communes`)

	-- Statistiques de construction (lues dans la sortie de generer.luau).
	local parties = 0
	for _, d in jungle:GetDescendants() do
		if d:IsA("BasePart") then
			parties += 1
		end
	end
	local formes = {}
	for _, info in res.etages do
		table.insert(
			formes,
			string.format("%d:%s(%.0f-%.0f)", info.numero, info.forme, info.bas - EAU, info.haut - EAU)
		)
	end
	print(
		string.format(
			"Jungle : %d pièces, %d pas, chemin %.0f studs, gouffre %.0f × %.0f, bord à %.0f ; radeaux %d, troncs %d, lances %d, plateformes %d, roues %d, effondrables %d, blocs %d, %d ornements retirés ; étages %s",
			parties,
			res.rang,
			res.longueur,
			GX * 2,
			GZ * 2,
			BORD - EAU,
			nb.R,
			nb.T,
			nb.S,
			nb.P,
			nb.M,
			nb.E,
			nb.B,
			retires,
			table.concat(formes, " ")
		)
	)

	biblio.calibrerSurfaces(jungle)
	return jungle
end
