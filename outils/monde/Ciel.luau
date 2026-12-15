-- Construction « Ciel » : le monde 3 (spec docs/specs/2026-12-14-agrandissement-vague1.md, critère 13 ; contrats
-- docs/contrats-mondes.md). `return function(R, biblio) … return modele end`, appelé par outils/monde/generer.luau.
-- Contrôle : outils/monde/verifier-mondes.luau (sauts tenables à la pose réelle des obstacles, fenêtres, dérives).
--
-- Ambiance : au-dessus d'une mer de nuages, en plein jour, une grande spirale qui monte autour d'une île flottante et
-- de son château blanc. Palette : blanc nuage, bleu ciel, or, corail, menthe. Matières : neige (nuages), planches
-- (passerelles), ardoise et herbe (îles), métal doré (balises).
-- Le chemin (pièces « Pas<rang> ») : 12 étapes de difficulté croissante, en dents de scie après la fin de la tour :
-- d'abord des lignes droites façon tuto, puis plateformes mobiles (« PlateformeMobile »), vents (« Vent ») et blocs
-- qui disparaissent (« BlocRythme »), quelques plateformes qui s'effondrent (« Effondrable »). Checkpoints : tag
-- « Checkpoint », attributs « Numero » (0..12) et « Monde » = « ciel ».
-- Grandes échelles : mer de nuages, montagnes de nuages à l'horizon, île centrale et château ; moyennes : îlots,
-- montgolfières, arcs-en-ciel ; petites : touffes de nuages, oiseaux, cerfs-volants, lanternes. Clins d'œil rennais
-- rares : un drapeau gwenn-ha-du sur le château, un arrêt de bus « Nuage 9 » au départ.
-- Rien de ce qui touche le chemin n'est fantôme : le décor fin est sous les pièces (1,2 stud de vide) ou loin d'elles
-- (outils/monde/verifier-bords.luau).
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, decor, fantome, boule, cylindre, piece =
		biblio.bloc, biblio.decor, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Chaine = biblio.chaine

	math.randomseed(20261214)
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

	-- Étapes : nom (vu par le joueur sur la balise), difficulté, recette (une entrée par pièce après le checkpoint).
	--   d dalle fixe · L passerelle · V passerelle dans le vent · A plateforme qui avance · H qui monte · C qui va de
	--   côté · B bloc qui disparaît · E plateforme qui s'effondre
	local ETAPES = {
		{ "Envol", "ddddddddd" },
		{ "Passerelles", "LddddLdddd" },
		{ "Nuages porteurs", "dddAddAddd" },
		{ "Courants d'air", "ddVddVdddd" },
		{ "Clignotants", "ddBBBddBBBd" },
		{ "Montgolfières", "ddHddCddHdd" },
		{ "Rafales", "dVdVAddVdd" },
		{ "Éclipses", "dBBBBdEdBBBd" },
		{ "Ascenseurs", "dHdAddCdHdd" },
		{ "Tempête", "dVCdVBBdAdd" },
		{ "Éphémères", "dEdBBBHdEdBBd" },
		{ "Dernier nuage", "dVAdBBEdHdVBBBdCd" },
	}
	local ARRIVEE = "Porte du ciel"
	local NB = #ETAPES -- 12 = Mondes.obtenir("ciel").nbEtapes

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
		-- Quatre lanternes dorées qui flottent aux coins, sans toucher la dalle.
		for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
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
			lumiere(lanterne, OR, 14, 0.9)
		end
		dessous(dDecor, x, haut - 1.4, z, h, h, "ilot")
		return p
	end

	-- La spirale : rayon de 300 à 150 sur un tour et demi ; on vise un point un peu plus loin sur la spirale.
	local TOURS = 1.5
	local function rayonA(theta: number): number
		return 300 - 150 * math.clamp(theta / (TOURS * 2 * math.pi), 0, 1)
	end
	local function angleDe(x: number, z: number): number
		return math.atan2(-(z - CZ), x - CX)
	end
	local thetaCumul = 0 -- angle parcouru (sans retour à 0 après un tour)
	local angleAvant = 0
	local function suivreAngle(x: number, z: number)
		local a = angleDe(x, z)
		local d = a - angleAvant
		if d < -math.pi then
			d += 2 * math.pi
		elseif d > math.pi then
			d -= 2 * math.pi
		end
		thetaCumul += d
		angleAvant = a
	end

	local x0, z0 = CX + rayonA(0), CZ
	local depart = balise(0, x0, BASE, z0, "Ciel")
	chaine.ajouter(depart)
	angleAvant = angleDe(x0, z0)
	local directionDroite = Chaine.direction(math.pi / 2) -- tangente au départ (vers -Z : sens anti-horaire)

	local phase = 0 -- instant où la pièce précédente est au bout de sa course (plateformes) ou repart (blocs)
	local precMobile = false
	local decalageBloc = 0
	local accentEtape = OR

	-- Direction de la prochaine pièce : droite au début (lignes droites), puis vers la spirale.
	local function cap(numeroEtape: number)
		if numeroEtape <= 2 then
			return directionDroite.X, directionDroite.Z
		end
		local cible = thetaCumul + 0.16
		local r = rayonA(cible)
		local tx, tz = CX + r * math.cos(cible), CZ - r * math.sin(cible)
		return tx - chaine.prec.x, tz - chaine.prec.z
	end

	local function poserFixe(dx, dz, vide: number, montee: number, hx: number, hz: number, style: string)
		local x, z = chaine.placer(dx, dz, vide, hx, hz)
		local p = dallePas(dChemin, x, chaine.prec.haut + montee, z, hx, hz, accentEtape, style)
		chaine.ajouter(p)
		suivreAngle(x, z)
		precMobile = false
		return p
	end

	for e, etape in ETAPES do
		local nom, recette = etape[1], etape[2]
		local d = (e - 1) / (NB - 1) -- 0 au premier, 1 au dernier
		accentEtape = ACCENTS[(e - 1) % #ACCENTS + 1]
		local serre = 0.36 + 0.44 * d -- part du vide tenable : 0,36 (tuto) à 0,80
		local demi = 4.6 - 1.4 * d
		local monteeHaut = 1 + 4 * d
		local objectif = BASE + 9 * e
		local n = #recette
		for i = 1, n do
			local c = recette:sub(i, i)
			local dx, dz = cap(e)
			local reste = objectif - chaine.prec.haut
			local montee = math.clamp(reste / (n - i + 1) + entre(-1.5, 1.5), -2.5, monteeHaut)
			local hx, hz = demi * entre(0.9, 1.15), demi * entre(0.9, 1.15)
			local partSerre = if precMobile then 0.5 else serre
			if c == "V" or recette:sub(i - 1, i - 1) == "V" then
				partSerre = math.min(partSerre, 0.55) -- le vent dévie le saut : on le garde court
			end
			if c == "d" then
				local style = if (i + e) % 3 == 0 then "ilot" else "nuage"
				poserFixe(dx, dz, videTenable(montee) * partSerre * entre(0.92, 1.05), montee, hx, hz, style)
			elseif c == "L" or c == "V" then
				-- Passerelle : longue dans l'axe dominant du cap, étroite en travers.
				local long = 13 + 3 * d
				local large = if c == "V" then 4.2 else 3.2
				local enX = math.abs(dx) >= math.abs(dz)
				local lx, lz = if enX then long else large, if enX then large else long
				local p = poserFixe(dx, dz, videTenable(montee) * partSerre, montee, lx, lz, "planche")
				if c == "V" then
					-- Le vent pousse vers l'extérieur de la spirale, en travers de la passerelle.
					local pos = p.CFrame.Position
					local ox, oz = pos.X - CX, pos.Z - CZ
					local dir
					if lx > lz then
						dir = Vector3.new(0, 0, if oz >= 0 then 1 else -1)
					else
						dir = Vector3.new(if ox >= 0 then 1 else -1, 0, 0)
					end
					local zone = fantome(
						bloc(dObstacles, "Vent", lx * 2, 9, lz * 2, pos.X, chaine.prec.haut + 9.5, pos.Z, BLANC)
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
					souffle.EmissionDirection = if dir.X > 0
						then Enum.NormalId.Right
						elseif dir.X < 0 then Enum.NormalId.Left
						elseif dir.Z > 0 then Enum.NormalId.Back
						else Enum.NormalId.Front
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
					deplacement = Vector3.new(-uz, 0, ux) * (12 + 4 * d)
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
				chaine.ajouter(
					p,
					{ x = x + deplacement.X, z = z + deplacement.Z, haut = haut + deplacement.Y, hx = 4, hz = 4 }
				)
				suivreAngle(x + deplacement.X, z + deplacement.Z)
				phase = decalage + periode / 2
				precMobile = true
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
				local precBloc = recette:sub(i - 1, i - 1) == "B"
				decalageBloc = if precBloc then decalageBloc + 1.4 else (e * 0.9) % 4.2
				p:SetAttribute("Periode", 4.2)
				p:SetAttribute("DureeAbsence", 1.4)
				p:SetAttribute("Decalage", decalageBloc)
				etiqueter(p, "BlocRythme")
				chaine.ajouter(p)
				suivreAngle(x, z)
				precMobile = false
			elseif c == "E" then
				local p = poserFixe(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), montee, 3.2, 3.2, "nuage")
				p.Color = Color3.fromRGB(255, 225, 200)
				p.Material = Enum.Material.Sand
				p:SetAttribute("DelaiChute", 0.5)
				p:SetAttribute("DelaiRetour", 4)
				etiqueter(p, "Effondrable")
			end
		end
		-- Le checkpoint suivant (le dernier : l'arrivée).
		local numero = e
		-- Cap de l'étape suivante : le virage vers la spirale (après l'étape 2) se prend avant le checkpoint, pas sur
		-- lui (sinon on saute de la pièce d'avant à celle d'après sans le toucher).
		local dx, dz = cap(e + 1)
		local hb = if numero == NB then 9 else 6
		local montee = math.clamp(objectif - chaine.prec.haut, -1, 2)
		local x, z = chaine.placer(dx, dz, videTenable(montee) * (if precMobile then 0.5 else 0.5), hb, hb)
		local p =
			balise(numero, x, chaine.prec.haut + montee, z, if numero == NB then ARRIVEE else ETAPES[numero + 1][1])
		chaine.ajouter(p)
		suivreAngle(x, z)
		precMobile = false
	end

	---------------------------------------------------------------------------------------------------------------
	-- Zone mortelle : sous toute la spirale, au-dessus de la mer de nuages (on tombe dans le blanc, on revient).
	local vide = etiqueter(bloc(ciel, "Vide", 900, 2, 900, CX, BASE - 50, CZ, Color3.fromRGB(0, 0, 0)), "Mortel")
	vide.Transparency = 1
	vide.CanCollide = false
	vide.CanQuery = false
	vide.CastShadow = false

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

	-- L'île centrale et son château blanc (le clin d'œil : un drapeau gwenn-ha-du au sommet du donjon).
	local dIle = dossier("IleCentrale", dDecor)
	local yIle = BASE + 30
	local sol = cylindre(
		dIle,
		"Pelouse",
		3,
		110,
		CFrame.new(CX, yIle - 1.5, CZ) * biblio.DEBOUT,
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
			CFrame.new(CX, yIle - h - 4.5, CZ) * biblio.DEBOUT,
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
	tour(CX, CZ, 18, 60)
	for k = 1, 5 do
		local a = k * 2 * math.pi / 5
		tour(CX + math.cos(a) * 26, CZ + math.sin(a) * 26, 9, entre(28, 38))
	end
	for k = 1, 5 do
		local a, b = k * 2 * math.pi / 5, (k + 1) * 2 * math.pi / 5
		local x1, z1, x2, z2 =
			CX + math.cos(a) * 26, CZ + math.sin(a) * 26, CX + math.cos(b) * 26, CZ + math.sin(b) * 26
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
	piece(dIle, "Mat", 0.5, 14, 0.5, CFrame.new(CX, yIle + 79, CZ), Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
	for k = 0, 8 do
		-- Gwenn-ha-du : neuf bandes noires et blanches (le canton d'hermines est suggéré par un carré blanc).
		piece(
			dIle,
			"Drapeau",
			0.1,
			0.6,
			9,
			CFrame.new(CX, yIle + 85.7 - k * 0.6, CZ + 4.8),
			if k % 2 == 0 then Color3.fromRGB(20, 20, 20) else BLANC,
			Enum.Material.Fabric
		)
	end
	piece(dIle, "Hermines", 0.12, 3, 4, CFrame.new(CX, yIle + 84.8, CZ + 2.3), BLANC, Enum.Material.Fabric)
	for _ = 1, 26 do
		local a, r = entre(0, 2 * math.pi), entre(36, 52)
		local x, z = CX + math.cos(a) * r, CZ + math.sin(a) * r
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
	lumiere(boule(dEclairage, "Phare", 3, CX, yIle + 68, CZ, OR, Enum.Material.Neon), OR, 60, 1.5)

	-- Le long de la spirale : îlots, montgolfières, cerfs-volants, oiseaux, arcs-en-ciel, touffes de nuages, loin du
	-- chemin (au moins 25 studs en dedans ou au dehors).
	local dAlentours = dossier("Alentours", dDecor)
	for k = 1, 60 do
		local theta = (k / 60) * TOURS * 2 * math.pi + entre(-0.05, 0.05)
		local cote = if k % 2 == 0 then 1 else -1
		local r = rayonA(theta) + cote * entre(30, 60)
		local x, z = CX + r * math.cos(theta), CZ - r * math.sin(theta)
		local y = BASE + 9 * 12 * theta / (TOURS * 2 * math.pi) + entre(-30, 20)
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

	-- Clin d'œil : l'arrêt de bus du départ (« Nuage 9 »), à côté de la balise, sans la toucher.
	local dArret = dossier("Arret", dDecor)
	local ax, az = x0 + 14, z0 + 4
	piece(dArret, "Poteau", 0.4, 9, 0.4, CFrame.new(ax, BASE - 1, az), Color3.fromRGB(70, 70, 75), Enum.Material.Metal)
	local plaque = piece(
		dArret,
		"Plaque",
		0.3,
		2.4,
		4.6,
		CFrame.new(ax, BASE + 4, az),
		Color3.fromRGB(215, 40, 50),
		Enum.Material.Metal
	)
	texte(Enum.NormalId.Left, "Arrêt Nuage 9", Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 40, 50)).Parent =
		plaque
	texte(Enum.NormalId.Right, "Arrêt Nuage 9", Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 40, 50)).Parent =
		plaque
	nuage(dArret, ax, BASE - 6, az, 6, 3)

	-- Panneau du classement du monde, au départ (src/serveur/Classement.luau remplit sa liste).
	biblio.tableau(
		ciel,
		x0 - 4,
		BASE,
		z0 + 19,
		Enum.NormalId.Front,
		"TableauTemps_ciel",
		"MEILLEURS TEMPS · CIEL",
		OR,
		true
	)

	biblio.calibrerSurfaces(ciel)
	return ciel
end
