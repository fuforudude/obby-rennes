-- Construction « Glace » : le monde 6 (spec docs/specs/2026-12-15-agrandissement-vague2.md, critères 4 à 7 ; contrats
-- docs/contrats-mondes.md, « Brancher un monde parcours »). `return function(R, biblio) … return modele end`, appelé
-- par outils/monde/generer.luau. Contrôle : outils/monde/verifier-mondes.luau.
--
-- Ambiance : fin d'après-midi polaire (préréglage du thème Glace du kit, posé par src/client/Ambiance.luau), on monte
-- en lacets la face d'un glacier en gradins : chaque étage est une corniche de dalles de glace bleue au-dessus d'une
-- crevasse, adossée à la falaise du gradin suivant ; d'en haut on voit les étages faits, le campement d'igloos et la
-- banquise en contrebas. Palette du thème (kit/src/Themes/Glace/Palette.luau) : bleu glacier (ce qui se marche),
-- turquoise (ce qui bouge ou disparaît), rouge (ce qui tue), blancs de neige, gris de roche, vert sapin ; accents par
-- étage. Matières : glacier, glace, neige, ardoise, bois.
-- Le chemin (pièces « Pas<rang> ») : 24 étapes sur 8 étages de 3 étapes (zigzag le long de X, chaque étage 32 studs
-- plus loin en -Z et une vingtaine plus haut, rejoint par un escalier de séracs dans une brèche de la falaise).
-- Obstacles du thème (habillages du kit, kit/src/Themes/Glace/Obstacles) : Blizzard (Vent), Bloc de glace qui fond
-- (BlocRythme), Dalle glissante (SolGlissant), Stalactites (Chute) sous des corniches de neige ; du cœur : plateformes
-- mobiles, plateformes qui montent, glace qui s'effondre. Difficulté en dents de scie (facile en début d'étage, plus
-- dur à la fin ; chaque étage plus dur que le précédent).
-- Checkpoints : tag « Checkpoint », attributs « Numero » (0..24) et « Monde » = « glace ».
-- Chutes : tomber hors du chemin, c'est toucher une zone mortelle invisible (fond de crevasse, intérieur de la falaise,
-- vide sous tout le monde) : retour au checkpoint, jamais sur un étage déjà franchi.
-- Tout le décor est traversable (fantôme) : seuls le chemin et le panneau du classement sont solides. Ce qui touche une
-- pièce du chemin est dans son emprise, ou à plus d'un stud d'elle (outils/monde/verifier-bords.luau).
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local bloc, fantome, piece = biblio.bloc, biblio.fantome, biblio.piece
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Chaine = biblio.chaine

	-- Le thème Glace du kit (chargé comme par les contrôles de carte : outils/monde/physique.luau).
	local Physique = require("./physique")
	local function kit(chemin: string): any
		return Physique.kit("Themes.Glace." .. chemin)
	end
	local Palette, Fabrique = kit("Palette"), kit("Fabrique")
	local Blizzard, BlocFondant = kit("Obstacles.Blizzard"), kit("Obstacles.BlocFondant")
	local DalleGlissante, Stalactite = kit("Obstacles.DalleGlissante"), kit("Obstacles.Stalactite")
	local DECORS = {}
	for _, nom in
		{
			"ArcheGlace",
			"Aurore",
			"BanquiseFissuree",
			"Congere",
			"CristauxGlace",
			"Iceberg",
			"Igloo",
			"Lanterne",
			"MontagneLointaine",
			"PanneauBois",
			"RochersGivres",
			"SapinEnneige",
		}
	do
		DECORS[nom] = kit("Decors." .. nom)
	end

	math.randomseed(20261215)
	local function entre(a: number, b: number): number
		return a + (b - a) * math.random()
	end
	local function choisir(liste)
		return liste[math.random(1, #liste)]
	end
	local function nuance(c, ecart: number?)
		local d = entre(-(ecart or 0.04), ecart or 0.04)
		return Color3.new(math.clamp(c.R + d, 0, 1), math.clamp(c.G + d, 0, 1), math.clamp(c.B + d * 0.6, 0, 1))
	end

	local ID = "glace"
	local CX, CZ = 12000, 0 -- loin des autres mondes (Ciel 3000, Usine 6000, Jungle 9000, Volcan 15000)
	local BASE = 300 -- dessus du départ
	local SOL = BASE - 30 -- la banquise, en contrebas
	local DZ = 32 -- d'un étage au suivant, vers -Z
	local FACE = 10 -- de la ligne d'un étage à la falaise derrière lui (et à celle de devant)
	local EPAISSEUR = 12 -- épaisseur d'un gradin de falaise (de FACE à FACE + EPAISSEUR)
	local NB_ETAGES = 8

	local glace = Instance.new("Model")
	glace.Name = "Glace"
	glace:SetAttribute("Monde", ID)
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or glace
		return f
	end
	local dChemin = dossier("Chemin")
	local dObstacles = dossier("Obstacles")
	local dDecor = dossier("Decor")
	local dFalaise = dossier("Falaise", dDecor)
	local dSeracs = dossier("Seracs", dDecor)
	local dVallee = dossier("Vallee", dDecor)
	local dHorizon = dossier("Horizon", dDecor)
	local dZones = dossier("ZonesMortelles")

	--- Tout ce qu'il y a sous `o` (et `o`) devient du décor qu'on traverse.
	local function fantomiser(o)
		for _, d in o:GetDescendants() do
			if d:IsA("BasePart") then
				fantome(d)
			end
		end
		if o:IsA("BasePart") then
			fantome(o)
		end
		return o
	end
	local function decor(nom: string, parent, pose, options)
		return fantomiser(DECORS[nom].construire(parent, pose, options))
	end

	local function aabb(cf, taille)
		local r, u, l = cf.XVector, cf.YVector, cf.ZVector
		local e = Vector3.new(
			math.abs(r.X) * taille.X / 2 + math.abs(u.X) * taille.Y / 2 + math.abs(l.X) * taille.Z / 2,
			math.abs(r.Y) * taille.X / 2 + math.abs(u.Y) * taille.Y / 2 + math.abs(l.Y) * taille.Z / 2,
			math.abs(r.Z) * taille.X / 2 + math.abs(u.Z) * taille.Y / 2 + math.abs(l.Z) * taille.Z / 2
		)
		return cf.Position - e, cf.Position + e
	end

	--- Retire de l'habillage d'une pièce du chemin ce qui déborde de son emprise ou dépasse de son dessus (bourrelets de
	--- neige à cheval sur l'arête, roseaux) : traversable, le joueur croirait s'y poser (verifier-bords.luau).
	local function rogner(part)
		local mn, mx = aabb(part.CFrame, part.Size)
		local trop = {}
		for _, d in part:GetDescendants() do
			if d:IsA("BasePart") then
				local a, b = aabb(d.CFrame, d.Size)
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
	-- Le chemin.
	local chaine = Chaine.nouvelle()
	local videTenable = Chaine.videTenable

	-- Étapes : nom (vu par le joueur sur la balise), recette (une lettre par pièce après le checkpoint).
	--   d dalle de glace · L pont de glace · v pont dans le blizzard · g dalle glissante · b bloc qui fond
	--   s pont sous des stalactites · A plateforme qui avance · H plateforme qui monte · E glace qui s'effondre
	--   T le virage : escalier de séracs vers l'étage suivant (en tête du premier pas de chaque étage)
	-- Trois étapes par étage ; un étage commence dans le sens où finissait le précédent, puis prend le virage.
	local ETAPES = {
		{ "Pied du glacier", "dddLddd" },
		{ "Première glace", "ddgddgd" },
		{ "Brise de crête", "ddLdvdd" },
		{ "Les lacets", "ddTddbdd" },
		{ "Glaçons", "ddsddsd" },
		{ "Ponts de glace", "dAddgdbd" },
		{ "Le col", "ddTdvdd" },
		{ "Patinoire", "dgdgddbbd" },
		{ "Séracs", "dsdEdsdd" },
		{ "Corniche", "ddTdbbdd" },
		{ "Rafales", "dvdvdAdd" },
		{ "Verglas", "dgEdgdsd" },
		{ "Crevasses", "ddTdHdbbd" },
		{ "Chute de glace", "dsdsdgdd" },
		{ "Tempête blanche", "dvdbbdvd" },
		{ "Glacier suspendu", "ddTdAdgd" },
		{ "Fonte", "dbbbdsdd" },
		{ "Miroirs", "dgdgdvdgd" },
		{ "Aiguilles", "ddTdsdsdd" },
		{ "Blizzard", "dvdvdbbd" },
		{ "Dernière glissade", "dgEdgdsdd" },
		{ "Mur de glace", "ddTdHdbbbd" },
		{ "Avalanche", "dsdvdsdgd" },
		{ "Sommet", "dvdgdbbdsd" },
	}
	local ARRIVEE = "Sommet du glacier"
	local NB = #ETAPES -- 24 = Mondes.obtenir("glace").nbEtapes

	local etage = 0
	local sens = 1 -- +X sur les étages pairs, -X sur les impairs
	local function ligne(f: number): number
		return CZ - DZ * f
	end
	local accent = Palette.accents[1]

	-- Les pièces posées, pour la falaise et les zones mortelles : emprise (union de la course pour ce qui bouge).
	type Emprise = { x1: number, x2: number, z1: number, z2: number, bas: number, haut: number, etage: number }
	local emprises: { Emprise } = {}
	local function noter(part, fin: any?)
		local a, b = aabb(part.CFrame, part.Size)
		local e: Emprise = { x1 = a.X, x2 = b.X, z1 = a.Z, z2 = b.Z, bas = a.Y, haut = b.Y, etage = etage }
		if fin then
			local c, d = aabb(part.CFrame + fin, part.Size)
			e.x1, e.x2, e.z1, e.z2 = math.min(e.x1, c.X), math.max(e.x2, d.X), math.min(e.z1, c.Z), math.max(e.z2, d.Z)
			e.bas, e.haut = math.min(e.bas, c.Y), math.max(e.haut, d.Y)
		end
		table.insert(emprises, e)
	end

	-- Sous une pièce fixe : un sérac (colonne de glace taillée, tournée sur Y seulement) 1,25 stud sous elle, et des
	-- glaçons pendus sous deux bords, dans l'emprise.
	local function sousPiece(x: number, bas: number, z: number, hx: number, hz: number)
		local haut = bas - 1.25
		local h = entre(9, 15)
		local a = entre(0, math.pi)
		local t = math.min(hx, hz) * 1.3 + 1
		piece(
			dSeracs,
			"Serac",
			t,
			h,
			t * entre(0.8, 1.1),
			CFrame.new(x, haut - h / 2, z) * CFrame.Angles(0, a, 0),
			nuance(Palette.glace[2], 0.05),
			Enum.Material.Glacier
		)
		for k = 1, 2 do
			local p = piece(
				dSeracs,
				"Serac",
				t * entre(0.45, 0.65),
				h * entre(0.5, 0.8),
				t * entre(0.45, 0.65),
				CFrame.new(x + entre(-0.3, 0.3) * t, haut - h * 0.55 - k * 2, z + entre(-0.3, 0.3) * t)
					* CFrame.Angles(0, entre(0, math.pi), 0),
				nuance(Palette.glace[3], 0.05),
				Enum.Material.Ice
			)
			p.Transparency = 0.15
		end
		if math.random() < 0.12 then
			local hasard = Fabrique.hasard(CFrame.new(x, bas, z), 1)
			local long = hx * 2 - 1.2
			for _, s in { -1, 1 } do
				Fabrique.glacons(
					dSeracs,
					CFrame.new(x, bas, z + s * (hz - 0.5)),
					long,
					math.max(2, math.floor(long / 2.5)),
					1.2,
					hasard,
					Palette.glace[1]
				)
			end
		end
	end

	-- Une dalle fixe du chemin (glacier bleu, cernée de l'accent de l'étage), son sérac, parfois une plaque de neige.
	-- `marche` : une marche d'escalier, dont le sérac, plus fin, recule sous elle (loin de la marche d'en dessous).
	local function dallePas(
		x: number,
		haut: number,
		z: number,
		hx: number,
		hz: number,
		materiau,
		couleur,
		marche: boolean?
	)
		local p = bloc(dChemin, "Pas", hx * 2, 1.2, hz * 2, x, haut, z, couleur, materiau)
		contour(p, accent, 0.07)
		if math.random() < 0.45 and hx > 2 and hz > 2 then
			fantome(
				Fabrique.piece(
					dDecor,
					"Neige",
					"Ovoide",
					Vector3.new((hx - 0.8) * 2 * entre(0.5, 0.9), 0.4, (hz - 0.8) * 2 * entre(0.5, 0.9)),
					CFrame.new(x + entre(-0.3, 0.3), haut, z + entre(-0.3, 0.3)),
					nuance(Palette.neige[1], 0.02),
					Enum.Material.Snow
				)
			)
		end
		if marche then
			sousPiece(x, haut - 1.2, z - 1, hx * 0.6, hz * 0.6)
		else
			sousPiece(x, haut - 1.2, z, hx, hz)
		end
		return p
	end

	-- Les lanternes froides d'une balise flottent aux coins, sans toucher la dalle (cristal au cœur lumineux).
	local function balise(numero: number, x: number, haut: number, z: number, nom: string)
		local final = numero == NB
		local h = if final or numero == 0 then 7 else 5
		local couleur = if final then Palette.accents[4] else Palette.neige[1]
		local p = bloc(dChemin, "Pas", h * 2, 1.4, h * 2, x, haut, z, couleur, Enum.Material.Snow)
		p:SetAttribute("Numero", numero)
		p:SetAttribute("Monde", ID)
		etiqueter(p, "Checkpoint")
		contour(p, accent, 0.12)
		local marque =
			fantome(bloc(dChemin, `Marque{numero}`, 4, 0.05, 4, x, haut + 0.05, z, accent, Enum.Material.Neon))
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(20, 30, 40), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then nom else `{numero} · {nom}`, accent, 6, 300)
		for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			local cristal = Fabrique.piece(
				dDecor,
				"Cristal",
				"Boule",
				Vector3.new(1.1, 1.1, 1.1),
				CFrame.new(x + c[1] * (h + 1.8), haut + 3.2, z + c[2] * (h + 1.8)),
				accent,
				Enum.Material.Neon
			)
			Fabrique.lumiere(cristal, accent, 14, 0.8)
		end
		sousPiece(x, haut - 1.4, z, h, h)
		return p
	end

	--- Direction de la prochaine pièce sur la ligne de l'étage : le sens de l'étage, et une légère ondulation en Z.
	local function cap(): (number, number)
		local cible = ligne(etage) + 1.1 * math.sin(chaine.rang * 0.9)
		return sens, (cible - chaine.prec.z) / 12
	end

	local phase = 0 -- instant où la pièce mobile précédente est au bout de sa course
	local precMobile = false
	local decalageBloc = 0
	local nbVents = 0
	local corniches = {} -- { x1, x2, z, haut } : où poser une corniche de neige au-dessus du chemin

	local function poserFixe(vide: number, montee: number, hx: number, hz: number, materiau, couleur)
		local dx, dz = cap()
		local x, z = chaine.placer(dx, dz, vide, hx, hz)
		local p = dallePas(x, chaine.prec.haut + montee, z, hx, hz, materiau, couleur)
		chaine.ajouter(p)
		noter(p)
		precMobile = false
		return p
	end

	-- Le virage : trois marches de séracs vers -Z, puis le palier d'angle sur la ligne de l'étage suivant (chacune
	-- 5 studs plus haut). La brèche dans la falaise se creuse d'elle-même (la falaise descend sous ce qui la traverse).
	local function virage()
		local depart = chaine.prec
		local zFin = ligne(etage + 1)
		for i = 1, 4 do
			local zc = depart.z + (zFin - depart.z) * i / 4
			local hx, hz = if i == 4 then 3.5 else 3.2, if i == 4 then 3.5 else 2.5
			local vide = (chaine.prec.z - zc) - chaine.prec.hz - hz
			local x, z = chaine.placer(0, -1, vide, hx, hz)
			local p = dallePas(
				x,
				chaine.prec.haut + 5,
				z,
				hx,
				hz,
				Enum.Material.Glacier,
				nuance(Palette.chemin:Lerp(Palette.glace[1], 0.25), 0.03),
				true
			)
			chaine.ajouter(p)
			noter(p)
			if i == 4 then
				etage += 1
				sens = -sens
				accent = Palette.accents[etage % #Palette.accents + 1]
			end
		end
		precMobile = false
	end

	local x0, z0 = CX - 140, CZ
	local depart = balise(0, x0, BASE, z0, "Glace")
	chaine.ajouter(depart)
	noter(depart)

	for e, etape in ETAPES do
		local recette = etape[2]
		-- Dents de scie : la difficulté monte d'un étage à l'autre, et d'une étape à l'autre dans l'étage.
		local d = math.clamp((e - 1) / (NB - 1) * 0.8 + ((e - 1) % 3) * 0.1, 0, 1)
		local serre = 0.38 + 0.37 * d -- part du vide tenable : 0,38 à 0,75
		local demi = 4.4 - 1.3 * d
		local n = #recette
		local objectif = chaine.prec.haut + 3
		for i = 1, n do
			local c = recette:sub(i, i)
			local reste = objectif - chaine.prec.haut
			local montee = math.clamp(reste / (n - i + 1) + entre(-1.2, 1.2), -1.5, 1 + 2 * d)
			local hx, hz = demi * entre(0.9, 1.12), demi * entre(0.9, 1.12)
			local partSerre = if precMobile then 0.5 else serre
			local avant = recette:sub(i - 1, i - 1)
			if c == "v" or avant == "v" then
				partSerre = math.min(partSerre, 0.5) -- le vent dévie le saut : on le garde court
			end
			if c == "T" then
				virage()
			elseif c == "d" then
				poserFixe(
					videTenable(montee) * partSerre * entre(0.92, 1.05),
					montee,
					hx,
					hz,
					Enum.Material.Glacier,
					nuance(Palette.chemin, 0.04)
				)
			elseif c == "L" or c == "s" or c == "v" then
				-- Pont de glace : long dans le sens de l'étage, étroit en travers.
				local long = if c == "s" then 8 + 1.5 * d else 7 + 2 * d
				local large = if c == "v" then 2.1 - 0.4 * d else 1.7
				local p = poserFixe(
					videTenable(montee) * partSerre,
					montee,
					long,
					large,
					Enum.Material.Ice,
					nuance(Palette.chemin:Lerp(Palette.glace[1], 0.35), 0.03)
				)
				local pos = p.CFrame.Position
				local dessus = pos.Y + p.Size.Y / 2
				if c == "v" then
					-- Blizzard : en travers du pont, une fois vers la falaise, une fois vers le vide.
					nbVents += 1
					local variante = if d < 0.4 then 3 elseif d < 0.75 then 1 else 2
					local vers = if nbVents % 2 == 0 then 1 else -1
					local zone = Blizzard.construire(dObstacles, CFrame.new(pos.X, dessus, pos.Z), {
						variante = variante,
						attributs = { Direction = Vector3.new(0, 0, vers) },
					})
					for _, enfant in zone:GetChildren() do
						if enfant.Name == "Congere" then
							enfant:Destroy() -- posées au sol de la zone, elles flotteraient au-dessus de la crevasse
						elseif enfant.Name == "Poteau" then
							-- Le poteau de la manche à air, hors du pont : planté sur une aiguille de glace.
							local pied = enfant.CFrame.Position.Y - enfant.Size.X / 2
							piece(
								dDecor,
								"Aiguille",
								1.1,
								10,
								1.1,
								CFrame.new(enfant.CFrame.Position.X, pied - 5, enfant.CFrame.Position.Z)
									* CFrame.Angles(0, entre(0, 1.5), 0),
								nuance(Palette.glace[2]),
								Enum.Material.Glacier
							)
						end
					end
				elseif c == "s" then
					-- Stalactites sous une corniche de neige, 13 studs au-dessus du pont : 1 à 3, de plus en plus serrées.
					local nombre = 1 + math.floor(d * 2.4)
					local periode = if nombre == 1 then 4 - 0.8 * d elseif nombre == 2 then 4.2 else 5.4
					local base = (e * 0.7) % periode
					local attache = dessus + 13
					for k = 1, nombre do
						local sx = pos.X + (if nombre == 1 then 0 else (k - (nombre + 1) / 2) * (long * 1.2 / nombre))
						local zone = Stalactite.construire(dObstacles, CFrame.new(sx, attache, pos.Z), {
							variante = (e + k) % 3 + 1,
							taille = 0.8,
							attributs = {
								Periode = periode,
								Preavis = 1,
								DureeChute = 0.6,
								Decalage = (base + (k - 1) * periode / nombre) % periode,
							},
						})
						-- Elle tombe jusqu'à un stud sous le dessus du pont.
						zone:SetAttribute("Hauteur", attache - zone.Size.Y - dessus + 1)
					end
					table.insert(corniches, { x1 = pos.X - long - 1, x2 = pos.X + long + 1, z = pos.Z, haut = attache })
				end
			elseif c == "g" then
				-- Dalle glissante (habillage du kit) : grande et douce d'abord, puis piste étroite qui garde l'élan.
				local variante = if d < 0.55 then 1 else 2
				local inertie = if variante == 1 then 0.8 + 0.1 * d else 1 + 0.2 * d
				local gx, gz = if variante == 1 then 6 else 12, if variante == 1 then 6 else 4
				local dx, dz = cap()
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), gx, gz)
				local dessus = chaine.prec.haut + montee
				local pose = CFrame.new(x, dessus, z)
					* (if variante == 2 then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new())
				local p =
					DalleGlissante.construire(dChemin, pose, { variante = variante, attributs = { Inertie = inertie } })
				rogner(p)
				contour(p, accent, 0.07)
				sousPiece(x, dessus - p.Size.Y, z, gx, gz)
				chaine.ajouter(p, { x = x, z = z, haut = dessus, hx = gx, hz = gz })
				noter(p)
				precMobile = false
			elseif c == "b" then
				-- Bloc de glace qui fond (habillage du kit) : en file, chacun fond 0,9 s après le précédent.
				local variante = if d < 0.35 then 1 elseif d < 0.7 then 2 else 3
				local bx, bz =
					if variante == 1 then 3.5 elseif variante == 2 then 3 else 2.5,
					if variante == 1 then 3.5 elseif variante == 2 then 3 else 4
				local dx, dz = cap()
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), bx, bz)
				local dessus = chaine.prec.haut + montee
				decalageBloc = if avant == "b" then decalageBloc + 0.9 else (e * 0.9) % 4
				local pose = CFrame.new(x, dessus, z)
					* (if variante == 3 then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new())
				local p = BlocFondant.construire(dChemin, pose, {
					variante = variante,
					attributs = { Periode = 4, DureeAbsence = 1.5 + 0.15 * d, Decalage = decalageBloc % 4 },
				})
				rogner(p)
				contour(p, Palette.neige[1], 0.07)
				chaine.ajouter(p, { x = x, z = z, haut = dessus, hx = bx, hz = bz })
				noter(p)
				precMobile = false
			elseif c == "A" or c == "H" then
				-- Plaque de banquise qui dérive le long de l'étage (A) ou qui monte (H) : posée à sa pose de repos (bout
				-- proche), la pièce suivante part de l'autre bout.
				local dx, dz = cap()
				local m = math.sqrt(dx * dx + dz * dz)
				local deplacement = if c == "A"
					then Vector3.new(dx / m, 0, 0) * (12 + 4 * d)
					else Vector3.new(0, 9 + 3 * d, 0)
				local periode = 6.5
				local montee0 = if c == "H" then math.min(montee, 0.5) else math.min(montee, 1)
				local x, z = chaine.placer(dx, dz, videTenable(montee0) * 0.5, 4, 4)
				local haut = chaine.prec.haut + montee0
				local p =
					bloc(dChemin, "Pas", 8, 1.2, 8, x, haut, z, nuance(Palette.obstacle, 0.03), Enum.Material.Glacier)
				contour(p, accent, 0.1)
				p:SetAttribute("Deplacement", deplacement)
				p:SetAttribute("Periode", periode)
				local decalage = if precMobile then phase else (e * 1.7 + i) % periode
				p:SetAttribute("Decalage", decalage)
				etiqueter(p, "PlateformeMobile")
				-- Glaçons et neige qui suivent la plaque (enfants : même mouvement), dans son emprise.
				Fabrique.glacons(
					p,
					CFrame.new(x, haut - 1.2, z + 3.4),
					7,
					4,
					1.4,
					Fabrique.hasard(p.CFrame, 2),
					Palette.glace[1]
				)
				Fabrique.glacons(
					p,
					CFrame.new(x, haut - 1.2, z - 3.4),
					7,
					4,
					1.4,
					Fabrique.hasard(p.CFrame, 3),
					Palette.glace[1]
				)
				Fabrique.piece(
					p,
					"Neige",
					"Ovoide",
					Vector3.new(5, 0.4, 4.5),
					CFrame.new(x + entre(-0.5, 0.5), haut, z + entre(-0.5, 0.5)),
					Palette.neige[1],
					Enum.Material.Snow
				)
				chaine.ajouter(
					p,
					{ x = x + deplacement.X, z = z + deplacement.Z, haut = haut + deplacement.Y, hx = 4, hz = 4 }
				)
				noter(p, deplacement)
				phase = decalage + periode / 2
				precMobile = true
			elseif c == "E" then
				-- Glace fragile : elle cède sous le pied et revient 4 s plus tard.
				local dx, dz = cap()
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), 3.4, 3.4)
				local p = bloc(
					dChemin,
					"Pas",
					6.8,
					1,
					6.8,
					x,
					chaine.prec.haut + montee,
					z,
					nuance(Palette.obstacle:Lerp(Palette.glace[1], 0.4), 0.03),
					Enum.Material.Ice
				)
				p.Transparency = 0.15
				contour(p, Palette.danger, 0.06)
				p:SetAttribute("DelaiChute", 0.5)
				p:SetAttribute("DelaiRetour", 4)
				etiqueter(p, "Effondrable")
				chaine.ajouter(p)
				noter(p)
				precMobile = false
			end
		end
		-- Le checkpoint de fin d'étape (le dernier : l'arrivée), toujours sur une ligne droite.
		local dx, dz = cap()
		local hb = if e == NB then 7 else 5
		local montee = math.clamp(objectif - chaine.prec.haut, -1, 2)
		local x, z = chaine.placer(dx, dz, videTenable(montee) * 0.5, hb, hb)
		local p = balise(e, x, chaine.prec.haut + montee, z, if e == NB then ARRIVEE else ETAPES[e + 1][1])
		chaine.ajouter(p)
		noter(p)
		precMobile = false
	end
	local arrivee = chaine.prec

	---------------------------------------------------------------------------------------------------------------
	-- La falaise en gradins et les zones mortelles. Gradin f : derrière l'étage f (z de ligne(f) - FACE à
	-- ligne(f) - FACE - EPAISSEUR), son dessus 8 studs sous l'étage f + 1 (le gradin -1 est devant l'étage 0, le
	-- gradin 7 est la crête du sommet). Il est découpé en tranches de 20 studs le long de X ; une tranche descend sous
	-- toute pièce du chemin qui la traverse (les escaliers des virages : brèche). Chaque tranche cache une zone mortelle
	-- (toucher la falaise, c'est tomber) ; sous chaque étage, la crevasse a la sienne.
	local xMin, xMax = math.huge, -math.huge
	local basEtage, hautEtage = {}, {}
	for _, em in emprises do
		xMin, xMax = math.min(xMin, em.x1), math.max(xMax, em.x2)
		basEtage[em.etage] = math.min(basEtage[em.etage] or math.huge, em.haut)
		hautEtage[em.etage] = math.max(hautEtage[em.etage] or -math.huge, em.haut)
	end
	--- Le plus bas dessous des pièces du chemin dont l'emprise, agrandie de `marge`, recoupe le rectangle (ou nil).
	local function plusBasDessous(x1: number, x2: number, z1: number, z2: number, marge: number): number?
		local bas = nil
		for _, em in emprises do
			if em.x1 - marge <= x2 and em.x2 + marge >= x1 and em.z1 - marge <= z2 and em.z2 + marge >= z1 then
				bas = math.min(bas or math.huge, em.bas)
			end
		end
		return bas
	end
	local function zoneMortelle(nom: string, x1, x2, y1, y2, z1, z2)
		local m = etiqueter(
			bloc(dZones, nom, x2 - x1, y2 - y1, z2 - z1, (x1 + x2) / 2, y2, (z1 + z2) / 2, Color3.new()),
			"Mortel"
		)
		m.Transparency = 1
		m.CanCollide = false
		m.CanQuery = false
		m.CastShadow = false
		return m
	end

	local LARGEUR = 28
	local debut = math.floor((xMin - 40) / LARGEUR) * LARGEUR
	local fin = math.ceil((xMax + 40) / LARGEUR) * LARGEUR
	local PROLONGE = 3 -- tranches de plus de chaque côté : la falaise retombe vers la banquise (contreforts)
	type Tranche = { x1: number, x2: number, z1: number, z2: number, haut: number, breche: boolean, gradin: number }
	local tranches: { Tranche } = {}
	for f = -1, NB_ETAGES - 1 do
		local z1, z2
		if f < 0 then
			z1, z2 = ligne(0) + FACE, ligne(0) + FACE + EPAISSEUR
		else
			z1, z2 = ligne(f) - FACE - EPAISSEUR, ligne(f) - FACE
		end
		local voulu = if f < NB_ETAGES - 1 then basEtage[f + 1] - 8 else hautEtage[f] + 10
		local couleurGlace = Palette.glace[(f + 1) % 3 + 1]
		for x = debut - PROLONGE * LARGEUR, fin + (PROLONGE - 1) * LARGEUR, LARGEUR do
			local x1, x2 = x, x + LARGEUR
			local horsBord = math.max(debut - x2, x1 - fin, 0) / LARGEUR -- tranches des contreforts : 1..PROLONGE
			local haut = voulu - entre(0, 2.5) - horsBord * (voulu - SOL) / (PROLONGE + 1.5)
			local breche = false
			local bas = plusBasDessous(x1, x2, z1, z2, 1.6)
			if bas and bas - 2.6 < haut then
				haut, breche = bas - 2.6, true
			end
			local tr: Tranche = { x1 = x1, x2 = x2, z1 = z1, z2 = z2, haut = haut, breche = breche, gradin = f }
			table.insert(tranches, tr)
			-- Roche en bas, glace de glacier au-dessus, neige sur le dessus ; légère rotation sur Y, dans la tranche.
			local hauteurGlace = math.min(entre(14, 22), haut - SOL)
			local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
			local rot = CFrame.Angles(0, entre(-0.025, 0.025), 0)
			if haut - hauteurGlace > SOL then
				piece(
					dFalaise,
					"Roche",
					LARGEUR,
					haut - hauteurGlace - SOL,
					z2 - z1 - 0.6,
					CFrame.new(cx, (SOL + haut - hauteurGlace) / 2, cz) * rot,
					nuance(choisir(Palette.roche), 0.03),
					Enum.Material.Slate
				)
			end
			piece(
				dFalaise,
				"Glacier",
				LARGEUR - 0.2,
				hauteurGlace - 1.2,
				z2 - z1 - 0.4,
				CFrame.new(cx, haut - 1.2 - (hauteurGlace - 1.2) / 2, cz) * rot,
				nuance(couleurGlace, 0.04),
				Enum.Material.Glacier
			)
			piece(
				dFalaise,
				"Neige",
				LARGEUR,
				1.2,
				z2 - z1,
				CFrame.new(cx, haut - 0.6, cz) * rot,
				nuance(Palette.neige[2], 0.02),
				Enum.Material.Snow
			)
			-- Coulée de glace bleue sur la face visible depuis le chemin, dans l'épaisseur de la tranche.
			if math.random() < 0.5 and haut - SOL > 16 then
				local face = if f < 0 then z1 + 0.5 else z2 - 0.5
				local hc = entre(8, 14)
				local coulee = piece(
					dFalaise,
					"Coulee",
					entre(3, 6),
					hc,
					0.8,
					CFrame.new(cx + entre(-6, 6), haut - 1.2 - hc / 2, face),
					Palette.glace[1],
					Enum.Material.Ice
				)
				coulee.Transparency = 0.2
			end
			zoneMortelle("Falaise", x1 + 0.3, x2 - 0.3, SOL, haut - 1.5, z1 + 0.5, z2 - 0.5)
		end
	end
	--- Le dessus du gradin `f` à l'abscisse `x`.
	local function hautGradin(f: number, x: number): number
		for _, tr in tranches do
			if tr.gradin == f and tr.x1 <= x and tr.x2 > x then
				return tr.haut
			end
		end
		return SOL
	end
	-- Crevasses : sous chaque étage, entre deux gradins ; zone mortelle 10 studs sous l'étage (au plus 6 sous ce qui la
	-- survole), fond de glace sombre plus bas.
	for f = 0, NB_ETAGES - 1 do
		local z1, z2 = ligne(f) - FACE + 0.5, ligne(f) + FACE - 0.5
		for x = debut, fin - LARGEUR, LARGEUR do
			local haut = basEtage[f] - 10
			local bas = plusBasDessous(x, x + LARGEUR, z1, z2, 1.3)
			if bas then
				haut = math.min(haut, bas - 6)
			end
			zoneMortelle("Crevasse", x, x + LARGEUR, haut - 2, haut, z1, z2)
		end
		piece(
			dFalaise,
			"FondCrevasse",
			fin - debut,
			1,
			z2 - z1,
			CFrame.new((debut + fin) / 2, basEtage[f] - 30, (z1 + z2) / 2),
			Palette.eau:Lerp(Palette.glace[3], 0.3),
			Enum.Material.Glacier
		)
	end
	-- Sous tout le monde, au ras de la banquise.
	zoneMortelle("Vide", CX - 800, CX + 800, SOL + 1, SOL + 2, CZ - 900, CZ + 700)

	---------------------------------------------------------------------------------------------------------------
	-- Corniches de neige au-dessus des ponts à stalactites, accrochées à la lèvre de la falaise.
	for _, c in corniches do
		local zf = c.z + 1.6
		local zb = c.z - FACE - 4
		local longueur = c.x2 - c.x1
		local cx = (c.x1 + c.x2) / 2
		local hauteur = 3
		piece(
			dDecor,
			"Corniche",
			longueur,
			hauteur,
			zf - zb,
			CFrame.new(cx, c.haut + hauteur / 2, (zf + zb) / 2),
			nuance(Palette.neige[1], 0.02),
			Enum.Material.Snow
		)
		local dessous = piece(
			dDecor,
			"Corniche",
			longueur - 0.6,
			0.8,
			zf - zb - 0.6,
			CFrame.new(cx, c.haut + 0.4, (zf + zb) / 2 - 0.3),
			Palette.glace[1],
			Enum.Material.Ice
		)
		dessous.Transparency = 0.2
		-- Le pilier de neige qui la relie au gradin, contre la falaise.
		piece(
			dDecor,
			"Corniche",
			longueur,
			10,
			4,
			CFrame.new(cx, c.haut - 4, zb + 2),
			nuance(Palette.neige[2], 0.02),
			Enum.Material.Snow
		)
		Fabrique.glacons(
			dDecor,
			CFrame.new(cx, c.haut, zf - 0.4),
			longueur - 1,
			math.floor(longueur / 4),
			1.6,
			Fabrique.hasard(CFrame.new(cx, c.haut, zf), 1),
			Palette.glace[1]
		)
	end

	---------------------------------------------------------------------------------------------------------------
	-- Sur les gradins (hors brèches) : sapins, rochers, congères, cristaux ; au milieu de l'épaisseur, loin du chemin.
	local dGradins = dossier("Gradins", dDecor)
	for k, tr in tranches do
		if tr.breche or tr.x1 < debut or tr.x2 > fin or math.random() > 0.3 then
			continue
		end
		local cz = (tr.z1 + tr.z2) / 2 + entre(-1.5, 1.5)
		local cx = (tr.x1 + tr.x2) / 2 + entre(-6, 6)
		local pose = CFrame.new(cx, tr.haut, cz) * CFrame.Angles(0, entre(0, 2 * math.pi), 0)
		local tirage = math.random()
		if tirage < 0.38 then
			decor("SapinEnneige", dGradins, pose, { variante = choisir({ 1, 3, 3 }), taille = entre(0.5, 0.65) })
		elseif tirage < 0.58 then
			decor("RochersGivres", dGradins, pose, { variante = choisir({ 1, 2 }), taille = entre(0.5, 0.65) })
		elseif tirage < 0.78 then
			decor("Congere", dGradins, pose, { variante = choisir({ 1, 2, 3 }), taille = 0.5 })
		elseif tirage < 0.9 then
			decor("CristauxGlace", dGradins, pose, {
				variante = choisir({ 1, 2, 3 }),
				taille = entre(0.7, 1),
				couleur = Palette.accents[k % #Palette.accents + 1],
			})
		end
	end
	-- Une lanterne froide devant chaque checkpoint, sur la lèvre du gradin d'en face (elle éclaire la dalle d'en bas).
	for _, d in dChemin:GetChildren() do
		if not d:HasTag("Checkpoint") then
			continue
		end
		local pos = d.CFrame.Position
		for _, tr in tranches do
			if tr.z1 > pos.Z and tr.z1 < pos.Z + FACE + 2 and tr.x1 <= pos.X and tr.x2 > pos.X and not tr.breche then
				decor(
					"Lanterne",
					dGradins,
					CFrame.new(pos.X + entre(-4, 4), tr.haut, tr.z1 + 5),
					{ variante = 3, couleur = Palette.accents[(d:GetAttribute("Numero") :: number) % 5 + 1] }
				)
			end
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le départ : une arche de glace au-dessus de la dalle, le panneau du classement, des panneaux de bois.
	decor("ArcheGlace", dDecor, CFrame.new(x0 - 2, hautGradin(-1, x0), z0) * CFrame.Angles(0, math.pi / 2, 0), {
		variante = 1,
		taille = 1.3,
	})
	biblio.tableau(
		glace,
		x0 - 13,
		BASE,
		z0,
		Enum.NormalId.Right,
		"TableauTemps_glace",
		"MEILLEURS TEMPS · GLACE",
		Palette.chemin,
		true
	)
	piece(
		dDecor,
		"PiedTableau",
		2,
		BASE + 5 - SOL,
		6,
		CFrame.new(x0 - 13.5, (BASE + 5 + SOL) / 2, z0),
		nuance(Palette.glace[2]),
		Enum.Material.Glacier
	)
	for k = 1, 2 do
		decor(
			"PanneauBois",
			dDecor,
			CFrame.new(x0 + 6 * k - 9, hautGradin(-1, x0 + 6 * k - 9), z0 + FACE + 4) * CFrame.Angles(0, math.pi, 0),
			{ variante = k }
		)
	end

	-- L'arrivée : une arche, un drapeau gwenn-ha-du planté comme au sommet d'une course (le clin d'œil rennais), des
	-- cristaux de toutes les couleurs.
	local ax, ah, az = arrivee.x, arrivee.haut, arrivee.z
	decor("ArcheGlace", dDecor, CFrame.new(ax, ah - 6, az) * CFrame.Angles(0, math.pi / 2, 0), {
		variante = 1,
		taille = 1.4,
	})
	local crete = hautEtage[NB_ETAGES - 1] + 10
	local mx, mz = ax, az - FACE - EPAISSEUR / 2
	piece(dDecor, "Mat", 0.5, 16, 0.5, CFrame.new(mx, crete + 8, mz), Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
	for k = 0, 8 do
		piece(
			dDecor,
			"Drapeau",
			0.1,
			0.6,
			9,
			CFrame.new(mx, crete + 15.7 - k * 0.6, mz + 4.8),
			if k % 2 == 0 then Color3.fromRGB(20, 20, 20) else Palette.neige[1],
			Enum.Material.Fabric
		)
	end
	piece(
		dDecor,
		"Hermines",
		0.12,
		3,
		4,
		CFrame.new(mx, crete + 14.8, mz + 2.3),
		Palette.neige[1],
		Enum.Material.Fabric
	)
	for k = 1, 5 do
		decor(
			"CristauxGlace",
			dDecor,
			CFrame.new(mx + (k - 3) * 7 + entre(-1, 1), crete, mz + entre(-2, 2)),
			{ variante = k % 3 + 1, couleur = Palette.accents[k] }
		)
	end
	-- Derrière la crête : le plateau du glacier, qui monte doucement vers les montagnes.
	local zPlateau = ligne(NB_ETAGES - 1) - FACE - EPAISSEUR
	for k = 0, 5 do
		local hauteur = crete - 4 + k * 6 - SOL
		piece(
			dFalaise,
			"Plateau",
			fin - debut + 2 * PROLONGE * LARGEUR,
			hauteur,
			40,
			CFrame.new((debut + fin) / 2, SOL + hauteur / 2, zPlateau - 20 - k * 40),
			nuance(Palette.neige[k % 3 + 1], 0.02),
			Enum.Material.Snow
		)
	end

	---------------------------------------------------------------------------------------------------------------
	-- En contrebas : la banquise, le campement d'igloos au pied du glacier, la mer gelée et ses icebergs.
	local banquise = piece(
		dVallee,
		"Banquise",
		2600,
		4,
		2600,
		CFrame.new(CX, SOL - 2, CZ - 100),
		Palette.neige[2],
		Enum.Material.Snow
	)
	banquise.CastShadow = false
	local zCamp = ligne(0) + FACE + EPAISSEUR + 30
	for k = 1, 3 do
		local x = x0 + 10 + (k - 2) * 26 + entre(-4, 4)
		local z = zCamp + entre(0, 14)
		decor("Igloo", dVallee, CFrame.new(x, SOL, z) * CFrame.Angles(0, math.pi + entre(-0.6, 0.6), 0), {
			variante = k,
			taille = entre(0.9, 1.1),
		})
	end
	for k = 1, 4 do
		decor(
			"Lanterne",
			dVallee,
			CFrame.new(x0 - 30 + k * 18, SOL, zCamp - 14 + entre(-3, 3)),
			{ variante = if k % 2 == 0 then 1 else 2 }
		)
	end
	decor("PanneauBois", dVallee, CFrame.new(x0 + 40, SOL, zCamp - 8) * CFrame.Angles(0, math.pi, 0), { variante = 3 })
	-- Bosquets de sapins, rochers et congères tout autour du pied du glacier.
	for _ = 1, 14 do
		local x = entre(debut - 60, fin + 60)
		local z = ligne(0) + FACE + EPAISSEUR + entre(8, 140)
		if math.abs(x - x0) < 45 and z < zCamp + 30 then
			continue -- le campement
		end
		local pose = CFrame.new(x, SOL, z) * CFrame.Angles(0, entre(0, 2 * math.pi), 0)
		local t = math.random()
		if t < 0.55 then
			for _ = 1, math.random(1, 3) do
				decor(
					"SapinEnneige",
					dVallee,
					pose * CFrame.new(entre(-8, 8), 0, entre(-8, 8)),
					{ variante = math.random(1, 3), taille = entre(0.8, 1.3) }
				)
			end
		elseif t < 0.8 then
			decor("RochersGivres", dVallee, pose, { variante = math.random(1, 3), taille = entre(0.9, 1.6) })
		else
			decor("Congere", dVallee, pose, { variante = math.random(1, 3), taille = entre(1, 1.6) })
		end
	end
	-- La mer gelée : eau sombre, plaques de banquise fissurée, icebergs.
	local zMer = ligne(0) + FACE + EPAISSEUR + 200
	local eau =
		piece(dVallee, "Eau", 900, 1, 300, CFrame.new(CX, SOL + 0.05, zMer + 120), Palette.eau, Enum.Material.Glass)
	eau.Transparency = 0.1
	eau.Reflectance = 0.15
	for _ = 1, 6 do
		decor(
			"BanquiseFissuree",
			dVallee,
			CFrame.new(CX + entre(-380, 380), SOL + 0.3, zMer + entre(-10, 60)),
			{ variante = math.random(1, 3), taille = 2 }
		)
	end
	for k = 1, 7 do
		decor(
			"Iceberg",
			dVallee,
			CFrame.new(CX + (k - 4) * 120 + entre(-30, 30), SOL, zMer + entre(90, 260))
				* CFrame.Angles(0, entre(0, 2 * math.pi), 0),
			{ variante = k % 3 + 1, taille = entre(1.5, 2) }
		)
	end

	-- L'horizon : une couronne de montagnes et des aurores dans le ciel (la brume de l'ambiance étage les plans).
	local centre = Vector3.new(CX, SOL, CZ - 110)
	for k = 1, 14 do
		local a = (k / 14) * 2 * math.pi + entre(-0.08, 0.08)
		local r = entre(750, 1050)
		local pos = centre + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		decor("MontagneLointaine", dHorizon, CFrame.lookAt(pos, Vector3.new(centre.X, SOL, centre.Z)), {
			variante = k % 3 + 1,
			taille = entre(1.8, 2),
		})
	end
	for k = 1, 4 do
		local a = math.pi * (1.15 + k * 0.23)
		local pos = Vector3.new(CX + math.cos(a) * 650, BASE + 260 + k * 15, CZ - 110 + math.sin(a) * 650)
		decor("Aurore", dHorizon, CFrame.lookAt(pos, Vector3.new(CX, pos.Y, CZ - 110)), {
			variante = k % 3 + 1,
			taille = entre(1.6, 2),
		})
	end

	biblio.calibrerSurfaces(glace)
	return glace
end
