-- Construction « Ciel » : le monde 3 (spec docs/specs/2026-12-15-agrandissement-vague2.md, critères 4 à 16 ; contrats
-- docs/contrats-mondes.md, « Brancher un monde parcours »). `return function(R, biblio) … return modele end`, appelé par
-- outils/monde/generer.luau. Le chemin est posé par le catalogue des formes d'étage (outils/monde/Etages.luau).
-- Contrôle : outils/monde/verifier-mondes.luau.
--
-- Ambiance : au-dessus d'une mer de nuages, en plein jour, on monte d'île en île, de passerelle en montgolfière, à
-- travers un cyclone, jusqu'à l'île flottante du château blanc. Palette : blanc nuage, bleu ciel, or, corail, menthe,
-- lavande, et le gris d'orage du passage marquant. Matières : neige (nuages), planches (passerelles), herbe et ardoise
-- (îles), marbre (phare, pont du défi final), métal doré (balises, cloches).
--
-- Plan de détail (à trois échelles) :
-- - grand : mer de nuages et montagnes de nuages à l'horizon, le cyclone (passage marquant), le phare des nuages, la
--   girouette géante de la fourche, l'île du château à l'arrivée, le front d'orage du défi final ;
-- - moyen : dessous de chaque pièce (nuage, îlot rocheux, poutres, corbeau de marbre), moulins à vent, montgolfières
--   amarrées aux épingles, îlots plantés, mâts et fanions, lanternes des balises ;
-- - petit : touffes de nuages, oiseaux, cerfs-volants, fleurs, éclairs, filets du courant-jet, pluie dans le cyclone.
--
-- Les étages (24 étapes, Etages.luau ; « forme » = attribut Forme du dossier Etage<n>). Vague 2c : les étages longs
-- tournent (serpentins « S », bifurcation en Z, méandre du défi final : aucune ligne droite de plus de 200 studs), et
-- les neuf premiers font le tour de l'île du château en montant (vue d'en haut : un anneau, sud, est, nord, puis
-- ouest) ; le défi final quitte l'anneau vers l'île, au milieu, qu'on voit de partout :
--   1 îlots        les îles d'envol (passerelle, nuage porteur, bloc, chacun seul)  sud, serpentin    étapes 1-3
--   2 couloir      les passerelles du vent (vent seul, effondrable seul, combinés)  sud, serpentin    4-6
--   3 épingles     la rampe des montgolfières (montgolfière seule, puis combinée)   coin sud-est      7-8
--   4 bifurcation  la fourche des alizés : tour long et sûr, ou tout droit dans le vent  est, en Z    9-10
--   5 spirale      L'ŒIL DU CYCLONE, passage marquant : on monte dans le nuage d'orage   coin nord-est 11-13
--   6 couloir      le courant-jet (courants, cloches, combinés)                     nord, serpentin   14-16
--   7 tour         le phare des nuages, sauts courts                                coin nord-ouest   17-18
--   8 îlots        l'archipel (tout combiné)                                        ouest, serpentin  19-20
--   9 épingles     les remparts (durcis)                                            coin sud-ouest    21-22
--  10 couloir      DÉFI FINAL : le pont des tempêtes, tout combiné et durci         méandre vers l'île 23-24
-- Lettres des recettes : d dalle · L passerelle · V passerelle dans le vent (Vent) · A nuage porteur qui avance et
-- H montgolfière qui monte (PlateformeMobile) · B bloc qui disparaît (BlocRythme) · E nuage qui s'effondre
-- (Effondrable) · G moulin qui tourne (Helice) · T courant-jet qui porte en avant (TapisRoulant) · K cloche qui balaie
-- la passerelle (Marteau).
-- Chaque obstacle paraît d'abord seul et facile (L 1, A 2, B 3, V 4, E 5, H 7, G 11, T 12, K 13), puis combiné, puis
-- durci. Checkpoints : zones de repos (14 studs, sans obstacle), tag « Checkpoint », attributs « Numero » (0..24) et
-- « Monde » = « ciel ».
-- Chutes : une zone mortelle sous tout le chemin ; les étages de l'anneau se suivent côte à côte, et là où une pièce a
-- une pièce bien plus haute à moins de RIDEAU_PORTEE studs, un rideau mortel invisible (« Rideau ») au-dessus d'elle,
-- loin de tout le chemin, tue celui qui tombe d'en haut au lieu de le poser sur un étage déjà franchi ; le défi final
-- passe au-dessus d'un coin de l'archipel : les nappes de garde communes (Etages.garder) couvrent le reste.
-- Rien de ce qui touche le chemin n'est fantôme : le décor fin est sous les pièces (1,2 stud de vide) ou loin d'elles
-- (outils/monde/verifier-bords.luau).
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, fantome, boule, cylindre, piece =
		biblio.bloc, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Etages = require("./Etages")(R, biblio)

	math.randomseed(20261216)
	local function entre(a: number, b: number): number
		return a + (b - a) * math.random()
	end
	local function melange(a, b, t: number)
		return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
	end
	local function nuance(c, ecart: number)
		local f = 1 + entre(-ecart, ecart)
		return Color3.new(math.clamp(c.R * f, 0, 1), math.clamp(c.G * f, 0, 1), math.clamp(c.B * f, 0, 1))
	end

	local ID = "ciel"
	local CX, CZ = 3000, 0 -- loin du tuto (x -60..900) et des autres mondes (x 6000, 9000, 12000, 15000)
	local BASE = 300

	local BLANC = Color3.fromRGB(246, 249, 255)
	local OMBRE_NUAGE = Color3.fromRGB(214, 226, 245)
	local BLEU = Color3.fromRGB(110, 180, 255)
	local OR = Color3.fromRGB(255, 205, 80)
	local CORAIL = Color3.fromRGB(255, 140, 160)
	local MENTHE = Color3.fromRGB(110, 225, 185)
	local LAVANDE = Color3.fromRGB(170, 150, 255)
	local BOIS = Color3.fromRGB(196, 140, 86)
	local ORAGE = Color3.fromRGB(92, 102, 132)
	local ECLAIR = Color3.fromRGB(255, 246, 170)
	local MARBRE = Color3.fromRGB(240, 236, 228)
	local HERBE = Color3.fromRGB(120, 205, 110)
	local ACCENTS = { OR, CORAIL, MENTHE, LAVANDE, BLEU }
	local function accentDe(etage: number?)
		return ACCENTS[((etage or 1) - 1) % #ACCENTS + 1]
	end
	local ETAGE_FINAL = 10

	local ciel = Instance.new("Model")
	ciel.Name = "Ciel"
	ciel:SetAttribute("Monde", ID)
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or ciel
		return f
	end
	local dChemin = dossier("Chemin") -- les étages (Etage<n>) et leurs pièces
	local dObstacles = dossier("Obstacles")
	local dDecor = dossier("Decor")
	local dDessous = dossier("Dessous", dDecor)
	local dFormes = dossier("Formes", dDecor)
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

	-- Une touffe de nuage : quelques boules blanches serrées, sans collision.
	local function nuage(parent, x: number, y: number, z: number, taille: number, n: number?, teinte: any?)
		for i = 1, n or 5 do
			local b = boule(
				parent,
				"Nuage",
				taille * entre(0.55, 1),
				x + entre(-taille, taille) * 0.7,
				y + entre(-0.15, 0.25) * taille,
				z + entre(-taille, taille) * 0.7,
				melange(teinte or BLANC, OMBRE_NUAGE, entre(0, 0.5)),
				Enum.Material.Snow
			)
			b.Transparency = entre(0.05, 0.25)
			b.CastShadow = false
			if i == 1 then
				b.Size = Vector3.new(taille, taille, taille)
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le dessous d'une pièce, toujours 1,2 stud sous elle : nuage, îlot rocheux, poutres, nuage d'orage, corbeau.
	local function dessous(x: number, bas: number, z: number, hx: number, hz: number, style: string)
		local y = bas - 1.2
		if style == "nuage" or style == "orage" then
			local orage = style == "orage"
			for _ = 1, if orage then 2 else 3 do
				local t = math.max(hx, hz) * (if orage then entre(0.9, 1.2) else entre(1.1, 1.6))
				local b = boule(
					dDessous,
					"Nuage",
					t,
					x + entre(-hx, hx) * 0.5,
					y - t / 2,
					z + entre(-hz, hz) * 0.5,
					if orage
						then melange(ORAGE, OMBRE_NUAGE, entre(0, 0.4))
						else melange(BLANC, OMBRE_NUAGE, entre(0.1, 0.6)),
					Enum.Material.Snow
				)
				b.Transparency = 0.1
				b.CastShadow = false
			end
		elseif style == "ilot" then
			local r = math.max(hx, hz) * 1.05
			local h = 0
			for k = 0, 3 do
				local d = r * 2 * (1 - k * 0.24)
				local hauteur = 2.4 - k * 0.3
				local c = cylindre(
					dDessous,
					"Rocher",
					hauteur,
					d,
					CFrame.new(x, y - h - hauteur / 2, z) * biblio.DEBOUT * CFrame.Angles(math.rad(entre(0, 360)), 0, 0),
					Color3.fromRGB(120 - k * 8, 112 - k * 8, 118 - k * 6),
					Enum.Material.Slate
				)
				c.CastShadow = k < 2
				h += hauteur
			end
			cylindre(
				dDessous,
				"Pointe",
				3,
				r * 0.4,
				CFrame.new(x, y - h - 1.5, z) * biblio.DEBOUT,
				Color3.fromRGB(90, 84, 92),
				Enum.Material.Slate
			)
		elseif style == "corbeau" then
			-- Corbeau de marbre sous la marche du phare, dans son aplomb (les marches sont serrées).
			piece(
				dDessous,
				"Corbeau",
				hx * 1.6,
				2.4,
				hz * 1.6,
				CFrame.new(x, y - 1.2, z),
				nuance(MARBRE, 0.04),
				Enum.Material.Marble
			)
		else -- poutres sous une passerelle
			for _, s in { -1, 1 } do
				if hx > hz then
					piece(
						dDessous,
						"Poutre",
						hx * 2 - 1,
						0.8,
						0.8,
						CFrame.new(x, y - 0.4, z + s * math.max(hz - 0.8, 0.4)),
						Color3.fromRGB(150, 100, 60),
						Enum.Material.Wood
					)
				else
					piece(
						dDessous,
						"Poutre",
						0.8,
						0.8,
						hz * 2 - 1,
						CFrame.new(x + s * math.max(hx - 0.8, 0.4), y - 0.4, z),
						Color3.fromRGB(150, 100, 60),
						Enum.Material.Wood
					)
				end
			end
		end
	end

	-- Dalle du chemin, au centre (ctx.x, ctx.z), dessus à ctx.haut, demi-tailles ctx.hx, ctx.hz. Matière selon la forme.
	local function dalle(ctx, style: string?)
		style = style or ctx.style
		local accent = accentDe(ctx.etage)
		local materiau, couleur, sous = Enum.Material.Snow, nuance(melange(BLANC, accent, 0.12), 0.02), "nuage"
		if style == "planche" or style == "epingles" then
			materiau, couleur, sous = Enum.Material.WoodPlanks, nuance(BOIS, 0.05), "poutres"
		elseif style == "ilots" then
			materiau, couleur, sous = Enum.Material.Grass, nuance(HERBE, 0.06), "ilot"
		elseif style == "spirale" then
			materiau, couleur, sous = Enum.Material.Slate, nuance(melange(ORAGE, BLANC, 0.45), 0.04), "orage"
		elseif style == "tour" then
			materiau, couleur, sous = Enum.Material.Marble, nuance(MARBRE, 0.03), "corbeau"
		elseif ctx.etage == ETAGE_FINAL then
			materiau, couleur = Enum.Material.Marble, nuance(melange(MARBRE, OR, 0.25), 0.03)
		elseif style == "carrefour" or style == "jonction" then
			materiau, couleur, sous = Enum.Material.Marble, nuance(MARBRE, 0.03), "ilot"
		end
		local p = bloc(ctx.dossier, "Pas", ctx.hx * 2, 1.2, ctx.hz * 2, ctx.x, ctx.haut, ctx.z, couleur, materiau)
		contour(p, accent, 0.07)
		dessous(ctx.x, ctx.haut - 1.2, ctx.z, ctx.hx, ctx.hz, sous)
		return p
	end

	-- Checkpoint : zone de repos large, sans obstacle, plaque dorée sur un îlot rocheux, quatre lanternes.
	local lanternes = {}
	local function balise(ctx)
		local numero, h, x, haut, z = ctx.numero, ctx.hx, ctx.x, ctx.haut, ctx.z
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
			Enum.Material.Metal
		)
		contour(p, OR, 0.12)
		local marque = fantome(bloc(p, `Marque{numero}`, 4, 0.05, 4, x, haut + 0.05, z, p.Color, Enum.Material.Neon))
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(20, 30, 40), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then ctx.nom else `{numero} · {ctx.nom}`, OR, 6, 300)
		for k, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			-- Posées après le chemin, là où elles ne frôlent aucune autre pièce.
			table.insert(
				lanternes,
				{ x = x + c[1] * (h + 1.8), haut = haut, z = z + c[2] * (h + 1.8), eclaire = k % 2 == 1 }
			)
		end
		if ctx.forme == "spirale" or ctx.forme == "tour" then
			dessous(x, haut - 1.4, z, h, h, if ctx.forme == "tour" then "corbeau" else "orage")
		else
			dessous(x, haut - 1.4, z, h, h, "ilot")
		end
		return p
	end

	---------------------------------------------------------------------------------------------------------------
	-- Les obstacles (Etages.luau : taille, poser, réglages du saut).
	local nb = { L = 0, V = 0, A = 0, H = 0, B = 0, E = 0, G = 0, T = 0, K = 0 }
	-- Après un vent ou un courant-jet, le saut suivant reste court (serre 0,5 dans Etages, comme après une pièce qui
	-- bouge) : la dérive allonge ou dévie le saut. `vent` : ce n'est pas une plateforme dont on suit la phase.
	local DERIVE = { mobile = true, coule = 0, phase = 0, vent = true }
	local function phaseDe(ctx, periode: number): number
		if ctx.prec.mobile and not ctx.prec.vent then
			return ctx.prec.phase -- à sa pose quand la pièce précédente est au bout de sa course
		end
		return (ctx.etape * 1.7 + ctx.indice) % periode
	end

	local dernierBloc = { etape = -1, indice = -1, decalage = 0 }
	local OBSTACLES = {
		L = {
			-- Passerelle : longue dans le sens du chemin, étroite en travers.
			taille = function()
				return entre(7, 9), entre(1.9, 2.2)
			end,
			poser = function(ctx)
				nb.L += 1
				return dalle(ctx, "planche")
			end,
		},
		V = {
			-- Passerelle dans le vent : le vent pousse en travers, d'un côté puis de l'autre.
			taille = function()
				return entre(6.5, 8), 3.4
			end,
			aligne = true,
			monteeMax = 0.5,
			serreMax = 0.55,
			poser = function(ctx)
				nb.V += 1
				local p = dalle(ctx, "planche")
				local s = if nb.V % 2 == 0 then -1 else 1
				local dir = if ctx.axe == "X" then Vector3.new(0, 0, s) else Vector3.new(s, 0, 0)
				local zone =
					fantome(bloc(dObstacles, "Vent", ctx.hx * 2, 9, ctx.hz * 2, ctx.x, ctx.haut + 9.5, ctx.z, BLANC))
				zone.Transparency = 1
				zone.CastShadow = false
				zone:SetAttribute("Direction", dir)
				zone:SetAttribute("Vitesse", 8 + 4 * ctx.d)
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
				souffle.EmissionDirection = if dir.X > 0
					then Enum.NormalId.Right
					elseif dir.X < 0 then Enum.NormalId.Left
					elseif dir.Z > 0 then Enum.NormalId.Back
					else Enum.NormalId.Front
				souffle.Parent = zone
				return p, nil, DERIVE
			end,
		},
		A = {
			-- Nuage porteur : posé à sa pose de repos (bout proche), la pièce suivante part de l'autre bout.
			taille = function()
				return 4, 4
			end,
			bouge = true,
			monteeMax = 0.5,
			serreFixe = 0.5,
			poser = function(ctx)
				nb.A += 1
				local x, haut, z = ctx.x, ctx.haut, ctx.z
				local deplacement = ctx.dir * (12 + 4 * ctx.d)
				local periode = 6.5 - 0.8 * ctx.d
				local decalage = phaseDe(ctx, periode)
				local p = bloc(
					ctx.dossier,
					"Pas",
					8,
					1.2,
					8,
					x,
					haut,
					z,
					melange(BLANC, accentDe(ctx.etage), 0.35),
					Enum.Material.Snow
				)
				contour(p, accentDe(ctx.etage), 0.1)
				p:SetAttribute("Deplacement", deplacement)
				p:SetAttribute("Periode", periode)
				p:SetAttribute("Decalage", decalage)
				etiqueter(p, "PlateformeMobile")
				for k = 1, 3 do
					local t = entre(5, 7)
					local b = boule(
						p,
						"Nuage",
						t,
						x + entre(-2, 2),
						haut - 2.5 - t / 2 - k * 0.3,
						z + entre(-2, 2),
						BLANC,
						Enum.Material.Snow
					)
					b.Transparency = 0.15
					b.CastShadow = false
				end
				local emprise = { x = x + deplacement.X, z = z + deplacement.Z, haut = haut, hx = 4, hz = 4 }
				return p, emprise, { mobile = true, coule = 0, phase = decalage + periode / 2 }
			end,
		},
		H = {
			-- Montgolfière : la nacelle monte et redescend ; on saute de la nacelle en haut de sa course.
			taille = function()
				return 4, 4
			end,
			bouge = true,
			monteeMax = 0.5,
			serreFixe = 0.5,
			poser = function(ctx)
				nb.H += 1
				local x, haut, z = ctx.x, ctx.haut, ctx.z
				local deplacement = Vector3.new(0, 9 + 3 * ctx.d, 0)
				local periode = 6.5 - 0.6 * ctx.d
				local decalage = phaseDe(ctx, periode)
				local p = bloc(ctx.dossier, "Pas", 8, 1.2, 8, x, haut, z, BOIS, Enum.Material.WoodPlanks)
				contour(p, accentDe(ctx.etage), 0.1)
				p:SetAttribute("Deplacement", deplacement)
				p:SetAttribute("Periode", periode)
				p:SetAttribute("Decalage", decalage)
				etiqueter(p, "PlateformeMobile")
				local ballon =
					boule(p, "Ballon", 9, x, haut + 13, z, ACCENTS[nb.H % #ACCENTS + 1], Enum.Material.Fabric)
				ballon.CastShadow = false
				for _, s in { -1, 1 } do
					piece(
						p,
						"Corde",
						0.15,
						7.5,
						0.15,
						CFrame.new(x + s * 2.5, haut + 5.6, z),
						Color3.fromRGB(90, 70, 50),
						Enum.Material.Fabric
					)
				end
				local emprise = { x = x, z = z, haut = haut + deplacement.Y, hx = 4, hz = 4 }
				return p, emprise, { mobile = true, coule = 0, phase = decalage + periode / 2 }
			end,
		},
		B = {
			-- Bloc de nuage de verre qui disparaît en rythme (les blocs qui se suivent, l'un après l'autre).
			taille = function()
				return 2.6, 2.6
			end,
			serreMax = 0.62,
			poser = function(ctx)
				nb.B += 1
				local accent = accentDe(ctx.etage)
				local p = bloc(ctx.dossier, "Pas", 5.2, 1.2, 5.2, ctx.x, ctx.haut, ctx.z, accent, Enum.Material.Glass)
				p.Transparency = 0.15
				contour(p, BLANC, 0.08)
				local suite = dernierBloc.etape == ctx.etape and dernierBloc.indice == ctx.indice - 1
				local decalage = if suite then dernierBloc.decalage + 1.4 else (ctx.etape * 0.9) % 4.2
				dernierBloc = { etape = ctx.etape, indice = ctx.indice, decalage = decalage }
				p:SetAttribute("Periode", 4.2)
				p:SetAttribute("DureeAbsence", 1.4)
				p:SetAttribute("Decalage", decalage)
				etiqueter(p, "BlocRythme")
				return p
			end,
		},
		E = {
			-- Nuage de sable qui s'effondre sous les pieds.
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
					1.2,
					6.4,
					ctx.x,
					ctx.haut,
					ctx.z,
					Color3.fromRGB(255, 225, 200),
					Enum.Material.Sand
				)
				contour(p, CORAIL, 0.06)
				p:SetAttribute("DelaiChute", 0.6 - 0.2 * ctx.d)
				p:SetAttribute("DelaiRetour", 4)
				etiqueter(p, "Effondrable")
				dessous(ctx.x, ctx.haut - 1.2, ctx.z, 3.2, 3.2, if ctx.forme == "spirale" then "orage" else "nuage")
				return p
			end,
		},
		G = {
			-- Moulin : une planche qui tourne sur son moyeu, au-dessus d'un nuage (rayon 10,3, sous HELICE_RAYON_MAX).
			taille = function()
				return 10, 2.3
			end,
			monteeMax = 0.5,
			serreFixe = 0.45,
			poser = function(ctx)
				nb.G += 1
				local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
				local p =
					bloc(ctx.dossier, "Pas", ctx.hx * 2, 1.2, ctx.hz * 2, x, haut, z, BOIS, Enum.Material.WoodPlanks)
				contour(p, accentDe(ctx.etage), 0.09)
				p:SetAttribute("Vitesse", (if nb.G % 2 == 0 then -1 else 1) * (30 + 20 * d))
				p:SetAttribute("Decalage", 0)
				etiqueter(p, "Helice")
				cylindre(p, "Moyeu", 0.3, 3.2, CFrame.new(x, haut + 0.15, z) * biblio.DEBOUT, OR, Enum.Material.Metal)
				local axeX = ctx.hx > ctx.hz
				for _, s in { -1, 1 } do
					local bx = if axeX then 1.6 else ctx.hx * 2
					local bz = if axeX then ctx.hz * 2 else 1.6
					local cx = if axeX then x + s * 9.2 else x
					local cz = if axeX then z else z + s * 9.2
					fantome(bloc(p, "Bout", bx, 0.05, bz, cx, haut + 0.05, cz, accentDe(ctx.etage), Enum.Material.Neon))
				end
				-- Le nuage qui porte le moyeu (court dans les formes empilées : la spire du dessous n'est pas loin).
				local empile = ctx.forme == "spirale" or ctx.forme == "tour"
				nuage(dDessous, x, haut - (if empile then 5 else 8), z, if empile then 3.5 else 6, 4)
				return p
			end,
		},
		T = {
			-- Courant-jet : un tapis de nuage qui porte vers l'avant du chemin.
			taille = function()
				return 9, 2.8
			end,
			aligne = true,
			monteeMax = 0.5,
			serreMax = 0.6,
			poser = function(ctx)
				nb.T += 1
				local x, haut, z = ctx.x, ctx.haut, ctx.z
				local p = bloc(
					ctx.dossier,
					"Pas",
					ctx.hx * 2,
					1.2,
					ctx.hz * 2,
					x,
					haut,
					z,
					Color3.fromRGB(200, 228, 255),
					Enum.Material.Glass
				)
				contour(p, accentDe(ctx.etage), 0.08)
				p:SetAttribute("Direction", ctx.dir)
				p:SetAttribute("Vitesse", 8 + 4 * ctx.d)
				etiqueter(p, "TapisRoulant")
				for k = -3, 3 do
					local cx, cz = x + ctx.dir.X * k * 2.4, z + ctx.dir.Z * k * 2.4
					local sx, sz = if ctx.axe == "X" then 0.6 else 2.4, if ctx.axe == "X" then 2.4 else 0.6
					fantome(bloc(p, "Chevron", sx, 0.05, sz, cx, haut + 0.05, cz, BLANC, Enum.Material.Neon))
				end
				dessous(x, haut - 1.2, z, ctx.hx, ctx.hz, if ctx.forme == "spirale" then "orage" else "nuage")
				return p, nil, DERIVE
			end,
		},
		K = {
			-- Cloche des vents : elle balaie la passerelle en travers (Marteau : elle pousse, elle ne tue pas).
			taille = function()
				return 5, 3
			end,
			aligne = true,
			monteeMax = 0.5,
			serreMax = 0.55,
			poser = function(ctx)
				nb.K += 1
				local x, haut, z, d = ctx.x, ctx.haut, ctx.z, ctx.d
				local p = dalle(ctx, "planche")
				local axeX = ctx.axe == "X"
				local pivot = Vector3.new(x, haut + 17, z)
				-- La cloche (bloc posé par son dessus) passe de 2 à 7 studs au-dessus de la passerelle.
				local sx, sz = if axeX then 4 else 5, if axeX then 5 else 4
				local cloche = bloc(dObstacles, "Cloche", sx, 5, sz, x, haut + 7, z, OR, Enum.Material.Metal)
				cloche:SetAttribute("Pivot", pivot)
				cloche:SetAttribute("Axe", if axeX then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1))
				cloche:SetAttribute("Amplitude", 75)
				cloche:SetAttribute("Periode", 4.4 - 0.6 * d)
				cloche:SetAttribute("Decalage", (nb.K * 0.9) % 4)
				etiqueter(cloche, "Marteau")
				for _, s in { -1, 1 } do
					local bx = if axeX then 0.2 else sx + 0.2
					local bz = if axeX then sz + 0.2 else 0.2
					local cx = if axeX then x + s * 1.6 else x
					local cz = if axeX then z else z + s * 1.6
					fantome(bloc(cloche, "Bande", bx, 0.6, bz, cx, haut + 3.2, cz, CORAIL, Enum.Material.Metal))
				end
				piece(
					cloche,
					"Bras",
					0.5,
					10,
					0.5,
					CFrame.new(x, haut + 12, z),
					Color3.fromRGB(90, 70, 50),
					Enum.Material.Fabric
				)
				-- Le nuage d'où pend la cloche, hors de portée.
				nuage(dDecor, x, haut + 19, z, 5, 3)
				return p
			end,
		},
	}

	---------------------------------------------------------------------------------------------------------------
	-- Le chemin : dix étages, 24 étapes (Mondes.obtenir("ciel").nbEtapes).
	local X, Z = Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)
	local ETAGES = {
		{
			forme = "ilots",
			cap = -Z,
			-- Serpentin (sud, est, nord, est, sud) aux deux derniers tronçons raccourcis : même sortie, et la file
			-- qui entre dans l'étage 2 reste sous les 200 studs (ligne droite du chemin entier, relecture du 2026-12-18).
			plan = { 120, 90, 120, 90, 80, -90, 120, -90, 80 },
			largeur = 26,
			pas = 26,
			relief = 3,
			montee = 10,
			etapes = {
				{ nom = "Envol", recette = "ddLddLd", d = 0.05 },
				{ nom = "Nuages porteurs", recette = "ddAddd", d = 0.1 },
				{ nom = "Clignotants", recette = "ddBdddBd", d = 0.15 },
			},
		},
		{
			forme = "couloir",
			cap = Z,
			virage = 26, -- assez large pour que le chemin qui remonte reste hors de portée de la fin de l'étage 1
			-- Serpentin qui finit de côté (vers l'est) : les épingles (cap nord) partent par un virage, même départ.
			plan = { 120, -90, 50, -90, 105, 90, 50, 90, 120, -90, 53 },
			montee = 10,
			etapes = {
				{ nom = "Courants d'air", recette = "ddVddd", d = 0.18 },
				{ nom = "Éphémères", recette = "ddEdddLd", d = 0.22 },
				{ nom = "Rafales", recette = "dLdVdAdE", d = 0.26 },
			},
		},
		{
			forme = "epingles",
			cap = Z,
			largeur = 80,
			branches = 3,
			ecart = 26,
			sens = -1,
			montee = 50,
			etapes = {
				{ nom = "Montgolfières", recette = "ddHdd", d = 0.28 },
				{ nom = "Ascenseurs", recette = "dHdBdEd", d = 0.32 },
			},
		},
		{
			forme = "bifurcation",
			cap = Z,
			plan = { 200, 90, 110, -90, 90 },
			corde = 150,
			ampleur = 60,
			sens = -1,
			montee = 10,
			risque = "VBVBV",
			etapes = {
				{ nom = "La fourche des alizés", recette = "dAdLd", d = 0.36 },
				{ nom = "Les alizés", recette = "dVdBBdE", d = 0.4 },
			},
		},
		{
			forme = "spirale",
			role = "PassageMarquant",
			cap = X, -- on y entre par un virage (l'étage 4 finit vers le nord), et l'on en ressort vers l'est
			rayon = 34,
			tours = 3.5,
			sens = 1,
			montee = 71, -- 20 studs par tour, comme avant le demi-tour de plus : les cloches passent sous la spire suivante
			etapes = {
				{ nom = "L'œil du cyclone", recette = "ddGdd", d = 0.42 },
				{ nom = "Le mur de l'orage", recette = "dTdddBdGd", d = 0.46 },
				{ nom = "Les éclairs", recette = "dKdddEdGd", d = 0.5 },
			},
		},
		{
			forme = "couloir",
			cap = Z,
			-- Serpentin qui finit vers le nord : le phare (cap ouest) part par un virage.
			plan = { 110, 90, 110, 90, 110, -90, 110, -90, 60 },
			montee = 10,
			etapes = {
				{ nom = "Le courant-jet", recette = "dTdTdVd", d = 0.55 },
				{ nom = "Le carillon", recette = "dKdBdKdL", d = 0.58 },
				{ nom = "Giboulées", recette = "dEdTdGdA", d = 0.62 },
			},
		},
		{
			forme = "tour",
			cap = -X,
			approche = 34,
			rayon = 18,
			tours = 2.25,
			sens = -1,
			montee = 42,
			etapes = {
				{ nom = "Le phare des nuages", recette = "dBdEd", d = 0.65 },
				{ nom = "La lanterne", recette = "dKdBdEd", d = 0.7 },
			},
		},
		{
			forme = "ilots",
			cap = -X,
			plan = { 130, 90, 50, 90, 50, -90, 110, -90, 130, 90, 60 },
			largeur = 28,
			pas = 24,
			relief = 3,
			montee = 12,
			etapes = {
				{ nom = "L'archipel", recette = "dAdGdBBdV", d = 0.74 },
				{ nom = "Front froid", recette = "dHdEdTdKd", d = 0.78 },
			},
		},
		{
			forme = "epingles",
			cap = -X, -- de travers : virage à l'entrée (l'archipel finit vers le sud) et à la sortie (le défi part au nord)
			largeur = 60,
			branches = 4,
			ecart = 26,
			sens = 1,
			montee = 50,
			etapes = {
				{ nom = "Les remparts", recette = "dBBdKdEdG", d = 0.82 },
				{ nom = "Stratosphère", recette = "dVdAdBdT", d = 0.86 },
			},
		},
		{
			forme = "couloir",
			role = "DefiFinal",
			cap = Z,
			plan = { 110, -90, 60, -90, 110, 90, 60, 90, 110, -90, 70, -90, 60 },
			montee = 12,
			etapes = {
				{ nom = "Le pont des tempêtes", recette = "dKdBBdGdTdVdE", d = 0.92 },
				{ nom = "Dernier nuage", recette = "dAdKdBBdGdEdTdVd", d = 0.97 },
			},
		},
	}
	assert(#ETAGES == ETAGE_FINAL, "le défi final est le dernier étage")
	local ARRIVEE = "Porte du ciel"

	local x0, z0 = CX - 300, CZ - 150
	local res = Etages.construire({
		racine = dChemin,
		monde = ID,
		nomDepart = "Ciel",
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

	-- Les pièces du chemin (Pas et Bis) en boîtes, course comprise pour ce qui bouge : dessus le plus haut (haut), plus
	-- bas (bas) et emprise au sol (x1..x2, z1..z2).
	type Boite = { x1: number, x2: number, z1: number, z2: number, haut: number, bas: number, nom: string }
	local pieces: { Boite } = {}
	for _, d in dChemin:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:match("^Pas%d+$") or d.Name:match("^Bis%d+$")) then
			local pos, s = d.CFrame.Position, d.Size
			local hx, hz = s.X / 2, s.Z / 2
			if d:HasTag("Helice") then
				local r = math.sqrt(hx * hx + hz * hz)
				hx, hz = r, r
			end
			local b = {
				x1 = pos.X - hx,
				x2 = pos.X + hx,
				z1 = pos.Z - hz,
				z2 = pos.Z + hz,
				haut = pos.Y + s.Y / 2,
				bas = pos.Y + s.Y / 2,
				nom = d.Name,
			}
			local dep = d:GetAttribute("Deplacement")
			if d:HasTag("PlateformeMobile") and typeof(dep) == "Vector3" then
				b.x1, b.x2 = math.min(b.x1, b.x1 + dep.X), math.max(b.x2, b.x2 + dep.X)
				b.z1, b.z2 = math.min(b.z1, b.z1 + dep.Z), math.max(b.z2, b.z2 + dep.Z)
				b.haut, b.bas = math.max(b.haut, b.haut + dep.Y), math.min(b.bas, b.bas + dep.Y)
			end
			table.insert(pieces, b)
		end
	end
	local function ecart(a, x1: number, x2: number, z1: number, z2: number): number
		local gx = math.max(0, a.x1 - x2, x1 - a.x2)
		local gz = math.max(0, a.z1 - z2, z1 - a.z2)
		return math.sqrt(gx * gx + gz * gz)
	end
	-- Un point loin du chemin : à `marge` studs au moins (à plat) de toute pièce dont le dessus est entre y - bas et
	-- y + haut.
	local function loinDuChemin(x: number, y: number, z: number, marge: number, bas: number?, haut: number?): boolean
		for _, b in pieces do
			if ecart(b, x, x, z, z) < marge and y > b.bas - (bas or 40) and y < b.haut + (haut or 30) then
				return false
			end
		end
		return true
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le décor propre à chaque forme d'étage.
	local function eclairs(parent, c, rayon: number, bas: number, haut: number, n: number)
		for k = 1, n do
			local a = k * 2 * math.pi / n + entre(-0.2, 0.2)
			local y = entre(bas + 10, haut - 10)
			local p = Vector3.new(c.X + math.cos(a) * rayon, y, c.Z + math.sin(a) * rayon)
			if not loinDuChemin(p.X, p.Y, p.Z, 8, 20, 20) then
				continue
			end
			for s = 0, 3 do
				local q = p + Vector3.new(entre(-2.5, 2.5), -6, entre(-2.5, 2.5))
				local seg = piece(
					parent,
					"Eclair",
					0.5,
					(q - p).Magnitude,
					0.5,
					CFrame.lookAt((p + q) / 2, q) * CFrame.Angles(math.pi / 2, 0, 0),
					ECLAIR,
					Enum.Material.Neon
				)
				seg.CastShadow = false
				if s == 0 and k % 2 == 0 then
					lumiere(seg, ECLAIR, 30, 2)
				end
				p = q
			end
		end
	end

	-- Direction à plat du chemin à la pièce k d'une liste (d'après ses voisines), et sa perpendiculaire : les étages
	-- tournent (vague 2c), le décor se pose de part et d'autre du chemin là où il passe.
	local function axes(pts, k: number)
		local a, b = pts[math.max(1, k - 1)], pts[math.min(#pts, k + 1)]
		local u = Vector3.new(b.x - a.x, 0, b.z - a.z)
		u = if u.Magnitude > 1e-6 then u.Unit else Vector3.new(1, 0, 0)
		return u, Vector3.new(-u.Z, 0, u.X)
	end

	local function decorEtage(info)
		local f = info.forme
		local accent = accentDe(info.numero)
		if f == "spirale" then
			-- L'ŒIL DU CYCLONE (passage marquant) : un mur de nuages d'orage tout autour de la spirale, des éclairs,
			-- la pluie, et au centre l'œil, une colonne de nuages blancs qui tourbillonne sous un rond de ciel bleu.
			local m = Instance.new("Model")
			m.Name = "PassageMarquant_OeilDuCyclone"
			m.Parent = dFormes
			local c = info.centre
			local rayonMur = info.rayon + 16
			local bas, haut = info.bas - 24, info.haut + 22
			local secteurs = 26
			local bandes = math.ceil((haut - bas) / 12)
			for b = 0, bandes - 1 do
				for k = 0, secteurs - 1 do
					local a = (k + 0.5 * (b % 2)) / secteurs * 2 * math.pi
					local r = rayonMur + entre(-2, 4)
					local x, y, z =
						c.X + math.cos(a) * r, bas + (b + 0.5) * (haut - bas) / bandes, c.Z + math.sin(a) * r
					-- Les portes : pas de mur là où passe le chemin.
					if loinDuChemin(x, y, z, 12, 14, 18) then
						local t = entre(13, 19)
						local n = boule(
							m,
							"MurOrage",
							t,
							x,
							y,
							z,
							melange(ORAGE, OMBRE_NUAGE, entre(0, 0.35)),
							Enum.Material.Snow
						)
						n.Transparency = entre(0.05, 0.2)
						n.CastShadow = false
					end
				end
			end
			eclairs(m, c, rayonMur - 7, bas, haut, 8)
			-- L'œil : une colonne de nuages qui tourbillonne au centre, loin des marches (rayon 34).
			for k = 0, math.floor((haut - bas) / 5) do
				local a = k * 0.9
				local y = bas + k * 5
				local t = entre(7, 11)
				local n = boule(
					m,
					"Tourbillon",
					t,
					c.X + math.cos(a) * 6,
					y,
					c.Z + math.sin(a) * 6,
					melange(BLANC, OMBRE_NUAGE, entre(0, 0.6)),
					Enum.Material.Snow
				)
				n.Transparency = entre(0.2, 0.45)
				n.CastShadow = false
			end
			local trouBleu = cylindre(
				m,
				"CielDeLOeil",
				0.4,
				46,
				CFrame.new(c.X, haut + 8, c.Z) * biblio.DEBOUT,
				BLEU,
				Enum.Material.Neon
			)
			trouBleu.Transparency = 0.55
			trouBleu.CastShadow = false
			lumiere(trouBleu, BLEU, 60, 1.2)
			-- La pluie, du haut du cyclone.
			local nuee = piece(
				m,
				"Pluie",
				rayonMur * 1.6,
				1,
				rayonMur * 1.6,
				CFrame.new(c.X, haut + 4, c.Z),
				ORAGE,
				Enum.Material.SmoothPlastic
			)
			nuee.Transparency = 1
			local pluie = Instance.new("ParticleEmitter")
			pluie.Name = "Pluie"
			pluie.Rate = 120
			pluie.Lifetime = NumberRange.new(1.6, 2.2)
			pluie.Speed = NumberRange.new(45, 55)
			pluie.Size = NumberSequence.new(0.12)
			pluie.Transparency = NumberSequence.new(0.4)
			pluie.Color = ColorSequence.new(Color3.fromRGB(200, 215, 240))
			pluie.EmissionDirection = Enum.NormalId.Bottom
			pluie.Orientation = Enum.ParticleOrientation.VelocityParallel
			pluie.Parent = nuee
			-- Le couvercle d'orage au-dessus, troué en son centre.
			for k = 1, 18 do
				local a = k * 2 * math.pi / 18
				local r = entre(30, rayonMur + 6)
				nuage(m, c.X + math.cos(a) * r, haut + entre(10, 16), c.Z + math.sin(a) * r, entre(12, 18), 3, ORAGE)
			end
		elseif f == "tour" then
			-- Le phare des nuages : un fût blanc à bandes corail au milieu de la tour, sa lanterne au sommet.
			local m = Instance.new("Model")
			m.Name = "PhareDesNuages"
			m.Parent = dFormes
			local c = info.centre
			local rayon = info.rayon - 3.6 * 1.45 - 1.6
			local bas, sommet = info.bas - 30, info.haut + 4
			local tranches = 8
			for k = 0, tranches - 1 do
				local ht = (sommet - bas) / tranches
				cylindre(
					m,
					"Fut",
					ht,
					rayon * 2 * (1 - k * 0.02),
					CFrame.new(c.X, bas + (k + 0.5) * ht, c.Z) * biblio.DEBOUT,
					if k % 2 == 0 then MARBRE else CORAIL,
					Enum.Material.Marble
				)
			end
			cylindre(
				m,
				"Galerie",
				1,
				rayon * 2 + 1,
				CFrame.new(c.X, sommet + 0.5, c.Z) * biblio.DEBOUT,
				OR,
				Enum.Material.Metal
			)
			local feu = cylindre(
				m,
				"Lanterne",
				7,
				rayon * 1.2,
				CFrame.new(c.X, sommet + 4.5, c.Z) * biblio.DEBOUT,
				ECLAIR,
				Enum.Material.Neon
			)
			feu.CastShadow = false
			lumiere(feu, OR, 60, 2)
			for k = 0, 3 do
				cylindre(
					m,
					"Toit",
					2,
					math.max(rayon * 1.5 * (1 - k * 0.28), 1),
					CFrame.new(c.X, sommet + 9 + k * 2, c.Z) * biblio.DEBOUT,
					LAVANDE,
					Enum.Material.Slate
				)
			end
			for _, a in { 0.4, 2.5, 4.6 } do
				local spot = Instance.new("SpotLight")
				spot.Color = OR
				spot.Range = 60
				spot.Angle = 35
				spot.Brightness = 2
				spot.Face = Enum.NormalId.Front
				local support = piece(
					m,
					"Faisceau",
					1,
					1,
					1,
					CFrame.lookAt(
						Vector3.new(c.X, sommet + 4.5, c.Z),
						Vector3.new(c.X + math.cos(a), sommet + 4.3, c.Z + math.sin(a))
					),
					OR,
					Enum.Material.Neon
				)
				support.Transparency = 1
				spot.Parent = support
			end
			nuage(m, c.X, bas, c.Z, 22, 7)
		elseif f == "epingles" then
			-- Aux épingles : une montgolfière amarrée (la rampe des montgolfières) ou un fanion sur un mât (les
			-- remparts), au centre de chaque virage, là où il n'y a pas de pièce.
			local m = Instance.new("Model")
			m.Name = `Epingles{info.numero}`
			m.Parent = dFormes
			local pts = info.pieces
			local virages = 0
			for k = 2, #pts - 1 do
				local a, b, c = pts[k - 1], pts[k], pts[k + 1]
				local u1 = Vector3.new(b.x - a.x, 0, b.z - a.z)
				local u2 = Vector3.new(c.x - b.x, 0, c.z - b.z)
				if u1.Magnitude > 0 and u2.Magnitude > 0 and u1.Unit:Dot(u2.Unit) < -0.2 then
					local cx, cz = (a.x + c.x) / 2, (a.z + c.z) / 2
					if not loinDuChemin(cx, b.haut, cz, 4, 40, 30) then
						continue
					end
					virages += 1
					piece(
						m,
						"Mat",
						0.8,
						40,
						0.8,
						CFrame.new(cx, b.haut - 18, cz),
						Color3.fromRGB(150, 100, 60),
						Enum.Material.Wood
					)
					nuage(m, cx, b.haut - 38, cz, 9, 4)
					if info.numero <= 5 then
						local couleur = ACCENTS[virages % #ACCENTS + 1]
						boule(m, "Ballon", 11, cx, b.haut + 16, cz, couleur, Enum.Material.Fabric).CastShadow = false
						piece(m, "Amarre", 0.2, 12, 0.2, CFrame.new(cx, b.haut + 6, cz), BOIS, Enum.Material.Fabric)
						for q = 0, 3 do
							piece(
								m,
								"Bande",
								11.2,
								1,
								1,
								CFrame.new(cx, b.haut + 16, cz) * CFrame.Angles(0, q * math.pi / 4, 0),
								BLANC,
								Enum.Material.Fabric
							)
						end
					else
						local fanion = piece(
							m,
							"Fanion",
							0.1,
							3,
							5,
							CFrame.new(cx, b.haut + 6, cz + 2.6),
							accent,
							Enum.Material.Fabric
						)
						fanion.CastShadow = false
						local feu = boule(m, "Lanterne", 1.4, cx, b.haut + 2.8, cz, OR, Enum.Material.Neon)
						lumiere(feu, OR, 18, 1)
					end
				end
			end
		elseif f == "bifurcation" then
			-- La girouette géante de la fourche, sur un pilier de nuages au milieu de la boucle du chemin sûr.
			local pts = info.pieces
			local cx, cz, n = 0, 0, 0
			for _, e in pts do
				cx += e.x
				cz += e.z
				n += 1
			end
			cx, cz = cx / n, cz / n
			local loin, mx, mz = -1, cx, cz
			for _, e in pts do
				local dd = (e.x - cx) ^ 2 + (e.z - cz) ^ 2
				if dd > loin then
					loin, mx, mz = dd, e.x, e.z
				end
			end
			local sx, sz = (mx + cx) / 2, (mz + cz) / 2
			local m = Instance.new("Model")
			m.Name = "GirouetteDesAlizes"
			m.Parent = dFormes
			local yb, yh = info.bas - 40, info.haut + 30
			for k = 0, 5 do
				nuage(m, sx, yb + k * 6, sz, 14 - k, 4)
			end
			cylindre(
				m,
				"Mat",
				yh - yb,
				1.4,
				CFrame.new(sx, (yb + yh) / 2, sz) * biblio.DEBOUT,
				Color3.fromRGB(80, 80, 90),
				Enum.Material.Metal
			)
			for k, nom in { "N", "E", "S", "O" } do
				local a = (k - 1) * math.pi / 2
				piece(
					m,
					`Cardinal{nom}`,
					10,
					0.6,
					0.6,
					CFrame.new(sx + math.cos(a) * 5, yh - 10, sz + math.sin(a) * 5) * CFrame.Angles(0, -a, 0),
					OR,
					Enum.Material.Metal
				)
				local plaque = piece(
					m,
					"Lettre",
					0.3,
					2.4,
					2.4,
					CFrame.new(sx + math.cos(a) * 10.5, yh - 10, sz + math.sin(a) * 10.5) * CFrame.Angles(0, -a, 0),
					OR,
					Enum.Material.Metal
				)
				texte(Enum.NormalId.Right, nom, Color3.fromRGB(60, 40, 10), OR).Parent = plaque
			end
			local fleche = CFrame.new(sx, yh - 3, sz) * CFrame.Angles(0, 0.7, 0)
			piece(m, "Fleche", 22, 0.8, 0.8, fleche, CORAIL, Enum.Material.Metal)
			piece(
				m,
				"Pointe",
				3,
				3,
				0.6,
				fleche * CFrame.new(11.5, 0, 0) * CFrame.Angles(0, 0, math.pi / 4),
				CORAIL,
				Enum.Material.Metal
			)
			piece(m, "Empennage", 4, 4, 0.4, fleche * CFrame.new(-10, 0, 0), OR, Enum.Material.Metal)
			local coq = boule(m, "Coq", 3, sx, yh + 1, sz, OR, Enum.Material.Metal)
			lumiere(coq, OR, 24, 1)
		elseif f == "couloir" then
			if info.numero == ETAGE_FINAL then
				-- Le front d'orage du défi final : des nuages sombres de part et d'autre du pont, des éclairs.
				local m = Instance.new("Model")
				m.Name = "DefiFinal_FrontDOrage"
				m.Parent = dFormes
				local pts = info.pieces
				for k = 1, #pts, 4 do
					local e = pts[k]
					local u, n = axes(pts, k)
					for _, s in { -1, 1 } do
						local p = Vector3.new(e.x, 0, e.z) + u * entre(-6, 6) + n * s * entre(32, 50)
						local x, y, z = p.X, e.haut + entre(-20, 25), p.Z
						if loinDuChemin(x, y, z, 24, 30, 30) then
							nuage(m, x, y, z, entre(10, 16), 4, ORAGE)
						end
					end
				end
				for k = 1, 6 do
					local e = pts[math.max(1, math.floor(#pts * k / 7))]
					eclairs(m, Vector3.new(e.x, 0, e.z), 34, e.haut, e.haut + 40, 2)
				end
			elseif info.numero <= 3 then
				-- Les passerelles du vent : des moulins à vent sur leurs îlots, à l'écart.
				local m = Instance.new("Model")
				m.Name = "MoulinsAVent"
				m.Parent = dFormes
				local pts = info.pieces
				for k = 1, 5 do
					local i = math.max(1, math.floor(#pts * k / 6))
					local e = pts[i]
					local u, n = axes(pts, i)
					local s = if k % 2 == 0 then -1 else 1
					local p = Vector3.new(e.x, 0, e.z) + u * entre(-10, 10) + n * s * entre(34, 46)
					local x, y, z = p.X, e.haut - 14, p.Z
					if not loinDuChemin(x, y + 10, z, 22, 40, 40) then
						continue
					end
					dessous(x, y + 1.2, z, 7, 7, "ilot")
					cylindre(m, "Pelouse", 1, 14, CFrame.new(x, y + 0.5, z) * biblio.DEBOUT, HERBE, Enum.Material.Grass)
					cylindre(m, "Tour", 14, 6, CFrame.new(x, y + 8, z) * biblio.DEBOUT, MARBRE, Enum.Material.Limestone)
					cylindre(m, "Toit", 3, 7, CFrame.new(x, y + 16, z) * biblio.DEBOUT, CORAIL, Enum.Material.Slate)
					-- Les ailes face au chemin, sur le flanc de la tour qui le regarde.
					local face = Vector3.new(x, y + 13, z) - n * s * 3.6
					local moyeu = CFrame.lookAt(face, face - n * s) * CFrame.Angles(0, 0, entre(0, 1.5))
					for q = 0, 3 do
						piece(
							m,
							"Aile",
							1.6,
							10,
							0.2,
							moyeu * CFrame.Angles(0, 0, q * math.pi / 2) * CFrame.new(0, 5, 0),
							BOIS,
							Enum.Material.WoodPlanks
						)
					end
				end
			else
				-- Le courant-jet : de longs filets de vent qui filent le long du chemin, à l'écart.
				local m = Instance.new("Model")
				m.Name = "FiletsDuCourant"
				m.Parent = dFormes
				local pts = info.pieces
				for k = 1, #pts - 1, 3 do
					local a, b = pts[k], pts[k + 1]
					local u, n = axes(pts, k)
					local l = math.max(8, Vector3.new(b.x - a.x, 0, b.z - a.z).Magnitude * 1.5)
					for _, s in { -1, 1 } do
						local p = Vector3.new(a.x, 0, a.z) + n * s * entre(18, 26)
						local x, y, z = p.X, a.haut + entre(4, 12), p.Z
						if loinDuChemin(x, y, z, 12, 20, 20) then
							local filet = piece(
								m,
								"Filet",
								0.2,
								0.2,
								l,
								CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z) + u),
								BLANC,
								Enum.Material.Neon
							)
							filet.Transparency = 0.5
							filet.CastShadow = false
						end
					end
				end
			end
		elseif f == "ilots" then
			-- Îlots plantés autour des îlots du chemin.
			local m = Instance.new("Model")
			m.Name = `IlotsPlantes{info.numero}`
			m.Parent = dFormes
			local pts = info.pieces
			for k = 1, 12 do
				local i = math.max(1, math.floor(#pts * k / 13))
				local e = pts[i]
				local u, n = axes(pts, i)
				local s = if k % 2 == 0 then -1 else 1
				local p = Vector3.new(e.x, 0, e.z) + u * entre(-12, 12) + n * s * entre(26, 40)
				local x, y, z = p.X, e.haut + entre(-18, 6), p.Z
				if not loinDuChemin(x, y, z, 14, 20, 20) then
					continue
				end
				local ix = entre(4, 7)
				cylindre(m, "Pelouse", 1.4, ix * 2, CFrame.new(x, y, z) * biblio.DEBOUT, HERBE, Enum.Material.Grass)
				dessous(x, y - 0.7, z, ix, ix, "ilot")
				if k % 3 ~= 0 then
					piece(
						m,
						"Tronc",
						0.9,
						4.5,
						0.9,
						CFrame.new(x, y + 2.9, z),
						Color3.fromRGB(120, 85, 55),
						Enum.Material.Wood
					)
					boule(
						m,
						"Feuillage",
						entre(4.5, 6),
						x,
						y + 6,
						z,
						nuance(melange(HERBE, MENTHE, entre(0, 0.5)), 0.06),
						Enum.Material.Grass
					)
				end
				for _ = 1, 3 do
					boule(
						m,
						"Fleur",
						0.8,
						x + entre(-ix, ix) * 0.6,
						y + 1,
						z + entre(-ix, ix) * 0.6,
						ACCENTS[math.random(1, #ACCENTS)],
						Enum.Material.Fabric
					)
				end
			end
		end
	end
	for _, info in res.etages do
		decorEtage(info)
	end
	for _, l in lanternes do
		local voisins = 0
		for _, b in pieces do
			if ecart(b, l.x, l.x, l.z, l.z) < 2.6 and math.abs(b.haut - l.haut) < 12 then
				voisins += 1
			end
		end
		if voisins <= 1 then -- sa balise seulement
			local lanterne = boule(dEclairage, "Lanterne", 1.2, l.x, l.haut + 3.5, l.z, OR, Enum.Material.Neon)
			if l.eclaire then
				lumiere(lanterne, OR, 16, 0.9)
			end
		end
	end

	-- L'emprise du chemin.
	local xMin, xMax, zMin, zMax = math.huge, -math.huge, math.huge, -math.huge
	for _, b in pieces do
		xMin, xMax = math.min(xMin, b.x1), math.max(xMax, b.x2)
		zMin, zMax = math.min(zMin, b.z1), math.max(zMax, b.z2)
	end
	local MX, MZ = (xMin + xMax) / 2, (zMin + zMax) / 2

	---------------------------------------------------------------------------------------------------------------
	-- Zones mortelles. Sous tout le chemin, au-dessus de la mer de nuages : on tombe dans le blanc, on revient.
	local vide = etiqueter(
		bloc(ciel, "Vide", xMax - xMin + 600, 2, zMax - zMin + 600, MX, BASE - 50, MZ, Color3.fromRGB(0, 0, 0)),
		"Mortel"
	)
	vide.Transparency = 1
	vide.CanCollide = false
	vide.CanQuery = false
	vide.CastShadow = false

	-- Rideaux : au-dessus d'une pièce qui a une pièce bien plus haute à moins de RIDEAU_PORTEE studs (on peut en
	-- tomber jusqu'à elle), de RIDEAU_SOUS studs au-dessus d'elle à RIDEAU_SUR studs sous la plus basse de ces pièces
	-- hautes, sur son emprise élargie de RIDEAU_BORD ; jamais à moins de RIDEAU_MARGE studs (à plat) d'une autre pièce
	-- dont le dessus serait entre leurs bornes élargies (on y saute, on y tombe d'un bord).
	local RIDEAU_PORTEE, RIDEAU_SOUS, RIDEAU_SUR, RIDEAU_BORD, RIDEAU_MARGE = 30, 14, 10, 4, 8
	local dRideaux = dossier("Rideaux")
	local rideaux = {}
	for _, p in pieces do
		local plafond = math.huge
		for _, q in pieces do
			if q.bas >= p.haut + RIDEAU_SOUS + RIDEAU_SUR + 4 and ecart(q, p.x1, p.x2, p.z1, p.z2) < RIDEAU_PORTEE then
				plafond = math.min(plafond, q.bas)
			end
		end
		if plafond == math.huge then
			continue
		end
		local x1, x2, z1, z2 = p.x1 - RIDEAU_BORD, p.x2 + RIDEAU_BORD, p.z1 - RIDEAU_BORD, p.z2 + RIDEAU_BORD
		local y1, y2 = p.haut + RIDEAU_SOUS, plafond - RIDEAU_SUR
		local change = true
		while change and y2 - y1 >= 4 do
			change = false
			for _, s in pieces do
				if
					s ~= p
					and ecart(s, x1, x2, z1, z2) < RIDEAU_MARGE
					and s.haut > y1 - RIDEAU_SOUS
					and s.bas < y2 + RIDEAU_SUR
				then
					if (s.haut + s.bas) / 2 < (y1 + y2) / 2 then
						y1 = s.haut + RIDEAU_SOUS
					else
						y2 = s.bas - RIDEAU_SUR
					end
					change = true
				end
			end
		end
		if y2 - y1 >= 4 then
			local r = etiqueter(
				bloc(dRideaux, "Rideau", x2 - x1, y2 - y1, z2 - z1, (x1 + x2) / 2, y2, (z1 + z2) / 2, BLANC),
				"Mortel"
			)
			r.Transparency = 1
			r.CanCollide = false
			r.CanQuery = false
			r.CastShadow = false
			table.insert(rideaux, { x1 = x1, x2 = x2, z1 = z1, z2 = z2, y1 = y1, y2 = y2 })
		end
	end
	-- Aucun rideau près d'une pièce du chemin qu'on fréquente : il ne tue que celui qui est déjà tombé.
	for _, r in rideaux do
		for _, s in pieces do
			if ecart(s, r.x1, r.x2, r.z1, r.z2) < RIDEAU_MARGE then
				assert(
					s.haut <= r.y1 - RIDEAU_SOUS + 0.01 or s.bas >= r.y2 + RIDEAU_SUR - 0.01,
					`rideau en ({r.x1}, {r.z1}) trop près de {s.nom}`
				)
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Mer de nuages, montagnes de nuages à l'horizon (la profondeur vient de l'Atmosphere de Lighting).
	local mer = fantome(bloc(dHorizon, "MerDeNuages", 3200, 4, 3200, MX, BASE - 80, MZ, BLANC, Enum.Material.Snow))
	mer.CastShadow = false
	for _ = 1, 70 do
		local a, r = entre(0, 2 * math.pi), entre(80, 1300)
		nuage(dHorizon, MX + r * math.cos(a), BASE - 80, MZ + r * math.sin(a), entre(14, 34), 4)
	end
	for k = 1, 16 do
		local a = (k / 16) * 2 * math.pi + entre(-0.1, 0.1)
		local r = entre(1200, 1500)
		local t = entre(160, 320)
		local m = boule(
			dHorizon,
			"MontagneDeNuages",
			t,
			MX + r * math.cos(a),
			BASE - 80 + t * 0.15,
			MZ + r * math.sin(a),
			melange(BLANC, CORAIL, entre(0, 0.15)),
			Enum.Material.Snow
		)
		m.CastShadow = false
	end

	-- Colonnes de nuages sous les étages à plat, qui les portent à l'œil (jamais près d'une autre pièce).
	local dColonnes = dossier("Colonnes", dDecor)
	for _, info in res.etages do
		if info.forme == "couloir" or info.forme == "ilots" or info.forme == "bifurcation" then
			for _, e in info.pieces do
				if math.random() < 0.15 then
					for k = 1, 3 do
						local x, y, z = e.x + entre(-3, 3), e.haut - 10 - k * 11, e.z + entre(-3, 3)
						if loinDuChemin(x, y, z, 12, 0, 40) then
							nuage(dColonnes, x, y, z, entre(7, 11) - k, 3)
						end
					end
				end
			end
		end
	end

	-- L'île du château, au milieu de l'anneau, 100 studs au-delà de l'arrivée dans l'axe du dernier saut (le pont des
	-- tempêtes y mène) : le but qu'on voit de partout en montant (le clin d'œil : un drapeau gwenn-ha-du au sommet du
	-- donjon).
	local dIle = dossier("IleCentrale", dDecor)
	local finale = res.etages[ETAGE_FINAL].pieces
	local versIle = Vector3.new(arrivee.x - finale[#finale - 1].x, 0, arrivee.z - finale[#finale - 1].z).Unit
	local IX, IZ = arrivee.x + versIle.X * 100, arrivee.z + versIle.Z * 100
	local yIle = arrivee.haut - 14
	local sol =
		cylindre(dIle, "Pelouse", 3, 110, CFrame.new(IX, yIle - 1.5, IZ) * biblio.DEBOUT, HERBE, Enum.Material.Grass)
	sol.CanCollide = false
	local h = 3
	for k = 1, 6 do
		local dia = 110 * (1 - k * 0.15)
		cylindre(
			dIle,
			"Roche",
			9,
			dia,
			CFrame.new(IX, yIle - h - 4.5, IZ) * biblio.DEBOUT,
			Color3.fromRGB(125 - k * 7, 115 - k * 7, 120 - k * 6),
			Enum.Material.Slate
		)
		h += 9
	end
	local function tour(x: number, z: number, dia: number, hauteur: number)
		cylindre(
			dIle,
			"Tour",
			hauteur,
			dia,
			CFrame.new(x, yIle + hauteur / 2, z) * biblio.DEBOUT,
			Color3.fromRGB(244, 242, 236),
			Enum.Material.Limestone
		)
		for k = 0, 3 do
			local d = dia * (1.15 - k * 0.3)
			cylindre(
				dIle,
				"Toit",
				3,
				math.max(d, 1),
				CFrame.new(x, yIle + hauteur + 1.5 + k * 3, z) * biblio.DEBOUT,
				LAVANDE,
				Enum.Material.Slate
			)
		end
		for k = 1, 4 do
			local a = k * math.pi / 2
			local fenetre = piece(
				dIle,
				"Fenetre",
				1.4,
				3,
				0.3,
				CFrame.new(x + math.cos(a) * dia / 2, yIle + hauteur * 0.7, z + math.sin(a) * dia / 2)
					* CFrame.Angles(0, -a + math.pi / 2, 0),
				OR,
				Enum.Material.Neon
			)
			if k == 1 then
				lumiere(fenetre, OR, 16, 0.8)
			end
		end
	end
	tour(IX, IZ, 18, 60)
	for k = 1, 5 do
		local a = k * 2 * math.pi / 5
		tour(IX + math.cos(a) * 26, IZ + math.sin(a) * 26, 9, entre(28, 38))
	end
	for k = 1, 5 do
		local a, b = k * 2 * math.pi / 5, (k + 1) * 2 * math.pi / 5
		local x1, z1, x2, z2 =
			IX + math.cos(a) * 26, IZ + math.sin(a) * 26, IX + math.cos(b) * 26, IZ + math.sin(b) * 26
		local l = math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2)
		piece(
			dIle,
			"Rempart",
			l,
			14,
			3,
			CFrame.lookAt(Vector3.new((x1 + x2) / 2, yIle + 7, (z1 + z2) / 2), Vector3.new(x2, yIle + 7, z2))
				* CFrame.Angles(0, math.pi / 2, 0),
			Color3.fromRGB(236, 232, 224),
			Enum.Material.Limestone
		)
	end
	piece(dIle, "Mat", 0.5, 14, 0.5, CFrame.new(IX, yIle + 79, IZ), Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
	for k = 0, 8 do
		-- Gwenn-ha-du : neuf bandes noires et blanches (le canton d'hermines est suggéré par un carré blanc).
		piece(
			dIle,
			"Drapeau",
			0.1,
			0.6,
			9,
			CFrame.new(IX, yIle + 85.7 - k * 0.6, IZ + 4.8),
			if k % 2 == 0 then Color3.fromRGB(20, 20, 20) else BLANC,
			Enum.Material.Fabric
		)
	end
	piece(dIle, "Hermines", 0.12, 3, 4, CFrame.new(IX, yIle + 84.8, IZ + 2.3), BLANC, Enum.Material.Fabric)
	for _ = 1, 26 do
		local a, r = entre(0, 2 * math.pi), entre(36, 52)
		local x, z = IX + math.cos(a) * r, IZ + math.sin(a) * r
		local s = entre(0.8, 1.3)
		piece(
			dIle,
			"Tronc",
			1 * s,
			6 * s,
			1 * s,
			CFrame.new(x, yIle + 3 * s, z),
			Color3.fromRGB(120, 85, 55),
			Enum.Material.Wood
		)
		boule(
			dIle,
			"Feuillage",
			6 * s,
			x,
			yIle + 7 * s,
			z,
			melange(Color3.fromRGB(90, 190, 100), MENTHE, entre(0, 0.5)),
			Enum.Material.Grass
		)
	end
	lumiere(boule(dEclairage, "Phare", 3, IX, yIle + 68, IZ, OR, Enum.Material.Neon), OR, 60, 1.5)

	-- Autour du chemin : îlots, montgolfières, cerfs-volants, oiseaux, arcs-en-ciel, touffes de nuages, hors de son
	-- emprise (de 40 à 150 studs au-delà), de la mer de nuages jusqu'au-dessus de l'arrivée.
	local dAlentours = dossier("Alentours", dDecor)
	local yHaut = arrivee.haut + 30
	for k = 1, 72 do
		local x, z
		local ecartBord = entre(40, 150)
		local bord = k % 4
		if bord == 0 then
			x, z = entre(xMin - ecartBord, xMax + ecartBord), zMin - ecartBord
		elseif bord == 1 then
			x, z = xMax + ecartBord, entre(zMin, zMax)
		elseif bord == 2 then
			x, z = entre(xMin - ecartBord, xMax + ecartBord), zMax + ecartBord
		else
			x, z = xMin - ecartBord, entre(zMin, zMax)
		end
		local y = entre(BASE - 40, yHaut)
		local genre = k % 6
		if genre == 0 then
			-- Montgolfière.
			local couleur = ACCENTS[k % #ACCENTS + 1]
			boule(dAlentours, "Ballon", 14, x, y + 12, z, couleur, Enum.Material.Fabric)
			for b = 0, 3 do
				piece(
					dAlentours,
					"Bande",
					14.2,
					1.2,
					1.2,
					CFrame.new(x, y + 12, z) * CFrame.Angles(0, b * math.pi / 4, 0),
					BLANC,
					Enum.Material.Fabric
				)
			end
			piece(dAlentours, "Nacelle", 3.5, 2.5, 3.5, CFrame.new(x, y + 1, z), BOIS, Enum.Material.WoodPlanks)
			lumiere(
				boule(dAlentours, "Bruleur", 0.8, x, y + 4.5, z, Color3.fromRGB(255, 160, 60), Enum.Material.Neon),
				Color3.fromRGB(255, 170, 80),
				12,
				1
			)
		elseif genre == 1 then
			-- Îlot avec un arbre.
			local ix = entre(5, 9)
			cylindre(
				dAlentours,
				"Pelouse",
				1.5,
				ix * 2,
				CFrame.new(x, y, z) * biblio.DEBOUT,
				HERBE,
				Enum.Material.Grass
			)
			cylindre(
				dAlentours,
				"Roche",
				4,
				ix * 1.6,
				CFrame.new(x, y - 2.7, z) * biblio.DEBOUT,
				Color3.fromRGB(115, 108, 116),
				Enum.Material.Slate
			)
			cylindre(
				dAlentours,
				"Roche",
				4,
				ix * 0.9,
				CFrame.new(x, y - 6.7, z) * biblio.DEBOUT,
				Color3.fromRGB(100, 94, 102),
				Enum.Material.Slate
			)
			piece(
				dAlentours,
				"Tronc",
				1,
				5,
				1,
				CFrame.new(x, y + 3.2, z),
				Color3.fromRGB(120, 85, 55),
				Enum.Material.Wood
			)
			boule(dAlentours, "Feuillage", 5.5, x, y + 6.5, z, Color3.fromRGB(95, 190, 105), Enum.Material.Grass)
			boule(dAlentours, "Fleur", 0.8, x + 2, y + 1, z + 1, CORAIL, Enum.Material.Fabric)
		elseif genre == 2 then
			-- Cerf-volant et sa queue.
			local couleur = ACCENTS[(k + 2) % #ACCENTS + 1]
			piece(
				dAlentours,
				"CerfVolant",
				0.2,
				4,
				4,
				CFrame.new(x, y + 10, z) * CFrame.Angles(math.rad(45), entre(0, 6), 0),
				couleur,
				Enum.Material.Fabric
			)
			for q = 1, 5 do
				piece(
					dAlentours,
					"Queue",
					0.2,
					0.6,
					0.9,
					CFrame.new(x, y + 8 - q * 1.2, z + q * 0.5),
					ACCENTS[q % #ACCENTS + 1],
					Enum.Material.Fabric
				)
			end
		elseif genre == 3 then
			-- Vol d'oiseaux.
			for o = 1, 5 do
				local ox, oy, oz = x + o * 2.2, y + 15 + math.abs(o - 3) * 0.8, z + math.abs(o - 3) * 1.8
				for _, s in { -1, 1 } do
					piece(
						dAlentours,
						"Aile",
						1.4,
						0.1,
						0.5,
						CFrame.new(ox, oy, oz + s * 0.6) * CFrame.Angles(s * 0.3, 0, 0),
						Color3.fromRGB(70, 75, 90),
						Enum.Material.Fabric
					)
				end
			end
		elseif genre == 4 then
			-- Arc-en-ciel : sept arcs fins.
			local couleurs = {
				Color3.fromRGB(255, 80, 80),
				Color3.fromRGB(255, 160, 60),
				Color3.fromRGB(255, 230, 80),
				Color3.fromRGB(110, 220, 110),
				Color3.fromRGB(90, 170, 255),
				Color3.fromRGB(120, 100, 230),
				Color3.fromRGB(190, 110, 230),
			}
			for b, couleur in couleurs do
				local rayon = 22 - b * 0.9
				for s = 0, 8 do
					local a = math.pi * s / 8
					local arc = piece(
						dAlentours,
						"ArcEnCiel",
						0.9,
						0.9,
						rayon * math.pi / 8 + 0.4,
						CFrame.new(x + math.cos(a) * rayon, y + math.sin(a) * rayon, z)
							* CFrame.Angles(0, 0, a)
							* CFrame.Angles(math.pi / 2, 0, 0),
						couleur,
						Enum.Material.Neon
					)
					arc.Transparency = 0.45
					arc.CastShadow = false
				end
			end
		else
			nuage(dAlentours, x, y, z, entre(8, 16), 6)
		end
	end

	-- Clin d'œil : l'arrêt de bus du départ (« Nuage 9 »), derrière la balise, sans la toucher.
	local dArret = dossier("Arret", dDecor)
	local ax, az = x0 - 14, z0 - 4
	piece(dArret, "Poteau", 0.4, 9, 0.4, CFrame.new(ax, BASE - 1, az), Color3.fromRGB(70, 70, 75), Enum.Material.Metal)
	local plaque = piece(
		dArret,
		"Plaque",
		4.6,
		2.4,
		0.3,
		CFrame.new(ax, BASE + 4, az),
		Color3.fromRGB(215, 40, 50),
		Enum.Material.Metal
	)
	texte(Enum.NormalId.Front, "Arrêt Nuage 9", Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 40, 50)).Parent =
		plaque
	texte(Enum.NormalId.Back, "Arrêt Nuage 9", Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 40, 50)).Parent =
		plaque
	nuage(dArret, ax, BASE - 6, az, 6, 3)

	-- Panneau du classement du monde, au départ, côté vide (src/serveur/Classement.luau remplit sa liste).
	biblio.tableau(
		ciel,
		x0 + 2,
		BASE,
		z0 - 19,
		Enum.NormalId.Back,
		"TableauTemps_ciel",
		"MEILLEURS TEMPS · CIEL",
		OR,
		true
	)

	-- Dernier dégagement : un ornement traversable du décor qui frôle une pièce du chemin autre que celle sous laquelle
	-- il est semblerait en prolonger le bord sans porter (verifier-bords) : il est retiré. Les formes empilées (spirale,
	-- tour, épingles) rapprochent des pièces qui ne se suivent pas, d'où ce contrôle d'ensemble.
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
	local marches = {}
	for _, d in dChemin:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:match("^Pas%d+$") or d.Name:match("^Bis%d+$")) then
			local mn, mx = boite(d)
			table.insert(marches, { mn = mn, mx = mx })
		end
	end
	local retires = 0
	local degages = {}
	for _, c in dDecor:GetDescendants() do
		if not c:IsA("BasePart") or c.CanCollide or c.Transparency >= 0.95 then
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

	-- Nappes de garde communes là où les protections du monde ne couvrent pas une chute sur un tronçon déjà
	-- franchi (Etages.garder, même règle que verifier-mondes.luau).
	print(`Ciel : {Etages.garder(ciel, dRideaux)} nappes de garde communes`)

	-- Statistiques de construction (lues dans la sortie de generer.luau).
	local parties = 0
	for _, d in ciel:GetDescendants() do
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
			"Ciel : %d pièces, %d pas, chemin %.0f studs, emprise %.0f × %.0f, arrivée à %.0f ; passerelles %d, vents %d, nuages porteurs %d, montgolfières %d, blocs %d, effondrables %d, moulins %d, courants-jets %d, cloches %d, %d rideaux, %d ornements retirés ; étages %s",
			parties,
			res.rang,
			res.longueur,
			xMax - xMin,
			zMax - zMin,
			arrivee.haut - BASE,
			nb.L,
			nb.V,
			nb.A,
			nb.H,
			nb.B,
			nb.E,
			nb.G,
			nb.T,
			nb.K,
			#rideaux,
			retires,
			table.concat(formes, " ")
		)
	)

	biblio.calibrerSurfaces(ciel)
	return ciel
end
