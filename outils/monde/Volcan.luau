-- Construction « Volcan » : le monde 7, dernier du jeu (spec docs/specs/2026-12-15-agrandissement-vague2.md, critères 4
-- à 8 ; contrats docs/contrats-mondes.md, « Brancher un monde parcours »). `return function(R, biblio) … return modele
-- end`, appelé par outils/monde/generer.luau. Contrôle : outils/monde/verifier-mondes.luau.
--
-- Ambiance : on gravit en lacets la paroi d'un volcan en éruption, au crépuscule, jusqu'au bord de son cratère. Thème
-- Volcan du kit (kit/docs/themes/volcan.md) : palette, décors et obstacles habillés y sont pris tels quels.
-- Palette : grès doré (ce qui se marche), soufre (ce qui bouge ou s'effondre), lave rouge-orangé en Neon (ce qui tue,
-- rien d'autre de cette couleur), basalte, obsidienne, roche rouille, cendre ; lueurs ambrées des braseros.
-- Matières : grès, basalte, ardoise, lave craquelée, verre (obsidienne), Neon (lave, braises).
--
-- Le chemin (pièces « Pas<rang> ») : 24 étapes sur 7 étages en zigzag (un étage par terrasse de la paroi, de 3 ou 4
-- étapes, alternativement vers +X et vers -X), chaque étage 14 studs au moins au-dessus du précédent. On change
-- d'étage par un virage vers la paroi (-Z) : deux marches (« escalier ») ou un geyser qui projette sur la terrasse du
-- dessus. Checkpoints : tag « Checkpoint », attributs « Numero » (0..24) et « Monde » = « volcan », jamais dans un
-- virage. Le dernier (l'arrivée, fin du jeu) est posé au bord du cratère, au sommet.
-- Obstacles du thème, chacun plusieurs fois et de plus en plus durs : lave qui monte (« NiveauLave », une nappe sous
-- chaque pierre de gué, en vague décalée vers la fin), geyser (« Geyser »), boule de feu (« Projectile », tirée depuis
-- la paroi par-dessus le chemin, double vers la fin), roche qui s'effondre (« Effondrable »). Obstacles du cœur :
-- radeaux de basalte (« PlateformeMobile »), obsidienne qui disparaît (« BlocRythme »), roue de basalte (« Helice »).
-- Sous chaque étage, une tranchée de lave (« Mortel ») : une chute renvoie au checkpoint, jamais sur un étage déjà
-- franchi ; tout en bas, la mer de lave (« Mortel »).
-- Trois échelles : grand (paroi en gradins, cratère fumant, cônes volcaniques à l'horizon, îles de basalte dans la mer
-- de lave) ; moyen (colonnes de basalte sous chaque dalle, cheminées de magma, arbres calcinés, os géants, ponts de
-- basalte) ; petit (cristaux de soufre, fumerolles, scories, rochers d'obsidienne, braseros le long du chemin).
-- Décor : tout est traversable (rien ne fait de marchepied pour sauter un checkpoint) et se tient à 1,2 stud sous les
-- pièces du chemin ou loin d'elles (outils/monde/verifier-bords.luau). Les nappes de lave des obstacles portent aussi
-- « Mortel » (avec leurs reflets) : ce sont des zones qui tuent, pas des bords qui devraient porter le joueur.
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, fantome, boule, cylindre, piece =
		biblio.bloc, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Chaine = biblio.chaine

	-- Le thème Volcan du kit (kit/src/Themes/Volcan), chargé comme le font les contrôles de carte.
	local Physique = require("./physique")
	local Palette = Physique.kit("Themes.Volcan.Palette")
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
		Decors[nom] = Physique.kit(`Themes.Volcan.Decors.{nom}`)
	end
	local Habilles = {}
	for _, nom in { "Geyser", "LaveMontante", "BouleDeFeu", "RocheEffondrable" } do
		Habilles[nom] = Physique.kit(`Themes.Volcan.Obstacles.{nom}`)
	end

	math.randomseed(20261216)
	local function entre(a: number, b: number): number
		return a + (b - a) * math.random()
	end
	local function melange(a, b, t: number)
		return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
	end

	local ID = "volcan"
	local CX, CZ = 15000, 0 -- loin des autres mondes (ciel 3000, usine 6000, jungle 9000, glace 12000)
	local BASE = 150 -- dessus du checkpoint de départ
	local MER = BASE - 60 -- dessus de la mer de lave
	local ECART_ETAGE = 14 -- montée d'un virage (un étage)

	local GRES = Palette.chemin
	local SOUFRE = Palette.obstacle
	local LAVE = Palette.danger
	local BASALTE, OBSIDIENNE, ROUILLE, CENDRE = Palette.decor[1], Palette.decor[2], Palette.decor[3], Palette.decor[4]
	local LUEUR = Palette.lueur[1]
	local ACCENTS = Palette.accents
	local OR = Color3.fromRGB(255, 206, 70)

	local volcan = Instance.new("Model")
	volcan.Name = "Volcan"
	volcan:SetAttribute("Monde", ID)
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or volcan
		return f
	end
	local dChemin = dossier("Chemin")
	local dObstacles = dossier("Obstacles")
	local dDecor = dossier("Decor")
	local dPiliers = dossier("Piliers", dDecor)
	local dMassif = dossier("Massif", dDecor)
	local dAlentours = dossier("Alentours", dDecor)
	local dHorizon = dossier("Horizon", dDecor)
	local dCratere = dossier("Cratere", dDecor)
	local dEclairage = dossier("Eclairage", dDecor)
	local dLave = dossier("Lave")

	local function lumiere(part, couleur, portee: number, force: number)
		local l = Instance.new("PointLight")
		l.Color = couleur
		l.Range = portee
		l.Brightness = force
		l.Parent = part
		return l
	end

	-- Lave qui tue au contact (« Mortel », src/serveur/Obstacles/Mortel.luau) : visible, traversable, touchable.
	local function laveMortelle(parent, nom: string, x1, x2, z1, z2, dessus: number, couleur)
		local p =
			bloc(parent, nom, x2 - x1, 1, z2 - z1, (x1 + x2) / 2, dessus, (z1 + z2) / 2, couleur, Enum.Material.Neon)
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		etiqueter(p, "Mortel")
		return p
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le chemin : son emprise est relevée pour que le décor s'en tienne loin (`libre`), et par étage pour la paroi.
	local chaine = Chaine.nouvelle()
	local videTenable = Chaine.videTenable

	-- Emprises (boîtes alignées, course des pièces qui bougent comprise) : { x1, x2, z1, z2, bas, haut }.
	local emprises = {}
	local function relever(x1, x2, z1, z2, bas, haut)
		table.insert(emprises, { x1 = x1, x2 = x2, z1 = z1, z2 = z2, bas = bas, haut = haut })
	end
	--- La boîte (x1..x2, z1..z2, y1..y2) est-elle à `marge` studs au moins de tout le chemin ?
	local function libre(x1, x2, z1, z2, y1, y2, marge: number): boolean
		for _, e in emprises do
			if
				x1 < e.x2 + marge
				and x2 > e.x1 - marge
				and z1 < e.z2 + marge
				and z2 > e.z1 - marge
				and y1 < e.haut + 10
				and y2 > e.bas - 3
			then
				return false
			end
		end
		return true
	end

	-- Étages : emprise de leurs pièces (sans les virages), ligne (z moyen), sens, bout de départ et d'arrivée.
	local etages = {}
	local etage -- l'étage en cours
	local function nouvelEtage(sens: number)
		etage = {
			numero = #etages + 1,
			sens = sens,
			x1 = math.huge,
			x2 = -math.huge,
			zSomme = 0,
			n = 0,
			z1 = math.huge, -- bords arrière (paroi) et avant (mer) des pièces de l'étage
			z2 = -math.huge,
			bas = math.huge,
			haut = -math.huge,
		}
		table.insert(etages, etage)
	end
	local function compter(x, z, hx, hz, haut)
		etage.x1, etage.x2 = math.min(etage.x1, x - hx), math.max(etage.x2, x + hx)
		etage.zSomme += z
		etage.z1, etage.z2 = math.min(etage.z1, z - hz), math.max(etage.z2, z + hz)
		etage.n += 1
		etage.bas, etage.haut = math.min(etage.bas, haut), math.max(etage.haut, haut)
	end

	-- Colonne de basalte sous une dalle (1,2 stud sous elle, plus étroite) : ce qui la porte, de loin.
	local function pilier(x: number, haut: number, z: number, hx: number, hz: number)
		local dia = math.min(hx, hz) * entre(1.1, 1.5)
		local long = entre(12, 18)
		local c = cylindre(
			dPiliers,
			"Colonne",
			long,
			dia,
			CFrame.new(x, haut - 2.4 - long / 2, z) * biblio.DEBOUT * CFrame.Angles(entre(0, 6), 0, 0),
			melange(BASALTE, OBSIDIENNE, entre(0, 0.5)),
			Enum.Material.Basalt
		)
		c.CastShadow = false
	end

	local function dallePas(x: number, haut: number, z: number, hx: number, hz: number, accent)
		local p = bloc(
			dChemin,
			"Pas",
			hx * 2,
			1.2,
			hz * 2,
			x,
			haut,
			z,
			melange(GRES, CENDRE, entre(0, 0.12)),
			Enum.Material.Sandstone
		)
		contour(p, accent, 0.07)
		pilier(x, haut, z, hx, hz)
		return p
	end

	local NB = 24 -- = Mondes.obtenir("volcan").nbEtapes
	local function balise(numero: number, x: number, haut: number, z: number, nom: string, accent)
		local final = numero == NB
		local h = if final then 9 elseif numero == 0 then 8 else 6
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
		contour(p, accent, 0.12)
		local marque =
			fantome(bloc(dChemin, `Marque{numero}`, 4, 0.05, 4, x, haut + 0.05, z, p.Color, Enum.Material.Neon))
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(30, 20, 20), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then nom else `{numero} · {nom}`, accent, 6, 300)
		-- Deux braseros aux coins (sur une tige de basalte), qui éclairent la balise sans la toucher.
		for _, c in { { -1, 1 }, { 1, -1 } } do
			local bx, bz = x + c[1] * (h + 1.8), z + c[2] * (h + 1.8)
			cylindre(
				dEclairage,
				"Tige",
				10,
				0.6,
				CFrame.new(bx, haut - 3.2, bz) * biblio.DEBOUT,
				BASALTE,
				Enum.Material.Basalt
			)
			cylindre(
				dEclairage,
				"Vasque",
				0.8,
				2,
				CFrame.new(bx, haut + 2, bz) * biblio.DEBOUT,
				ROUILLE,
				Enum.Material.Rock
			)
			lumiere(boule(dEclairage, "Braise", 1.1, bx, haut + 2.6, bz, LUEUR, Enum.Material.Neon), LUEUR, 18, 1.2)
		end
		if not final then
			pilier(x, haut, z, h, h)
		end
		return p
	end

	local function ajouter(p, emprise: any?)
		chaine.ajouter(p, emprise)
		local e = chaine.prec
		relever(e.x - e.hx, e.x + e.hx, e.z - e.hz, e.z + e.hz, e.haut - 2, e.haut)
		return p
	end

	-- Étapes : nom (vu sur la balise), recette (une lettre par pièce avant la balise), étage.
	--   d dalle fixe · E roche qui s'effondre · L pierre de gué dans la lave qui monte · F dalle sous une boule de feu ·
	--   X dalle sous deux boules de feu · G geyser qui projette sur la dalle suivante, plus haut · A radeau qui avance ·
	--   C radeau qui va de côté · H radeau qui monte · O obsidienne qui disparaît · R roue de basalte qui tourne
	-- Chaque étage commence facile et finit dur (dents de scie), et chaque étage est plus dur que le précédent.
	local ETAGES = {
		{ virage = nil, etapes = 4 },
		{ virage = "escalier", etapes = 3 },
		{ virage = "geyser", etapes = 4 },
		{ virage = "geyser", etapes = 3 },
		{ virage = "escalier", etapes = 4 },
		{ virage = "geyser", etapes = 3 },
		{ virage = "geyser", etapes = 3 },
	}
	local ETAPES = {
		{ "Pied du volcan", "dddddd" },
		{ "Roches fragiles", "ddEdddEd" },
		{ "Bains de lave", "ddLLddd" },
		{ "Premières braises", "ddFddEdd" },
		-- étage 2
		{ "Radeaux de basalte", "ddAddCdd" },
		{ "Obsidienne", "ddOOOddEd" },
		{ "Jets de vapeur", "ddGddFdd" },
		-- étage 3
		{ "Coulée", "ddLLLddEd" },
		{ "Roue de basalte", "ddRddAdd" },
		{ "Pluie de feu", "dFdFddOOd" },
		{ "Faille", "dEdHddEdd" },
		-- étage 4
		{ "Lave vive", "ddLLLdFd" },
		{ "Éboulis", "dEdEdOOOd" },
		{ "Geysers", "dGdRddEd" },
		-- étage 5
		{ "Cendres", "dFFdCdEd" },
		{ "Marée de lave", "dLLLLddd" },
		{ "Orgues", "dOOdAdHd" },
		{ "Fournaise", "dXdEdGdd" },
		-- étage 6
		{ "Roues de feu", "dRdFFdEd" },
		{ "Lac de feu", "dLLLLdEd" },
		{ "Cheminée", "dGdOOOdXd" },
		-- étage 7
		{ "Dernières braises", "dXdLLLdEd" },
		{ "Gueule du volcan", "dRdFFdOOdEd" },
		{ "Cratère", "dLLLLdXdGdEd" },
	}
	local ARRIVEE = "Bord du cratère"
	assert(#ETAPES == NB)

	-- Obstacles posés après le chemin (ils ont besoin de la paroi) : boules de feu.
	local boulesDeFeu = {} -- { x, z, haut, hz, etage, periode, decalage }
	local nbGeysers, nbLaves = 0, 0

	local function poserGeyser(x: number, haut: number, z: number, d: number)
		nbGeysers += 1
		local colonne = Habilles.Geyser.construire(dObstacles, CFrame.new(x, haut, z), {
			taille = 0.6,
			variante = 1, -- la variante soufre a des cristaux hauts qu'on traverserait
			attributs = {
				Periode = 4 - 0.6 * d,
				Decalage = (nbGeysers * 1.3) % 3,
			},
		})
		-- Les dépôts serrés contre la bouche (solide) la prolongeraient sans porter : solides eux aussi (moins
		-- de 0,4 stud de haut, on les enjambe).
		for _, enfant in colonne:GetChildren() do
			if enfant:IsA("BasePart") and (enfant.Name == "Depot" or enfant.Name == "Soufre") then
				enfant.CanCollide = true
			end
		end
	end

	-- Départ : en bas à gauche de la paroi, face à +X.
	local x0, z0 = CX - 200, CZ + 100
	nouvelEtage(1)
	local depart = balise(0, x0, BASE, z0, "Volcan", ACCENTS[1])
	ajouter(depart)
	compter(x0, z0, 8, 8, BASE)
	local zLigne = z0

	local phase, precMobile, decalageBloc = 0, false, 0
	local nbHelices = 0
	local objectif = BASE
	local e = 0
	for k, def in ETAGES do
		local accent = ACCENTS[(k - 1) % #ACCENTS + 1]
		for j = 1, def.etapes do
			e += 1
			local nom, recette = ETAPES[e][1], ETAPES[e][2]
			local d = (e - 1) / (NB - 1)
			-- Dents de scie : la première étape d'un étage est un peu plus large que la précédente.
			local scie = if j == 1 then 0.08 else 0
			local serre = 0.45 + 0.4 * d - scie -- part du vide tenable
			local demi = 4.3 - 1.4 * d + scie * 4
			local monteeHaut = 1 + 2.5 * d

			-- Le virage vers l'étage du dessus, au début de la première étape de l'étage (jamais sur une balise : une
			-- dalle dans le sens de l'étage d'avant, puis deux vers la paroi).
			if j == 1 and def.virage then
				local sensAvant = etage.sens
				if def.virage == "geyser" then
					local x, z = chaine.placer(sensAvant, 0, videTenable(0) * serre, 5, 5)
					local p = dallePas(x, chaine.prec.haut, z, 5, 5, accent)
					ajouter(p)
					compter(x, z, 5, 5, chaine.prec.haut)
					poserGeyser(x, chaine.prec.haut, z, d)
					local h1 = demi
					x, z = chaine.placer(0, -1, 9, h1, h1)
					ajouter(dallePas(x, chaine.prec.haut + ECART_ETAGE, z, h1, h1, accent))
					x, z = chaine.placer(0, -1, videTenable(0) * serre, 4.5, 4.5)
					nouvelEtage(-sensAvant)
					local q = dallePas(x, chaine.prec.haut, z, 4.5, 4.5, accent)
					ajouter(q)
					compter(x, z, 4.5, 4.5, chaine.prec.haut)
					zLigne = z
				else
					local x, z = chaine.placer(sensAvant, 0, videTenable(0) * serre, 4.5, 4.5)
					ajouter(dallePas(x, chaine.prec.haut, z, 4.5, 4.5, accent))
					compter(x, z, 4.5, 4.5, chaine.prec.haut)
					for _ = 1, 2 do
						x, z = chaine.placer(0, -1, videTenable(ECART_ETAGE / 2) * 0.7, 4.5, 4.5)
						ajouter(dallePas(x, chaine.prec.haut + ECART_ETAGE / 2, z, 4.5, 4.5, accent))
					end
					nouvelEtage(-sensAvant)
					compter(x, z, 4.5, 4.5, chaine.prec.haut)
					zLigne = z
				end
				objectif = chaine.prec.haut
				precMobile = false
			end

			local sens = etage.sens
			local n = #recette
			local i = 1
			while i <= n do
				local c = recette:sub(i, i)
				local dx = sens
				local dz = math.clamp((zLigne - chaine.prec.z) * 0.08 + entre(-0.1, 0.1), -0.25, 0.25)
				local reste = objectif - chaine.prec.haut
				local montee = math.clamp(reste / (n - i + 1) + entre(-1.5, 1.5), -2, monteeHaut)
				local hx, hz = demi * entre(0.9, 1.15), demi * entre(0.9, 1.1)
				local partSerre = if precMobile then 0.5 else serre
				if c == "d" or c == "F" or c == "X" then
					if recette:sub(i - 1, i - 1) == "L" then
						montee = math.max(montee, 0.5) -- on sort du gué vers le haut : la lave au repos reste dessous
					end
					local x, z = chaine.placer(dx, dz, videTenable(montee) * partSerre * entre(0.92, 1.05), hx, hz)
					local haut = chaine.prec.haut + montee
					local p = dallePas(x, haut, z, hx, hz, accent)
					ajouter(p)
					compter(x, z, hx, hz, haut)
					if c ~= "d" then
						-- Deux boules sur la même dalle (X) : chacune garde sa demi-période, assez pour passer entre elles.
						local periode = if c == "X" then 4 else 4 - 0.8 * d
						local deca = (e * 1.1 + i * 0.7) % periode
						table.insert(boulesDeFeu, {
							x = x,
							z = z,
							haut = haut,
							hz = hz,
							etage = etage,
							periode = periode,
							decalage = deca,
						})
						if c == "X" then
							table.insert(boulesDeFeu, {
								x = x,
								z = z,
								haut = haut,
								hz = hz,
								etage = etage,
								periode = periode,
								decalage = (deca + periode / 2) % periode,
							})
						end
					end
					precMobile = false
				elseif c == "G" then
					-- Le geyser sur une large dalle, puis la dalle suivante loin au-dessus : on n'y monte que porté.
					local x, z = chaine.placer(dx, dz, videTenable(0) * partSerre, 5, 5)
					local haut = chaine.prec.haut
					ajouter(dallePas(x, haut, z, 5, 5, accent))
					compter(x, z, 5, 5, haut)
					poserGeyser(x, haut, z, d)
					local saut = 12
					x, z = chaine.placer(dx, dz, 7 + 2 * d, hx, hz)
					ajouter(dallePas(x, haut + saut, z, hx, hz, accent))
					compter(x, z, hx, hz, haut + saut)
					objectif += saut
					precMobile = false
					i += 1 -- la lettre suivante (« d ») est la dalle d'arrivée du jet
				elseif c == "E" then
					local h = math.max(demi * 0.85, 3)
					local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), h, h)
					local haut = chaine.prec.haut + montee
					local p = Habilles.RocheEffondrable.construire(dChemin, CFrame.new(x, haut, z), {
						taille = h / 4,
						variante = 1,
						attributs = { DelaiRetour = 4 },
					})
					contour(p, accent, 0.07)
					ajouter(p)
					compter(x, z, h, h, haut)
					precMobile = false
				elseif c == "L" then
					-- Un gué : des pierres de même hauteur, chacune dans sa nappe de lave qui monte en rythme (vague
					-- décalée vers la fin du monde). La nappe au repos est 0,6 stud sous les pierres.
					local nbPierres = 0
					while recette:sub(i + nbPierres, i + nbPierres) == "L" do
						nbPierres += 1
					end
					nbLaves += 1
					local vidGue = videTenable(0) * math.min(serre, 0.62)
					local periode = 8 - 2 * d
					local vague = if d > 0.4 then 0.6 + 0.6 * d else 0
					local h = math.max(demi * 0.8, 2.8)
					local hautGue = chaine.prec.haut - 1
					for q = 1, nbPierres do
						local x, z = chaine.placer(dx, dz, if q == 1 then videTenable(-1) * 0.55 else vidGue, h, h)
						local p = bloc(
							dChemin,
							"Pas",
							h * 2,
							1.2,
							h * 2,
							x,
							hautGue,
							z,
							melange(BASALTE, CENDRE, entre(0.3, 0.5)),
							Enum.Material.Basalt
						)
						contour(p, accent, 0.07)
						ajouter(p)
						compter(x, z, h, h, hautGue)
						local cote = h * 2 + vidGue
						local nappe = Habilles.LaveMontante.construire(dObstacles, CFrame.new(x, hautGue - 0.6, z), {
							taille = math.max(cote / 24, 0.5), -- TAILLE_MIN du kit
							variante = if (q + nbLaves) % 3 == 0 then 2 else 1,
							attributs = {
								Periode = periode,
								Decalage = (nbLaves * 2.3 + q * vague) % periode,
							},
						})
						-- Une zone qui tue, pas un bord : le contrôle des bords ne la prend pas pour un sol traversable.
						etiqueter(nappe, "Mortel")
						for _, enfant in nappe:GetDescendants() do
							if enfant:IsA("BasePart") then
								etiqueter(enfant, "Mortel")
							end
						end
					end
					i += nbPierres - 1
					precMobile = false
				elseif c == "A" or c == "H" or c == "C" then
					-- Radeau de basalte : posé à sa pose de repos (bout proche), la pièce suivante part de l'autre bout.
					local m = math.sqrt(dx * dx + dz * dz)
					local ux, uz = dx / m, dz / m
					local deplacement
					if c == "A" then
						deplacement = Vector3.new(ux, 0, uz) * (12 + 4 * d)
					elseif c == "H" then
						deplacement = Vector3.new(0, 9 + 3 * d, 0)
					else
						deplacement = Vector3.new(0, 0, 12 + 3 * d) -- vers l'extérieur : jamais dans la paroi
					end
					local periode = 6.5
					local montee0 = if c == "H" then math.min(montee, 0.5) else math.min(montee, 1)
					local x, z = chaine.placer(dx, dz, videTenable(montee0) * 0.5, 4, 4)
					local haut = chaine.prec.haut + montee0
					local p =
						bloc(dChemin, "Pas", 8, 1.2, 8, x, haut, z, melange(SOUFRE, BASALTE, 0.25), Enum.Material.Slate)
					contour(p, accent, 0.1)
					p:SetAttribute("Deplacement", deplacement)
					p:SetAttribute("Periode", periode)
					local decalage = if precMobile then phase else (e * 1.7 + i) % periode
					p:SetAttribute("Decalage", decalage)
					etiqueter(p, "PlateformeMobile")
					-- La croûte sous le radeau (enfant : elle le suit), à 1,2 stud sous lui.
					local croute = fantome(
						bloc(p, "Croute", 6.4, 2, 6.4, x, haut - 2.4, z, Palette.croute, Enum.Material.CrackedLava)
					)
					croute.CastShadow = false
					lumiere(croute, LUEUR, 10, 0.8)
					chaine.ajouter(
						p,
						{ x = x + deplacement.X, z = z + deplacement.Z, haut = haut + deplacement.Y, hx = 4, hz = 4 }
					)
					relever(
						math.min(x, x + deplacement.X) - 4,
						math.max(x, x + deplacement.X) + 4,
						math.min(z, z + deplacement.Z) - 4,
						math.max(z, z + deplacement.Z) + 4,
						haut - 3,
						haut + deplacement.Y
					)
					compter(x, z, 4, 4, haut)
					phase = decalage + periode / 2
					precMobile = true
				elseif c == "O" then
					local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.62), 2.6, 2.6)
					local haut = chaine.prec.haut + montee
					local p = bloc(
						dChemin,
						"Pas",
						5.2,
						1.2,
						5.2,
						x,
						haut,
						z,
						melange(SOUFRE, OBSIDIENNE, 0.35),
						Enum.Material.Glass
					)
					p.Transparency = 0.1
					contour(p, SOUFRE, 0.08)
					local precBloc = recette:sub(i - 1, i - 1) == "O"
					local periode = 4.2 - 0.2 * d
					decalageBloc = if precBloc then decalageBloc + 1.3 else (e * 0.9) % periode
					p:SetAttribute("Periode", periode)
					p:SetAttribute("DureeAbsence", 1.2)
					p:SetAttribute("Decalage", decalageBloc % periode)
					etiqueter(p, "BlocRythme")
					ajouter(p)
					compter(x, z, 2.6, 2.6, haut)
					precMobile = false
				elseif c == "R" then
					nbHelices += 1
					local x, z = chaine.placer(dx, dz, videTenable(math.min(montee, 0.5)) * 0.45, 11, 2.6)
					local haut = chaine.prec.haut + math.min(montee, 0.5)
					local p = bloc(
						dChemin,
						"Pas",
						22,
						1.2,
						5.2,
						x,
						haut,
						z,
						melange(SOUFRE, ROUILLE, 0.3),
						Enum.Material.Slate
					)
					contour(p, accent, 0.09)
					p:SetAttribute("Vitesse", (if nbHelices % 2 == 0 then -1 else 1) * (36 + 20 * d))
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
					for _, s in { -1, 1 } do
						fantome(bloc(p, "Braise", 2, 0.05, 5.2, x + s * 10, haut + 0.05, z, LUEUR, Enum.Material.Neon))
					end
					cylindre(
						dPiliers,
						"Axe",
						16,
						2.2,
						CFrame.new(x, haut - 2.4 - 8, z) * biblio.DEBOUT,
						BASALTE,
						Enum.Material.Basalt
					)
					ajouter(p)
					relever(x - 11.4, x + 11.4, z - 11.4, z + 11.4, haut - 3, haut)
					compter(x, z, 11, 2.6, haut)
					precMobile = true
					phase = 0
				end
				i += 1
			end

			-- La balise de fin d'étape (la dernière : l'arrivée, au bord du cratère, après la montée finale).
			if e == NB then
				for _ = 1, 2 do
					local x, z = chaine.placer(0, -1, videTenable(4) * serre, 4, 4)
					ajouter(dallePas(x, chaine.prec.haut + 4, z, 4, 4, OR))
				end
				local x, z = chaine.placer(0, -1, videTenable(3) * 0.5, 9, 9)
				ajouter(balise(e, x, chaine.prec.haut + 3, z, ARRIVEE, OR))
			else
				local dz = math.clamp((zLigne - chaine.prec.z) * 0.08, -0.25, 0.25)
				local montee = math.clamp(objectif - chaine.prec.haut, -1, 2)
				local x, z = chaine.placer(sens, dz, videTenable(montee) * 0.5, 6, 6)
				local haut = chaine.prec.haut + montee
				ajouter(balise(e, x, haut, z, ETAPES[e + 1][1], accent))
				compter(x, z, 6, 6, haut)
			end
			precMobile = false
		end
	end
	local arrivee = chaine.prec

	for _, et in etages do
		et.z = et.zSomme / et.n
		-- Le bout où l'étage commence (virage d'arrivée) et celui où il finit (virage de départ).
		et.debut = if et.sens > 0 then et.x1 else et.x2
		et.fin = if et.sens > 0 then et.x2 else et.x1
		et.lave = et.bas - 7 -- dessus de la tranchée de lave sous l'étage
	end

	---------------------------------------------------------------------------------------------------------------
	-- La paroi : un gradin par étage, falaise derrière lui (vers -Z), tranchée de lave (« Mortel ») sous lui, entaillé
	-- là où l'on passe d'un étage à l'autre (le virage monte dans une ravine).
	local ZFOND = etages[#etages].z - 140
	local function coupe(et, x1: number, x2: number, marge: number): (number, number)
		-- Retire la ravine du virage de départ de l'étage `et` (au bout `fin`).
		if et.sens > 0 then
			return x1, math.min(x2, et.fin - marge)
		end
		return math.max(x1, et.fin + marge), x2
	end
	for k, et in etages do
		-- Tranchée de lave sous l'étage, sauf dans la ravine du virage d'arrivée.
		local x1, x2 = et.x1 - 8, et.x2 + 8
		if k > 1 then
			x1, x2 = coupe(etages[k - 1], x1, x2, 12)
		end
		if x2 > x1 + 4 then
			laveMortelle(
				dLave,
				"Tranchee",
				x1,
				x2,
				et.z1 - 1.5,
				et.z2 + 1.5,
				et.lave,
				melange(LAVE, Palette.lave[3], 0.25)
			)
		end
		-- Le gradin derrière l'étage : de la mer jusqu'au niveau de la tranchée de l'étage du dessus.
		-- Le dernier gradin est le sommet : 1,8 stud au moins sous la montée finale vers l'arrivée.
		local dessus = if etages[k + 1] then etages[k + 1].lave else arrivee.haut - 10
		local suivant = etages[k + 1] or et
		local gx1, gx2 = math.min(et.x1, suivant.x1) - 30, math.max(et.x2, suivant.x2) + 30
		if etages[k + 1] then
			gx1, gx2 = coupe(et, gx1, gx2, 12)
		end
		local gz2 = et.z1 - 2.5 -- la falaise, juste derrière les pièces de l'étage
		et.gradin = { x1 = gx1, x2 = gx2, dessus = dessus, z2 = gz2 }
		local gradin = bloc(
			dMassif,
			"Gradin",
			gx2 - gx1,
			dessus - MER + 2,
			gz2 - ZFOND,
			(gx1 + gx2) / 2,
			dessus,
			(gz2 + ZFOND) / 2,
			melange(BASALTE, OBSIDIENNE, 0.2 + 0.1 * (k % 2)),
			Enum.Material.Basalt
		)
		fantome(gradin)
		-- Croûte rouillée au bord du gradin, et fissures ambrées dans la falaise.
		fantome(
			bloc(
				dMassif,
				"Corniche",
				gx2 - gx1,
				1,
				4,
				(gx1 + gx2) / 2,
				dessus + 0.4,
				gz2 - 2,
				ROUILLE,
				Enum.Material.Rock
			)
		)
		for _ = 1, math.floor((gx2 - gx1) / 45) do
			local fx = entre(gx1 + 6, gx2 - 6)
			local fy = entre(dessus - 20, dessus - 4)
			local fissure = piece(
				dMassif,
				"Fissure",
				entre(0.6, 1.2),
				entre(5, 11),
				0.4,
				CFrame.new(fx, fy, gz2 + 0.1) * CFrame.Angles(0, 0, entre(-0.5, 0.5)),
				LUEUR,
				Enum.Material.Neon
			)
			fissure.CastShadow = false
		end
		-- Coulées de lave qui débordent du gradin et tombent dans la tranchée, aux bouts loin du chemin.
		if etages[k + 1] then
			for _, bout in { gx1 + 10, gx2 - 10 } do
				if libre(bout - 3, bout + 3, gz2 - 2, gz2 + 2, et.lave, dessus, 3) then
					local cascade = piece(
						dLave,
						"Cascade",
						entre(3, 5),
						dessus - et.lave,
						0.6,
						CFrame.new(bout, (dessus + et.lave) / 2, gz2 + 0.4),
						Palette.lave[2],
						Enum.Material.Neon
					)
					cascade.CastShadow = false
				end
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le cratère, derrière l'arrivée : anneau de roche (ouvert devant l'arrivée), lac de lave, cheminée, panache.
	local xc, zc = arrivee.x, arrivee.z - 46
	local fondCratere = etages[#etages].gradin.dessus
	local hautAnneau = arrivee.haut - 2.6
	local lac = laveMortelle(dLave, "LacDuCratere", xc - 25, xc + 25, zc - 25, zc + 25, fondCratere + 1, LAVE)
	lumiere(lac, Palette.lave[2], 60, 2)
	for q = 0, 23 do
		local a = q / 24 * 2 * math.pi
		local px, pz = xc + math.cos(a) * 38, zc + math.sin(a) * 38
		local haut = hautAnneau + entre(-1.5, 4)
		-- Juste sous l'arrivée (1,2 stud sous elle), plus haut ailleurs.
		local sousArrivee = math.abs(px - arrivee.x) < arrivee.hx + 22 and math.abs(pz - arrivee.z) < arrivee.hz + 22
		if sousArrivee then
			haut = arrivee.haut - 1.4 - 1.2
		end
		local bord = piece(
			dCratere,
			"Rempart",
			13,
			haut - MER,
			8,
			CFrame.new(px, (haut + MER) / 2, pz) * CFrame.Angles(0, -a + math.pi / 2, 0),
			melange(BASALTE, ROUILLE, entre(0, 0.35)),
			Enum.Material.Basalt
		)
		bord.CastShadow = q % 2 == 0
		if not sousArrivee and q % 3 == 0 then
			fantome(
				bloc(
					dCratere,
					"Croute",
					10,
					0.6,
					6,
					px,
					haut + 0.3,
					pz,
					melange(CENDRE, ROUILLE, entre(0, 0.5)),
					Enum.Material.Rock
				)
			)
		end
	end
	Decors.ChemineeMagma.construire(dCratere, CFrame.new(xc + 8, fondCratere + 1, zc - 6), { taille = 2, variante = 1 })
	local panache =
		fantome(bloc(dCratere, "Panache", 30, 1, 30, xc, fondCratere + 40, zc, BASALTE, Enum.Material.SmoothPlastic))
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
	-- Fin du jeu : une bannière au-dessus du cratère, vue depuis l'arrivée.
	local banniere = fantome(
		bloc(dCratere, "Banniere", 34, 7, 0.6, xc, arrivee.haut + 22, zc + 20, Palette.croute, Enum.Material.Slate)
	)
	texte(Enum.NormalId.Back, "Bravo ! Tu as traversé les sept mondes", OR, Palette.croute).Parent = banniere
	contour(banniere, OR, 0.15)
	lumiere(banniere, OR, 24, 1)

	---------------------------------------------------------------------------------------------------------------
	-- Les boules de feu : tirées d'un cratère sur la falaise derrière l'étage, elles passent par-dessus la dalle
	-- (centre de la boule à 2,5 studs au-dessus) et retombent devant, sur le bord de la terrasse.
	for _, b in boulesDeFeu do
		local et = b.etage
		local depart3 = Vector3.new(b.x, b.haut + 8.5, et.gradin.z2 - 7)
		local arrivee3 = Vector3.new(b.x, b.haut - 6.4, et.z2 + 8)
		local u = (depart3.Z - b.z) / (depart3.Z - arrivee3.Z)
		local corde = depart3.Y + (arrivee3.Y - depart3.Y) * u
		local hauteurArc = math.clamp((b.haut + 2.5 - corde) / (4 * u * (1 - u)), 1, 60)
		local pied = depart3 - Vector3.new(0, 2.5, 0)
		local pose = CFrame.lookAt(pied, Vector3.new(arrivee3.X, pied.Y, arrivee3.Z))
		-- L'éperon de basalte qui porte le cratère de lancement, contre la falaise.
		cylindre(
			dMassif,
			"Eperon",
			24,
			9,
			CFrame.new(pied.X, pied.Y - 12.4, pied.Z) * biblio.DEBOUT,
			melange(BASALTE, ROUILLE, 0.2),
			Enum.Material.Basalt
		)
		local boule3 = Habilles.BouleDeFeu.construire(dObstacles, pose, {
			variante = if b.decalage > b.periode / 2 then 2 else 1,
			attributs = {
				Depart = depart3,
				Arrivee = arrivee3,
				HauteurArc = hauteurArc,
				Periode = b.periode,
				Decalage = b.decalage,
			},
		})
		-- Le socle (cratère de lancement, marque d'impact) est du décor : traversable.
		local socle = dObstacles:FindFirstChild(boule3.Name .. "Socle")
		if socle then
			socle.Name = "SocleBouleDeFeu"
			socle.Parent = dDecor
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Mer de lave sous tout le monde (une chute y ramène au checkpoint), croûtes flottantes, îles de basalte.
	local mer = laveMortelle(
		volcan,
		"MerDeLave",
		CX - 1300,
		CX + 1300,
		CZ - 1300,
		CZ + 1300,
		MER,
		melange(Palette.lave[3], LAVE, 0.35)
	)
	mer.Name = "MerDeLave"

	local function poserDecor(nom: string, parent, x: number, y: number, z: number, taille: number?, variante: number?)
		local D = Decors[nom]
		return D.construire(parent, CFrame.new(x, y, z) * CFrame.Angles(0, entre(0, 2 * math.pi), 0), {
			taille = math.clamp(taille or entre(0.85, 1.25), 0.5, 2),
			variante = variante or math.random(1, D.variantes),
		})
	end

	-- Cônes volcaniques à l'horizon (la brume de l'ambiance les fond en silhouettes).
	for q = 1, 14 do
		local a = q / 14 * 2 * math.pi + entre(-0.12, 0.12)
		local r = entre(650, 1050)
		poserDecor(
			"ConeVolcanique",
			dHorizon,
			CX + math.cos(a) * r,
			MER,
			CZ + math.sin(a) * r,
			entre(1.6, 2),
			(q % 3) + 1
		)
	end

	-- Îles de basalte dans la mer de lave, devant et autour de la paroi, chacune avec un petit groupe de décors.
	local GROUPES = {
		{ "ArbreCalcine", "Scories", "RocherObsidienne" },
		{ "ChemineeMagma", "Fumerolle", "Scories" },
		{ "ColonnesBasaltiques", "CristauxSoufre", "Fumerolle" },
		{ "OsGeants", "RocherObsidienne", "CristauxSoufre" },
		{ "ArbreCalcine", "ArbreCalcine", "Fumerolle" },
		{ "RocherObsidienne", "CristauxSoufre", "Scories" },
	}
	local massifX1, massifX2 = math.huge, -math.huge
	for _, et in etages do
		massifX1, massifX2 = math.min(massifX1, et.gradin.x1), math.max(massifX2, et.gradin.x2)
	end
	local iles = 0
	for _ = 1, 160 do
		if iles >= 34 then
			break
		end
		local a, r = entre(0, 2 * math.pi), entre(120, 560)
		local x, z = CX + math.cos(a) * r, (etages[1].z + etages[#etages].z) / 2 + math.sin(a) * r
		local rayon = entre(14, 26)
		local devant = z > etages[1].z + 30 + rayon
		local cotes = x < massifX1 - 10 - rayon or x > massifX2 + 10 + rayon
		if (devant or cotes) and libre(x - rayon, x + rayon, z - rayon, z + rayon, MER, MER + 30, 12) then
			iles += 1
			local yIle = MER + entre(2, 5)
			for s = 0, 2 do
				local c = cylindre(
					dAlentours,
					"Ile",
					3,
					rayon * 2 * (1 - s * 0.2),
					CFrame.new(x, yIle - 1.5 - s * 3, z) * biblio.DEBOUT * CFrame.Angles(entre(0, 6), 0, 0),
					melange(BASALTE, ROUILLE, entre(0, 0.3) + s * 0.1),
					if s == 0 then Enum.Material.Basalt else Enum.Material.Rock
				)
				c.CastShadow = s == 0
			end
			local groupe = GROUPES[iles % #GROUPES + 1]
			for g, nom in groupe do
				local ga, gr =
					entre(0, 2 * math.pi), if g == 1 then entre(0, rayon * 0.3) else entre(rayon * 0.35, rayon * 0.75)
				poserDecor(nom, dAlentours, x + math.cos(ga) * gr, yIle, z + math.sin(ga) * gr)
			end
		end
	end
	-- Ponts de basalte entre des rochers de la mer, croûtes figées qui flottent.
	for q = 1, 22 do
		local a, r = entre(0, 2 * math.pi), entre(90, 700)
		local x, z = CX + math.cos(a) * r, etages[1].z + 40 + math.abs(math.sin(a)) * r
		if libre(x - 30, x + 30, z - 30, z + 30, MER, MER + 20, 10) then
			if q % 4 == 0 then
				poserDecor("PontBasalte", dAlentours, x, MER + 10, z, entre(1, 1.4))
			else
				poserDecor("CouleeFigee", dAlentours, x, MER + 0.6, z, entre(1.3, 2))
			end
		end
	end

	-- Sur les gradins, aux bouts loin du chemin : arbres calcinés, cheminées, orgues, cristaux, fumerolles.
	local SUR_GRADIN = {
		"ArbreCalcine",
		"ChemineeMagma",
		"ColonnesBasaltiques",
		"CristauxSoufre",
		"Fumerolle",
		"RocherObsidienne",
		"Scories",
		"OsGeants",
	}
	for k, et in etages do
		local g = et.gradin
		local dessus, zAvant = g.dessus, g.z2
		-- La bande visible du dessus du gradin : jusqu'à la falaise du gradin suivant.
		local profondeur = if etages[k + 1] then zAvant - etages[k + 1].gradin.z2 - 4 else 60
		for _ = 1, 26 do
			local x = entre(g.x1 + 4, g.x2 - 4)
			local z = zAvant - entre(2, profondeur)
			if libre(x - 8, x + 8, z - 8, z + 8, dessus, dessus + 16, 8) then
				poserDecor(SUR_GRADIN[math.random(1, #SUR_GRADIN)], dAlentours, x, dessus, z)
			end
		end
	end

	-- Braseros le long du chemin, du côté de la mer (devant), sur une tige : ils éclairent les dalles.
	for rang = 3, chaine.rang, 4 do
		local p = dChemin:FindFirstChild(string.format("Pas%03d", rang))
		if p and not p:GetAttribute("Deplacement") and not p:HasTag("Helice") then
			local pos = p.CFrame.Position
			local haut = pos.Y + p.Size.Y / 2
			local bx, bz = pos.X, pos.Z + p.Size.Z / 2 + 3
			local ok = true
			for _, em in emprises do
				if
					bx > em.x1 - 2
					and bx < em.x2 + 2
					and bz > em.z1 - 2
					and bz < em.z2 + 2
					and haut + 3 > em.bas - 3
				then
					ok = false
					break
				end
			end
			if ok then
				cylindre(
					dEclairage,
					"Tige",
					12,
					0.5,
					CFrame.new(bx, haut - 4.5, bz) * biblio.DEBOUT,
					BASALTE,
					Enum.Material.Basalt
				)
				cylindre(
					dEclairage,
					"Vasque",
					0.6,
					1.6,
					CFrame.new(bx, haut + 1.6, bz) * biblio.DEBOUT,
					ROUILLE,
					Enum.Material.Rock
				)
				lumiere(boule(dEclairage, "Braise", 0.9, bx, haut + 2.1, bz, LUEUR, Enum.Material.Neon), LUEUR, 16, 1)
			end
		end
	end

	-- Au départ : une cage d'os géants sur l'île du départ, et le panneau des meilleurs temps du monde.
	poserDecor("OsGeants", dAlentours, x0 - 30, MER + 3, z0 + 34, 1.6, 1)
	biblio.tableau(
		volcan,
		x0 - 4,
		BASE,
		z0 + 21,
		Enum.NormalId.Front,
		"TableauTemps_volcan",
		"MEILLEURS TEMPS · VOLCAN",
		ACCENTS[1],
		true
	)

	-- Tout le décor se traverse : rien ne sert de marchepied (verifier-mondes compte le décor fixe horizontal).
	for _, d in dDecor:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end

	biblio.calibrerSurfaces(volcan)
	return volcan
end
