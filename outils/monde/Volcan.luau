-- Construction « Volcan » : le monde 7, dernier du jeu (spec docs/specs/2026-12-15-agrandissement-vague2.md, critères 4
-- à 16 ; contrats docs/contrats-mondes.md, « Brancher un monde parcours »). `return function(R, biblio) … return modele
-- end`, appelé par outils/monde/generer.luau. Le chemin est posé par le catalogue des formes d'étage
-- (outils/monde/Etages.luau). Contrôle : outils/monde/verifier-mondes.luau.
--
-- Ambiance : un volcan en éruption au crépuscule, au milieu d'une mer de lave. On part de la grève au sud et on fait
-- le tour du cône en montant (sud, est, nord, ouest ; chaque étage tourne sur lui-même, en serpentin, en Z ou en U,
-- sans longue ligne droite), on grimpe dans une cheminée de magma et l'orgue basaltique, on fait le tour du cône à
-- mi-pente, et on finit en spirale autour de son sommet, jusqu'au bord du cratère : la fin du jeu. Thème Volcan du
-- kit (kit/docs/themes/volcan.md) :
-- palette, ambiance (posée par src/client/Ambiance.luau), décors et obstacles habillés.
-- Palette : grès doré (ce qui se marche), soufre (ce qui bouge ou s'effondre), lave orange incandescent en Neon (ce qui
-- tue, rien d'autre de cette couleur : Palette.danger et Palette.lave, jamais de rouge pur), basalte, obsidienne, roche
-- rouille, cendre ; lueurs ambrées (Palette.lueur) des braseros, fissures et cheminées.
-- Matières : grès, ardoise, basalte, lave craquelée (chemin) ; basalte, roche, ardoise, verre (obsidienne), sable
-- (cendre), Neon (lave, lueurs).
--
-- Plan de détail (à trois échelles) :
-- - grand : le cône du volcan au milieu de l'anneau (couronnes de basalte, coulées figées, fissures ambrées, environ
--   190 studs de rayon à la base, centré sur la spirale du défi final), la cheminée de magma
--   (passage marquant), l'orgue basaltique, le crâne du dragon à la fourche, l'aqueduc de lave au-dessus du couloir,
--   le cratère et son panache à l'arrivée, la mer de lave et ses îles, cônes volcaniques à l'horizon ;
-- - moyen : colonnes de basalte sous chaque dalle (ou rocher flottant, console, corbeau selon l'étage), éperons qui
--   lancent les boules de feu, piliers d'impact, cheminées, arbres calcinés, os géants, ponts de basalte ;
-- - petit : braseros des balises, cristaux de soufre, fumerolles, scories, rochers d'obsidienne, braises.
--
-- Les étages (24 étapes, Etages.luau ; « forme » = attribut Forme du dossier Etage<n>), en anneau autour du cône
-- (vague 2c : les étages longs suivent un plan, aucune ligne droite de plus de 200 studs, aucun étage étiré) :
--   1 îlots        la grève de feu (sud, serpentin) : roche qui s'effondre, lave qui monte, chacune seule   1-3
--   2 couloir      la coulée (est, serpentin) : boule de feu seule, radeaux, ponce qui coule seule         4-6
--   3 épingles     les lacets de cendre (nord-est) : geyser seul, obsidienne qui disparaît                 7-8
--   4 bifurcation  le crâne du dragon (nord, en Z) : tour long et sûr, ou tout droit sous les boules de feu 9-10
--   5 spirale      LA CHEMINÉE DE MAGMA (nord-ouest), passage marquant : on monte autour de la colonne    11-13
--   6 couloir      sous la coulée (ouest, en U) : radeau qui monte, doubles boules de feu, marée de lave 14-16
--   7 tour         l'orgue basaltique (sud-ouest), sauts courts sur l'obsidienne                        17-18
--   8 îlots        les bombes, le lac de feu, les geysers (le tour du cône, à mi-pente) : combinés      19-21
--   9 spirale      DÉFI FINAL : la gueule du volcan, autour du sommet du cône, tout combiné et durci,   22-24
--                  jusqu'au bord du cratère
-- Lettres des recettes : d dalle · E roche qui s'effondre (Effondrable) · L pierre de gué dans la lave qui monte
-- (NiveauLave) · F dalle sous une boule de feu (Projectile) · X sous deux boules de feu · G geyser (Geyser) qui porte
-- sur J, la dalle d'arrivée du jet, 11 studs plus haut · A radeau de basalte qui avance, C de côté, H qui monte
-- (PlateformeMobile) · K radeau de ponce qui s'enfonce (Coulant) · O obsidienne qui disparaît (BlocRythme) · R roue
-- de basalte qui tourne (Helice) : sept types d'obstacles du kit (critère 19 ; le geyser n'est pas compté, il n'est
-- ni une pièce du chemin ni une menace).
-- Chaque obstacle paraît d'abord seul et facile (E 1, L 2, F 4, A 5, K 6, G 7, O 8, R 11, H 14, X 15), puis combiné,
-- puis durci. Checkpoints : zones de repos (14 studs, sans obstacle), tag « Checkpoint », attributs « Numero » (0..24) et
-- « Monde » = « volcan » ; le dernier (l'arrivée, fin du jeu) au bord du cratère.
-- Chutes : la mer de lave (« Mortel ») sous tout le monde ; et sous toute pièce qui surplombe une partie du chemin
-- d'une étape déjà franchie, une nappe de garde (« Mortel ») qui renvoie au checkpoint au lieu de laisser tomber le
-- joueur sur l'étage d'en dessous (spec, « Forme d'un monde »). Elle se tient assez haut au-dessus de ce qu'elle
-- couvre pour qu'aucun saut d'en dessous ne l'atteigne.
-- Tout le décor se traverse (aucune prise hors du chemin), sauf le cône et les remparts du cratère, solides (QA du
-- 2026-12-22) sous une peau mortelle invisible : on ne s'y tient pas. Rien de ce qui se traverse ne touche une pièce du
-- chemin (1,2 stud de vide au moins, outils/monde/verifier-bords.luau).
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, fantome, boule, cylindre, piece =
		biblio.bloc, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Etages = require("./Etages")(R, biblio)

	-- Le thème Volcan du kit, chargé comme le chargent les contrôles (outils/monde/physique.luau).
	local Physique = require("./physique")
	local function kit(nom: string): any
		return Physique.kit("Themes.Volcan." .. nom)
	end
	local Palette = kit("Palette")
	local Decors = {}
	for _, nom in
		{
			"ArbreCalcine",
			"ChemineeMagma",
			"ColonnesBasaltiques",
			"ConeVolcanique",
			"CouleeFigee",
			"CristauxSoufre",
			"Fumerolle",
			"OsGeants",
			"PontBasalte",
			"RocherObsidienne",
			"Scories",
		}
	do
		Decors[nom] = kit("Decors." .. nom)
	end
	local Geyser, LaveMontante, BouleDeFeu, RocheEffondrable =
		kit("Obstacles.Geyser"),
		kit("Obstacles.LaveMontante"),
		kit("Obstacles.BouleDeFeu"),
		kit("Obstacles.RocheEffondrable")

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

	local ID = "volcan"
	local CX, CZ = 15000, 0 -- loin des autres mondes (ciel 3000, usine 6000, jungle 9000, glace 12000)
	local BASE = 150 -- dessus du checkpoint de départ
	local MER = BASE - 16 -- dessus de la mer de lave

	local GRES, SOUFRE, LAVE = Palette.chemin, Palette.obstacle, Palette.danger
	local BASALTE, OBSIDIENNE, ROUILLE, CENDRE = Palette.decor[1], Palette.decor[2], Palette.decor[3], Palette.decor[4]
	local LUEUR = Palette.lueur[1]
	local ACCENTS = Palette.accents
	local OR = ACCENTS[2]
	local function accentDe(etage: number?)
		return ACCENTS[((etage or 1) - 1) % #ACCENTS + 1]
	end

	local volcan = Instance.new("Model")
	volcan.Name = "Volcan"
	volcan:SetAttribute("Monde", ID)
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or volcan
		return f
	end
	local dChemin = dossier("Chemin") -- les étages (Etage<n>) et leurs pièces
	local dLave = dossier("Lave") -- ce qui tue : mer, nappes de garde, lac du cratère, colonne de magma
	local dDecor = dossier("Decor")
	local dDessous = dossier("Dessous", dDecor)
	local dFormes = dossier("Formes", dDecor)
	local dMassif = dossier("Massif", dDecor)
	local dAlentours = dossier("Alentours", dDecor)
	local dHorizon = dossier("Horizon", dDecor)
	local dCratere = dossier("Cratere", dDecor)
	local dEclairage = dossier("Eclairage", dDecor)

	local function lumiere(part, couleur, portee: number, force: number)
		local l = Instance.new("PointLight")
		l.Color = couleur
		l.Range = portee
		l.Brightness = force
		l.Parent = part
		return l
	end

	-- Lave qui tue au contact (« Mortel », src/serveur/Obstacles/Mortel.luau) : visible, traversable, touchable.
	local function laveMortelle(parent, nom: string, x1, x2, z1, z2, dessus: number, epaisseur: number, couleur)
		local p = bloc(
			parent,
			nom,
			x2 - x1,
			epaisseur,
			z2 - z1,
			(x1 + x2) / 2,
			dessus,
			(z1 + z2) / 2,
			couleur,
			Enum.Material.Neon
		)
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		etiqueter(p, "Mortel")
		return p
	end

	local function poserDecor(nom: string, parent, cf, taille: number?, variante: number?)
		local D = Decors[nom]
		return D.construire(parent, cf, {
			taille = math.clamp(taille or entre(0.85, 1.25), 0.5, 2),
			variante = variante or math.random(1, D.variantes),
		})
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le dessous d'une pièce, toujours 1,2 stud sous elle : près de la mer, une colonne de basalte qui y plonge ; dans
	-- la cheminée, une console accrochée ; dans la tour, un corbeau dans l'aplomb ; ailleurs, un rocher de basalte
	-- flottant et sa coulée figée qui pend.
	local function dessous(x: number, bas: number, z: number, hx: number, hz: number, style: string?)
		local y = bas - 1.2
		if y - MER < 34 and style ~= "spirale" and style ~= "tour" then
			local haut = y - MER + 4
			local dia = math.min(hx, hz) * 2 * entre(0.85, 1.05)
			cylindre(
				dDessous,
				"Colonne",
				haut,
				dia,
				CFrame.new(x, y - haut / 2, z) * biblio.DEBOUT * CFrame.Angles(entre(0, 6), 0, 0),
				nuance(BASALTE:Lerp(OBSIDIENNE, entre(0, 0.5)), 0.06),
				Enum.Material.Basalt
			)
			piece(
				dDessous,
				"Croute",
				dia * 1.3,
				0.8,
				dia * 1.3,
				CFrame.new(x, MER + 0.1, z) * CFrame.Angles(0, entre(0, 6.28), 0),
				Palette.croute,
				Enum.Material.CrackedLava
			)
			return
		end
		local yr = y - 0.5 -- un rocher un peu penché garde 1,2 stud de vide à ses coins
		if style == "tour" then
			piece(
				dDessous,
				"Corbeau",
				hx * 1.6,
				2.4,
				hz * 1.6,
				CFrame.new(x, yr - 1.2, z),
				nuance(BASALTE, 0.06),
				Enum.Material.Basalt
			)
			return
		end
		if style == "spirale" then
			piece(
				dDessous,
				"Console",
				hx * 1.7,
				2,
				hz * 1.7,
				CFrame.new(x, yr - 1, z) * CFrame.Angles(0, entre(0, 6.28), 0),
				nuance(OBSIDIENNE:Lerp(BASALTE, 0.5), 0.06),
				Enum.Material.Basalt
			)
			local fente = piece(
				dDessous,
				"Fissure",
				hx * 1.2,
				0.3,
				0.4,
				CFrame.new(x, yr - 2.05, z) * CFrame.Angles(0, entre(0, 6.28), 0),
				LUEUR,
				Enum.Material.Neon
			)
			fente.CastShadow = false
			return
		end
		local l, p = hx * entre(1.3, 1.7), hz * entre(1.3, 1.7)
		if style == "ilots" then
			-- L'îlot : un bloc de basalte qui flotte, à peine plus large que la dalle (QA du 2026-12-18 : plus large, son
			-- liseré sombre noyait la dalle dans la lave en vue d'ensemble).
			l, p = hx * entre(1.3, 1.5), hz * entre(1.3, 1.5)
		end
		piece(
			dDessous,
			"Rocher",
			l,
			2.4,
			p,
			CFrame.new(x, yr - 1.2, z) * CFrame.Angles(entre(-0.03, 0.03), entre(0, 6.28), entre(-0.03, 0.03)),
			nuance(BASALTE:Lerp(ROUILLE, entre(0, 0.3)), 0.06),
			Enum.Material.Basalt
		)
		piece(
			dDessous,
			"Rocher",
			l * 0.6,
			3,
			p * 0.6,
			CFrame.new(x + entre(-0.5, 0.5), yr - 3.6, z + entre(-0.5, 0.5))
				* CFrame.Angles(entre(-0.15, 0.15), entre(0, 6.28), entre(-0.15, 0.15)),
			nuance(OBSIDIENNE:Lerp(BASALTE, 0.6), 0.08),
			Enum.Material.Rock
		)
		local pointe = Instance.new("WedgePart")
		pointe.Name = "Coulure"
		pointe.Anchored = true
		pointe.Size = Vector3.new(l * 0.35, entre(3, 5), p * 0.35)
		pointe.CFrame = CFrame.new(x, yr - 6.6, z) * CFrame.Angles(math.pi, entre(0, 6.28), 0)
		pointe.Color = Palette.croute
		pointe.Material = Enum.Material.CrackedLava
		pointe.Parent = dDessous
		fantome(pointe)
		if math.random() < 0.35 then
			local fente = piece(
				dDessous,
				"Fissure",
				0.4,
				2,
				l * 0.5,
				CFrame.new(x, yr - 2.4, z) * CFrame.Angles(0, entre(0, 6.28), 0),
				LUEUR,
				Enum.Material.Neon
			)
			fente.CastShadow = false
		end
	end

	-- Dalle du chemin, au centre (ctx.x, ctx.z), dessus à ctx.haut, demi-tailles ctx.hx, ctx.hz. Matière selon la forme.
	local function dalle(ctx, style: string?)
		style = style or ctx.style
		local materiau, couleur = Enum.Material.Sandstone, nuance(GRES, 0.05)
		if style == "ilots" then
			materiau, couleur = Enum.Material.Slate, nuance(GRES:Lerp(CENDRE, 0.25), 0.05)
		elseif style == "spirale" then
			materiau, couleur = Enum.Material.Basalt, nuance(GRES:Lerp(ROUILLE, 0.2), 0.04)
		elseif style == "tour" then
			materiau, couleur = Enum.Material.Slate, nuance(GRES:Lerp(BASALTE, 0.25), 0.04)
		elseif style == "epingles" then
			materiau, couleur = Enum.Material.Sandstone, nuance(GRES:Lerp(CENDRE, 0.15), 0.05)
		elseif style == "carrefour" or style == "jonction" or (ctx.indice or 0) % 3 == 0 then
			materiau, couleur = Enum.Material.Cobblestone, nuance(GRES:Lerp(ROUILLE, 0.25), 0.04)
		end
		local p = bloc(ctx.dossier, "Pas", ctx.hx * 2, 1.2, ctx.hz * 2, ctx.x, ctx.haut, ctx.z, couleur, materiau)
		contour(p, accentDe(ctx.etage), 0.1) -- un liseré qui se voit de loin sur la lave (QA du 2026-12-18)
		dessous(ctx.x, ctx.haut - 1.2, ctx.z, ctx.hx, ctx.hz, style)
		return p
	end

	-- Brasero : une tige de basalte, sa vasque et sa braise, hors de la dalle (1,8 stud de vide).
	local function brasero(x: number, haut: number, z: number, eclaire: boolean)
		cylindre(dEclairage, "Tige", 8, 0.6, CFrame.new(x, haut - 1, z) * biblio.DEBOUT, BASALTE, Enum.Material.Basalt)
		cylindre(
			dEclairage,
			"Vasque",
			0.8,
			2,
			CFrame.new(x, haut + 3.2, z) * biblio.DEBOUT,
			ROUILLE,
			Enum.Material.Rock
		)
		local braise = boule(dEclairage, "Braise", 1.1, x, haut + 3.8, z, LUEUR, Enum.Material.Neon)
		braise.CastShadow = false
		if eclaire then
			lumiere(braise, LUEUR, 18, 1.2)
			local feu = Instance.new("Fire")
			feu.Size = 2
			feu.Heat = 5
			feu.Color = LUEUR
			feu.SecondaryColor = Palette.lueur[2]
			feu.Parent = braise
		end
	end

	-- Checkpoint : zone de repos large, sans obstacle, socle de basalte à gradins, braseros aux coins.
	local braseros = {}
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
			Enum.Material.Slate
		)
		contour(p, if ctx.final then OR else accent, 0.12)
		local marque = fantome(bloc(p, `Marque{numero}`, 4, 0.05, 4, x, haut + 0.05, z, LUEUR, Enum.Material.Neon))
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(30, 20, 20), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then ctx.nom else `{numero} · {ctx.nom}`, accent, 6, 300)
		for k, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			-- Posés après le chemin, là où ils ne frôlent aucune autre pièce.
			table.insert(
				braseros,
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
				nuance(BASALTE:Lerp(ROUILLE, 0.15 * k), 0.05),
				Enum.Material.Basalt
			)
		end
		local frise = piece(
			dDessous,
			"Frise",
			h * 2 * 0.83,
			0.5,
			h * 2 * 0.83,
			CFrame.new(x, haut - 1.4 - 1.2 - 1.5, z),
			accent,
			Enum.Material.Neon
		)
		frise.CastShadow = false
		return p
	end

	---------------------------------------------------------------------------------------------------------------
	-- Les obstacles (Etages.luau : taille, poser, réglages du saut).
	local nb = { E = 0, L = 0, F = 0, G = 0, A = 0, O = 0, R = 0, K = 0 }
	local geysers = {} -- dessus des pièces à geyser : rien ne doit les surplomber à portée du jet
	local hautGeyser = 0 -- dessus de la dernière pièce à geyser (la suivante, J, est 11 studs plus haut)

	-- Une boule de feu tirée en travers de la dalle `p` : elle part d'un éperon de basalte d'un côté, passe 2,5 studs
	-- au-dessus du milieu de la dalle et retombe sur un pilier de l'autre côté.
	local function poserBoule(_piece, ctx, cote: number, periode: number, decalage: number)
		nb.F += 1
		local c = Vector3.new(ctx.x, ctx.haut, ctx.z)
		local tr = ctx.travers * cote
		local large = ctx.large or math.max(ctx.hx, ctx.hz)
		local depart = c + tr * (large + 9) + Vector3.new(0, 8.5, 0)
		local arrivee = c - tr * (large + 7) + Vector3.new(0, -6.4, 0)
		local plat = Vector3.new(arrivee.X - depart.X, 0, arrivee.Z - depart.Z)
		local u = ((c.X - depart.X) * plat.X + (c.Z - depart.Z) * plat.Z) / (plat.X * plat.X + plat.Z * plat.Z)
		local corde = depart.Y + (arrivee.Y - depart.Y) * u
		local hauteurArc = math.clamp((ctx.haut + 2.5 - corde) / (4 * u * (1 - u)), 1, 60)
		local pied = depart - Vector3.new(0, 2.5, 0)
		local pose = CFrame.lookAt(pied, Vector3.new(arrivee.X, pied.Y, arrivee.Z))
		local b = BouleDeFeu.construire(ctx.dossier, pose, {
			variante = if nb.F % 3 == 0 then 2 else 1,
			attributs = {
				Depart = depart,
				Arrivee = arrivee,
				HauteurArc = hauteurArc,
				Periode = periode,
				Decalage = decalage % periode,
			},
		})
		b.Name = "BouleDeFeu"
		-- Le socle (cratère de lancement, marque d'impact) est du décor : traversable.
		local socle = ctx.dossier:FindFirstChild("BouleDeFeuSocle")
		if socle then
			socle.Name = "SocleBouleDeFeu"
			socle.Parent = dDecor
		end
		-- L'éperon qui porte le cratère de lancement, le pilier qui reçoit l'impact.
		local eperon = 26
		cylindre(
			dDessous,
			"Eperon",
			eperon,
			7,
			CFrame.new(pied.X, pied.Y - 0.6 - eperon / 2, pied.Z) * biblio.DEBOUT,
			nuance(BASALTE:Lerp(ROUILLE, 0.2), 0.05),
			Enum.Material.Basalt
		)
		cylindre(
			dDessous,
			"Racine",
			12,
			4,
			CFrame.new(pied.X, pied.Y - 0.6 - eperon - 6, pied.Z) * biblio.DEBOUT,
			nuance(BASALTE, 0.05),
			Enum.Material.Basalt
		)
		cylindre(
			dDessous,
			"PilierImpact",
			14,
			5,
			CFrame.new(arrivee.X, arrivee.Y - 0.4 - 7, arrivee.Z) * biblio.DEBOUT,
			nuance(OBSIDIENNE:Lerp(BASALTE, 0.5), 0.05),
			Enum.Material.Basalt
		)
	end

	-- Radeau de basalte : genre de la pièce (A avance, C de côté, H monte).
	local function radeau(genre: string)
		return {
			taille = function()
				return 4, 4
			end,
			bouge = true,
			monteeMax = if genre == "H" then 0.5 else 1,
			serreFixe = 0.5,
			poser = function(ctx)
				nb.A += 1
				local d = ctx.d
				local deplacement
				if genre == "A" then
					deplacement = ctx.dir * (12 + 4 * d)
				elseif genre == "H" then
					deplacement = Vector3.new(0, 9 + 3 * d, 0)
				else
					deplacement = ctx.exterieur * (12 + 3 * d)
				end
				local periode = 6.5
				local decalage = if ctx.prec.mobile then ctx.prec.phase else (ctx.etape * 1.7 + ctx.indice) % periode
				local x, haut, z = ctx.x, ctx.haut, ctx.z
				local p =
					bloc(ctx.dossier, "Pas", 8, 1.2, 8, x, haut, z, SOUFRE:Lerp(BASALTE, 0.25), Enum.Material.Slate)
				contour(p, accentDe(ctx.etage), 0.1)
				p:SetAttribute("Deplacement", deplacement)
				p:SetAttribute("Periode", periode)
				p:SetAttribute("Decalage", decalage)
				etiqueter(p, "PlateformeMobile")
				-- La croûte sous le radeau (enfant : elle le suit), à 1,2 stud sous lui.
				local croute =
					fantome(bloc(p, "Croute", 6.4, 2, 6.4, x, haut - 2.4, z, Palette.croute, Enum.Material.CrackedLava))
				croute.CastShadow = false
				lumiere(croute, LUEUR, 10, 0.8)
				local emprise = {
					x = x + deplacement.X,
					z = z + deplacement.Z,
					haut = haut + deplacement.Y,
					hx = 4,
					hz = 4,
				}
				return p, emprise, { mobile = true, coule = 0, phase = decalage + periode / 2 }
			end,
		}
	end

	local dernierBloc = { etape = -1, indice = -1, decalage = 0 }
	local derniereLave = { etape = -1, indice = -1 }
	local OBSTACLES = {
		E = {
			taille = function(ctx)
				local h = math.max(3.8 - 0.8 * ctx.d, 3.1)
				return h, h
			end,
			serreMax = 0.6,
			poser = function(ctx)
				nb.E += 1
				local h = ctx.hx
				local p = RocheEffondrable.construire(ctx.dossier, CFrame.new(ctx.x, ctx.haut, ctx.z), {
					taille = h / 4,
					variante = 1, -- la variante 2 est un disque couché : penchée pour le contrôle
					attributs = { DelaiRetour = 4 },
				})
				contour(p, accentDe(ctx.etage), 0.07)
				return p
			end,
		},
		L = {
			-- Pierre de gué : sa nappe de lave (1 stud de plus de chaque côté) dort 0,6 stud sous elle et monte de 8
			-- studs en rythme ; les pierres d'un même gué montent en vague.
			taille = function(ctx)
				local h = math.max(3.4 - 0.8 * ctx.d, 2.8)
				return h, h
			end,
			monteeMax = 0,
			serreMax = 0.62,
			poser = function(ctx)
				local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
				local suite = derniereLave.etape == ctx.etape and derniereLave.indice == ctx.indice - 1
				if not suite then
					nb.L += 1
				end
				derniereLave = { etape = ctx.etape, indice = ctx.indice }
				local h = ctx.hx
				local p = bloc(
					ctx.dossier,
					"Pas",
					h * 2,
					1.2,
					h * 2,
					x,
					haut,
					z,
					nuance(BASALTE:Lerp(CENDRE, 0.4), 0.05),
					Enum.Material.Basalt
				)
				contour(p, accentDe(ctx.etage), 0.07)
				local periode = 8 - 2 * d
				local vague = if d > 0.4 then 0.6 + 0.6 * d else 0
				local nappe = LaveMontante.construire(ctx.dossier, CFrame.new(x, haut - 0.6, z), {
					taille = math.max((h * 2 + 2) / 24, 0.5), -- TAILLE_MIN du kit
					variante = if (ctx.indice + nb.L) % 3 == 0 then 2 else 1,
					attributs = {
						Periode = periode,
						Decalage = (nb.L * 2.3 + ctx.indice * vague) % periode,
					},
				})
				-- Une zone qui tue, pas un bord : le contrôle des bords ne la prend pas pour un sol traversable.
				etiqueter(nappe, "Mortel")
				for _, enfant in nappe:GetDescendants() do
					if enfant:IsA("BasePart") then
						etiqueter(enfant, "Mortel")
					end
				end
				return p
			end,
		},
		F = {
			aligne = true, -- la boule balaie la dalle en travers : la pièce suivante part tout droit
			poser = function(ctx)
				local p = dalle(ctx)
				local periode = 4 - 0.8 * ctx.d
				poserBoule(p, ctx, if nb.F % 2 == 0 then 1 else -1, periode, nb.F * 1.1 + ctx.indice * 0.7)
				return p
			end,
		},
		X = {
			-- Deux boules, une de chaque côté, à une demi-période l'une de l'autre : assez pour passer entre elles.
			aligne = true,
			poser = function(ctx)
				local p = dalle(ctx)
				local deca = nb.F * 1.1 + ctx.indice * 0.7
				poserBoule(p, ctx, 1, 4, deca)
				poserBoule(p, ctx, -1, 4, deca + 2)
				return p
			end,
		},
		G = {
			-- Le geyser, sur une large dalle de plain-pied ; la pièce suivante (J) est hors de portée sans le jet.
			taille = function()
				return 5, 5
			end,
			monteeMax = 0,
			poser = function(ctx)
				nb.G += 1
				local p = dalle(ctx, "carrefour")
				local colonne = Geyser.construire(ctx.dossier, CFrame.new(ctx.x, ctx.haut, ctx.z), {
					taille = 0.6,
					variante = 1, -- la variante soufre a des cristaux hauts qu'on traverserait
					attributs = {
						Periode = 4 - 0.6 * ctx.d,
						Decalage = (nb.G * 1.3) % 3,
					},
				})
				-- Les dépôts serrés contre la bouche (solide) la prolongeraient sans porter : solides eux aussi (moins
				-- de 0,4 stud de haut, on les enjambe).
				for _, enfant in colonne:GetChildren() do
					if enfant:IsA("BasePart") and (enfant.Name == "Depot" or enfant.Name == "Soufre") then
						enfant.CanCollide = true
					end
				end
				hautGeyser = ctx.haut
				table.insert(geysers, { x = ctx.x, z = ctx.z, haut = ctx.haut })
				return p
			end,
		},
		J = {
			-- L'arrivée du jet : 11 studs au-dessus du geyser (le double saut n'en monte que 9).
			serreMax = 0.5,
			hauteur = function()
				return hautGeyser + 11
			end,
			poser = function(ctx)
				return dalle(ctx, "carrefour")
			end,
		},
		A = radeau("A"),
		C = radeau("C"),
		H = radeau("H"),
		K = {
			-- Radeau de ponce (Coulant) : il s'enfonce sous le joueur, remonte quand il est parti. Ses fissures (enfants)
			-- le suivent ; le rocher qui le porte attend plus bas, sous sa course.
			taille = function()
				return 4, 4
			end,
			bouge = true,
			monteeMax = 0,
			serreMax = 0.5,
			poser = function(ctx)
				nb.K += 1
				local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
				local profondeur = 3 + 1 * d
				local p = bloc(
					ctx.dossier,
					"Pas",
					8,
					1.2,
					8,
					x,
					haut,
					z,
					nuance(CENDRE:Lerp(SOUFRE, 0.15), 0.05),
					Enum.Material.Sand
				)
				contour(p, accentDe(ctx.etage), 0.07)
				p:SetAttribute("Profondeur", profondeur)
				p:SetAttribute("VitesseEnfoncement", 1.5 + 2.5 * d)
				p:SetAttribute("VitesseRemontee", 3)
				etiqueter(p, "Coulant")
				for q = 0, 1 do
					local fente = piece(
						p,
						"Fissure",
						entre(3, 5.5),
						0.05,
						0.35,
						CFrame.new(x + entre(-1.5, 1.5), haut + 0.03, z + entre(-1.5, 1.5))
							* CFrame.Angles(0, q * 1.4 + entre(0, 0.8), 0),
						LUEUR,
						Enum.Material.Neon
					)
					fantome(fente)
					fente.CastShadow = false
				end
				dessous(x, haut - 1.2 - profondeur, z, 4, 4, ctx.style)
				return p, nil, { mobile = false, coule = profondeur, phase = 0 }
			end,
		},
		O = {
			taille = function()
				return 2.6, 2.6
			end,
			serreMax = 0.62,
			poser = function(ctx)
				nb.O += 1
				local x, haut, z = ctx.x, ctx.haut, ctx.z
				local p = bloc(
					ctx.dossier,
					"Pas",
					5.2,
					1.2,
					5.2,
					x,
					haut,
					z,
					SOUFRE:Lerp(OBSIDIENNE, 0.35),
					Enum.Material.Glass
				)
				p.Transparency = 0.1
				contour(p, SOUFRE, 0.08)
				local periode = 4.2 - 0.2 * ctx.d
				local suite = dernierBloc.etape == ctx.etape and dernierBloc.indice == ctx.indice - 1
				local decalage = if suite then dernierBloc.decalage + 1.3 else (ctx.etape * 0.9) % periode
				dernierBloc = { etape = ctx.etape, indice = ctx.indice, decalage = decalage }
				p:SetAttribute("Periode", periode)
				p:SetAttribute("DureeAbsence", 1.2)
				p:SetAttribute("Decalage", decalage % periode)
				etiqueter(p, "BlocRythme")
				dessous(x, haut - 1.2, z, 2.6, 2.6, ctx.style)
				return p
			end,
		},
		R = {
			-- Roue de basalte couchée : une poutre qui tourne sur son axe.
			taille = function()
				return 11, 2.6
			end,
			monteeMax = 0.5,
			serreFixe = 0.45,
			aligne = true, -- elle balaie un disque : on y arrive dans l'axe, et on en repart tout droit
			poser = function(ctx)
				nb.R += 1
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
					SOUFRE:Lerp(ROUILLE, 0.3),
					Enum.Material.Slate
				)
				contour(p, accentDe(ctx.etage), 0.09)
				p:SetAttribute("Vitesse", (if nb.R % 2 == 0 then -1 else 1) * (34 + 20 * d))
				p:SetAttribute("Decalage", 0)
				etiqueter(p, "Helice")
				local moyeu = cylindre(
					p,
					"Moyeu",
					0.3,
					3,
					CFrame.new(x, haut + 0.15, z) * biblio.DEBOUT,
					BASALTE,
					Enum.Material.Basalt
				)
				moyeu.CanCollide = false
				local axe = if ctx.axe == "X" then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1)
				for _, s in { -1, 1 } do
					local bout = Vector3.new(x, 0, z) + axe * (s * 10)
					local bx = if ctx.axe == "X" then 2 else 2 * ctx.hx
					local bz = if ctx.axe == "X" then 2 * ctx.hz else 2
					fantome(bloc(p, "Braise", bx, 0.05, bz, bout.X, haut + 0.05, bout.Z, LUEUR, Enum.Material.Neon))
				end
				-- L'axe descend dans le vide (court dans les formes empilées : la spire du dessous n'est pas loin).
				local empile = ctx.forme == "spirale" or ctx.forme == "tour"
				local longAxe = if empile then 6 else 16
				cylindre(
					dDessous,
					"Axe",
					longAxe,
					2.2,
					CFrame.new(x, haut - 2.4 - longAxe / 2, z) * biblio.DEBOUT,
					BASALTE,
					Enum.Material.Basalt
				)
				return p
			end,
		},
	}

	---------------------------------------------------------------------------------------------------------------
	-- Le chemin : neuf étages, 24 étapes (Mondes.obtenir("volcan").nbEtapes).
	-- Vague 2c : les étages font le tour du cône en montant (vue d'en haut : un anneau, sud, est, nord, ouest, puis
	-- deux étages qui tournent autour du cône lui-même, au milieu de l'anneau, vers le cratère : QA en jeu du 2026-12-18,
	-- ils le traversaient et le cône n'avait plus de place), et chaque étage long tourne :
	-- serpentin (plan « S ») dont les tronçons vont et viennent en travers de l'anneau et qui avance le long de lui, Z de
	-- la bifurcation, U de l'ouest. X et N (nord, +Z) : directions des caps.
	local X, N = Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)
	local ETAGES = {
		{
			forme = "ilots",
			cap = N,
			-- Serpentin vers +X (nord, est, sud, est…) aux tronçons de côté inégaux, qui finit par un tronçon court
			-- vers l'est : la file qui entre dans l'étage 2 reste sous les 200 studs (relecture du 2026-12-18).
			plan = { 50, -90, 120, -90, 120, 90, 120, 90, 90, -90, 120, -90, 120, 90, 130, 90, 60 },
			largeur = 28,
			pas = 26,
			relief = 3,
			montee = 8,
			etapes = {
				{ nom = "Le rivage", recette = "ddEdd", d = 0.05 },
				{ nom = "Bains de lave", recette = "ddLLdd", d = 0.1 },
				{ nom = "Roches fragiles", recette = "dEdLLdEd", d = 0.16 },
			},
		},
		{
			forme = "couloir",
			cap = X,
			-- Serpentin vers le nord dont le dernier tronçon, court, part vers l'ouest : les épingles partent d'un virage.
			plan = { 130, 90, 120, 90, 70, -90, 120, -90, 125, 90, 120, 90, 55, -90, 95, 90, 50 },
			montee = 10,
			etapes = {
				{ nom = "Premières braises", recette = "ddFdd", d = 0.2 },
				{ nom = "Radeaux de basalte", recette = "dAddFdAd", d = 0.24 },
				{ nom = "La ponce qui coule", recette = "ddKddKdd", d = 0.28 },
			},
		},
		{
			forme = "epingles",
			cap = N,
			largeur = 62,
			branches = 5,
			ecart = 30,
			sens = 1, -- les branches s'empilent vers le cône
			montee = 48,
			etapes = {
				{ nom = "Jets de vapeur", recette = "ddGJdd", d = 0.3 },
				{ nom = "Obsidienne", recette = "dOddOOdEd", d = 0.34 },
			},
		},
		{
			forme = "bifurcation",
			cap = -X,
			plan = { 205, -90, 60, 90, 130, 90, 60 }, -- ouest (la fourche), nord, ouest, sud (court : la spirale part d'un virage)
			corde = 155, -- la fin du chemin sûr et la sortie de la jonction, alignées, restent sous 200 studs (critère 17)
			ampleur = 50,
			sens = -1, -- le chemin sûr contourne côté mer
			montee = 10,
			risque = "FOLLOXO",
			etapes = {
				{ nom = "Le crâne du dragon", recette = "dEddOd", d = 0.38 },
				{ nom = "Le champ de geysers", recette = "dGJdLLdFd", d = 0.42 },
			},
		},
		{
			forme = "spirale",
			role = "PassageMarquant",
			rayon = 36,
			tours = 3,
			sens = 1, -- la cheminée est du côté du cône
			montee = 96, -- 32 studs par tour : une nappe de garde tient entre deux spires
			etapes = {
				{ nom = "La cheminée de magma", recette = "ddRdd", d = 0.45 },
				{ nom = "Le cœur du volcan", recette = "dOdOOdEd", d = 0.5 },
				{ nom = "Le souffle", recette = "dEdOOdRdEd", d = 0.54 },
			},
		},
		{
			forme = "couloir",
			cap = -X,
			plan = { 130, 90, 130, 90, 130, -90, 90 }, -- ouest, sud, est, sud (court) : vers l'orgue
			montee = 18,
			etapes = {
				{ nom = "Sous la coulée", recette = "dHddLLdFd", d = 0.58 },
				{ nom = "Pluie de feu", recette = "dXdAdXdEd", d = 0.62 },
				{ nom = "Marée de lave", recette = "dLLdKdGJdCd", d = 0.66 },
			},
		},
		{
			forme = "tour",
			cap = X,
			approche = 34,
			rayon = 15,
			tours = 2.25,
			sens = 1,
			montee = 80, -- 35 studs par tour (nappes de garde)
			etapes = {
				{ nom = "Les orgues", recette = "dOd", d = 0.68 },
				{ nom = "Le pilier", recette = "dEdOOdEdOd", d = 0.72 },
			},
		},
		{
			forme = "ilots",
			cap = X,
			-- Le tour du cône (vague 2c, QA du 2026-12-18 : « Déplacer E8-E9 ») : de l'orgue, à l'ouest, par le nord et
			-- l'est, de 250 à 80 studs de l'axe, en grands virages (30 à 40 studs de rayon) ; le dernier tronçon, court, file
			-- plein ouest, tangent à la spirale du défi final (rayon 80 autour de l'axe du cône).
			virage = 40,
			rayonVirage = 30,
			plan = { 100, 60, 100, -90, 110, -45, 110, -45, 80, -60, 50 },
			largeur = 26,
			pas = 30,
			relief = 3,
			montee = 12,
			etapes = {
				{ nom = "Les bombes", recette = "dXdAdFdEd", d = 0.75 },
				{ nom = "Lac de feu", recette = "dKdLLdKdHdd", d = 0.78 },
				{ nom = "Les geysers", recette = "dGJdXdOOdEd", d = 0.82 },
			},
		},
		{
			forme = "spirale",
			role = "DefiFinal",
			-- La gueule : on monte autour du cône, à 80 studs de son axe (le cône et le cratère sont centrés sur cette
			-- spirale), jusqu'au bord du cratère. 43 studs par tour : une nappe de garde tient entre deux spires, et le
			-- jet d'un geyser (24,5 studs) n'atteint pas la spire du dessus. Le rayon laisse au sommet du cône (18 studs
			-- en retrait des dalles, que les obstacles alignés sur les axes écartent de la spirale) un cratère.
			rayon = 80,
			tours = 1.5,
			sens = -1, -- dans le sens du tour de l'étage 8
			montee = 64,
			etapes = {
				{ nom = "La gueule du volcan", recette = "dFdOOdEdGJd", d = 0.88 },
				{ nom = "La fournaise", recette = "dXdLLdRdEd", d = 0.93 },
				{ nom = "Le dernier souffle", recette = "dGJdXdOOdLLLdEd", d = 0.98 },
			},
		},
	}
	local ARRIVEE = "Bord du cratère"

	local x0, z0 = CX - 450, CZ - 520
	local res = Etages.construire({
		racine = dChemin,
		monde = ID,
		nomDepart = "Volcan",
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
	local arrivee = res.arrivee

	---------------------------------------------------------------------------------------------------------------
	-- Les pièces du chemin relues sur la carte : rang, checkpoint qui les précède, emprise (course comprise).
	local marches = {} -- boîtes de toutes les pièces où l'on pose les pieds (Pas et Bis)
	local parRang = {}
	local rangsCheckpoints = {}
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
	for _, d in dChemin:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local rang = d.Name:match("^Pas(%d+)$")
		local bis = d.Name:match("^Bis%d+$")
		if not (rang or bis) then
			continue
		end
		local mn, mx = boite(d)
		local m = {
			part = d,
			rang = if rang then tonumber(rang) else nil,
			mn = mn,
			mx = mx,
			x1 = mn.X,
			x2 = mx.X,
			z1 = mn.Z,
			z2 = mx.Z,
			haut = mx.Y,
			hautMax = mx.Y, -- course comprise (radeau qui monte)
		}
		local deplacement = d:GetAttribute("Deplacement")
		if typeof(deplacement) == "Vector3" then
			m.x1, m.x2 = math.min(m.x1, m.x1 + deplacement.X), math.max(m.x2, m.x2 + deplacement.X)
			m.z1, m.z2 = math.min(m.z1, m.z1 + deplacement.Z), math.max(m.z2, m.z2 + deplacement.Z)
			m.hautMax = m.haut + math.max(0, deplacement.Y)
		elseif d:HasTag("Helice") then
			local r = math.sqrt(d.Size.X ^ 2 + d.Size.Z ^ 2) / 2
			local c = d.CFrame.Position
			m.x1, m.x2, m.z1, m.z2 = c.X - r, c.X + r, c.Z - r, c.Z + r
		end
		if bis then
			local f = d.Parent
			while f and f:GetAttribute("Depart") == nil do
				f = f.Parent
			end
			m.rangDepart = f and f:GetAttribute("Depart") or 0
		end
		table.insert(marches, m)
		if m.rang then
			parRang[m.rang] = m
			if d:HasTag("Checkpoint") then
				table.insert(rangsCheckpoints, m.rang)
			end
		end
	end
	table.sort(rangsCheckpoints)
	-- Le rang du dernier checkpoint touché quand on est sur la pièce de rang `r`.
	local function checkpointAvant(r: number): number
		local meilleur = 0
		for _, rc in rangsCheckpoints do
			if rc <= r then
				meilleur = rc
			end
		end
		return meilleur
	end

	-- Le décor se tient à `marge` studs (à plat) de tout le chemin, entre `bas` studs sous ses pièces et `haut` dessus.
	local function loinDe(liste, x: number, y: number, z: number, marge: number, bas: number?, haut: number?): boolean
		for _, e in liste do
			local gx = math.max(0, e.x1 - x, x - e.x2)
			local gz = math.max(0, e.z1 - z, z - e.z2)
			if gx * gx + gz * gz < marge * marge and y > e.haut - (bas or 40) and y < e.hautMax + (haut or 30) then
				return false
			end
		end
		return true
	end
	local function loinDuChemin(x: number, y: number, z: number, marge: number, bas: number?, haut: number?): boolean
		return loinDe(marches, x, y, z, marge, bas, haut)
	end

	---------------------------------------------------------------------------------------------------------------
	-- Nappes de garde : sous une pièce qui surplombe une partie du chemin d'avant le dernier checkpoint touché, une nappe
	-- de lave (« Mortel ») attrape la chute et renvoie au checkpoint, au lieu de laisser le joueur sur l'étage déjà
	-- franchi. Elle couvre la pièce et la moitié des vides vers ses voisines, 3 studs sous la plus basse des trois,
	-- et reste à SAUT_LIBRE studs au-dessus de tout ce qu'elle couvre (un double saut d'en dessous ne l'atteint pas ;
	-- GEYSER_LIBRE au-dessus d'un geyser).
	local SAUT_LIBRE = Physique.HAUTEUR_DOUBLE + 5 + 0.6 -- envol du double saut, le corps, du jeu
	local GEYSER_LIBRE = 24.5 + 5 + 1 -- levée du jet du geyser (verifier-mondes), le corps, du jeu
	local gardes, sansGarde = 0, {}
	local dGarde = dossier("Gardes", dLave)
	for _, p in marches do
		local r = p.rang or p.rangDepart
		local cp = checkpointAvant(r)
		local menace = false
		for _, q in marches do
			local rq = q.rang or q.rangDepart
			if rq < cp and p.haut - q.hautMax > 6 then
				local gx = math.max(0, q.x1 - p.x2, p.x1 - q.x2)
				local gz = math.max(0, q.z1 - p.z2, p.z1 - q.z2)
				if gx * gx + gz * gz < 12 * 12 then
					menace = true
					break
				end
			end
		end
		if not menace then
			continue
		end
		-- L'emprise : la pièce et la moitié des vides vers ses voisines du chemin.
		local x1, x2, z1, z2, bas = p.x1, p.x2, p.z1, p.z2, p.haut
		for _, dv in { -1, 1 } do
			local v = p.rang and parRang[p.rang + dv]
			if v then
				local mx, mz = ((v.x1 + v.x2) / 2 + (p.x1 + p.x2) / 2) / 2, ((v.z1 + v.z2) / 2 + (p.z1 + p.z2) / 2) / 2
				x1, x2, z1, z2 = math.min(x1, mx), math.max(x2, mx), math.min(z1, mz), math.max(z2, mz)
				bas = math.min(bas, v.haut)
			end
		end
		x1, x2, z1, z2 = x1 - 2.5, x2 + 2.5, z1 - 2.5, z2 + 2.5
		local dessus = bas - 3
		local ok = true
		for _, q in marches do
			local gx = math.max(0, q.x1 - x2, x1 - q.x2)
			local gz = math.max(0, q.z1 - z2, z1 - q.z2)
			if gx * gx + gz * gz < 1 and q.haut < dessus + 2.5 and q.hautMax + SAUT_LIBRE > dessus - 0.6 then
				ok = false
				break
			end
		end
		for _, g in geysers do
			if
				g.x > x1 - 3
				and g.x < x2 + 3
				and g.z > z1 - 3
				and g.z < z2 + 3
				and g.haut + GEYSER_LIBRE > dessus - 0.6
			then
				ok = false
			end
		end
		if ok then
			gardes += 1
			local nappe = laveMortelle(dGarde, "Garde", x1, x2, z1, z2, dessus, 0.6, LAVE)
			nappe.Transparency = 0.15
		else
			table.insert(sansGarde, p.part.Name)
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le décor propre à chaque forme d'étage.
	local function inerte(modele)
		for _, d in modele:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
			end
		end
		return modele
	end
	local centresFormes = {} -- piliers, cheminée, tour : le cône s'en écarte aussi

	local function decorEtage(info)
		local f = info.forme
		local accent = accentDe(info.numero)
		if f == "spirale" and info.params.role ~= "PassageMarquant" then
			return -- la gueule (défi final) : son décor est le cône et le cratère, posés plus bas
		elseif f == "spirale" then
			-- LA CHEMINÉE DE MAGMA (passage marquant) : un puits de basalte fendu de lueurs, autour d'une colonne de
			-- magma qui monte du fond ; on y grimpe en spirale sur des consoles. Deux brèches où le chemin entre et sort.
			local m = Instance.new("Model")
			m.Name = "PassageMarquant_ChemineeDeMagma"
			m.Parent = dFormes
			local c = info.centre
			local rayonMur = info.rayon + 16
			local bas, haut = MER - 2, info.haut + 24
			table.insert(centresFormes, { x = c.X, z = c.Z, rayon = rayonMur + 4, haut = haut })
			local bandes = math.ceil((haut - bas) / 18)
			local secteurs = 36
			for k = 0, secteurs - 1 do
				local a = (k + 0.5) / secteurs * 2 * math.pi
				local px, pz = c.X + math.cos(a) * rayonMur, c.Z + math.sin(a) * rayonMur
				for b = 0, bandes - 1 do
					local hb = (haut - bas) / bandes
					local y = bas + (b + 0.5) * hb
					if loinDuChemin(px, y, pz, 8, hb / 2 + 3.2, hb / 2 + 8) then
						piece(
							m,
							"Paroi",
							2 * math.pi * rayonMur / secteurs + 1.2,
							hb + 0.6,
							4,
							CFrame.lookAt(Vector3.new(px, y, pz), Vector3.new(c.X, y, c.Z))
								* CFrame.Angles(0, 0, entre(-0.02, 0.02)),
							nuance(BASALTE:Lerp(if (k + b) % 3 == 0 then ROUILLE else OBSIDIENNE, 0.3), 0.06),
							if (k + b) % 2 == 0 then Enum.Material.Basalt else Enum.Material.Rock
						)
						if math.random() < 0.18 then
							local fente = piece(
								m,
								"Fissure",
								entre(0.5, 1),
								hb * entre(0.4, 0.9),
								0.4,
								CFrame.lookAt(Vector3.new(px, y, pz), Vector3.new(c.X, y, c.Z))
									* CFrame.new(entre(-2, 2), 0, -2.2)
									* CFrame.Angles(0, 0, entre(-0.4, 0.4)),
								LUEUR,
								Enum.Material.Neon
							)
							fente.CastShadow = false
						end
					end
				end
			end
			-- La colonne de magma : de la lave qui tue (hors de portée du chemin), dans une gaine de basalte ajourée.
			local colonne = cylindre(
				dLave,
				"ColonneDeMagma",
				info.haut + 6 - MER,
				16,
				CFrame.new(c.X, (info.haut + 6 + MER) / 2, c.Z) * biblio.DEBOUT,
				LAVE,
				Enum.Material.Neon
			)
			colonne.CanTouch = true
			colonne.CastShadow = false
			etiqueter(colonne, "Mortel")
			lumiere(colonne, Palette.lave[2], 60, 2)
			for k = 1, math.floor((info.haut - MER) / 14) do
				local y = MER + k * 14
				for q = 0, 5 do
					local a = q * math.pi / 3 + k * 0.4
					piece(
						m,
						"Gaine",
						6,
						entre(4, 8),
						2,
						CFrame.new(c.X + math.cos(a) * 9, y, c.Z + math.sin(a) * 9)
							* CFrame.Angles(0, -a + math.pi / 2, 0),
						nuance(Palette.croute, 0.1),
						Enum.Material.CrackedLava
					)
				end
			end
			local bouillon = Instance.new("ParticleEmitter")
			bouillon.Name = "Braises"
			bouillon.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			bouillon.Color = ColorSequence.new(LUEUR)
			bouillon.Size = NumberSequence.new(0.6, 0)
			bouillon.Rate = 25
			bouillon.Lifetime = NumberRange.new(3, 6)
			bouillon.Speed = NumberRange.new(8, 16)
			bouillon.SpreadAngle = Vector2.new(25, 25)
			bouillon.EmissionDirection = Enum.NormalId.Top
			local sommet = piece(m, "Sommet", 14, 1, 14, CFrame.new(c.X, info.haut + 7, c.Z), LUEUR, Enum.Material.Neon)
			sommet.Transparency = 1
			bouillon.Parent = sommet
			local fumee = Instance.new("ParticleEmitter")
			fumee.Name = "Fumee"
			fumee.Texture = "rbxasset://textures/particles/smoke_main.dds"
			fumee.Color = ColorSequence.new(Color3.fromRGB(70, 60, 58), Color3.fromRGB(40, 34, 34))
			fumee.Size = NumberSequence.new(14, 40)
			fumee.Transparency = NumberSequence.new(0.5, 1)
			fumee.Lifetime = NumberRange.new(8, 12)
			fumee.Rate = 3
			fumee.Speed = NumberRange.new(6, 10)
			fumee.SpreadAngle = Vector2.new(12, 12)
			fumee.EmissionDirection = Enum.NormalId.Top
			local bouche = piece(m, "Bouche", 30, 1, 30, CFrame.new(c.X, haut + 2, c.Z), BASALTE, Enum.Material.Basalt)
			bouche.Transparency = 1
			fumee.Parent = bouche
		elseif f == "tour" then
			-- L'ORGUE BASALTIQUE : un faisceau de colonnes hexagonales au milieu de la tour, braseros au sommet.
			local m = Instance.new("Model")
			m.Name = `OrgueBasaltique{info.numero}`
			m.Parent = dFormes
			local c = info.centre
			local rayon = info.rayon - 3.6 * 1.45 - 1.8
			table.insert(centresFormes, { x = c.X, z = c.Z, rayon = info.rayon + 8, haut = info.haut + 6 })
			local fut = rayon * 0.62
			for q = 0, 6 do
				local cx, cz = c.X, c.Z
				if q > 0 then
					local a = q * math.pi / 3 + 0.3
					cx, cz = c.X + math.cos(a) * (rayon - fut / 2), c.Z + math.sin(a) * (rayon - fut / 2)
				end
				local sommet = info.haut + 4 - (if q == 0 then 0 else entre(4, 26))
				local h = sommet - (MER - 2)
				local col = cylindre(
					m,
					"Colonne",
					h,
					fut,
					CFrame.new(cx, MER - 2 + h / 2, cz) * biblio.DEBOUT * CFrame.Angles(q * 0.5, 0, 0),
					nuance(BASALTE:Lerp(OBSIDIENNE, entre(0, 0.6)), 0.05),
					Enum.Material.Basalt
				)
				col.CastShadow = q % 2 == 0
				cylindre(
					m,
					"Chapiteau",
					0.8,
					fut + 0.3,
					CFrame.new(cx, sommet - 0.4, cz) * biblio.DEBOUT,
					accent:Lerp(BASALTE, 0.6),
					Enum.Material.Slate
				)
			end
			local braise = boule(m, "Braise", 2.4, c.X, info.haut + 5.6, c.Z, LUEUR, Enum.Material.Neon)
			braise.CastShadow = false
			lumiere(braise, LUEUR, 30, 1.6)
		elseif f == "epingles" then
			-- Les lacets : une aiguille de basalte monte de la mer au centre de chaque épingle (là où il n'y a pas de
			-- dalle), une fumerolle ou des cristaux à son sommet.
			local m = Instance.new("Model")
			m.Name = `Lacets{info.numero}`
			m.Parent = dFormes
			local pts = info.pieces
			for k = 2, #pts - 1 do
				local a, b, c = pts[k - 1], pts[k], pts[k + 1]
				local u1 = Vector3.new(b.x - a.x, 0, b.z - a.z)
				local u2 = Vector3.new(c.x - b.x, 0, c.z - b.z)
				if u1.Magnitude > 0 and u2.Magnitude > 0 and u1.Unit:Dot(u2.Unit) < -0.2 then
					local cx, cz, cy = (a.x + c.x) / 2, (a.z + c.z) / 2, b.haut - 8
					if loinDuChemin(cx, cy, cz, 4, 30, 10) then
						local h = cy - MER + 2
						cylindre(
							m,
							"Aiguille",
							h,
							entre(5, 7),
							CFrame.new(cx, cy - h / 2, cz) * biblio.DEBOUT * CFrame.Angles(entre(0, 6), 0, 0),
							nuance(BASALTE:Lerp(ROUILLE, entre(0, 0.4)), 0.06),
							Enum.Material.Basalt
						)
						poserDecor(
							if math.random() < 0.5 then "Fumerolle" else "CristauxSoufre",
							m,
							CFrame.new(cx, cy, cz) * CFrame.Angles(0, entre(0, 6.28), 0),
							entre(0.6, 0.8)
						)
					end
				end
			end
		elseif f == "bifurcation" then
			-- LE CRÂNE DU DRAGON : un crâne géant sur un socle de basalte, dans la boucle du chemin sûr ; le chemin
			-- risqué passe à ses dents.
			local pts = info.pieces
			local cx, cz, n = 0, 0, 0
			for _, e in pts do
				cx += e.x
				cz += e.z
				n += 1
			end
			cx, cz = cx / n, cz / n
			local mx, mz, loin = cx, cz, -1
			for _, e in pts do
				local dd = (e.x - cx) ^ 2 + (e.z - cz) ^ 2
				if dd > loin then
					loin, mx, mz = dd, e.x, e.z
				end
			end
			local sx, sz = (mx + cx) / 2, (mz + cz) / 2
			local m = Instance.new("Model")
			m.Name = "CraneDuDragon"
			m.Parent = dFormes
			local dessusSocle = info.bas - 16
			cylindre(
				m,
				"Socle",
				dessusSocle - MER + 2,
				24,
				CFrame.new(sx, (dessusSocle + MER - 2) / 2, sz) * biblio.DEBOUT,
				nuance(BASALTE:Lerp(ROUILLE, 0.2), 0.05),
				Enum.Material.Basalt
			)
			poserDecor("OsGeants", m, CFrame.new(sx, dessusSocle, sz) * CFrame.Angles(0, math.pi / 2, 0), 2, 2)
			for k = 1, 3 do
				local a = k * 2.1
				poserDecor(
					"ArbreCalcine",
					m,
					CFrame.new(sx + math.cos(a) * 9, dessusSocle, sz + math.sin(a) * 9) * CFrame.Angles(0, a, 0),
					entre(0.8, 1.1)
				)
			end
		elseif f == "couloir" and info.numero > 2 then
			-- SOUS LA COULÉE : un aqueduc de basalte porte une rivière de lave au-dessus du couloir, assez haut pour
			-- qu'aucun saut ne l'atteigne ; elle tombe en cascade dans la mer, loin du chemin.
			local pts = info.pieces
			local mi = pts[math.floor(#pts / 2)]
			local avant, apres = pts[math.floor(#pts / 2) - 2], pts[math.floor(#pts / 2) + 2]
			local dir = Vector3.new(apres.x - avant.x, 0, apres.z - avant.z).Unit
			local tr = Vector3.new(-dir.Z, 0, dir.X)
			local plusHaut = -math.huge
			for _, e in pts do
				if math.abs((e.x - mi.x) * dir.X + (e.z - mi.z) * dir.Z) < 20 then
					plusHaut = math.max(plusHaut, e.haut)
				end
			end
			local y = plusHaut + SAUT_LIBRE + 3 -- dessous du canal
			local m = Instance.new("Model")
			m.Name = "AqueducDeLave"
			m.Parent = dFormes
			local portee = 70
			local centre = Vector3.new(mi.x, y, mi.z)
			local rot = CFrame.lookAt(Vector3.zero, tr).Rotation
			piece(
				m,
				"Canal",
				10,
				3,
				portee,
				CFrame.new(centre + Vector3.new(0, 1.5, 0)) * rot,
				BASALTE,
				Enum.Material.Basalt
			)
			for _, s in { -1, 1 } do
				piece(
					m,
					"Rebord",
					1.2,
					2.4,
					portee,
					CFrame.new(centre + Vector3.new(0, 4.2, 0) + dir * (s * 4.4)) * rot,
					nuance(ROUILLE, 0.05),
					Enum.Material.Rock
				)
				local pile = centre + tr * (s * (portee / 2 - 6))
				if loinDuChemin(pile.X, y - 20, pile.Z, 9, 60, 40) then
					local h = y - MER + 2
					piece(
						m,
						"Pile",
						8,
						h,
						8,
						CFrame.new(pile.X, y - h / 2, pile.Z) * rot,
						nuance(BASALTE:Lerp(OBSIDIENNE, 0.3), 0.05),
						Enum.Material.Basalt
					)
				end
			end
			local riviere = laveMortelle(dLave, "RiviereDeLave", -4, 4, -portee / 2, portee / 2, 0, 1, LAVE)
			riviere.CFrame = CFrame.new(centre + Vector3.new(0, 3.4, 0)) * rot
			lumiere(riviere, Palette.lave[2], 40, 1.6)
			-- La cascade, au bout de l'aqueduc côté extérieur (là où le chemin n'est pas).
			for _, s in { -1, 1 } do
				local bout = centre + tr * (s * portee / 2)
				if loinDuChemin(bout.X, (y + MER) / 2, bout.Z, 12, y - MER, 40) then
					local chute = laveMortelle(dLave, "Cascade", -3.5, 3.5, -0.6, 0.6, 0, y - MER + 4, LAVE)
					chute.CFrame = CFrame.new(bout.X, (y + 4 + MER) / 2, bout.Z) * rot
					break
				end
			end
		elseif f == "couloir" then
			-- LA COULÉE FIGÉE : des coulées refroidies et des arbres calcinés de part et d'autre, sur la mer.
			for _, e in info.pieces do
				if math.random() < 0.18 then
					local cote = if math.random() < 0.5 then 1 else -1
					local x, z = e.x + entre(18, 30) * cote * 0.3, e.z + entre(18, 30) * cote
					if loinDuChemin(x, MER, z, 14, 60, 40) then
						poserDecor(
							choisir({ "CouleeFigee", "ArbreCalcine", "Scories" }),
							dAlentours,
							CFrame.new(x, MER + 0.4, z) * CFrame.Angles(0, entre(0, 6.28), 0),
							entre(1, 1.6)
						)
					end
				end
			end
		end
	end
	for _, info in res.etages do
		decorEtage(info)
	end

	---------------------------------------------------------------------------------------------------------------
	-- Les braseros des balises, là où ils ne frôlent aucune autre pièce.
	for _, b in braseros do
		local voisins = 0
		for _, e in marches do
			local gx = math.max(0, e.x1 - b.x, b.x - e.x2)
			local gz = math.max(0, e.z1 - b.z, b.z - e.z2)
			if gx * gx + gz * gz < 2.6 * 2.6 and math.abs(e.haut - b.haut) < 14 then
				voisins += 1
			end
		end
		if voisins <= 1 then -- sa balise seulement
			brasero(b.x, b.haut, b.z, b.eclaire)
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le cratère, au sommet du cône, centré sur la spirale du défi final (vague 2c : le chemin tourne autour du cône au
	-- lieu de traverser l'anneau) : un anneau de remparts, un lac de lave, une cheminée, le panache. L'arrivée (fin du
	-- jeu), au bout de la spirale, domine le cratère : les remparts finissent quelques studs sous elle ; au-dessus du
	-- lac, la bannière de fin, tournée vers elle.
	local gueule = res.etages[#res.etages]
	assert(gueule.forme == "spirale" and gueule.centre, "le défi final du Volcan tourne autour du cône (spirale)")
	local C = Vector3.new(gueule.centre.X, 0, gueule.centre.Z)
	local xa, za, ya = arrivee.x, arrivee.z, arrivee.haut
	local versCratere = (C - Vector3.new(xa, 0, za)).Unit
	-- Les remparts (10 studs de large, 9 d'épaisseur, 36 de haut) sont centrés 11 studs en deçà des boîtes des pièces du
	-- chemin à leur hauteur (course des hélices et des plateformes comprise) : bord à bord, 6,3 studs au moins de ces
	-- boîtes (coins du rempart compris), soit, sur la carte de la vague 2c, 8 studs de la pointe d'une hélice et 10 d'une
	-- pièce fixe.
	local hautAnneau = ya - 5
	local fondCratere = ya - 14
	local RAYON_CRATERE = math.huge
	for _, e in marches do
		if e.hautMax > hautAnneau - 40 then
			local gx = math.max(0, e.x1 - C.X, C.X - e.x2)
			local gz = math.max(0, e.z1 - C.Z, C.Z - e.z2)
			RAYON_CRATERE = math.min(RAYON_CRATERE, math.sqrt(gx * gx + gz * gz) - 6 - 5)
		end
	end
	local demiLac = (RAYON_CRATERE - 5) / math.sqrt(2) -- le lac (carré) tient dans l'anneau
	local lac = laveMortelle(
		dLave,
		"LacDuCratere",
		C.X - demiLac,
		C.X + demiLac,
		C.Z - demiLac,
		C.Z + demiLac,
		fondCratere,
		2,
		LAVE
	)
	lumiere(lac, Palette.lave[2], 70, 2.2)
	local nbRemparts = math.floor(2 * math.pi * RAYON_CRATERE / 8)
	local remparts = {} -- rendus solides à la fin, sous leur peau mortelle
	for q = 0, nbRemparts - 1 do
		local a = q / nbRemparts * 2 * math.pi
		local px, pz = C.X + math.cos(a) * RAYON_CRATERE, C.Z + math.sin(a) * RAYON_CRATERE
		local haut = hautAnneau + entre(-1.5, 3)
		if loinDuChemin(px, haut, pz, 6, 40, 12) then
			local bord = piece(
				dCratere,
				"Rempart",
				10,
				36,
				9,
				CFrame.new(px, haut - 18, pz)
					* CFrame.Angles(0, -a + math.pi / 2, 0)
					* CFrame.Angles(0, 0, entre(-0.04, 0.04)),
				nuance(BASALTE:Lerp(ROUILLE, entre(0, 0.35)), 0.05),
				Enum.Material.Basalt
			)
			bord.CastShadow = q % 2 == 0
			table.insert(remparts, bord)
		end
	end
	poserDecor("ChemineeMagma", dCratere, CFrame.new(C.X + 6, fondCratere, C.Z - 5), 2, 1)
	local panache =
		piece(dCratere, "Panache", 30, 1, 30, CFrame.new(C.X, fondCratere + 40, C.Z), BASALTE, Enum.Material.Basalt)
	panache.Transparency = 1
	local fumee = Instance.new("ParticleEmitter")
	fumee.Name = "FumeeLointaine"
	fumee.Texture = "rbxasset://textures/particles/smoke_main.dds"
	fumee.Color = ColorSequence.new(Color3.fromRGB(70, 60, 58), Color3.fromRGB(40, 34, 34))
	fumee.Size = NumberSequence.new(10, 30)
	fumee.Transparency = NumberSequence.new(0.5, 1)
	fumee.Lifetime = NumberRange.new(10, 14)
	fumee.Rate = 4
	fumee.Speed = NumberRange.new(4, 7)
	fumee.SpreadAngle = Vector2.new(15, 15)
	fumee.Acceleration = Vector3.new(1, 0.5, 0)
	fumee.EmissionDirection = Enum.NormalId.Top
	fumee.Parent = panache
	-- Fin du jeu : la bannière au-dessus du lac, tournée vers l'arrivée.
	local posBanniere = C + Vector3.new(0, ya + 22, 0)
	local banniere = piece(
		dCratere,
		"Banniere",
		34,
		7,
		0.6,
		CFrame.lookAt(posBanniere, posBanniere + versCratere),
		Palette.croute,
		Enum.Material.Slate
	)
	texte(Enum.NormalId.Back, "Bravo ! Tu as traversé les sept mondes", OR, Palette.croute).Parent = banniere
	contour(banniere, OR, 0.15)
	lumiere(banniere, OR, 24, 1)

	---------------------------------------------------------------------------------------------------------------
	-- Le cône du volcan, au milieu de l'anneau : des couronnes de basalte de la mer jusque sous les remparts du cratère,
	-- de RAYON_BASE à la base au rayon du cratère au sommet ; chacune aussi large que le permettent le chemin (18 studs à
	-- plat de toute pièce qui n'est pas 14 studs au moins au-dessus d'elle : les étages 8 et 9 en font le tour) et les
	-- grandes formes (cheminée, orgue). Couronnes droites (sans rotation) : leur boîte est leur emprise.
	local obstaclesCone = table.clone(marches)
	local couronnes = {} -- de la base au sommet, rendues solides à la fin, sous leur peau mortelle
	local rayonsCone = {}
	do
		local RAYON_BASE, COUCHE = 200, 14
		local sommet = hautAnneau - 20 -- les remparts (36 studs de haut) le coiffent
		local pente = (RAYON_BASE - RAYON_CRATERE) / (sommet - MER)
		local ECART = 18
		local precR = math.huge
		local y = MER - 4
		local couche = 0
		-- Hauteurs voulues de la pile (verifier-mondes : aucune couronne ne manque, ni tout en bas ni tout en haut) ;
		-- chaque couronne déborde d'un stud sous et sur sa couche.
		dMassif:SetAttribute("CouchesBas", y - 1)
		dMassif:SetAttribute("CouchesHaut", sommet + 1)
		while y < sommet do
			local hautCouche = math.min(y + COUCHE, sommet)
			local r = RAYON_CRATERE + (sommet - hautCouche) * pente
			for _, e in obstaclesCone do
				if e.haut < hautCouche + 14 then
					local gx = math.max(0, e.x1 - C.X, C.X - e.x2)
					local gz = math.max(0, e.z1 - C.Z, C.Z - e.z2)
					r = math.min(r, math.sqrt(gx * gx + gz * gz) - ECART)
				end
			end
			for _, cf in centresFormes do
				if y < cf.haut then
					r = math.min(r, (Vector3.new(cf.x, 0, cf.z) - C).Magnitude - cf.rayon - 10)
				end
			end
			r = math.min(r, precR)
			precR = r
			table.insert(rayonsCone, string.format("%.0f", r))
			if r > 20 then
				local couronne = cylindre(
					dMassif,
					"Couronne",
					hautCouche - y + 2,
					r * 2,
					CFrame.new(C.X, (y + hautCouche) / 2, C.Z) * biblio.DEBOUT,
					nuance(BASALTE:Lerp(if couche % 2 == 0 then OBSIDIENNE else ROUILLE, 0.25), 0.04),
					if couche % 3 == 0 then Enum.Material.Rock else Enum.Material.Basalt
				)
				couronne.CastShadow = true
				table.insert(couronnes, couronne)
				-- Sur la marche de la couronne : coulées figées, fumerolles, arbres calcinés, fissures ambrées.
				for _ = 1, math.floor(r / 30) do
					local a = entre(0, 2 * math.pi)
					local rr = r - entre(2, 6)
					local px, pz = C.X + math.cos(a) * rr, C.Z + math.sin(a) * rr
					if loinDuChemin(px, hautCouche, pz, 16, 40, 30) then
						if math.random() < 0.3 then
							local fente = piece(
								dMassif,
								"Fissure",
								entre(10, 24),
								0.4,
								entre(0.8, 1.6),
								CFrame.new(px, hautCouche + 1.05, pz) * CFrame.Angles(0, -a, 0),
								LUEUR,
								Enum.Material.Neon
							)
							fente.CastShadow = false
						else
							poserDecor(
								choisir({ "CouleeFigee", "Fumerolle", "ArbreCalcine", "RocherObsidienne", "Scories" }),
								dMassif,
								CFrame.new(px, hautCouche + 1, pz) * CFrame.Angles(0, entre(0, 6.28), 0)
							)
						end
					end
				end
			end
			y = hautCouche
			couche += 1
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Mer de lave sous tout le monde : une chute y ramène au checkpoint.
	laveMortelle(
		dLave,
		"MerDeLave",
		CX - 1300,
		CX + 1300,
		CZ - 1300,
		CZ + 1300,
		MER,
		2,
		LAVE:Lerp(Palette.lave[3], 0.35)
	)

	-- Cônes volcaniques à l'horizon (la brume de l'ambiance les fond en silhouettes).
	for q = 1, 14 do
		local a = q / 14 * 2 * math.pi + entre(-0.12, 0.12)
		local r = entre(700, 1100)
		poserDecor(
			"ConeVolcanique",
			dHorizon,
			CFrame.new(CX + math.cos(a) * r, MER, CZ + math.sin(a) * r) * CFrame.Angles(0, entre(0, 6.28), 0),
			entre(1.6, 2),
			(q % 3) + 1
		)
	end

	-- Îles de basalte dans la mer de lave, chacune avec un petit groupe de décors.
	local GROUPES = {
		{ "ArbreCalcine", "Scories", "RocherObsidienne" },
		{ "ChemineeMagma", "Fumerolle", "Scories" },
		{ "ColonnesBasaltiques", "CristauxSoufre", "Fumerolle" },
		{ "OsGeants", "RocherObsidienne", "CristauxSoufre" },
		{ "ArbreCalcine", "ArbreCalcine", "Fumerolle" },
		{ "RocherObsidienne", "CristauxSoufre", "Scories" },
	}
	local iles = 0
	for _ = 1, 260 do
		if iles >= 40 then
			break
		end
		local x, z = CX + entre(-750, 850), CZ + entre(-650, 700)
		local rayon = entre(14, 26)
		local horsCone = (Vector3.new(x, 0, z) - C).Magnitude > (tonumber(rayonsCone[1]) or 0) + rayon + 10
		if horsCone and loinDuChemin(x, MER, z, rayon + 12, 80, 60) then
			iles += 1
			local yIle = MER + entre(2, 5)
			for s = 0, 2 do
				local c = cylindre(
					dAlentours,
					"Ile",
					3,
					rayon * 2 * (1 - s * 0.2),
					CFrame.new(x, yIle - 1.5 - s * 3, z) * biblio.DEBOUT * CFrame.Angles(entre(0, 6), 0, 0),
					nuance(BASALTE:Lerp(ROUILLE, entre(0, 0.3) + s * 0.1), 0.04),
					if s == 0 then Enum.Material.Basalt else Enum.Material.Rock
				)
				c.CastShadow = s == 0
			end
			local groupe = GROUPES[iles % #GROUPES + 1]
			for g, nom in groupe do
				local ga = entre(0, 2 * math.pi)
				local gr = if g == 1 then entre(0, rayon * 0.3) else entre(rayon * 0.35, rayon * 0.75)
				poserDecor(
					nom,
					dAlentours,
					CFrame.new(x + math.cos(ga) * gr, yIle, z + math.sin(ga) * gr) * CFrame.Angles(0, entre(0, 6.28), 0)
				)
			end
		end
	end
	-- Ponts de basalte et coulées figées qui flottent, loin du chemin.
	for q = 1, 26 do
		local x, z = CX + entre(-800, 900), CZ + entre(-700, 750)
		if loinDuChemin(x, MER, z, 34, 80, 60) and (Vector3.new(x, 0, z) - C).Magnitude > 200 then
			if q % 4 == 0 then
				poserDecor(
					"PontBasalte",
					dAlentours,
					CFrame.new(x, MER + 10, z) * CFrame.Angles(0, entre(0, 6.28), 0),
					entre(1, 1.4)
				)
			else
				poserDecor(
					"CouleeFigee",
					dAlentours,
					CFrame.new(x, MER + 0.6, z) * CFrame.Angles(0, entre(0, 6.28), 0),
					entre(1.3, 2)
				)
			end
		end
	end

	-- Au départ : une cage d'os géants sur une île près de la grève, et le panneau des meilleurs temps du monde.
	poserDecor("OsGeants", dAlentours, CFrame.new(x0 - 34, MER + 3, z0 + 36) * CFrame.Angles(0, 0.6, 0), 1.6, 1)
	cylindre(
		dAlentours,
		"Ile",
		3,
		60,
		CFrame.new(x0 - 34, MER + 1.5, z0 + 36) * biblio.DEBOUT,
		nuance(BASALTE, 0.04),
		Enum.Material.Basalt
	)
	biblio.tableau(
		volcan,
		x0 - 1,
		BASE,
		z0 + 15,
		Enum.NormalId.Front,
		"TableauTemps_volcan",
		"MEILLEURS TEMPS · VOLCAN",
		ACCENTS[1],
		true
	)
	for _, dx in { -6, 6 } do
		piece(
			dAlentours,
			"PoteauTableau",
			0.8,
			BASE + 16 - MER,
			0.8,
			CFrame.new(x0 - 1 + dx, (BASE + 16 + MER) / 2, z0 + 17.2),
			BASALTE,
			Enum.Material.Basalt
		)
	end

	---------------------------------------------------------------------------------------------------------------
	-- Dernier dégagement : un ornement traversable du décor qui frôle une pièce du chemin autre que la sienne (celle
	-- sous laquelle il est) semblerait en prolonger le bord sans porter (verifier-bords) : il est retiré. Les formes
	-- empilées (spirale, tour, épingles) rapprochent des pièces qui ne se suivent pas, d'où ce contrôle d'ensemble.
	local retires = 0
	local degages = {}
	-- Couronnes du cône et remparts : solides (plus bas), pas des ornements, et déjà loin du chemin par construction.
	-- Leur boîte englobante (un carré pour une couronne) frôlait les pièces de la spirale finale : une couronne entière
	-- était retirée, un trou de 14 studs dans le cône (QA du 2026-12-22, y 425 à 437). Reconnues à leur nom et à leur
	-- dossier : une instance relue n'est pas la même clé de table.
	for _, c in dDecor:GetDescendants() do
		if not c:IsA("BasePart") or c.Transparency >= 0.95 then
			continue
		end
		if (c.Name == "Couronne" and c.Parent == dMassif) or (c.Name == "Rempart" and c.Parent == dCratere) then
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
			if not sienne and gx * gx + gz * gz <= 1.4 * 1.4 and mx.Y >= b.mx.Y - 3 and mn.Y <= b.mx.Y + 6 then
				table.insert(degages, c)
				break
			end
		end
	end
	for _, c in degages do
		if c.Parent then
			c.Parent = nil
			retires += 1
		end
	end
	-- Tout le décor se traverse : rien ne sert de marchepied (verifier-mondes compte le décor fixe horizontal) ; le cône
	-- et les remparts redeviennent solides plus bas, sous leur peau mortelle.
	inerte(dDecor)

	-- Nappes de garde communes là où les protections du monde ne couvrent pas une chute sur un tronçon déjà
	-- franchi (Etages.garder, même règle que verifier-mondes.luau).
	print(`Volcan : {Etages.garder(volcan, dGarde, { geysers = geysers })} nappes de garde communes`)

	-- Le cône et les remparts du cratère sont solides (QA du 2026-12-22, choix de Titouan : une chute de E8 ou E9 ne
	-- traverse plus la montagne) : décor solide comme ailleurs (ni toucher ni requête, biblio.decor). On ne s'y tient
	-- pourtant pas : une couronne (14 studs) se gravit au double saut (14,4) et le chemin est à portée de saut (18 studs
	-- à plat), le cône serait un escalier hors du chemin, d'un étage à l'autre et jusqu'au cratère. Une peau mortelle
	-- invisible sur la marche de chaque couronne et sur chaque rempart renvoie au checkpoint qui s'y pose : la chute
	-- reste mortelle, elle s'arrête sur la pente au lieu de la traverser. Posée après Etages.garder : le cône reste à
	-- 18 studs du chemin à sa hauteur, il n'arrête aucune chute d'une pièce du chemin sur une autre.
	local dPeaux = dossier("Peaux", dLave)
	local function peau(nom: string, taille, cf, forme)
		local p = Instance.new("Part")
		p.Name = nom
		p.Anchored, p.CanCollide, p.CanQuery, p.CastShadow = true, false, false, false
		p.Transparency = 1
		if forme then
			p.Shape = forme
		end
		p.Size = taille
		p.CFrame = cf
		etiqueter(p, "Mortel")
		p.Parent = dPeaux
		return p
	end
	for i, c in couronnes do
		c.CanCollide = true
		local r, dessus = c.Size.Y / 2, c.CFrame.Position.Y + c.Size.X / 2
		local suivante = couronnes[i + 1]
		if not suivante or suivante.Size.Y / 2 < r then -- une marche dépasse de la couronne du dessus
			peau(
				"PeauDuCone",
				Vector3.new(0.8, 2 * r + 1, 2 * r + 1),
				CFrame.new(C.X, dessus + 0.3, C.Z) * biblio.DEBOUT,
				Enum.PartType.Cylinder
			)
		end
	end
	for _, bord in remparts do
		bord.CanCollide = true
		peau(
			"PeauDuRempart",
			Vector3.new(bord.Size.X, 0.8, bord.Size.Z),
			bord.CFrame * CFrame.new(0, bord.Size.Y / 2 + 0.3, 0)
		)
	end

	-- Statistiques de construction (lues dans la sortie de generer.luau).
	local parties = 0
	for _, d in volcan:GetDescendants() do
		if d:IsA("BasePart") then
			parties += 1
		end
	end
	print(
		string.format(
			"Volcan : %d pièces, %d nappes de garde, %d pièces surplombantes sans garde%s, %d ornements retirés ; cône en (%.0f, %.0f), cratère de %.0f studs de rayon, couronnes %s",
			parties,
			gardes,
			#sansGarde,
			if #sansGarde > 0 then ` ({table.concat(sansGarde, ", ")})` else "",
			retires,
			C.X,
			C.Z,
			RAYON_CRATERE,
			table.concat(rayonsCone, " ")
		)
	)

	biblio.calibrerSurfaces(volcan)
	return volcan
end
