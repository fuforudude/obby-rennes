-- Construction « Ciel » : le monde 3 (spec docs/specs/2026-12-15-agrandissement-vague2.md, critères 4 à 8 ; contrats
-- docs/contrats-mondes.md). `return function(R, biblio) … return modele end`, appelé par outils/monde/generer.luau.
-- Contrôle : outils/monde/verifier-mondes.luau (sauts tenables à la pose réelle des obstacles, fenêtres, dérives,
-- zigzag d'au moins 6 étages qui montent).
--
-- Ambiance : au-dessus d'une mer de nuages, en plein jour, un grand escalier de nuages en zigzag qui monte vers une
-- île flottante et son château blanc. Palette : blanc nuage, bleu ciel, or, corail, menthe. Matières : neige (nuages),
-- planches (passerelles), ardoise et herbe (îles), métal doré (balises).
-- Le chemin (pièces « Pas<rang> ») : 24 étapes sur 8 étages de 3 étapes. Chaque étage file dans un sens (le premier
-- vers +X), la montée (une dalle, une montgolfière, un bac qui traverse) le fait passer ETAGE_H plus haut et environ 40
-- studs plus loin vers +Z, et le suivant repart dans l'autre sens : d'en haut, on voit les étages faits, et aucun
-- n'est au-dessus d'un autre. Les 12 premières étapes gardent leur nom et leurs obstacles de la vague 1 (le checkpoint
-- 7 de l'ancien Ciel est le 7 du nouveau). Difficulté en dents de scie : elle monte le long d'un étage et retombe un
-- peu au suivant, de 0 (premier étage) à 1 (dernier). Obstacles : passerelles, plateformes mobiles
-- (« PlateformeMobile »), vents (« Vent »), blocs qui disparaissent (« BlocRythme »), plateformes qui s'effondrent
-- (« Effondrable »), et à partir du 5e étage moulins qui tournent (« Helice ») et courants-jets (« TapisRoulant »).
-- Checkpoints : tag « Checkpoint », attributs « Numero » (0..24) et « Monde » = « ciel ».
-- Chute : une zone mortelle sous tout le chemin, et des rideaux mortels invisibles (« Rideau ») dans le vide entre deux
-- étages, à RIDEAU_MARGE studs au moins de toute pièce du chemin : une chute vers un étage déjà franchi passe par un
-- rideau et renvoie au checkpoint, au lieu de poser le joueur en arrière.
-- Grandes échelles : mer de nuages, montagnes de nuages à l'horizon, île du château au sommet ; moyennes : îlots,
-- montgolfières, arcs-en-ciel, colonnes de nuages sous les étages ; petites : touffes de nuages, oiseaux,
-- cerfs-volants, lanternes. Clins d'œil rennais rares : un drapeau gwenn-ha-du sur le château, un arrêt de bus
-- « Nuage 9 » au départ.
-- Rien de ce qui touche le chemin n'est fantôme : le décor fin est sous les pièces (1,2 stud de vide) ou loin d'elles
-- (outils/monde/verifier-bords.luau).
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, fantome, boule, cylindre, piece =
		biblio.bloc, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Chaine = biblio.chaine

	math.randomseed(20261215)
	local function entre(a: number, b: number): number
		return a + (b - a) * math.random()
	end
	local function melange(a, b, t: number)
		return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
	end

	local ID = "ciel"
	local CX, CZ = 3000, 0 -- loin du tuto (x -60..900) et de l'usine (x 6000) : le streaming ne charge que les environs
	local BASE = 300

	local BLANC = Color3.fromRGB(246, 249, 255)
	local OMBRE_NUAGE = Color3.fromRGB(214, 226, 245)
	local BLEU = Color3.fromRGB(110, 180, 255)
	local OR = Color3.fromRGB(255, 205, 80)
	local CORAIL = Color3.fromRGB(255, 140, 160)
	local MENTHE = Color3.fromRGB(110, 225, 185)
	local LAVANDE = Color3.fromRGB(170, 150, 255)
	local BOIS = Color3.fromRGB(196, 140, 86)
	local ACCENTS = { OR, CORAIL, MENTHE, LAVANDE, BLEU }

	local ciel = Instance.new("Model")
	ciel.Name = "Ciel"
	ciel:SetAttribute("Monde", ID)
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or ciel
		return f
	end
	local dDecor = dossier("Decor")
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
	local function nuage(parent, x: number, y: number, z: number, taille: number, n: number?)
		for i = 1, n or 5 do
			local b = boule(
				parent,
				"Nuage",
				taille * entre(0.55, 1),
				x + entre(-taille, taille) * 0.7,
				y + entre(-0.15, 0.25) * taille,
				z + entre(-taille, taille) * 0.7,
				melange(BLANC, OMBRE_NUAGE, entre(0, 0.5)),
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
	-- Le chemin.
	local chaine = Chaine.nouvelle()
	local videTenable = Chaine.videTenable

	-- Étapes : nom (vu par le joueur sur la balise du checkpoint qui l'ouvre), recette (une lettre par pièce après le
	-- checkpoint ; entre crochets, la montée vers l'étage suivant, qui part vers +Z).
	--   d dalle fixe · L passerelle · V passerelle dans le vent · A plateforme qui avance · H qui monte · C qui
	--   traverse vers l'étage suivant (montée seulement) · B bloc qui disparaît · E plateforme qui s'effondre ·
	--   G moulin qui tourne · T courant-jet qui porte en avant
	local NB_ETAGES, PAR_ETAGE, ETAGE_H = 8, 3, 24
	local ETAPES = {
		-- Étage 1 (vers +X)
		{ "Envol", "ddddddddd" },
		{ "Passerelles", "LddddLdddd" },
		{ "Nuages porteurs", "dddAd[dHd]dAddd" },
		-- Étage 2 (vers -X)
		{ "Courants d'air", "ddVddVdddd" },
		{ "Clignotants", "ddBBBddBBBd" },
		{ "Montgolfières", "ddHdd[dCH]ddd" },
		-- Étage 3
		{ "Rafales", "dVdVAddVdd" },
		{ "Éclipses", "dBBBBdEdBBBd" },
		{ "Ascenseurs", "dHdAd[dCH]ddd" },
		-- Étage 4
		{ "Tempête", "dVAdVBBdAdd" },
		{ "Éphémères", "dEdBBBHdEdBBd" },
		{ "Mi-ciel", "dVAdBBEdHd[dCH]Vdd" },
		-- Étage 5 : les moulins et les courants-jets arrivent
		{ "Moulins", "ddGddGdddd" },
		{ "Courant-jet", "dTdBBdTdVdd" },
		{ "Girouettes", "dGdAdEd[dHC]dGdd" },
		-- Étage 6
		{ "Giboulées", "dBBBdEdBBBdVd" },
		{ "Arc-en-ciel", "dLdHdTdGdAd" },
		{ "Front froid", "dVdVBBd[dHC]EdGdd" },
		-- Étage 7
		{ "Cumulonimbus", "dGdVAdBBdEdHd" },
		{ "Œil du cyclone", "dVBBdGdTdVAdd" },
		{ "Stratosphère", "dEdBBBdGd[dCH]VAdEd" },
		-- Étage 8
		{ "Aurore", "dHdGdBBBdTdVd" },
		{ "Zénith", "dVAdGdEdBBBdHdd" },
		{ "Dernier nuage", "dVAdBBEdHdVBBBdGdAd" },
	}
	local ARRIVEE = "Porte du ciel"
	local NB = #ETAPES -- 24 = Mondes.obtenir("ciel").nbEtapes
	assert(NB == NB_ETAGES * PAR_ETAGE, "une étape de trop ou de moins")

	local dChemin = dossier("Chemin")
	local dObstacles = dossier("Obstacles")

	-- Le dessous d'une pièce du chemin : nuage, îlot rocheux ou poutres, toujours 1,2 stud sous elle.
	local function dessous(parent, x: number, bas: number, z: number, hx: number, hz: number, style: string)
		local y = bas - 1.2
		if style == "nuage" then
			for _ = 1, 3 do
				local t = math.max(hx, hz) * entre(1.1, 1.6)
				local b = boule(
					parent,
					"Nuage",
					t,
					x + entre(-hx, hx) * 0.5,
					y - t / 2,
					z + entre(-hz, hz) * 0.5,
					melange(BLANC, OMBRE_NUAGE, entre(0.1, 0.6)),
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
					parent,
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
				parent,
				"Pointe",
				3,
				r * 0.4,
				CFrame.new(x, y - h - 1.5, z) * biblio.DEBOUT,
				Color3.fromRGB(90, 84, 92),
				Enum.Material.Slate
			)
		else -- poutres sous une passerelle
			for _, s in { -1, 1 } do
				if hx > hz then
					piece(
						parent,
						"Poutre",
						hx * 2 - 1,
						0.8,
						0.8,
						CFrame.new(x, y - 0.4, z + s * (hz - 0.8)),
						Color3.fromRGB(150, 100, 60),
						Enum.Material.Wood
					)
				else
					piece(
						parent,
						"Poutre",
						0.8,
						0.8,
						hz * 2 - 1,
						CFrame.new(x + s * (hx - 0.8), y - 0.4, z),
						Color3.fromRGB(150, 100, 60),
						Enum.Material.Wood
					)
				end
			end
		end
	end

	local accentEtape = OR

	local function dallePas(parent, x: number, haut: number, z: number, hx: number, hz: number, accent, style: string)
		local materiau = if style == "planche"
			then Enum.Material.WoodPlanks
			elseif style == "ilot" then Enum.Material.Grass
			else Enum.Material.Snow
		local couleur = if style == "planche"
			then BOIS
			elseif style == "ilot" then Color3.fromRGB(120, 205, 110)
			else melange(BLANC, accent, 0.12)
		local p = bloc(parent, "Pas", hx * 2, 1.2, hz * 2, x, haut, z, couleur, materiau)
		contour(p, accent, 0.07)
		dessous(dDecor, x, haut - 1.2, z, hx, hz, if style == "planche" then "poutres" else style)
		return p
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
			Enum.Material.Metal
		)
		p:SetAttribute("Numero", numero)
		p:SetAttribute("Monde", ID)
		etiqueter(p, "Checkpoint")
		contour(p, OR, 0.12)
		local marque =
			fantome(bloc(dChemin, `Marque{numero}`, 4, 0.05, 4, x, haut + 0.05, z, p.Color, Enum.Material.Neon))
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(20, 30, 40), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then nom else `{numero} · {nom}`, OR, 6, 300)
		-- Quatre lanternes dorées qui flottent aux coins, sans toucher la dalle ; deux éclairent (25 balises).
		for k, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			local lanterne = boule(
				dEclairage,
				"Lanterne",
				1.2,
				x + c[1] * (h + 1.8),
				haut + 3.5,
				z + c[2] * (h + 1.8),
				OR,
				Enum.Material.Neon
			)
			if k % 2 == 1 then
				lumiere(lanterne, OR, 16, 0.9)
			end
		end
		dessous(dDecor, x, haut - 1.4, z, h, h, "ilot")
		return p
	end

	-- Emprise au sol de chaque pièce du chemin (course comprise pour ce qui bouge) et son étage (n + 0,5 : la montée de
	-- l'étage n au suivant) : de quoi poser les rideaux mortels entre les étages, loin du chemin.
	type Emprise = { x1: number, x2: number, z1: number, z2: number, haut: number, etage: number }
	local emprises: { Emprise } = {}
	local function noter(x1: number, x2: number, z1: number, z2: number, haut: number, etage: number)
		table.insert(emprises, { x1 = x1, x2 = x2, z1 = z1, z2 = z2, haut = haut, etage = etage })
	end
	local function noterPart(p, etage: number)
		local pos, s = p.CFrame.Position, p.Size
		noter(pos.X - s.X / 2, pos.X + s.X / 2, pos.Z - s.Z / 2, pos.Z + s.Z / 2, pos.Y + s.Y / 2, etage)
	end

	local function hauteurEtage(f: number): number
		return BASE + ETAGE_H * (f - 1)
	end

	local x0, z0 = CX - 300, CZ - 150
	local depart = balise(0, x0, BASE, z0, "Ciel")
	chaine.ajouter(depart)
	noterPart(depart, 1)

	local etage, sens, zEtage = 1, 1, z0 -- étage courant, son sens sur X et la ligne (z) qu'il suit
	local phase = 0 -- instant où la pièce précédente est au bout de sa course (plateformes) ou repart (blocs)
	local precMobile = false
	local decalageBloc = 0
	local nbMoulins = 0

	local function capEtage(): (number, number)
		return sens, math.clamp((zEtage - chaine.prec.z) * 0.08 + entre(-0.1, 0.1), -0.3, 0.3)
	end

	local function poserFixe(dx, dz, vide: number, montee: number, hx: number, hz: number, style: string, ou: number)
		local x, z = chaine.placer(dx, dz, vide, hx, hz)
		local p = dallePas(dChemin, x, chaine.prec.haut + montee, z, hx, hz, accentEtape, style)
		chaine.ajouter(p)
		noterPart(p, ou)
		precMobile = false
		return p
	end

	for e, etape in ETAPES do
		local nom, recette = etape[1], etape[2]
		local rangEtage = (e - 1) % PAR_ETAGE -- 0, 1, 2 dans son étage
		-- Dents de scie : +0,15 par étape le long d'un étage, +0,1 d'un étage au suivant.
		local d = math.clamp(0.1 * ((e - 1) // PAR_ETAGE) + 0.15 * rangEtage, 0, 1)
		accentEtape = ACCENTS[(e - 1) % #ACCENTS + 1]
		local serre = 0.36 + 0.44 * d -- part du vide tenable : 0,36 (tuto) à 0,80
		local demi = 4.6 - 1.4 * d
		local monteeHaut = 1 + 4 * d

		-- Les pièces de la recette, la montée marquée, et combien il en reste dans leur tronçon (étage ou montée).
		local jetons = {}
		local dansMontee = false
		for i = 1, #recette do
			local c = recette:sub(i, i)
			if c == "[" or c == "]" then
				dansMontee = c == "["
			else
				table.insert(jetons, { c = c, montee = dansMontee })
			end
		end
		for i = #jetons, 1, -1 do
			local suivant = jetons[i + 1]
			jetons[i].reste = if suivant and suivant.montee == jetons[i].montee then suivant.reste + 1 else 1
		end
		assert(#jetons == 0 or not jetons[#jetons].montee, `{nom} : la montée finit avant le checkpoint`)

		local apresMontee = false
		for i, jeton in jetons do
			local c = jeton.c
			local avant = jetons[i - 1]
			if avant and avant.montee and not jeton.montee then
				-- Fin de la montée : l'étage suivant repart dans l'autre sens, sur la ligne où la montée l'a posé.
				etage += 1
				sens = -sens
				zEtage = chaine.prec.z
				apresMontee = true
			end
			local ou = if jeton.montee then etage + 0.5 else etage
			local dx, dz
			if jeton.montee then
				dx, dz = 0, 1
			else
				dx, dz = capEtage()
			end
			local objectif = if jeton.montee
				then hauteurEtage(etage + 1) - 4
				else hauteurEtage(etage) + 2.5 * (if apresMontee then 0 else rangEtage + 1)
			local reste = objectif - chaine.prec.haut
			local montee = if jeton.montee
				then math.clamp(reste / jeton.reste + entre(-0.5, 0.5), 0, 6)
				else math.clamp(reste / jeton.reste + entre(-1.5, 1.5), -2.5, monteeHaut)
			local hx, hz = demi * entre(0.9, 1.15), demi * entre(0.9, 1.15)
			local partSerre = if precMobile then 0.5 else serre
			local precC = if avant then avant.c else ""
			if c == "V" or precC == "V" then
				partSerre = math.min(partSerre, 0.55) -- le vent dévie le saut : on le garde court
			end
			assert(c ~= "C" or jeton.montee, `{nom} : un bac qui traverse ne sert qu'à la montée`)
			if c == "d" then
				local style = if (i + e) % 3 == 0 then "ilot" else "nuage"
				poserFixe(dx, dz, videTenable(montee) * partSerre * entre(0.92, 1.05), montee, hx, hz, style, ou)
			elseif c == "L" or c == "V" then
				-- Passerelle : longue dans le sens de l'étage, étroite en travers.
				local long = 13 + 3 * d
				local large = if c == "V" then 4.2 else 3.2
				local p = poserFixe(dx, dz, videTenable(montee) * partSerre, montee, long, large, "planche", ou)
				if c == "V" then
					-- Le vent pousse en travers de la passerelle, vers +Z aux étages impairs, vers -Z aux pairs.
					local pos = p.CFrame.Position
					local dir = Vector3.new(0, 0, if etage % 2 == 1 then 1 else -1)
					local zone = fantome(
						bloc(dObstacles, "Vent", long * 2, 9, large * 2, pos.X, chaine.prec.haut + 9.5, pos.Z, BLANC)
					)
					zone.Transparency = 1
					zone.CastShadow = false
					zone:SetAttribute("Direction", dir)
					zone:SetAttribute("Vitesse", 8 + 4 * d)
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
					souffle.EmissionDirection = if dir.Z > 0 then Enum.NormalId.Back else Enum.NormalId.Front
					souffle.Parent = zone
				end
			elseif c == "A" or c == "H" or c == "C" then
				-- Plateforme mobile : posée à sa pose de repos (bout proche), la pièce suivante part de l'autre bout.
				local m = math.sqrt(dx * dx + dz * dz)
				local ux, uz = dx / m, dz / m
				local deplacement
				if c == "A" then
					deplacement = Vector3.new(ux, 0, uz) * (12 + 4 * d)
				elseif c == "H" then
					deplacement = Vector3.new(0, 9 + 3 * d, 0)
				else
					deplacement = Vector3.new(0, 0, 12 + 4 * d) -- vers l'étage suivant
				end
				local periode = 6.5
				local montee0 = if c == "H" then math.min(montee, 0.5) else math.min(montee, 1)
				local x, z = chaine.placer(dx, dz, videTenable(montee0) * 0.5, 4, 4)
				local haut = chaine.prec.haut + montee0
				local p =
					bloc(dChemin, "Pas", 8, 1.2, 8, x, haut, z, melange(BLANC, accentEtape, 0.35), Enum.Material.Snow)
				contour(p, accentEtape, 0.1)
				p:SetAttribute("Deplacement", deplacement)
				p:SetAttribute("Periode", periode)
				-- À sa pose quand la pièce précédente (si elle bouge) est au bout de sa course.
				local decalage = if precMobile then phase else (e * 1.7 + i) % periode
				p:SetAttribute("Decalage", decalage)
				etiqueter(p, "PlateformeMobile")
				-- La nacelle d'une montgolfière : un ballon au-dessus, qui suit (enfants : même mouvement rigide).
				if c == "H" then
					local ballon = boule(p, "Ballon", 9, x, haut + 13, z, CORAIL, Enum.Material.Fabric)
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
				else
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
				end
				local bx, bz = x + deplacement.X, z + deplacement.Z
				chaine.ajouter(p, { x = bx, z = bz, haut = haut + deplacement.Y, hx = 4, hz = 4 })
				noter(
					math.min(x, bx) - 4,
					math.max(x, bx) + 4,
					math.min(z, bz) - 4,
					math.max(z, bz) + 4,
					haut + deplacement.Y,
					ou
				)
				phase = decalage + periode / 2
				precMobile = true
			elseif c == "G" then
				-- Moulin : une planche qui tourne sur son moyeu, au-dessus d'un nuage (rayon 9,3, sous HELICE_RAYON_MAX).
				nbMoulins += 1
				local montee0 = math.min(montee, 0.5)
				local x, z = chaine.placer(dx, dz, videTenable(montee0) * 0.45, 9, 2.2)
				local haut = chaine.prec.haut + montee0
				local p = bloc(dChemin, "Pas", 18, 1.2, 4.4, x, haut, z, BOIS, Enum.Material.WoodPlanks)
				contour(p, accentEtape, 0.09)
				p:SetAttribute("Vitesse", (if nbMoulins % 2 == 0 then -1 else 1) * (36 + 24 * d))
				p:SetAttribute("Decalage", 0)
				etiqueter(p, "Helice")
				-- Moyeu et bouts peints, plats sur la planche : ils tournent avec elle.
				local moyeu = fantome(
					cylindre(p, "Moyeu", 0.3, 3, CFrame.new(x, haut + 0.15, z) * biblio.DEBOUT, OR, Enum.Material.Metal)
				)
				moyeu.CanCollide = false
				for _, s in { -1, 1 } do
					fantome(bloc(p, "Bout", 2, 0.05, 4.4, x + s * 8, haut + 0.05, z, accentEtape, Enum.Material.Neon))
				end
				nuage(dDecor, x, haut - 8, z, 6, 4)
				-- L'emprise est la même à chaque demi-tour : on repart de l'autre bout.
				chaine.ajouter(p)
				noter(x - 9.3, x + 9.3, z - 9.3, z + 9.3, haut, ou)
				precMobile = true
				phase = 0
			elseif c == "T" then
				-- Courant-jet : un tapis de nuage qui porte vers l'avant de l'étage.
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), 9, 2.8)
				local haut = chaine.prec.haut + montee
				local p =
					bloc(dChemin, "Pas", 18, 1.2, 5.6, x, haut, z, Color3.fromRGB(200, 228, 255), Enum.Material.Glass)
				contour(p, accentEtape, 0.08)
				p:SetAttribute("Direction", Vector3.new(sens, 0, 0))
				p:SetAttribute("Vitesse", 8 + 4 * d)
				etiqueter(p, "TapisRoulant")
				for k = -3, 3 do
					local chevron = fantome(
						bloc(dChemin, "Chevron", 0.6, 0.05, 2.4, x + k * 2.4, haut + 0.05, z, BLANC, Enum.Material.Neon)
					)
					chevron.CFrame = chevron.CFrame * CFrame.Angles(0, if sens > 0 then 0 else math.pi, 0)
				end
				dessous(dDecor, x, haut - 1.2, z, 9, 2.8, "nuage")
				chaine.ajouter(p)
				noterPart(p, ou)
				precMobile = false
			elseif c == "B" then
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.62), 2.6, 2.6)
				local p = bloc(
					dChemin,
					"Pas",
					5.2,
					1.2,
					5.2,
					x,
					chaine.prec.haut + montee,
					z,
					accentEtape,
					Enum.Material.Glass
				)
				p.Transparency = 0.15
				contour(p, BLANC, 0.08)
				decalageBloc = if precC == "B" then decalageBloc + 1.4 else (e * 0.9) % 4.2
				p:SetAttribute("Periode", 4.2)
				p:SetAttribute("DureeAbsence", 1.4)
				p:SetAttribute("Decalage", decalageBloc)
				etiqueter(p, "BlocRythme")
				chaine.ajouter(p)
				noterPart(p, ou)
				precMobile = false
			elseif c == "E" then
				local p =
					poserFixe(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), montee, 3.2, 3.2, "nuage", ou)
				p.Color = Color3.fromRGB(255, 225, 200)
				p.Material = Enum.Material.Sand
				p:SetAttribute("DelaiChute", 0.5)
				p:SetAttribute("DelaiRetour", 4)
				etiqueter(p, "Effondrable")
			else
				error(`{nom} : pièce « {c} » inconnue`)
			end
		end
		-- Le checkpoint suivant (le dernier : l'arrivée), dans l'axe de l'étage : jamais sur la montée.
		local dx, dz = capEtage()
		local hb = if e == NB then 9 else 6
		local objectif = hauteurEtage(etage) + 2.5 * (if apresMontee then 0 else rangEtage + 1)
		local montee = math.clamp(objectif - chaine.prec.haut, -1, 2)
		local x, z = chaine.placer(dx, dz, videTenable(montee) * 0.5, hb, hb)
		local p = balise(e, x, chaine.prec.haut + montee, z, if e == NB then ARRIVEE else ETAPES[e + 1][1])
		chaine.ajouter(p)
		noterPart(p, etage)
		precMobile = false
	end
	assert(etage == NB_ETAGES, `{etage} étages au lieu de {NB_ETAGES}`)
	local arrivee = chaine.prec

	---------------------------------------------------------------------------------------------------------------
	-- Zones mortelles. Sous tout le chemin, au-dessus de la mer de nuages : on tombe dans le blanc, on revient.
	local xMin, xMax, zMin, zMax = math.huge, -math.huge, math.huge, -math.huge
	for _, em in emprises do
		xMin, xMax = math.min(xMin, em.x1), math.max(xMax, em.x2)
		zMin, zMax = math.min(zMin, em.z1), math.max(zMax, em.z2)
	end
	local vide = etiqueter(
		bloc(
			ciel,
			"Vide",
			xMax - xMin + 600,
			2,
			zMax - zMin + 600,
			(xMin + xMax) / 2,
			BASE - 50,
			(zMin + zMax) / 2,
			Color3.fromRGB(0, 0, 0)
		),
		"Mortel"
	)
	vide.Transparency = 1
	vide.CanCollide = false
	vide.CanQuery = false
	vide.CastShadow = false

	-- Rideaux entre deux étages : par tranches de RIDEAU_LARGEUR studs sur X, du côté +Z de l'étage n (ce qui est sous
	-- lui ou avant lui), à RIDEAU_MARGE studs au moins de toute pièce du chemin, de la hauteur de l'étage n à celle de
	-- l'étage n + 1 (plus que le double saut). Une tranche où passe la montée de n à n + 1 n'en a pas : c'est le chemin.
	local RIDEAU_MARGE, RIDEAU_LARGEUR, RIDEAU_EPAISSEUR = 10, 30, 14
	local dRideaux = dossier("Rideaux")
	local rideaux = {}
	for n = 1, NB_ETAGES - 1 do
		local a1, a2 = math.huge, -math.huge
		for _, em in emprises do
			if em.etage == n then
				a1, a2 = math.min(a1, em.x1), math.max(a2, em.x2)
			end
		end
		local a = a1 - RIDEAU_MARGE
		while a < a2 + RIDEAU_MARGE do
			local b = a + RIDEAU_LARGEUR
			local zBas, hBas, zHaut, hHaut = -math.huge, math.huge, math.huge, -math.huge
			local montee, ici = false, false
			for _, em in emprises do
				if em.x2 + RIDEAU_MARGE > a and em.x1 - RIDEAU_MARGE < b then
					if em.etage == n + 0.5 then
						montee = true
					elseif em.etage <= n then
						zBas = math.max(zBas, em.z2)
						if em.etage >= n - 0.5 then
							ici = true
							hBas = math.min(hBas, em.haut)
						end
					else
						zHaut = math.min(zHaut, em.z1)
						if em.etage <= n + 1 then
							hHaut = math.max(hHaut, em.haut)
						end
					end
				end
			end
			if ici and not montee then
				local z1 = zBas + RIDEAU_MARGE
				local z2 = math.min(zHaut - RIDEAU_MARGE, z1 + RIDEAU_EPAISSEUR)
				local y1 = hBas - 1
				local y2 = (if hHaut > -math.huge then hHaut else hBas + ETAGE_H) + 10
				if z2 - z1 >= 2 then
					local r = etiqueter(
						bloc(dRideaux, "Rideau", b - a, y2 - y1, z2 - z1, (a + b) / 2, y2, (z1 + z2) / 2, BLANC),
						"Mortel"
					)
					r.Transparency = 1
					r.CanCollide = false
					r.CanQuery = false
					r.CastShadow = false
					table.insert(rideaux, r)
				end
			end
			a = b
		end
	end
	-- Aucun rideau à moins de RIDEAU_MARGE d'une pièce du chemin (vue de dessus) : il ne tue que celui qui est déjà
	-- tombé du chemin.
	for _, r in rideaux do
		local pos, s = r.CFrame.Position, r.Size
		for _, em in emprises do
			local gx = math.max(em.x1 - (pos.X + s.X / 2), (pos.X - s.X / 2) - em.x2, 0)
			local gz = math.max(em.z1 - (pos.Z + s.Z / 2), (pos.Z - s.Z / 2) - em.z2, 0)
			assert(
				math.max(gx, gz) >= RIDEAU_MARGE - 0.01, -- les Part gardent leurs positions en float32
				`rideau en {pos} à {math.max(gx, gz)} studs d'une pièce du chemin`
			)
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Mer de nuages, montagnes de nuages à l'horizon (la profondeur vient de l'Atmosphere de Lighting).
	local mer = fantome(bloc(dHorizon, "MerDeNuages", 3200, 4, 3200, CX, BASE - 80, CZ, BLANC, Enum.Material.Snow))
	mer.CastShadow = false
	for _ = 1, 70 do
		local a, r = entre(0, 2 * math.pi), entre(80, 1300)
		nuage(dHorizon, CX + r * math.cos(a), BASE - 80, CZ + r * math.sin(a), entre(14, 34), 4)
	end
	for k = 1, 16 do
		local a = (k / 16) * 2 * math.pi + entre(-0.1, 0.1)
		local r = entre(1200, 1500)
		local t = entre(160, 320)
		local m = boule(
			dHorizon,
			"MontagneDeNuages",
			t,
			CX + r * math.cos(a),
			BASE - 80 + t * 0.15,
			CZ + r * math.sin(a),
			melange(BLANC, CORAIL, entre(0, 0.15)),
			Enum.Material.Snow
		)
		m.CastShadow = false
	end

	-- Colonnes de nuages sous chaque étage, qui le portent à l'œil (sous lui seulement : jamais devant un autre).
	local dColonnes = dossier("Colonnes", dDecor)
	for _, em in emprises do
		if em.etage == math.floor(em.etage) and math.random() < 0.18 then
			local x, z = (em.x1 + em.x2) / 2, (em.z1 + em.z2) / 2
			for k = 1, 3 do
				nuage(dColonnes, x + entre(-3, 3), em.haut - 10 - k * 11, z + entre(-3, 3), entre(7, 11) - k, 3)
			end
		end
	end

	-- L'île du château, au-delà de l'arrivée et sous elle : le but qu'on voit de tout le zigzag (le clin d'œil : un
	-- drapeau gwenn-ha-du au sommet du donjon).
	local dIle = dossier("IleCentrale", dDecor)
	local IX, IZ = arrivee.x + sens * 95, arrivee.z + 40
	local yIle = arrivee.haut - 14
	local sol = cylindre(
		dIle,
		"Pelouse",
		3,
		110,
		CFrame.new(IX, yIle - 1.5, IZ) * biblio.DEBOUT,
		Color3.fromRGB(120, 205, 110),
		Enum.Material.Grass
	)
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

	-- Autour du zigzag : îlots, montgolfières, cerfs-volants, oiseaux, arcs-en-ciel, touffes de nuages, hors de son
	-- emprise (de 40 à 150 studs au-delà), de la mer de nuages jusqu'au-dessus du dernier étage.
	local dAlentours = dossier("Alentours", dDecor)
	local yHaut = hauteurEtage(NB_ETAGES) + 30
	for k = 1, 72 do
		local x, z
		local ecart = entre(40, 150)
		local cote = k % 4
		if cote == 0 then
			x, z = entre(xMin - ecart, xMax + ecart), zMin - ecart
		elseif cote == 1 then
			x, z = xMax + ecart, entre(zMin, zMax)
		elseif cote == 2 then
			x, z = entre(xMin - ecart, xMax + ecart), zMax + ecart
		else
			x, z = xMin - ecart, entre(zMin, zMax)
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
				Color3.fromRGB(120, 205, 110),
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

	biblio.calibrerSurfaces(ciel)
	return ciel
end
