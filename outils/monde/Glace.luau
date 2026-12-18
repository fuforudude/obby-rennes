-- Construction « Glace » : le monde 6 (spec docs/specs/2026-12-15-agrandissement-vague2.md, critères 4 à 16 ; contrats
-- docs/contrats-mondes.md, « Brancher un monde parcours »). `return function(R, biblio) … return modele end`, appelé par
-- outils/monde/generer.luau. Le chemin est posé par le catalogue des formes d'étage (outils/monde/Etages.luau).
-- Contrôle : outils/monde/verifier-mondes.luau.
--
-- Ambiance : un fjord pris dans les glaces, une fin d'après-midi polaire (préréglage du thème Glace du kit, posé par
-- src/client/Ambiance.luau). Le chemin part de la banquise, au pied du campement d'igloos, et fait le tour du fjord en
-- montant (spec vague 2c : étages qui tournent) : il remonte la rive ouest vers le fond, longe le fond du fjord sous le
-- glacier, puis redescend la rive est vers la mer en montant toujours, jusqu'à l'aiguille du sommet dressée au-dessus
-- de l'entrée du fjord. Les étages longs sont des serpentins (Etages.luau, plan « S ») qui avancent le long de la
-- rive ; les étages compacts (spirale, épingles, tour) marquent les coins et le fond. Le fjord lui-même, au milieu, reste
-- de la mer gelée qu'on voit de partout. Thème Glace du kit (kit/src/Themes/Glace/) : palette, ambiance, décors (dont
-- les maillages générés des montagnes, rochers et icebergs) et obstacles habillés.
-- Palette du thème : bleu glacier (ce qui se marche), turquoise (ce qui bouge ou disparaît), rouge (ce qui tue), glace
-- vive (ce qui glisse), blancs de neige, gris de roche, vert sapin, eau sombre ; un accent par étage (vert aurore, cyan,
-- violet, or pâle, rose).
-- Matières : glacier, glace, ardoise, pavés et passerelles de bois (chemin) ; neige, glace, ardoise, verre d'eau.
--
-- Plan de détail (à trois échelles) :
-- - grand : falaises de glace du cirque et leur plateau enneigé, mer gelée et icebergs, le grand sérac (pilier de la
--   première spirale), LA GROTTE BLEUE (passage marquant), le glacier fendu de la fourche, l'aiguille du sommet, montagnes
--   et aurores à l'horizon, un volcan lointain qui fume (le monde suivant) ;
-- - moyen : dessous de chaque dalle (sérac qui sort de l'eau, ou bloc de glace suspendu et ses glaçons), arches de glace
--   des stalactites, cascades gelées des épingles, cuvettes d'eau de fonte des plaques qui s'enfoncent, campement
--   d'igloos, plaques de banquise ;
-- - petit : plaques de neige, glaçons, cristaux lumineux, lanternes de glace des balises, congères, sapins, phoques sur
--   la banquise, oiseaux.
--
-- Les étages (24 étapes, Etages.luau ; « forme » = attribut Forme du dossier Etage<n>) :
--   1 îlots        rive ouest, la banquise : plaques de glace sur la mer, en serpentin vers le fond      1-3
--                  (plaque qui s'enfonce, glissade, plaque qui dérive, bloc qui fond)
--   2 couloir      rive ouest, le front du glacier, en serpentin (blizzard, stalactites, glace fragile)  4-6
--   3 spirale      coin du fond : le grand sérac, autour d'un pilier de glace (plaque qui monte)          7-9
--   4 épingles     fond du fjord : les lacets (piste glissante seule, puis stalactites et blizzard)       10-11
--   5 tour         LA GROTTE BLEUE, passage marquant : on grimpe la colonne de cristal d'une grotte de glace 12-13
--   6 bifurcation  le glacier fendu, qui tourne vers la rive est : le grand tour sûr, ou tout droit sur les   14-15
--                  blocs qui fondent
--   7 îlots        rive est, les séracs suspendus, en serpentin vers la mer                               16-18
--   8 couloir      rive est, la crête des blizzards, en serpentin                                         19-20
--   9 épingles     le mur de glace, près de l'entrée du fjord                                             21-22
--  10 spirale      DÉFI FINAL : l'aiguille du sommet au-dessus de l'entrée du fjord, tout combiné et durci 23-24
-- Lettres des recettes : d dalle · l pont de glace · g dalle glissante · G piste glissante (SolGlissant) · b bloc de
-- glace qui fond (BlocRythme) · v dalle dans le blizzard (Vent) · s dalle sous les stalactites (Chute) · P plaque de
-- banquise qui s'enfonce (Coulant) · A plaque qui dérive · C plaque qui dérive en travers · H plaque qui monte
-- (PlateformeMobile) · E glace fragile (Effondrable). Sept types d'obstacles du kit (critère 19).
-- Chaque obstacle paraît d'abord seul et facile (P 1, g 2, A 2, b 3, v 4, s 5, E 6, H 7, G 10), puis combiné, puis
-- durci (blizzard arrière puis de travers et plus fort, blocs plus petits et plus longtemps absents, glace plus longue
-- à freiner, une puis deux puis trois stalactites, plaques plus rapides, banquise qui s'enfonce plus vite).
-- Checkpoints : zones de repos (14 studs, sans obstacle), tag « Checkpoint », attributs « Numero » (0..24) et
-- « Monde » = « glace ».
-- Chutes : une zone mortelle sous toute la mer, et des nappes mortelles invisibles (« Nappe ») dans le vide entre deux
-- niveaux du chemin, loin de toute pièce (NAPPE_MARGE studs autour, de NAPPE_SOUS sous elle à NAPPE_SUR au-dessus) :
-- une chute vers un étage déjà franchi renvoie au checkpoint au lieu de poser le joueur en arrière.
-- Tout le décor se traverse (seuls le chemin et le panneau du classement sont solides) ; rien de ce qui se traverse ne
-- touche une pièce du chemin (outils/monde/verifier-bords.luau).
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, fantome, boule, cylindre, piece =
		biblio.bloc, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Etages = require("./Etages")(R, biblio)

	-- Le thème Glace du kit (chargé comme par les contrôles de carte : outils/monde/physique.luau).
	local Physique = require("./physique")
	local function kit(chemin: string): any
		return Physique.kit("Themes.Glace." .. chemin)
	end
	local Palette, Fabrique = kit("Palette"), kit("Fabrique")
	local Blizzard, BlocFondant = kit("Obstacles.Blizzard"), kit("Obstacles.BlocFondant")
	local DalleGlissante, Stalactite = kit("Obstacles.DalleGlissante"), kit("Obstacles.Stalactite")

	math.randomseed(20261216)
	local function entre(a: number, b: number): number
		return a + (b - a) * math.random()
	end
	local function choisir(liste)
		return liste[math.random(1, #liste)]
	end
	local function nuance(c, ecart: number?)
		local f = 1 + entre(-(ecart or 0.04), ecart or 0.04)
		return Color3.new(math.clamp(c.R * f, 0, 1), math.clamp(c.G * f, 0, 1), math.clamp(c.B * f, 0, 1))
	end

	local ID = "glace"
	local CX, CZ = 12000, 0 -- loin du Ciel (x 3000), de l'Usine (6000), de la Jungle (9000) et du Volcan (15000)
	local EAU = 280 -- surface de la mer gelée
	local BASE = EAU + 2.6 -- dessus des dalles du premier étage
	-- Nappes mortelles entre deux niveaux du chemin (voir l'en-tête).
	local NAPPE_MARGE, NAPPE_SOUS, NAPPE_SUR, NAPPE_MAILLE = 10, 5, 20, 6

	local CHEMIN, OBSTACLE, DANGER = Palette.chemin, Palette.obstacle, Palette.danger
	local ACCENTS = Palette.accents
	local function accentDe(etage: number?)
		return ACCENTS[((etage or 1) - 1) % #ACCENTS + 1]
	end

	local glace = Instance.new("Model")
	glace.Name = "Glace"
	glace:SetAttribute("Monde", ID)
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or glace
		return f
	end
	local dChemin = dossier("Chemin") -- les étages (Etage<n>) et leurs pièces
	local dDecor = dossier("Decor")
	local dDessous = dossier("Dessous", dDecor)
	local dFormes = dossier("Formes", dDecor)
	local dCirque = dossier("Cirque", dDecor)
	local dMer = dossier("Mer", dDecor)
	local dVie = dossier("Vie", dDecor)
	local dHorizon = dossier("Horizon", dDecor)
	local dEclairage = dossier("Eclairage")
	local dZones = dossier("ZonesMortelles")

	-- Décor pur : se traverse, ne se touche pas, ne s'interroge pas (rien hors du chemin ne porte le joueur).
	local function inerte(modele)
		for _, d in modele:GetDescendants() do
			if d:IsA("BasePart") then
				fantome(d)
			end
		end
		if modele:IsA("BasePart") then
			fantome(modele)
		end
		return modele
	end
	local function decorKit(nom: string, parent, pose, options)
		return inerte(kit("Decors." .. nom).construire(parent, pose, options))
	end
	local function hasard(x: number, y: number, z: number, n: number)
		return Fabrique.hasard(CFrame.new(x, y, z), n)
	end
	local function lumiere(part, couleur, portee: number, force: number)
		return Fabrique.lumiere(part, couleur, portee, force)
	end

	-- Boîte alignée sur les axes d'une pièce (min, max).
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

	--- Retire de l'habillage d'un obstacle du kit ce qui déborde de son emprise ou dépasse de son dessus (bourrelets de
	--- neige à cheval sur l'arête, roseaux) : traversable, le joueur croirait s'y poser (verifier-bords.luau).
	local function rogner(part)
		local mn, mx = boite(part)
		local trop = {}
		for _, d in part:GetDescendants() do
			if d:IsA("BasePart") then
				local a, b = boite(d)
				if a.X < mn.X - 0.2 or b.X > mx.X + 0.2 or a.Z < mn.Z - 0.2 or b.Z > mx.Z + 0.2 or b.Y > mx.Y + 0.4 then
					table.insert(trop, d)
				end
			end
		end
		for _, d in trop do
			d.Parent = nil -- pas Destroy : un enfant d'une pièce déjà retirée y passe aussi
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le dessous d'une pièce, toujours 1,2 stud sous elle : près de l'eau, un sérac qui en sort ; sinon un bloc de
	-- glace suspendu, sa pointe et ses glaçons (une console compacte dans les formes empilées : la spire du dessous
	-- n'est pas loin).
	local function dessous(x: number, bas: number, z: number, hx: number, hz: number, style: string?)
		local y = bas - 1.2
		local h = hasard(x, y, z, 7)
		if y - EAU < 24 then
			local haut = y - (EAU - 8)
			piece(
				dDessous,
				"Serac",
				hx * 1.5,
				haut,
				hz * 1.5,
				CFrame.new(x, y - haut / 2, z) * CFrame.Angles(0, entre(-0.12, 0.12), 0),
				nuance(Palette.glace[2], 0.05),
				Enum.Material.Glacier
			)
			-- Le col de neige à fleur d'eau, seulement s'il ne frôle pas le dessous de la dalle (il en prolongerait le bord).
			if y - EAU < 3 then
				return
			end
			piece(
				dDessous,
				"Neige",
				hx * 2.1,
				0.8,
				hz * 2.1,
				CFrame.new(x, EAU + 0.2, z) * CFrame.Angles(0, entre(0, 6.28), 0),
				nuance(Palette.neige[2], 0.03),
				Enum.Material.Snow
			)
			return
		end
		if style == "tour" or style == "spirale" then
			piece(
				dDessous,
				"Console",
				hx * 1.6,
				2.2,
				hz * 1.6,
				CFrame.new(x, y - 1.1, z),
				nuance(Palette.glace[3], 0.05),
				Enum.Material.Glacier
			)
			Fabrique.glacons(
				dDessous,
				CFrame.new(x, y - 2.2, z),
				hx * 1.3,
				math.max(2, math.floor(hx)),
				1.3,
				h,
				Palette.glace[1]
			)
			return
		end
		local yr = bas - 1.7 -- le bloc penché garde 1,2 stud de vide même à ses coins
		local l, p = hx * entre(1.4, 1.8), hz * entre(1.4, 1.8)
		if style == "ilots" then
			l, p = hx * entre(1.8, 2.2), hz * entre(1.8, 2.2) -- l'îlot : un gros sérac suspendu
		end
		piece(
			dDessous,
			"Bloc",
			l,
			2.6,
			p,
			CFrame.new(x, yr - 1.3, z) * CFrame.Angles(entre(-0.03, 0.03), entre(0, 6.28), entre(-0.03, 0.03)),
			nuance(Palette.glace[2], 0.05),
			Enum.Material.Glacier
		)
		local noyau = piece(
			dDessous,
			"Bloc",
			l * 0.6,
			4,
			p * 0.6,
			CFrame.new(x + entre(-0.5, 0.5), yr - 4.4, z + entre(-0.5, 0.5))
				* CFrame.Angles(entre(-0.12, 0.12), entre(0, 6.28), entre(-0.12, 0.12)),
			nuance(Palette.glace[3], 0.06),
			Enum.Material.Ice
		)
		noyau.Transparency = 0.15
		local pointe = Instance.new("WedgePart")
		pointe.Name = "Pointe"
		pointe.Anchored = true
		pointe.Size = Vector3.new(l * 0.35, 4, p * 0.35)
		pointe.CFrame = CFrame.new(x, yr - 8.4, z) * CFrame.Angles(math.pi, entre(0, 6.28), 0)
		pointe.Color = nuance(Palette.glace[1], 0.05)
		pointe.Material = Enum.Material.Ice
		pointe.Parent = dDessous
		fantome(pointe)
		Fabrique.glacons(dDessous, CFrame.new(x, yr - 2.6, z + p * 0.3), l * 0.8, 3, 1.6, h, Palette.glace[1])
	end

	-- Dalle du chemin, au centre (ctx.x, ctx.z), dessus à ctx.haut, demi-tailles ctx.hx, ctx.hz. Matière selon la forme.
	local function dalle(ctx, style: string?)
		style = style or ctx.style
		local materiau, couleur = Enum.Material.Glacier, nuance(CHEMIN, 0.04)
		if style == "pont" then
			materiau, couleur = Enum.Material.Ice, nuance(CHEMIN:Lerp(Palette.glace[1], 0.35), 0.03)
		elseif style == "ilots" then
			materiau, couleur = Enum.Material.Ice, nuance(CHEMIN:Lerp(Palette.neige[2], 0.22), 0.04)
		elseif style == "spirale" then
			materiau, couleur = Enum.Material.Glacier, nuance(CHEMIN:Lerp(Palette.glace[3], 0.3), 0.04)
		elseif style == "tour" then
			materiau, couleur = Enum.Material.Slate, nuance(CHEMIN:Lerp(Palette.roche[1], 0.35), 0.04)
		elseif style == "epingles" then
			materiau, couleur = Enum.Material.WoodPlanks, nuance(CHEMIN:Lerp(Palette.bois[1], 0.3), 0.04)
		elseif style == "carrefour" or style == "jonction" or (ctx.indice or 0) % 3 == 0 then
			materiau, couleur = Enum.Material.Cobblestone, nuance(CHEMIN:Lerp(Palette.glace[2], 0.2), 0.04)
		end
		local p = bloc(ctx.dossier, "Pas", ctx.hx * 2, 1.2, ctx.hz * 2, ctx.x, ctx.haut, ctx.z, couleur, materiau)
		contour(p, accentDe(ctx.etage), 0.07)
		if math.random() < 0.4 and ctx.hx > 2.4 and ctx.hz > 2.4 and style ~= "epingles" then
			-- Plaque de neige sur le dessus, dans l'emprise (rangée sous la pièce : le dégagement la reconnaît).
			Fabrique.piece(
				dDessous,
				"Neige",
				"Ovoide",
				Vector3.new((ctx.hx - 0.8) * 2 * entre(0.5, 0.9), 0.4, (ctx.hz - 0.8) * 2 * entre(0.5, 0.9)),
				CFrame.new(ctx.x + entre(-0.3, 0.3), ctx.haut, ctx.z + entre(-0.3, 0.3)),
				nuance(Palette.neige[1], 0.02),
				Enum.Material.Snow
			)
		end
		dessous(ctx.x, ctx.haut - 1.2, ctx.z, ctx.hx, ctx.hz, style)
		return p
	end

	-- Checkpoint : zone de repos large, sans obstacle, dalle de neige sur un socle de glace à gradins ; quatre lanternes
	-- de glace aux coins, posées après le chemin là où elles ne frôlent aucune autre pièce.
	local lanternes = {}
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
			if ctx.final then ACCENTS[4] else Palette.neige[1],
			Enum.Material.Snow
		)
		contour(p, accent, 0.12)
		local marque = fantome(bloc(p, `Marque{numero}`, 4, 0.05, 4, x, haut + 0.05, z, accent, Enum.Material.Neon))
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(20, 30, 40), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then ctx.nom else `{numero} · {ctx.nom}`, accent, 6, 300)
		for k, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			table.insert(lanternes, {
				x = x + c[1] * (h + 1.8),
				haut = haut,
				z = z + c[2] * (h + 1.8),
				eclaire = k % 2 == 1,
				accent = accent,
			})
		end
		if haut - EAU < 24 then
			dessous(x, haut - 1.4, z, h, h, "ilots")
			return p
		end
		for k = 1, 3 do
			piece(
				dDessous,
				"Gradin",
				h * 2 * (1 - k * 0.18),
				2,
				h * 2 * (1 - k * 0.18),
				CFrame.new(x, haut - 1.4 - 1.2 - (k - 0.5) * 2, z) * CFrame.Angles(0, k * 0.15, 0),
				nuance(Palette.glace[k], 0.04),
				Enum.Material.Glacier
			)
		end
		Fabrique.glacons(
			dDessous,
			CFrame.new(x, haut - 1.4 - 1.2 - 6, z),
			h * 1.2,
			4,
			1.8,
			hasard(x, haut, z, 3),
			Palette.glace[1]
		)
		return p
	end

	---------------------------------------------------------------------------------------------------------------
	-- Les obstacles (Etages.luau : taille, poser, réglages du saut).
	local nb = { g = 0, G = 0, b = 0, v = 0, s = 0, A = 0, C = 0, H = 0, E = 0, P = 0 }
	local function axeDe(ctx)
		return if ctx.axe == "X" then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1)
	end
	-- Demi-longueur de la pièce le long de son axe, et demi-largeur en travers.
	local function demiLong(ctx): number
		return if ctx.axe == "X" then ctx.hx else ctx.hz
	end
	local function demiLarge(ctx): number
		return if ctx.axe == "X" then ctx.hz else ctx.hx
	end
	local function emprise(ctx)
		return { x = ctx.x, z = ctx.z, haut = ctx.haut, hx = ctx.hx, hz = ctx.hz }
	end

	-- Le plafond des stalactites. Dans les formes empilées (spirale), une poutre de glace qui sort du pilier central
	-- au-dessus de la dalle ; ailleurs, une arche de glace : deux piliers en travers du chemin et un linteau.
	local function voute(ctx, attache: number)
		local axe = axeDe(ctx)
		local travers = Vector3.new(-axe.Z, 0, axe.X)
		local long, large = demiLong(ctx), demiLarge(ctx)
		local c = Vector3.new(ctx.x, attache, ctx.z)
		local rot = CFrame.lookAt(Vector3.zero, axe).Rotation -- -Z local le long du chemin
		local m = Instance.new("Model")
		m.Name = "ArcheStalactites"
		m.Parent = dFormes
		if ctx.forme == "spirale" then
			local vers = -ctx.exterieur -- vers le pilier
			local bout = c + vers * 6
			local p = piece(
				m,
				"Poutre",
				long * 2 + 1,
				1.4,
				16,
				CFrame.lookAt(bout + Vector3.new(0, 0.7, 0), bout + Vector3.new(0, 0.7, 0) + vers),
				nuance(Palette.glace[2], 0.04),
				Enum.Material.Glacier
			)
			local neige = piece(
				m,
				"Neige",
				long * 2 + 1.4,
				0.6,
				16,
				p.CFrame * CFrame.new(0, 1, 0),
				Palette.neige[1],
				Enum.Material.Snow
			)
			neige.CastShadow = false
			return
		end
		local ecart = large + 3.5
		for _, sn in { -1, 1 } do
			local pied = c + travers * (sn * ecart)
			local bas = ctx.haut - 9
			piece(
				m,
				"Pilier",
				2.6,
				attache + 3 - bas,
				2.6,
				CFrame.new(pied.X, (attache + 3 + bas) / 2, pied.Z)
					* rot
					* CFrame.Angles(0, entre(-0.2, 0.2), sn * 0.04),
				nuance(Palette.glace[2], 0.05),
				Enum.Material.Glacier
			)
			local pointe = Instance.new("WedgePart")
			pointe.Name = "Pointe"
			pointe.Anchored = true
			pointe.Size = Vector3.new(2.2, 3.5, 2.2)
			pointe.CFrame = CFrame.new(pied.X, bas - 1.75, pied.Z) * CFrame.Angles(math.pi, entre(0, 6.28), 0)
			pointe.Color = Palette.glace[1]
			pointe.Material = Enum.Material.Ice
			pointe.Parent = m
			fantome(pointe)
		end
		local linteau = piece(
			m,
			"Linteau",
			ecart * 2 + 2.6,
			2.6,
			long * 2 + 2,
			CFrame.new(c.X, attache + 1.3, c.Z) * rot,
			nuance(Palette.glace[1], 0.04),
			Enum.Material.Glacier
		)
		piece(
			m,
			"Neige",
			ecart * 2 + 3.2,
			0.8,
			long * 2 + 2.6,
			linteau.CFrame * CFrame.new(0, 1.6, 0),
			Palette.neige[1],
			Enum.Material.Snow
		)
		for _, sn in { -1, 1 } do
			Fabrique.glacons(
				m,
				CFrame.new(c + axe * (sn * (long + 0.6))) * CFrame.lookAt(Vector3.zero, travers).Rotation,
				ecart * 1.6,
				5,
				1.4,
				hasard(c.X, attache, c.Z, sn + 2),
				Palette.glace[1]
			)
		end
	end

	-- Une plaque de glace qui bouge (PlateformeMobile) : A le long du chemin, C en travers, H vers le haut. Posée à sa
	-- pose de repos (bout proche) ; la pièce suivante part de l'autre bout.
	local function plaque(genre: string)
		return {
			taille = function()
				return 4, 4
			end,
			bouge = true,
			monteeMax = 0.5,
			serreFixe = 0.5,
			poser = function(ctx)
				nb[genre] += 1
				local d = ctx.d
				local deplacement
				if genre == "A" then
					deplacement = ctx.dir * (12 + 4 * d)
				elseif genre == "H" then
					deplacement = Vector3.new(0, 8 + 3 * d, 0)
				else
					deplacement = ctx.exterieur * (12 + 3 * d)
				end
				local periode = 7 - 1.4 * d
				local decalage = if ctx.prec.mobile then ctx.prec.phase else (ctx.etape * 1.7 + ctx.indice) % periode
				local x, haut, z = ctx.x, ctx.haut, ctx.z
				local p = bloc(ctx.dossier, "Pas", 8, 1.2, 8, x, haut, z, nuance(OBSTACLE, 0.03), Enum.Material.Glacier)
				contour(p, accentDe(ctx.etage), 0.1)
				p:SetAttribute("Deplacement", deplacement)
				p:SetAttribute("Periode", periode)
				p:SetAttribute("Decalage", decalage)
				etiqueter(p, "PlateformeMobile")
				-- Glaçons et neige qui suivent la plaque (enfants : même mouvement), dans son emprise.
				for k, s in { -1, 1 } do
					Fabrique.glacons(
						p,
						CFrame.new(x, haut - 1.2, z + s * 3.4),
						7,
						4,
						1.4,
						Fabrique.hasard(p.CFrame, k + 1),
						Palette.glace[1]
					)
				end
				Fabrique.piece(
					p,
					"Neige",
					"Ovoide",
					Vector3.new(5, 0.4, 4.5),
					CFrame.new(x + entre(-0.5, 0.5), haut, z + entre(-0.5, 0.5)),
					Palette.neige[1],
					Enum.Material.Snow
				)
				local fin = {
					x = x + deplacement.X,
					z = z + deplacement.Z,
					haut = haut + deplacement.Y,
					hx = ctx.hx,
					hz = ctx.hz,
				}
				return p, fin, { mobile = true, coule = 0, phase = decalage + periode / 2 }
			end,
		}
	end

	local dernierBloc = { etape = -1, indice = -1, dossier = nil :: any, decalage = 0 }
	local OBSTACLES = {
		l = {
			-- Pont de glace : long et étroit.
			taille = function()
				return entre(5.5, 7), entre(1.5, 1.8)
			end,
			poser = function(ctx)
				return dalle(ctx, "pont")
			end,
		},
		g = {
			-- Dalle glissante (habillage du kit) : carrée et douce d'abord, puis mare gelée plus longue à freiner.
			taille = function(ctx)
				if ctx.d < 0.5 then
					return 6, 6
				end
				return 8, 8
			end,
			serreMax = 0.6,
			poser = function(ctx)
				nb.g += 1
				local variante = if ctx.d < 0.5 then 1 else 3
				local inertie = if variante == 1 then 0.8 + 0.2 * ctx.d else 1 + 0.4 * ctx.d
				local p = DalleGlissante.construire(ctx.dossier, CFrame.new(ctx.x, ctx.haut, ctx.z), {
					variante = variante,
					attributs = { Inertie = inertie },
				})
				rogner(p)
				contour(p, accentDe(ctx.etage), 0.07)
				dessous(ctx.x, ctx.haut - p.Size.Y, ctx.z, ctx.hx, ctx.hz, ctx.style)
				return p, emprise(ctx)
			end,
		},
		G = {
			-- Piste glissante (habillage du kit, 8 × 24) : on y arrive dans sa longueur, elle garde l'élan.
			taille = function()
				return 12, 4
			end,
			aligne = true,
			serreMax = 0.55,
			poser = function(ctx)
				nb.G += 1
				local rot = if ctx.axe == "X" then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new()
				local p = DalleGlissante.construire(ctx.dossier, CFrame.new(ctx.x, ctx.haut, ctx.z) * rot, {
					variante = 2,
					attributs = { Inertie = 1.1 + 0.4 * ctx.d },
				})
				rogner(p)
				contour(p, accentDe(ctx.etage), 0.07)
				dessous(ctx.x, ctx.haut - p.Size.Y, ctx.z, ctx.hx, ctx.hz, ctx.style)
				return p, emprise(ctx)
			end,
		},
		b = {
			-- Bloc de glace qui fond (habillage du kit) : grand d'abord, puis plus petit, puis dalle fêlée étroite ; en
			-- file, chacun fond 0,9 s après le précédent.
			taille = function(ctx)
				if ctx.d < 0.35 then
					return 3.5, 3.5
				elseif ctx.d < 0.7 then
					return 3, 3
				end
				return 4, 2.5
			end,
			serreMax = 0.6,
			poser = function(ctx)
				nb.b += 1
				local d = ctx.d
				local variante = if d < 0.35 then 1 elseif d < 0.7 then 2 else 3
				-- La dalle fêlée (8 × 5) est longue sur son X : tournée quand le chemin suit Z.
				local rot = if variante == 3 and ctx.axe == "Z" then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new()
				local suite = dernierBloc.etape == ctx.etape
					and dernierBloc.indice == ctx.indice - 1
					and dernierBloc.dossier == ctx.dossier
				local decalage = if suite then dernierBloc.decalage + 0.9 else (nb.b * 1.3) % 4
				dernierBloc = { etape = ctx.etape, indice = ctx.indice, dossier = ctx.dossier, decalage = decalage }
				local p = BlocFondant.construire(ctx.dossier, CFrame.new(ctx.x, ctx.haut, ctx.z) * rot, {
					variante = variante,
					attributs = { Periode = 4, DureeAbsence = 1.5 + 0.2 * d, Decalage = decalage % 4 },
				})
				rogner(p)
				contour(p, Palette.neige[1], 0.07)
				dessous(ctx.x, ctx.haut - p.Size.Y, ctx.z, ctx.hx, ctx.hz, ctx.style)
				return p, emprise(ctx)
			end,
		},
		v = {
			-- Dalle dans le blizzard (habillage du kit, mécanique Vent) : vent arrière léger d'abord, puis de travers et
			-- plus fort. Large en travers : le joueur vise en amont du vent.
			taille = function()
				return entre(4.2, 5), entre(4.4, 5)
			end,
			aligne = true,
			monteeMax = 1,
			serreMax = 0.5,
			poser = function(ctx)
				nb.v += 1
				local p = dalle(ctx)
				local d = ctx.d
				local variante = if d < 0.35 then 3 elseif d < 0.7 then 1 else 2
				local vers = if variante == 3 then ctx.dir else ctx.exterieur * (if nb.v % 2 == 0 then 1 else -1)
				local zone = Blizzard.construire(ctx.dossier, CFrame.new(ctx.x, ctx.haut, ctx.z), {
					variante = variante,
					attributs = { Direction = vers },
				})
				-- Le décor de la zone (manche à air, banderoles) se plante hors de la dalle, sur une aiguille de glace ; ce
				-- qui frôlerait la dalle est retiré (le vent se voit encore à sa neige soufflée).
				local mn, mx = boite(p)
				local proche = false
				for _, c in zone:GetDescendants() do
					if c:IsA("BasePart") then
						local a, b = boite(c)
						local gx = math.max(0, mn.X - b.X, a.X - mx.X)
						local gz = math.max(0, mn.Z - b.Z, a.Z - mx.Z)
						if c.Name == "Congere" or gx * gx + gz * gz < 2 * 2 then
							proche = proche or c.Name ~= "Congere"
						end
					end
				end
				for _, c in zone:GetChildren() do
					if c:IsA("BasePart") and (proche or c.Name == "Congere") then
						c.Parent = nil
					elseif c.Name == "Poteau" then
						local pied = c.CFrame.Position - Vector3.new(0, c.Size.X / 2, 0)
						piece(
							dDessous,
							"Aiguille",
							1.1,
							10,
							1.1,
							CFrame.new(pied.X, pied.Y - 5, pied.Z) * CFrame.Angles(0, entre(0, 1.5), 0),
							nuance(Palette.glace[2], 0.04),
							Enum.Material.Glacier
						)
					end
				end
				return p
			end,
		},
		s = {
			-- Dalle sous les stalactites (habillage du kit, mécanique Chute) : une, puis deux, puis trois, accrochées au
			-- plafond d'une arche de glace ; chacune tombe jusqu'à un stud sous le dessus de la dalle.
			taille = function()
				return entre(5, 6), entre(3.2, 3.8)
			end,
			aligne = true,
			monteeMax = 1,
			serreMax = 0.55,
			poser = function(ctx)
				nb.s += 1
				local p = dalle(ctx)
				local d = ctx.d
				local dessus = ctx.haut
				local nombre = if d < 0.3 then 1 elseif d < 0.65 then 2 else 3
				local periode = if nombre == 1 then 4 - 0.6 * d elseif nombre == 2 then 4.4 else 6
				local attache = dessus + 12
				local axe = axeDe(ctx)
				local long = demiLong(ctx)
				local base = (nb.s * 0.7) % periode
				for k = 1, nombre do
					local decal = if nombre == 1 then 0 else (k - (nombre + 1) / 2) * (long * 1.2 / nombre)
					local pos = Vector3.new(ctx.x, attache, ctx.z) + axe * decal
					local zone = Stalactite.construire(ctx.dossier, CFrame.new(pos), {
						variante = (nb.s + k) % 3 + 1,
						taille = 0.8,
						attributs = {
							Periode = periode,
							Preavis = 1,
							DureeChute = 0.6,
							Decalage = (base + (k - 1) * periode / nombre) % periode,
						},
					})
					zone:SetAttribute("Hauteur", attache - zone.Size.Y - dessus + 1)
				end
				voute(ctx, attache)
				return p
			end,
		},
		P = {
			-- Plaque de banquise qui s'enfonce sous le pied (mécanique Coulant du kit) et remonte quand on la quitte :
			-- au ras de la mer sur la banquise, ailleurs dans une cuvette d'eau de fonte suspendue. Elle s'enfonce plus
			-- vite à mesure que le monde se durcit.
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
				nb.P += 1
				local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
				local profondeur = 3 + 1 * d
				local p = bloc(
					ctx.dossier,
					"Pas",
					8,
					0.8,
					8,
					x,
					haut,
					z,
					nuance(OBSTACLE:Lerp(Palette.neige[1], 0.45), 0.03),
					Enum.Material.Ice
				)
				contour(p, accentDe(ctx.etage), 0.07)
				p:SetAttribute("Profondeur", profondeur)
				p:SetAttribute("VitesseEnfoncement", 1.5 + 2.5 * d)
				p:SetAttribute("VitesseRemontee", 3)
				etiqueter(p, "Coulant")
				-- Neige et fissures sur le dessus (enfants : elles coulent avec la plaque), dans son emprise.
				Fabrique.piece(
					p,
					"Neige",
					"Ovoide",
					Vector3.new(entre(4, 5.5), 0.35, entre(4, 5.5)),
					CFrame.new(x + entre(-0.6, 0.6), haut, z + entre(-0.6, 0.6)),
					Palette.neige[1],
					Enum.Material.Snow
				)
				for k = 1, 2 do
					fantome(
						bloc(
							p,
							"Fissure",
							entre(3, 5.5),
							0.05,
							0.18,
							x + entre(-1.5, 1.5),
							haut + 0.02,
							z + (k - 1.5) * entre(2, 3),
							OBSTACLE,
							Enum.Material.Neon
						)
					)
				end
				if haut - EAU > 5 then
					-- Cuvette d'eau de fonte suspendue : l'eau 2,1 studs sous le dessus (plus d'un stud sous la plaque, dont
					-- elle semblerait sinon prolonger le bord : verifier-bords.luau), le bord de glace à 3 studs de la plaque,
					-- un bloc de glacier dessous.
					local eau = cylindre(
						dDessous,
						"Eau",
						0.4,
						15,
						CFrame.new(x, haut - 2.3, z) * biblio.DEBOUT,
						Palette.eau:Lerp(Palette.glace[3], 0.3),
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
							nuance(Palette.glace[1 + b % 2], 0.05),
							Enum.Material.Glacier
						)
					end
					cylindre(
						dDessous,
						"Cuve",
						3,
						16,
						CFrame.new(x, haut - 4.3, z) * biblio.DEBOUT,
						nuance(Palette.glace[2], 0.05),
						Enum.Material.Glacier
					)
					cylindre(
						dDessous,
						"Pied",
						6,
						7,
						CFrame.new(x, haut - 8.8, z) * biblio.DEBOUT,
						nuance(Palette.glace[3], 0.05),
						Enum.Material.Ice
					)
					Fabrique.glacons(
						dDessous,
						CFrame.new(x, haut - 12.3, z),
						5,
						4,
						1.6,
						hasard(x, haut, z, 5),
						Palette.glace[1]
					)
				end
				return p, nil, { mobile = false, coule = profondeur, phase = 0 }
			end,
		},
		A = plaque("A"),
		C = plaque("C"),
		H = plaque("H"),
		E = {
			-- Glace fragile : elle cède sous le pied et revient 4 s plus tard.
			taille = function()
				return 3.2, 3.2
			end,
			serreMax = 0.6,
			poser = function(ctx)
				nb.E += 1
				local p = bloc(
					ctx.dossier,
					"Pas",
					6.4,
					1,
					6.4,
					ctx.x,
					ctx.haut,
					ctx.z,
					nuance(OBSTACLE:Lerp(Palette.glace[1], 0.4), 0.03),
					Enum.Material.Ice
				)
				p.Transparency = 0.15
				contour(p, DANGER, 0.06)
				p:SetAttribute("DelaiChute", 0.6 - 0.2 * ctx.d)
				p:SetAttribute("DelaiRetour", 4)
				etiqueter(p, "Effondrable")
				return p
			end,
		},
	}

	---------------------------------------------------------------------------------------------------------------
	-- Le chemin : dix étages, 24 étapes (Mondes.obtenir("glace").nbEtapes).
	local X, Z = Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)
	local ETAGES = {
		{
			-- Côte ouest du fjord, vers le fond (+Z) : un serpentin de plaques sur la mer.
			forme = "ilots",
			cap = X,
			-- Serpentin (est, nord, ouest, nord, est, nord) au dernier tronçon court (les deux autres vers le nord
			-- allongés) : la file qui entre dans l'étage 2 reste sous les 200 studs.
			plan = { 120, 90, 130, 90, 120, -90, 130, -90, 120, 90, 80 },
			largeur = 24,
			pas = 26,
			relief = 2,
			montee = 10,
			etapes = {
				{ nom = "Les plaques", recette = "ddPdd", d = 0.05 },
				{ nom = "La débâcle", recette = "dgdAddl", d = 0.1 },
				{ nom = "La glace qui fond", recette = "ddbdPdgd", d = 0.14 },
			},
		},
		{
			forme = "couloir",
			cap = -X,
			plan = { 120, -90, 130, -90, 120, 90, 130, 90, 120, -90, 90 }, -- dernier tronçon court
			montee = 10,
			etapes = {
				{ nom = "Le front du glacier", recette = "ddvddld", d = 0.18 },
				{ nom = "Les glaçons", recette = "ddsddld", d = 0.22 },
				{ nom = "Les ponts de glace", recette = "dlEddgdb", d = 0.26 },
			},
		},
		{
			-- Au fond du fjord (+Z), d'ouest en est : sérac, lacets, grotte bleue, glacier fendu.
			forme = "spirale",
			cap = X,
			virage = 8, -- virage serré à l'entrée : la file de la côte ne se prolonge pas dans la spirale
			rayon = 30,
			tours = 3,
			sens = 1,
			montee = 60,
			etapes = {
				{ nom = "Le grand sérac", recette = "ddHddbd", d = 0.3 },
				{ nom = "Le pilier de givre", recette = "dgdbdvd", d = 0.34 },
				{ nom = "La couronne du sérac", recette = "dbbdsdEd", d = 0.38 },
			},
		},
		{
			forme = "epingles",
			cap = Z,
			largeur = 56,
			branches = 4,
			ecart = 24,
			sens = -1,
			montee = 46,
			etapes = {
				{ nom = "Les lacets", recette = "ddGddsd", d = 0.4 },
				{ nom = "Le couloir de glace", recette = "dvdsdbd", d = 0.44 },
			},
		},
		{
			forme = "tour",
			role = "PassageMarquant",
			cap = X,
			approche = 60,
			rayon = 15,
			tours = 2,
			sens = 1,
			montee = 40,
			etapes = {
				{ nom = "La grotte bleue", recette = "dbd", d = 0.46 },
				{ nom = "La colonne de cristal", recette = "dbdEdbd", d = 0.5 },
			},
		},
		{
			forme = "bifurcation",
			cap = X,
			plan = { 200, -90, 90 }, -- dernier tronçon court : la côte est part d'un virage
			corde = 150,
			ampleur = 56,
			sens = 1, -- le grand tour passe côté falaise, loin de la grotte
			montee = 10,
			risque = "bsbvb",
			etapes = {
				{ nom = "Le glacier fendu", recette = "dAdgd", d = 0.52 },
				{ nom = "Le pont de neige", recette = "dsdvdbd", d = 0.56 },
			},
		},
		{
			-- Côte est du fjord, vers la mer (-Z).
			forme = "ilots",
			cap = X,
			plan = "S",
			sensPlan = -1,
			longueur = 720,
			largeur = 28,
			pas = 24,
			relief = 3,
			montee = 12,
			etapes = {
				{ nom = "Les séracs suspendus", recette = "dHdbdgdE", d = 0.6 },
				{ nom = "Rafales", recette = "dvdbbdPd", d = 0.64 },
				{ nom = "Le vide bleu", recette = "dsdgdEdv", d = 0.68 },
			},
		},
		{
			forme = "couloir",
			cap = -X,
			plan = { 120, 90, 130, 90, 120, -90, 80 }, -- dernier tronçon court : les épingles partent d'un virage
			montee = 10,
			etapes = {
				{ nom = "La crête des blizzards", recette = "dvdCdbbdv", d = 0.72 },
				{ nom = "Le col", recette = "dsdGdvdPd", d = 0.76 },
			},
		},
		{
			forme = "epingles",
			cap = -X,
			virage = 8, -- virage serré à l'entrée
			largeur = 56,
			branches = 4,
			ecart = 24,
			sens = 1,
			montee = 56,
			etapes = {
				{ nom = "Le mur de glace", recette = "dGdsdbbd", d = 0.8 },
				{ nom = "Les aiguilles", recette = "dsdvdEdb", d = 0.84 },
			},
		},
		{
			-- À l'entrée du fjord : l'aiguille du sommet se dresse au-dessus de la mer.
			forme = "spirale",
			role = "DefiFinal",
			cap = -Z,
			virage = 40, -- un large virage : l'aiguille se dresse au-delà du mur de glace, pas au-dessus
			rayon = 26,
			tours = 2.75,
			sens = -1,
			montee = 72,
			etapes = {
				{ nom = "L'aiguille du sommet", recette = "dbbdvdHdgds", d = 0.9 },
				{ nom = "Le dernier blizzard", recette = "dvdbdEdbbdsdG", d = 0.97 },
			},
		},
	}
	local ARRIVEE = "Sommet du glacier"

	local x0, z0 = CX - 360, CZ - 380
	local res = Etages.construire({
		racine = dChemin,
		monde = ID,
		nomDepart = "Glace",
		arrivee = ARRIVEE,
		depart = Vector3.new(x0, BASE, z0),
		cap = Z,
		theme = {
			dalle = dalle,
			balise = balise,
			obstacles = OBSTACLES,
		},
		etages = ETAGES,
	})
	local emprises = res.emprises
	local arrivee = res.arrivee

	-- Les pièces où l'on pose les pieds (chemin et bifurcations), avec la course de ce qui bouge : pour les nappes, le
	-- décor et le dégagement.
	local marches = {}
	for _, d in dChemin:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:match("^Pas%d+$") or d.Name:match("^Bis%d+$")) then
			local mn, mx = boite(d)
			local dep = d:GetAttribute("Deplacement")
			if dep then
				mn, mx = mn:Min(mn + dep), mx:Max(mx + dep)
			end
			table.insert(marches, { mn = mn, mx = mx, part = d })
		end
	end
	local function loinDe(x: number, y: number, z: number, marge: number, bas: number?, haut: number?): boolean
		for _, b in marches do
			local gx = math.max(0, b.mn.X - x, x - b.mx.X)
			local gz = math.max(0, b.mn.Z - z, z - b.mx.Z)
			if gx * gx + gz * gz < marge * marge and y > b.mx.Y - (bas or 40) and y < b.mx.Y + (haut or 30) then
				return false
			end
		end
		return true
	end
	-- Le plus haut dessus du chemin dans un disque (x, z, r) sous `plafond` (nil : aucun).
	local function plusHautSous(x: number, z: number, r: number, plafond: number): number?
		local h = nil
		for _, b in marches do
			local gx = math.max(0, b.mn.X - x, x - b.mx.X)
			local gz = math.max(0, b.mn.Z - z, z - b.mx.Z)
			if gx * gx + gz * gz < r * r and b.mx.Y < plafond then
				h = math.max(h or -math.huge, b.mx.Y)
			end
		end
		return h
	end

	---------------------------------------------------------------------------------------------------------------
	-- L'emprise du cirque : celle du chemin, avec du jeu.
	local minX, maxX, minZ, maxZ, plusHaut = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	for _, b in marches do
		minX, maxX = math.min(minX, b.mn.X), math.max(maxX, b.mx.X)
		minZ, maxZ = math.min(minZ, b.mn.Z), math.max(maxZ, b.mx.Z)
		plusHaut = math.max(plusHaut, b.mx.Y)
	end
	for _, info in res.etages do
		if info.centre then
			local r = info.rayon + 30
			minX, maxX = math.min(minX, info.centre.X - r), math.max(maxX, info.centre.X + r)
			minZ, maxZ = math.min(minZ, info.centre.Z - r), math.max(maxZ, info.centre.Z + r)
		end
	end
	local GCX, GCZ = (minX + maxX) / 2, (minZ + maxZ) / 2
	local GX, GZ = (maxX - minX) / 2 + 60, (maxZ - minZ) / 2 + 60
	local BORD = EAU + 170 -- le plateau du glacier : les derniers étages et l'aiguille du sommet le dominent

	---------------------------------------------------------------------------------------------------------------
	-- Nappes mortelles entre deux niveaux du chemin. Par mailles de NAPPE_MAILLE studs : chaque pièce interdit, à
	-- NAPPE_MARGE studs autour d'elle (vue de dessus), la tranche de hauteur de NAPPE_SOUS sous son dessus à NAPPE_SUR
	-- au-dessus (le saut, le double saut et le corps) ; entre deux tranches interdites d'une même maille, une nappe
	-- remplit le vide. Les mailles voisines aux mêmes nappes sont fusionnées le long de X.
	local nbNappes = 0
	do
		local x1 = math.floor((minX - NAPPE_MARGE) / NAPPE_MAILLE) * NAPPE_MAILLE
		local x2 = math.ceil((maxX + NAPPE_MARGE) / NAPPE_MAILLE) * NAPPE_MAILLE
		local z1 = math.floor((minZ - NAPPE_MARGE) / NAPPE_MAILLE) * NAPPE_MAILLE
		local z2 = math.ceil((maxZ + NAPPE_MARGE) / NAPPE_MAILLE) * NAPPE_MAILLE
		local function trous(cx1: number, cx2: number, cz1: number, cz2: number)
			local tranches = {}
			for _, b in marches do
				if
					b.mn.X - NAPPE_MARGE < cx2
					and b.mx.X + NAPPE_MARGE > cx1
					and b.mn.Z - NAPPE_MARGE < cz2
					and b.mx.Z + NAPPE_MARGE > cz1
				then
					local haut = b.mx.Y
					local bas = haut - math.max(0, (b.mx.Y - b.mn.Y) - 1.4) -- une plaque qui monte : toute sa course
					table.insert(tranches, { bas - NAPPE_SOUS, haut + NAPPE_SUR })
				end
			end
			table.sort(tranches, function(a, b)
				return a[1] < b[1]
			end)
			local liste, fin = {}, nil
			for _, t in tranches do
				if fin and t[1] > fin + 2 then
					table.insert(liste, { math.ceil(fin), math.floor(t[1]) })
				end
				fin = math.max(fin or -math.huge, t[2])
			end
			return liste
		end
		local function cle(liste): string
			local morceaux = {}
			for _, t in liste do
				table.insert(morceaux, `{t[1]}:{t[2]}`)
			end
			return table.concat(morceaux, ",")
		end
		for z = z1, z2 - NAPPE_MAILLE, NAPPE_MAILLE do
			local debut, courante, liste = nil, nil, nil
			local function poser(fin: number)
				if debut and liste and #liste > 0 then
					for _, t in liste do
						local n = etiqueter(
							bloc(
								dZones,
								"Nappe",
								fin - debut,
								t[2] - t[1],
								NAPPE_MAILLE,
								(debut + fin) / 2,
								t[2],
								z + NAPPE_MAILLE / 2,
								Color3.new()
							),
							"Mortel"
						)
						n.Transparency = 1
						n.CanCollide = false
						n.CanQuery = false
						n.CastShadow = false
						nbNappes += 1
					end
				end
			end
			for x = x1, x2, NAPPE_MAILLE do
				local l = if x < x2 then trous(x, x + NAPPE_MAILLE, z, z + NAPPE_MAILLE) else {}
				local c = cle(l)
				if c ~= courante then
					poser(x)
					debut, courante, liste = x, c, l
				end
			end
		end
		-- Aucune nappe à moins de NAPPE_MARGE d'une pièce du chemin dans sa tranche (vérifié, pas supposé).
		for _, n in dZones:GetChildren() do
			local a, b = boite(n)
			for _, m in marches do
				local gx = math.max(0, m.mn.X - b.X, a.X - m.mx.X)
				local gz = math.max(0, m.mn.Z - b.Z, a.Z - m.mx.Z)
				local dedans = b.Y > m.mx.Y - NAPPE_SOUS + 0.01 and a.Y < m.mx.Y + NAPPE_SUR - 0.01
				assert(
					not (dedans and math.max(gx, gz) < NAPPE_MARGE - 0.01),
					`nappe en {n.CFrame.Position} trop près de {m.part:GetFullName()}`
				)
			end
		end
	end

	-- Sous toute la mer : on tombe à l'eau, on repart du checkpoint.
	local fond = etiqueter(
		bloc(dZones, "Vide", GX * 2 + 200, 4, GZ * 2 + 200, GCX, EAU - 4, GCZ, Color3.fromRGB(0, 0, 0)),
		"Mortel"
	)
	fond.Transparency = 1
	fond.CanCollide = false
	fond.CanQuery = false
	fond.CastShadow = false

	---------------------------------------------------------------------------------------------------------------
	-- Outils du décor.
	-- Le pied d'une colonne de rayon r en (x, z) qui monte jusqu'à `plafond` : la mer, ou 18 studs au-dessus du chemin
	-- qu'elle surplombe (elle s'arrête alors sur une pointe de glace pendue de 10 studs, qui reste hors de portée).
	local function piedColonne(x: number, z: number, r: number, plafond: number): number
		local h = plusHautSous(x, z, r + 3, plafond - 4)
		return if h then h + 18 else EAU - 8
	end
	-- Une colonne de glace : des tambours de glacier un peu décalés, une bague de neige de loin en loin, et une pointe
	-- pendue sous elle si elle ne part pas de la mer. Rend son modèle.
	local function colonne(parent, nom: string, x: number, z: number, r: number, bas: number, haut: number)
		local m = Instance.new("Model")
		m.Name = nom
		m.Parent = parent
		local n = math.max(1, math.ceil((haut - bas) / 16))
		local h = (haut - bas) / n
		for k = 0, n - 1 do
			local y = bas + (k + 0.5) * h
			local c = cylindre(
				m,
				"Tambour",
				h + 0.4,
				r * 2 * entre(0.96, 1),
				CFrame.new(x + entre(-0.4, 0.4), y, z + entre(-0.4, 0.4))
					* CFrame.Angles(0, entre(0, 6.28), 0)
					* biblio.DEBOUT,
				nuance(Palette.glace[k % 3 + 1], 0.05),
				if k % 4 == 3 then Enum.Material.Ice else Enum.Material.Glacier
			)
			c.CastShadow = k % 2 == 0
			if k % 3 == 1 then
				cylindre(
					m,
					"Bague",
					1.2,
					r * 2 + 0.6,
					CFrame.new(x, bas + (k + 1) * h - 0.6, z) * biblio.DEBOUT,
					nuance(Palette.neige[1], 0.02),
					Enum.Material.Snow
				)
			end
		end
		if bas > EAU then
			local etages = 5
			for k = 1, etages do
				cylindre(
					m,
					"Pointe",
					2,
					r * 2 * (1 - k / (etages + 1)),
					CFrame.new(x, bas - (k - 0.5) * 2, z) * biblio.DEBOUT,
					nuance(Palette.glace[(k % 3) + 1], 0.05),
					Enum.Material.Ice
				)
			end
		end
		return m
	end
	-- Le rayon libre autour du centre d'un étage empilé : la plus proche de ses pièces, moins `jeu`.
	local function rayonLibre(info, jeu: number): number
		local c = info.centre
		local r = math.huge
		for _, e in info.pieces do
			local gx = math.max(0, math.abs(e.x - c.X) - e.hx)
			local gz = math.max(0, math.abs(e.z - c.Z) - e.hz)
			r = math.min(r, math.sqrt(gx * gx + gz * gz))
		end
		return r - jeu
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le décor propre à chaque étage.
	local function decorEtage(info)
		local f = info.forme
		local accent = accentDe(info.numero)
		if f == "spirale" and info.params.role ~= "DefiFinal" then
			-- Le grand sérac : un pilier de glace autour duquel monte la spirale, des cristaux sur ses bagues.
			local c = info.centre
			local r = rayonLibre(info, 3)
			local m = colonne(dFormes, "LeGrandSerac", c.X, c.Z, r, piedColonne(c.X, c.Z, r, info.bas), info.haut + 10)
			for k = 1, 4 do
				local cp = Fabrique.blocBrut(
					m,
					"Cime",
					Vector3.new(r * entre(0.8, 1.2), entre(6, 12), r * entre(0.8, 1.2)),
					CFrame.new(c.X + entre(-3, 3), info.haut + 10 + k * 3, c.Z + entre(-3, 3))
						* CFrame.Angles(entre(-0.2, 0.2), entre(0, 6.28), entre(-0.2, 0.2)),
					nuance(Palette.glace[k % 3 + 1], 0.05),
					Enum.Material.Glacier,
					hasard(c.X, info.haut, c.Z, k),
					3
				)
				for _, p in cp do
					fantome(p)
				end
			end
			decorKit(
				"CristauxGlace",
				m,
				CFrame.new(c.X, info.haut + 10 + 14, c.Z),
				{ variante = 3, taille = 2, couleur = accent }
			)
		elseif f == "spirale" then
			-- L'aiguille du sommet (défi final) : un pilier qui se dresse loin au-dessus du plateau, cristal à la pointe.
			local c = info.centre
			local r = rayonLibre(info, 3)
			local m = colonne(dFormes, "AiguilleDuSommet", c.X, c.Z, r, piedColonne(c.X, c.Z, r, info.bas), info.haut)
			for k = 1, 6 do
				cylindre(
					m,
					"Fleche",
					12,
					r * 2 * (1 - k / 7),
					CFrame.new(c.X, info.haut + (k - 0.5) * 12, c.Z) * biblio.DEBOUT,
					nuance(Palette.glace[k % 3 + 1], 0.04),
					if k % 2 == 0 then Enum.Material.Ice else Enum.Material.Glacier
				)
			end
			local cristal = boule(dEclairage, "Cristal", 5, c.X, info.haut + 74, c.Z, ACCENTS[4], Enum.Material.Neon)
			cristal.CastShadow = false
			lumiere(cristal, ACCENTS[4], 60, 2)
		elseif f == "tour" then
			-- LA GROTTE BLEUE (passage marquant) : une grotte de glace creusée dans un sérac géant. On y entre par une
			-- brèche, on grimpe la colonne de cristal en son cœur, sous un oculus ouvert sur l'aurore.
			local m = Instance.new("Model")
			m.Name = "PassageMarquant_GrotteBleue"
			m.Parent = dFormes
			local c = info.centre
			local rc = rayonLibre(info, 1.6)
			local rayonMur = info.rayon + 14
			local plafond = info.haut + 22
			-- Le sol de la grotte, 40 studs sous le pied de la tour : un lac de lumière ; le sérac qui la porte descend
			-- jusqu'à la mer. Tomber dans la grotte, c'est tomber : une zone mortelle couvre son sol.
			local bas = info.bas - 40
			colonne(m, "Serac", c.X, c.Z, rayonMur + 2, piedColonne(c.X, c.Z, rayonMur + 4, bas), bas)
			cylindre(
				m,
				"Sol",
				2,
				rayonMur * 2,
				CFrame.new(c.X, bas + 1, c.Z) * biblio.DEBOUT,
				Palette.glace[3],
				Enum.Material.Glacier
			)
			local lac = cylindre(
				m,
				"LacDeLumiere",
				0.4,
				rayonMur * 1.3,
				CFrame.new(c.X, bas + 2.1, c.Z) * biblio.DEBOUT,
				Palette.glace[1]:Lerp(OBSTACLE, 0.5),
				Enum.Material.Neon
			)
			lac.Transparency = 0.3
			lac.CastShadow = false
			lumiere(lac, OBSTACLE, 40, 1.5)
			local zone = etiqueter(
				bloc(dZones, "Grotte", rayonMur * 2, 3, rayonMur * 2, c.X, bas + 3, c.Z, Color3.new()),
				"Mortel"
			)
			zone.Transparency = 1
			zone.CanCollide = false
			zone.CanQuery = false
			zone.CastShadow = false
			-- La colonne de cristal, au cœur, veinée de lueur.
			local coeur = colonne(m, "ColonneDeCristal", c.X, c.Z, rc, bas, plafond)
			for _, t in coeur:GetChildren() do
				if t.Name == "Tambour" then
					t.Color = Palette.glace[1]:Lerp(OBSTACLE, 0.25)
					t.Material = Enum.Material.Ice
					t.Transparency = 0.1
				end
			end
			for k = 1, 8 do
				local y = info.bas + (k - 0.5) * (plafond - info.bas) / 8
				local veine = boule(
					m,
					"Lueur",
					entre(1, 1.6),
					c.X + math.cos(k * 2.3) * (rc - 0.4),
					y,
					c.Z + math.sin(k * 2.3) * (rc - 0.4),
					OBSTACLE,
					Enum.Material.Neon
				)
				veine.CastShadow = false
				if k % 2 == 0 then
					lumiere(veine, Palette.glace[1], 26, 1.2)
				end
			end
			-- Le mur : des pans de glace en anneau, une brèche là où passe le chemin.
			local secteurs = 30
			local bandes = math.ceil((plafond - bas) / 18)
			local hb = (plafond - bas) / bandes
			for k = 0, secteurs - 1 do
				local a = (k + 0.5) / secteurs * 2 * math.pi
				local px, pz = c.X + math.cos(a) * rayonMur, c.Z + math.sin(a) * rayonMur
				for b = 0, bandes - 1 do
					local y = bas + (b + 0.5) * hb
					if loinDe(px, y, pz, 8, hb / 2 + 4, hb / 2 + 9) then
						piece(
							m,
							"Paroi",
							2 * math.pi * rayonMur / secteurs + 1.4,
							hb + 0.6,
							4,
							CFrame.lookAt(Vector3.new(px, y, pz), Vector3.new(c.X, y, c.Z))
								* CFrame.Angles(0, 0, entre(-0.02, 0.02)),
							nuance(Palette.glace[(k + b) % 3 + 1], 0.06),
							if (k + b) % 3 == 0 then Enum.Material.Ice else Enum.Material.Glacier
						)
					end
				end
			end
			-- La voûte : trois anneaux qui se resserrent, l'oculus au milieu ; neige dessus, glaçons dessous.
			for k, r in { rayonMur - 2, rayonMur - 8, rayonMur - 14 } do
				local y = plafond + (k - 0.5) * 3
				local n = math.max(10, math.floor(2 * math.pi * r / 7))
				for s = 0, n - 1 do
					local a = (s + 0.5) / n * 2 * math.pi
					local px, pz = c.X + math.cos(a) * r, c.Z + math.sin(a) * r
					local pan = piece(
						m,
						"Voute",
						2 * math.pi * r / n + 1,
						3.2,
						7,
						CFrame.lookAt(Vector3.new(px, y, pz), Vector3.new(c.X, y, c.Z)) * CFrame.Angles(-0.25, 0, 0),
						nuance(Palette.glace[(s + k) % 3 + 1], 0.05),
						Enum.Material.Glacier
					)
					if k == 1 then
						piece(
							m,
							"Neige",
							2 * math.pi * r / n + 1.4,
							1,
							7.4,
							pan.CFrame * CFrame.new(0, 1.9, 0),
							Palette.neige[1],
							Enum.Material.Snow
						)
					end
					if s % 2 == 0 then
						Fabrique.cone(
							m,
							"Stalactite",
							entre(3, 7),
							entre(0.8, 1.4),
							CFrame.new(px, y - 1.8, pz) * CFrame.Angles(math.pi, 0, 0),
							nuance(Palette.glace[1], 0.04),
							Enum.Material.Ice,
							3
						)
					end
				end
			end
			-- Le puits de lumière de l'oculus (l'aurore, au-dessus) et les cristaux des parois.
			local puits = piece(
				m,
				"Puits",
				9,
				plafond - info.bas + 6,
				9,
				CFrame.new(c.X, (plafond + info.bas) / 2 + 3, c.Z) * CFrame.Angles(0, 0.4, 0),
				Palette.aurore[1],
				Enum.Material.Neon
			)
			puits.Transparency = 0.9
			puits.CastShadow = false
			local poses = 0
			for _ = 1, 60 do
				if poses >= 14 then
					break
				end
				local a = entre(0, 6.28)
				local y = entre(math.max(bas, info.bas - 20), plafond - 4)
				local x, z = c.X + math.cos(a) * (rayonMur - 3.5), c.Z + math.sin(a) * (rayonMur - 3.5)
				if loinDe(x, y, z, 7, 12, 10) then
					poses += 1
					local cr = decorKit(
						"CristauxGlace",
						m,
						CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(c.X, y, c.Z))
							* CFrame.Angles(-math.pi / 2, 0, 0),
						{ variante = poses % 3 + 1, taille = entre(1, 1.6), couleur = ACCENTS[poses % #ACCENTS + 1] }
					)
					local lueur = cr:FindFirstChildWhichIsA("BasePart", true)
					if lueur and poses % 3 == 0 then
						lumiere(lueur, ACCENTS[poses % #ACCENTS + 1], 22, 1)
					end
				end
			end
			-- Dehors : le sérac qui la porte, des blocs éboulés et de la neige au pied, un manteau de neige sur la voûte.
			for k = 1, 8 do
				local a = k / 8 * 2 * math.pi + entre(-0.2, 0.2)
				local x, z = c.X + math.cos(a) * (rayonMur + 6), c.Z + math.sin(a) * (rayonMur + 6)
				local y = plafond - entre(4, 30)
				if loinDe(x, y, z, 10, 20, 20) then
					for _, p in
						Fabrique.blocBrut(
							m,
							"Bloc",
							Vector3.new(entre(8, 14), entre(10, 20), entre(8, 14)),
							CFrame.new(x, y, z) * CFrame.Angles(entre(-0.2, 0.2), entre(0, 6.28), entre(-0.2, 0.2)),
							nuance(Palette.glace[k % 3 + 1], 0.05),
							Enum.Material.Glacier,
							hasard(x, y, z, k),
							3
						)
					do
						fantome(p)
					end
				end
			end
		elseif f == "bifurcation" then
			-- Le glacier fendu : un monolithe de glace coupé en deux par une crevasse qui luit, dans la boucle du grand
			-- tour ; le chemin risqué passe à son pied.
			local risque = {}
			for _, d in info.branche:GetChildren() do
				if d:IsA("BasePart") then
					table.insert(risque, d.CFrame.Position)
				end
			end
			local rx, rz = 0, 0
			for _, p in risque do
				rx += p.X / #risque
				rz += p.Z / #risque
			end
			local loin, sx, sz = -1, rx, rz
			for _, e in info.pieces do
				local d2 = (e.x - rx) ^ 2 + (e.z - rz) ^ 2
				if d2 > loin and d2 < 120 * 120 then
					loin, sx, sz = d2, e.x, e.z
				end
			end
			local mx, mz = (rx + sx) / 2, (rz + sz) / 2
			local ecart = math.sqrt(loin)
			local axe = Vector3.new(sx - rx, 0, sz - rz).Unit -- en travers du chemin risqué
			local long = Vector3.new(-axe.Z, 0, axe.X)
			local rot = CFrame.fromMatrix(Vector3.zero, long, Vector3.new(0, 1, 0))
			local haut = info.bas - 6
			local largeur = math.max(6, ecart / 2 - 14)
			local bas = piedColonne(mx, mz, 22, info.bas)
			local m = Instance.new("Model")
			m.Name = "LeGlacierFendu"
			m.Parent = dFormes
			for _, sn in { -1, 1 } do
				local cc = Vector3.new(mx, 0, mz) + axe * (sn * (largeur / 2 + 1.6))
				piece(
					m,
					"Moitie",
					30,
					haut - bas,
					largeur,
					CFrame.new(cc.X, (haut + bas) / 2, cc.Z) * rot * CFrame.Angles(0, 0, sn * 0.02),
					nuance(Palette.glace[if sn < 0 then 2 else 3], 0.04),
					Enum.Material.Glacier
				)
				piece(
					m,
					"Neige",
					31,
					1.6,
					largeur + 1,
					CFrame.new(cc.X, haut + 0.6, cc.Z) * rot,
					Palette.neige[1],
					Enum.Material.Snow
				)
				Fabrique.glacons(
					m,
					CFrame.new(cc.X, haut - 3, cc.Z) * rot * CFrame.new(0, 0, sn * (largeur / 2 + 0.3)),
					26,
					7,
					2.2,
					hasard(cc.X, haut, cc.Z, sn + 2),
					Palette.glace[1]
				)
			end
			local fente = piece(
				m,
				"Fente",
				26,
				haut - bas - 6,
				0.8,
				CFrame.new(mx, (haut + bas) / 2 - 3, mz) * rot,
				Palette.glace[1]:Lerp(OBSTACLE, 0.4),
				Enum.Material.Neon
			)
			fente.CastShadow = false
			lumiere(fente, OBSTACLE, 30, 1.2)
		elseif f == "epingles" then
			-- Cascades gelées : au centre de chaque épingle, un rideau de glace qui tombe jusqu'à la mer.
			local pts = info.pieces
			for k = 2, #pts - 1 do
				local a, b, c = pts[k - 1], pts[k], pts[k + 1]
				local u1 = Vector3.new(b.x - a.x, 0, b.z - a.z)
				local u2 = Vector3.new(c.x - b.x, 0, c.z - b.z)
				if u1.Magnitude > 0 and u2.Magnitude > 0 and u1.Unit:Dot(u2.Unit) < -0.2 then
					local cx, cz = (a.x + c.x) / 2, (a.z + c.z) / 2
					local haut = b.haut - 6
					if loinDe(cx, haut, cz, 4, 30, 8) then
						local bas = piedColonne(cx, cz, 4, haut)
						for r = 0, 1 do
							local rideau = piece(
								dFormes,
								"CascadeGelee",
								entre(4, 6) - r * 1.5,
								haut - bas,
								entre(2, 3) + r,
								CFrame.new(cx + entre(-0.6, 0.6), (haut + bas) / 2, cz + entre(-0.6, 0.6))
									* CFrame.Angles(0, entre(0, 6.28), 0),
								if r == 0 then Palette.glace[1] else Palette.neige[2],
								if r == 0 then Enum.Material.Ice else Enum.Material.Glacier
							)
							rideau.Transparency = if r == 0 then 0.2 else 0
						end
						Fabrique.cone(
							dFormes,
							"Glacon",
							5,
							3,
							CFrame.new(cx, bas, cz) * CFrame.Angles(math.pi, 0, 0),
							Palette.glace[1],
							Enum.Material.Ice,
							3
						)
					end
				end
			end
		elseif f == "ilots" and info.bas - EAU < 20 then
			-- La banquise : plaques fissurées, glaçons flottants et phoques autour des plaques du chemin.
			local a, b = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge)
			for _, e in info.pieces do
				a = a:Min(Vector3.new(e.x, 0, e.z))
				b = b:Max(Vector3.new(e.x, 0, e.z))
			end
			local poses = 0
			for _ = 1, 80 do
				if poses >= 16 then
					break
				end
				local x, z = entre(a.X - 40, b.X + 40), entre(a.Z - 50, b.Z + 50)
				if loinDe(x, EAU, z, 18, 10, 30) then
					poses += 1
					decorKit(
						"BanquiseFissuree",
						dMer,
						CFrame.new(x, EAU + 0.3, z) * CFrame.Angles(0, entre(0, 6.28), 0),
						{ variante = poses % 3 + 1, taille = entre(0.8, 1.3) }
					)
					if poses % 4 == 1 then
						-- Un phoque qui dort sur la plaque.
						local corps = Fabrique.piece(
							dVie,
							"Phoque",
							"Ovoide",
							Vector3.new(3.4, 1.4, 1.6),
							CFrame.new(x + 2, EAU + 1.3, z) * CFrame.Angles(0, entre(0, 6.28), 0),
							Color3.fromRGB(96, 100, 108),
							Enum.Material.Fabric
						)
						Fabrique.piece(
							dVie,
							"Tete",
							"Boule",
							Vector3.new(1, 1, 1),
							corps.CFrame * CFrame.new(1.8, 0.35, 0),
							Color3.fromRGB(82, 86, 94),
							Enum.Material.Fabric
						)
					end
				end
			end
		end
	end
	for _, info in res.etages do
		decorEtage(info)
	end

	-- Les lanternes des balises : un poteau de glace et son cristal, aux coins qui ne frôlent aucune autre pièce.
	for _, t in lanternes do
		local voisins = 0
		for _, b in marches do
			local gx = math.max(0, b.mn.X - t.x, t.x - b.mx.X)
			local gz = math.max(0, b.mn.Z - t.z, t.z - b.mx.Z)
			if gx * gx + gz * gz < 2.6 * 2.6 and math.abs(b.mx.Y - t.haut) < 12 then
				voisins += 1
			end
		end
		if voisins <= 1 then -- sa balise seulement
			piece(
				dEclairage,
				"Poteau",
				0.8,
				7,
				0.8,
				CFrame.new(t.x, t.haut - 0.5, t.z) * CFrame.Angles(0, entre(0, 1.5), 0),
				Palette.glace[2],
				Enum.Material.Glacier
			)
			local cristal = Fabrique.piece(
				dEclairage,
				"Cristal",
				"Boule",
				Vector3.new(1.2, 1.2, 1.2),
				CFrame.new(t.x, t.haut + 3.6, t.z),
				t.accent,
				Enum.Material.Neon
			)
			cristal.CastShadow = false
			if t.eclaire then
				lumiere(cristal, t.accent, 16, 0.9)
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le cirque : la mer gelée au fond, des falaises de glace sur trois côtés (le quatrième, côté départ, s'ouvre sur
	-- la banquise et la mer), le plateau enneigé du glacier au-dessus.
	local mer = piece(
		dMer,
		"Eau",
		math.min(2048, GX * 2 + 400),
		1,
		math.min(2048, GZ * 2 + 400),
		CFrame.new(GCX, EAU, GCZ),
		Palette.eau,
		Enum.Material.Glass
	)
	mer.Transparency = 0.12
	mer.Reflectance = 0.15
	mer.CastShadow = false
	local large = piece(
		dMer,
		"Large",
		2048,
		1,
		2048,
		CFrame.new(GCX, EAU - 0.05, GCZ - GZ - 1000),
		Palette.eau:Lerp(Palette.glace[3], 0.15),
		Enum.Material.Glass
	)
	large.Transparency = 0.1
	large.Reflectance = 0.12
	large.CastShadow = false
	fantome(
		bloc(
			dMer,
			"Fond",
			math.min(2048, GX * 2 + 400),
			4,
			math.min(2048, GZ * 2 + 400),
			GCX,
			EAU - 30,
			GCZ,
			Palette.eau:Lerp(Color3.new(0, 0, 0), 0.4),
			Enum.Material.Glacier
		)
	)

	-- Un pan de falaise de glace : roche en bas, glacier au-dessus, coulées de glace bleue, neige sur la lèvre.
	local function pan(x: number, z: number, nx: number, nz: number, largeur: number)
		local yb = EAU - 24
		local hauteur = BORD - yb
		local rot = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x + nx, 0, z + nz))
		local couches = math.max(3, math.ceil(hauteur / 55))
		for k = 0, couches - 1 do
			local ht = hauteur / couches + 6
			local saillie = 6 - k * 10 / couches + entre(-3, 3) -- le pied avance dans le cirque, le haut recule
			local cf = CFrame.new(x, yb + (k + 0.5) * hauteur / couches, z)
				* rot
				* CFrame.new(entre(-3, 3), 0, 15 - saillie)
				* CFrame.Angles(entre(-0.06, 0.06), entre(-0.12, 0.12), entre(-0.05, 0.05))
			piece(
				dCirque,
				"Falaise",
				largeur * entre(1.05, 1.25),
				ht,
				30,
				cf,
				if k == 0 then nuance(choisir(Palette.roche), 0.06) else nuance(Palette.glace[(k % 3) + 1], 0.05),
				if k == 0 then Enum.Material.Slate elseif k % 2 == 0 then Enum.Material.Ice else Enum.Material.Glacier
			)
		end
		piece(
			dCirque,
			"Corniche",
			largeur * 1.2,
			4,
			34,
			CFrame.new(x, BORD + 1, z) * rot * CFrame.new(0, 0, 12),
			nuance(Palette.neige[1], 0.02),
			Enum.Material.Snow
		)
		if math.random() < 0.55 then
			local hc = entre(40, 110)
			local coulee = piece(
				dCirque,
				"Coulee",
				largeur * entre(0.2, 0.45),
				hc,
				1,
				CFrame.new(x, BORD - hc / 2 - entre(0, 30), z)
					* rot
					* CFrame.new(entre(-largeur, largeur) * 0.3, 0, -0.2),
				Palette.glace[1],
				Enum.Material.Ice
			)
			coulee.Transparency = 0.15
		end
		if math.random() < 0.3 then
			-- Une crevasse sombre qui fend la paroi.
			piece(
				dCirque,
				"Crevasse",
				entre(1.5, 3),
				entre(60, 140),
				1,
				CFrame.new(x, BORD - entre(40, 80), z) * rot * CFrame.new(entre(-largeur, largeur) * 0.3, 0, -0.3),
				Palette.eau:Lerp(Palette.glace[3], 0.3),
				Enum.Material.Glacier
			)
		end
		Fabrique.glacons(
			dCirque,
			CFrame.new(x, BORD - 1, z) * rot * CFrame.new(0, 0, -1),
			largeur,
			math.random(3, 6),
			entre(4, 8),
			hasard(x, BORD, z, 5),
			Palette.glace[1]
		)
	end
	local PAS_PAN = 40
	for k = 0, math.floor(2 * GX / PAS_PAN) do
		local x = GCX - GX + k * PAS_PAN
		pan(x, GCZ + GZ, 0, -1, PAS_PAN / 2 + 2)
	end
	for k = 0, math.floor(2 * GZ / PAS_PAN) do
		local z = GCZ - GZ + k * PAS_PAN
		pan(GCX - GX, z, 1, 0, PAS_PAN / 2 + 2)
		pan(GCX + GX, z, -1, 0, PAS_PAN / 2 + 2)
	end
	-- Le plateau : trois bandes de neige autour des falaises.
	local LARGE = 320
	for _, b in
		{
			{ GCX, GCZ + GZ + 12 + LARGE / 2, GX * 2 + 2 * LARGE, LARGE },
			{ GCX - GX - 12 - LARGE / 2, GCZ - 40, LARGE, GZ * 2 + 80 },
			{ GCX + GX + 12 + LARGE / 2, GCZ - 40, LARGE, GZ * 2 + 80 },
		}
	do
		local p = fantome(
			bloc(
				dCirque,
				"Plateau",
				math.min(2048, b[3]),
				6,
				math.min(2048, b[4]),
				b[1],
				BORD,
				b[2],
				Palette.neige[2],
				Enum.Material.Snow
			)
		)
		p.CastShadow = false
	end
	-- Les deux caps de falaise qui ferment le cirque côté mer, et leurs éboulis de glace dans l'eau.
	for _, sn in { -1, 1 } do
		local x = GCX + sn * GX
		for k = 1, 3 do
			piece(
				dCirque,
				"Cap",
				60 - k * 12,
				BORD - EAU + 20 - k * 30,
				50 - k * 8,
				CFrame.new(x + sn * entre(-6, 6), EAU - 20 + (BORD - EAU + 20 - k * 30) / 2, GCZ - GZ - 20 - k * 18)
					* CFrame.Angles(0, entre(-0.3, 0.3), 0),
				nuance(Palette.glace[k], 0.05),
				Enum.Material.Glacier
			)
		end
	end
	-- Sur le plateau : sapins, rochers givrés et congères au bord du vide, montagnes basses au-delà.
	local function surLeBord(t: number): (number, number, number, number)
		-- Un point du bord (t de 0 à 1 sur les trois côtés), et la normale vers l'extérieur.
		local total = 2 * GX + 4 * GZ
		local p = t * total
		if p < 2 * GZ then
			return GCX - GX - 16, GCZ - GZ + p, -1, 0
		end
		p -= 2 * GZ
		if p < 2 * GX then
			return GCX - GX + p, GCZ + GZ + 16, 0, 1
		end
		p -= 2 * GX
		return GCX + GX + 16, GCZ + GZ - p, 1, 0
	end
	for k = 1, 46 do
		local x, z, nx, nz = surLeBord((k + entre(-0.3, 0.3)) / 47)
		local ecart = entre(6, 60)
		local pose = CFrame.new(x + nx * ecart, BORD, z + nz * ecart) * CFrame.Angles(0, entre(0, 6.28), 0)
		local t = k % 5
		if t <= 1 then
			for _ = 1, math.random(2, 4) do
				decorKit(
					"SapinEnneige",
					dCirque,
					pose * CFrame.new(entre(-9, 9), 0, entre(-9, 9)),
					{ variante = math.random(1, 3), taille = entre(1, 1.6) }
				)
			end
		elseif t == 2 then
			decorKit("RochersGivres", dCirque, pose, { variante = math.random(1, 3), taille = entre(1.2, 2) })
		elseif t == 3 then
			decorKit("Congere", dCirque, pose, { variante = math.random(1, 3), taille = entre(1.2, 2) })
		else
			decorKit(
				"CristauxGlace",
				dCirque,
				pose,
				{ variante = math.random(1, 3), taille = entre(1.4, 2), couleur = choisir(ACCENTS) }
			)
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- La mer gelée : plaques de banquise et icebergs dans le cirque, loin du chemin, et au large.
	for k = 1, 26 do
		local x, z = entre(GCX - GX + 30, GCX + GX - 30), entre(GCZ - GZ + 30, GCZ + GZ - 30)
		if loinDe(x, EAU, z, 40, 10, 60) then
			if k % 3 == 0 then
				decorKit(
					"Iceberg",
					dMer,
					CFrame.new(x, EAU, z) * CFrame.Angles(0, entre(0, 6.28), 0),
					{ variante = k % 3 + 1, taille = entre(1.2, 2) }
				)
			else
				decorKit(
					"BanquiseFissuree",
					dMer,
					CFrame.new(x, EAU + 0.3, z) * CFrame.Angles(0, entre(0, 6.28), 0),
					{ variante = k % 3 + 1, taille = entre(1.2, 2) }
				)
			end
		end
	end
	for k = 1, 12 do
		decorKit(
			"Iceberg",
			dMer,
			CFrame.new(GCX + entre(-GX - 200, GX + 200), EAU, GCZ - GZ - entre(80, 600))
				* CFrame.Angles(0, entre(0, 6.28), 0),
			{ variante = k % 3 + 1, taille = entre(1.4, 2) }
		)
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le départ : le campement sur un banc de neige au bord de la banquise, et le panneau du classement.
	do
		local cx, cz = x0 + 10, z0 - 60
		local banc = piece(
			dMer,
			"Banc",
			150,
			2,
			64,
			CFrame.new(cx, EAU + 0.2, cz) * CFrame.Angles(0, 0.06, 0),
			Palette.neige[1],
			Enum.Material.Snow
		)
		banc.CastShadow = false
		for k = 1, 3 do
			decorKit(
				"Igloo",
				dMer,
				CFrame.new(cx - 40 + k * 22 + entre(-3, 3), EAU + 1.2, cz - 12 + entre(-4, 4))
					* CFrame.Angles(0, entre(-0.5, 0.5), 0),
				{ variante = k, taille = entre(0.9, 1.15) }
			)
		end
		for k = 1, 4 do
			decorKit(
				"Lanterne",
				dMer,
				CFrame.new(cx - 54 + k * 22, EAU + 1.2, cz + 14 + entre(-2, 2)),
				{ variante = if k % 2 == 0 then 1 else 2 }
			)
		end
		decorKit(
			"PanneauBois",
			dMer,
			CFrame.new(cx + 30, EAU + 1.2, cz + 18) * CFrame.Angles(0, math.pi, 0),
			{ variante = 3 }
		)
		for k = 1, 5 do
			decorKit(
				"SapinEnneige",
				dMer,
				CFrame.new(cx + 50 + entre(-8, 8), EAU + 1.2, cz - 20 + k * 8) * CFrame.Angles(0, entre(0, 6.28), 0),
				{ variante = k % 3 + 1, taille = entre(0.8, 1.2) }
			)
		end
		decorKit("Congere", dMer, CFrame.new(cx - 60, EAU + 1.2, cz + 4), { variante = 2, taille = 1.2 })
		biblio.tableau(
			glace,
			x0 + 1,
			BASE,
			z0 - 15,
			Enum.NormalId.Back,
			"TableauTemps_glace",
			"MEILLEURS TEMPS · GLACE",
			ACCENTS[2],
			true
		)
		for _, dx in { -6, 6 } do
			piece(
				dMer,
				"PoteauTableau",
				0.8,
				BASE + 16 - EAU,
				0.8,
				CFrame.new(x0 + 1 + dx, (BASE + 16 + EAU) / 2, z0 - 17.2),
				Palette.bois[1],
				Enum.Material.Wood
			)
		end
	end

	-- L'arrivée : une arche de glace derrière la dalle, le drapeau gwenn-ha-du planté comme au sommet d'une course (le
	-- clin d'œil rennais), des cristaux de toutes les couleurs.
	do
		local ax, ah, az = arrivee.x, arrivee.haut, arrivee.z
		local precedent = emprises[#emprises - 1]
		local dir = Vector3.new(ax - precedent.x, 0, az - precedent.z)
		dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(1, 0, 0)
		-- Le pinacle de neige au-delà de la dalle, où se dressent l'arche, le drapeau et les cristaux.
		local apres = Vector3.new(ax, ah - 6, az) + dir * 24
		local pose = CFrame.lookAt(apres, apres + dir)
		local travers = Vector3.new(-dir.Z, 0, dir.X)
		piece(dFormes, "Pinacle", 40, 8, 16, pose * CFrame.new(0, -4, 0), Palette.neige[1], Enum.Material.Snow)
		piece(dFormes, "Pinacle", 34, 14, 12, pose * CFrame.new(0, -15, 0), Palette.glace[2], Enum.Material.Glacier)
		local pointe = Instance.new("WedgePart")
		pointe.Name = "Pointe"
		pointe.Anchored = true
		pointe.Size = Vector3.new(24, 20, 8)
		pointe.CFrame = pose * CFrame.new(0, -32, 0) * CFrame.Angles(math.pi, 0, 0)
		pointe.Color = Palette.glace[1]
		pointe.Material = Enum.Material.Ice
		pointe.Parent = dFormes
		fantome(pointe)
		decorKit("ArcheGlace", dFormes, pose, { variante = 1, taille = 1.3 })
		local mat = apres + travers * 16
		local sol = apres.Y + 6
		piece(
			dFormes,
			"Mat",
			0.5,
			22,
			0.5,
			CFrame.new(mat.X, sol + 5, mat.Z),
			Color3.fromRGB(80, 80, 85),
			Enum.Material.Metal
		)
		local rotDrapeau = CFrame.lookAt(Vector3.zero, travers).Rotation
		for k = 0, 8 do
			piece(
				dFormes,
				"Drapeau",
				9,
				0.6,
				0.1,
				CFrame.new(mat.X, sol + 15.7 - k * 0.6, mat.Z) * rotDrapeau * CFrame.new(4.8, 0, 0),
				if k % 2 == 0 then Color3.fromRGB(20, 20, 20) else Palette.neige[1],
				Enum.Material.Fabric
			)
		end
		piece(
			dFormes,
			"Hermines",
			4,
			3,
			0.12,
			CFrame.new(mat.X, sol + 14.8, mat.Z) * rotDrapeau * CFrame.new(2.3, 0, 0),
			Palette.neige[1],
			Enum.Material.Fabric
		)
		for k = 1, 5 do
			local p = apres - travers * (14 + entre(0, 3)) + dir * ((k - 3) * 2.5)
			decorKit("CristauxGlace", dFormes, CFrame.new(p), { variante = k % 3 + 1, couleur = ACCENTS[k] })
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- La vie : des oiseaux de mer en vol, au large du chemin.
	for _ = 1, 9 do
		local x, y, z = GCX + entre(-GX, GX), EAU + entre(40, 200), GCZ + entre(-GZ, GZ)
		if loinDe(x, y, z, 30, 60, 60) then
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
						Color3.fromRGB(235, 238, 242),
						Enum.Material.Fabric
					)
				end
			end
		end
	end

	-- L'horizon : une couronne de montagnes, des aurores dans le ciel, et au loin un volcan qui fume (le monde suivant).
	-- Les montagnes se dressent sur le plateau (au-dessus des falaises) côté terre, sur l'eau côté large (une côte
	-- lointaine) ; une trouée laisse voir le volcan.
	local centre = Vector3.new(GCX, EAU, GCZ)
	local VX, VZ = GCX + 900, GCZ - GZ - 1300
	local versVolcan = math.atan2(VZ - GCZ, VX - GCX)
	for k = 1, 20 do
		local a = (k / 20) * 2 * math.pi + entre(-0.08, 0.08)
		local ecartVolcan = math.abs((a - versVolcan + math.pi) % (2 * math.pi) - math.pi)
		if ecartVolcan < 0.3 then
			continue
		end
		local r = entre(1050, 1350)
		local pos = centre + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local large = pos.Z < GCZ - GZ
		pos = Vector3.new(pos.X, if large then EAU - 4 else BORD - 10, pos.Z)
		decorKit("MontagneLointaine", dHorizon, CFrame.lookAt(pos, Vector3.new(centre.X, pos.Y, centre.Z)), {
			variante = k % 3 + 1,
			taille = entre(1.7, 2), -- le kit plafonne à 2
		})
	end
	for k = 1, 4 do
		local a = math.pi * (0.15 + k * 0.23)
		local pos = Vector3.new(GCX + math.cos(a) * 1000, BORD + 220 + k * 15, GCZ + math.sin(a) * 1000)
		decorKit("Aurore", dHorizon, CFrame.lookAt(pos, Vector3.new(GCX, pos.Y, GCZ)), {
			variante = k % 3 + 1,
			taille = 2,
		})
	end
	do
		local vx, vz = VX, VZ
		for k = 0, 4 do
			local c = cylindre(
				dHorizon,
				"Volcan",
				80,
				700 - k * 130,
				CFrame.new(vx, EAU - 40 + k * 80, vz) * biblio.DEBOUT,
				Color3.fromRGB(70 - k * 4, 62 - k * 4, 60 - k * 3),
				Enum.Material.Basalt
			)
			c.CastShadow = false
		end
		local fumee = Instance.new("ParticleEmitter")
		fumee.Name = "Fumee"
		fumee.Texture = "rbxasset://textures/particles/smoke_main.dds"
		fumee.Color = ColorSequence.new(Color3.fromRGB(110, 105, 104))
		fumee.Size = NumberSequence.new(60, 140)
		fumee.Transparency = NumberSequence.new(0.5, 1)
		fumee.Rate = 2
		fumee.Lifetime = NumberRange.new(14, 20)
		fumee.Speed = NumberRange.new(10, 16)
		fumee.SpreadAngle = Vector2.new(12, 12)
		fumee.EmissionDirection = Enum.NormalId.Top
		local cratere =
			boule(dHorizon, "Cratere", 40, vx, EAU + 340, vz, Color3.fromRGB(255, 110, 30), Enum.Material.Neon)
		cratere.CastShadow = false
		fumee.Parent = cratere
	end

	---------------------------------------------------------------------------------------------------------------
	-- Dernier dégagement : un ornement traversable du décor qui frôle une pièce du chemin autre que la sienne (celle
	-- sous laquelle il est) semblerait en prolonger le bord sans porter (verifier-bords) : il est retiré. Les formes
	-- empilées (spirale, tour, épingles) rapprochent des pièces qui ne se suivent pas, d'où ce contrôle d'ensemble.
	-- Les obstacles du kit ont leurs propres règles, sauf le décor des blizzards (manche à air), planté hors du chemin.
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
			local a, kitTague = c.Parent, false
			while a and a ~= glace do
				kitTague = kitTague or (#a:GetTags() > 0 and not a:HasTag("Vent"))
				a = a.Parent
			end
			if kitTague or (racineDecor == dChemin and c.Name ~= "Rebord" and not c.Parent:HasTag("Vent")) then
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
					and not (racineDecor == dChemin and gx + gz < 0.05 and not c.Parent:HasTag("Vent"))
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
	print(`Glace : {Etages.garder(glace, dZones)} nappes de garde communes`)

	-- Statistiques de construction (lues dans la sortie de generer.luau).
	local parties = 0
	for _, d in glace:GetDescendants() do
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
			"Glace : %d pièces, %d pas, chemin %.0f studs, cirque %.0f × %.0f, plateau à %.0f ; glissantes %d+%d, blocs %d, blizzards %d, stalactites %d, plaques %d+%d+%d, banquise qui s'enfonce %d, fragiles %d, %d nappes, %d ornements retirés ; étages %s",
			parties,
			res.rang,
			res.longueur,
			GX * 2,
			GZ * 2,
			BORD - EAU,
			nb.g,
			nb.G,
			nb.b,
			nb.v,
			nb.s,
			nb.A,
			nb.C,
			nb.H,
			nb.P,
			nb.E,
			nbNappes,
			retires,
			table.concat(formes, " ")
		)
	)

	biblio.calibrerSurfaces(glace)
	return glace
end
