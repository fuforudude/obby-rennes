-- Construction « Usine » : le monde 4 (spec docs/specs/2026-12-14-agrandissement-vague1.md, critère 14 ; contrats
-- docs/contrats-mondes.md). `return function(R, biblio) … return modele end`, appelé par outils/monde/generer.luau.
-- Contrôle : outils/monde/verifier-mondes.luau (sauts tenables à la pose réelle des obstacles, fenêtres de passage).
--
-- Ambiance : une grande halle d'usine en activité, métal, vapeur et lampes au sodium, le jour qui tombe des verrières.
-- Palette : gris acier, jaune sécurité, orange sodium, rouge alarme, bleu cyan des balises. Matières : tôle à
-- pastilles, métal, métal rouillé, béton, planches des caisses.
-- Le chemin (pièces « Pas<rang> ») serpente en 12 rangées, une par étape, de plus en plus dures : hélices
-- (« Helice »), tapis roulants (« TapisRoulant », dans le sens puis à contre-sens), marteaux (« Marteau »), lasers
-- (« Laser », déjà connus de la tour), plateformes qui s'effondrent (« Effondrable ») et chariots
-- (« PlateformeMobile »). Checkpoints : tag « Checkpoint », attributs « Numero » (0..12) et « Monde » = « usine ».
-- Grandes échelles : la halle, ses fermes et ses verrières, les cheminées au-dehors ; moyennes : machines, piles de
-- caisses, tuyauteries, portiques des marteaux ; petites : fûts, palettes, clés, chevrons des tapis, lampes. Clins
-- d'œil rennais rares : une caisse « La Janais » (l'usine automobile au sud de Rennes) et une affiche de galette.
-- Rien de ce qui touche le chemin n'est fantôme : le décor est sous les pièces (1,2 stud de vide) ou loin d'elles.
return function(R, biblio)
	local Instance, Vector3, Color3, CFrame, Enum = R.Instance, R.Vector3, R.Color3, R.CFrame, R.Enum
	local NumberRange, NumberSequence, ColorSequence, Vector2 =
		R.NumberRange, R.NumberSequence, R.ColorSequence, R.Vector2
	local bloc, fantome, boule, cylindre, piece, boite =
		biblio.bloc, biblio.fantome, biblio.boule, biblio.cylindre, biblio.piece, biblio.boite
	local contour, etiqueter, etiquette, texte = biblio.contour, biblio.etiqueter, biblio.etiquette, biblio.texte
	local Chaine = biblio.chaine

	math.randomseed(20261215)
	local function entre(a: number, b: number): number
		return a + (b - a) * math.random()
	end

	local ID = "usine"
	local CX, CZ = 6000, 0 -- loin du tuto et du ciel (x 3000)
	local SOL = 40 -- sol de la halle
	local BASE = 58 -- dessus du checkpoint de départ
	local ECART_RANGEES = 64 -- plus que le plus long saut possible : pas de raccourci d'une rangée à l'autre

	local ACIER = Color3.fromRGB(120, 128, 140)
	local ACIER_SOMBRE = Color3.fromRGB(62, 66, 74)
	local JAUNE = Color3.fromRGB(255, 196, 30)
	local NOIR = Color3.fromRGB(30, 30, 34)
	local SODIUM = Color3.fromRGB(255, 176, 92)
	local ROUGE = Color3.fromRGB(235, 50, 45)
	local CYAN = biblio.couleurs.checkpoint
	local ROUILLE = Color3.fromRGB(150, 85, 50)
	local CAISSE = Color3.fromRGB(176, 130, 80)
	local ACCENTS = { JAUNE, Color3.fromRGB(255, 120, 40), Color3.fromRGB(90, 200, 255), Color3.fromRGB(130, 230, 90) }

	local usine = Instance.new("Model")
	usine.Name = "Usine"
	usine:SetAttribute("Monde", ID)
	local function dossier(nom: string, parent: any?)
		local f = Instance.new("Folder")
		f.Name = nom
		f.Parent = parent or usine
		return f
	end
	local dChemin = dossier("Chemin")
	local dObstacles = dossier("Obstacles")
	local dDecor = dossier("Decor")
	local dMachines = dossier("Machines", dDecor)
	local dHalle = dossier("Halle", dDecor)
	local dEclairage = dossier("Eclairage")

	local function lumiere(part, couleur, portee: number, force: number)
		local l = Instance.new("PointLight")
		l.Color = couleur
		l.Range = portee
		l.Brightness = force
		l.Parent = part
		return l
	end

	local function vapeur(part, debit: number?)
		local v = Instance.new("ParticleEmitter")
		v.Name = "Vapeur"
		v.Rate = debit or 5
		v.Lifetime = NumberRange.new(3, 5)
		v.Speed = NumberRange.new(3, 6)
		v.SpreadAngle = Vector2.new(12, 12)
		v.Size = NumberSequence.new(1.5, 7)
		v.Transparency = NumberSequence.new(0.55, 1)
		v.Color = ColorSequence.new(Color3.fromRGB(225, 225, 230))
		v.EmissionDirection = Enum.NormalId.Top
		v.Parent = part
		return v
	end

	---------------------------------------------------------------------------------------------------------------
	-- Ce qui porte une pièce du chemin, 1,2 stud sous elle : pile de caisses, machine, fût, ou rien (pièce suspendue).
	local function support(x: number, bas: number, z: number, hx: number, hz: number)
		local y = bas - 1.2
		local genre = math.random(1, 4)
		if genre == 1 then
			-- Pile de caisses jusqu'au sol, un peu de travers.
			local h = y
			while h - SOL > 3 do
				local t = math.min(entre(4, 6), h - SOL)
				local c = piece(
					dMachines,
					"Caisse",
					math.min(hx * 2 - 0.4, 6),
					t,
					math.min(hz * 2 - 0.4, 6),
					CFrame.new(x + entre(-0.4, 0.4), h - t / 2, z + entre(-0.4, 0.4))
						* CFrame.Angles(0, math.rad(entre(-6, 6)), 0),
					CAISSE,
					Enum.Material.WoodPlanks
				)
				c.CanCollide = false
				h -= t + 0.1
			end
		elseif genre == 2 then
			-- Machine : un bâti, un moteur, un tuyau qui fume.
			local hauteur = y - SOL
			piece(
				dMachines,
				"Bati",
				hx * 2 - 0.6,
				hauteur,
				hz * 2 - 0.6,
				CFrame.new(x, SOL + hauteur / 2, z),
				ACIER_SOMBRE,
				Enum.Material.Metal
			)
			cylindre(
				dMachines,
				"Moteur",
				hx * 1.2,
				2.4,
				CFrame.new(x, SOL + hauteur * 0.6, z + hz),
				JAUNE,
				Enum.Material.Metal
			)
			local cheminee = cylindre(
				dMachines,
				"Tuyau",
				hauteur * 0.6,
				0.8,
				CFrame.new(x + hx + 0.8, SOL + hauteur * 0.3, z) * biblio.DEBOUT,
				ROUILLE,
				Enum.Material.CorrodedMetal
			)
			if math.random() < 0.4 then
				vapeur(cheminee, 3)
			end
		elseif genre == 3 then
			-- Poteau métallique et sa semelle.
			piece(dMachines, "Poteau", 1.2, y - SOL, 1.2, CFrame.new(x, (y + SOL) / 2, z), ACIER, Enum.Material.Metal)
			piece(dMachines, "Semelle", 3, 0.6, 3, CFrame.new(x, SOL + 0.3, z), ACIER_SOMBRE, Enum.Material.Concrete)
		end
		-- genre 4 : suspendue (chaînes jusqu'au toit, posées plus bas avec la halle).
	end

	local function dallePas(x: number, haut: number, z: number, hx: number, hz: number, accent, materiau)
		local p = bloc(dChemin, "Pas", hx * 2, 1.2, hz * 2, x, haut, z, ACIER, materiau or Enum.Material.DiamondPlate)
		contour(p, accent, 0.07)
		support(x, haut - 1.2, z, hx, hz)
		return p
	end

	local NB = 12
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
			if final then biblio.couleurs.or_ else CYAN,
			Enum.Material.Metal
		)
		p:SetAttribute("Numero", numero)
		p:SetAttribute("Monde", ID)
		etiqueter(p, "Checkpoint")
		contour(p, JAUNE, 0.12)
		local marque =
			fantome(bloc(dChemin, `Marque{numero}`, 4, 0.05, 4, x, haut + 0.05, z, p.Color, Enum.Material.Neon))
		texte(Enum.NormalId.Top, tostring(numero), Color3.fromRGB(20, 30, 40), Color3.fromRGB(255, 255, 255)).Parent =
			marque
		etiquette(marque, if numero == 0 then nom else `{numero} · {nom}`, JAUNE, 6, 300)
		-- Bandes jaunes et noires au pied (sous la dalle, sans la toucher) et gyrophare flottant.
		for k = -2, 2 do
			piece(
				dMachines,
				"Bande",
				1.2,
				0.6,
				h * 2,
				CFrame.new(x + k * 2.4, haut - 1.4 - 1.5, z),
				if k % 2 == 0 then JAUNE else NOIR,
				Enum.Material.Metal
			)
		end
		piece(
			dMachines,
			"Socle",
			h * 2 - 1,
			haut - 1.4 - 1.2 - SOL - 0.6,
			h * 2 - 1,
			CFrame.new(x, (haut - 3.2 + SOL) / 2 - 0.4, z),
			ACIER_SOMBRE,
			Enum.Material.Concrete
		)
		local gyro = boule(dEclairage, "Gyrophare", 1.4, x + h + 2, haut + 4, z + h + 2, CYAN, Enum.Material.Neon)
		lumiere(gyro, CYAN, 20, 1.2)
		return p
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le chemin.
	--   d dalle · T tapis dans le sens · R tapis à contre-sens · H hélice · M marteau au-dessus d'une passerelle ·
	--   Z laser qui monte et descend au-dessus d'une dalle · E plateforme qui s'effondre · A chariot qui avance
	local ETAPES = {
		{ "Quai de chargement", "dddddddd" },
		{ "Tapis roulants", "ddTdTddTdd" },
		{ "Hélices", "dddHddHddd" },
		{ "Presses", "ddMddMdddd" },
		{ "Contre-courant", "dRddRdTdRdd" },
		{ "Lasers", "ddZddZdZddd" },
		{ "Turbines", "dHdHddHddAd" },
		{ "Forge", "dMdEdMdEdZd" },
		{ "Chaîne de montage", "dTdMdRdZdAdMd" },
		{ "Ventilation", "dHdZdHdZdMdd" },
		{ "Salle des machines", "dMdHdEdZdRdAdd" },
		{ "Sortie de secours", "dHdMdZdEdHdRdMdZd" },
	}
	local ARRIVEE = "Fin de service"
	local chaine = Chaine.nouvelle()
	local videTenable = Chaine.videTenable

	local depart = balise(0, CX, BASE, CZ, "Usine")
	chaine.ajouter(depart)

	local precMobile, phase = false, 0
	local nbHelices = 0
	for e, etape in ETAPES do
		local nom, recette = etape[1], etape[2]
		local d = (e - 1) / (NB - 1)
		local accent = ACCENTS[(e - 1) % #ACCENTS + 1]
		local sens = if e % 2 == 1 then 1 else -1 -- rangées alternées
		local zRangee = CZ + (e - 1) * ECART_RANGEES
		local serre = 0.38 + 0.46 * d
		local demi = 4.4 - 1.2 * d
		local objectif = BASE + 4 * e
		local n = #recette
		for i = 1, n do
			local c = recette:sub(i, i)
			local dx = sens
			local dz = math.clamp((zRangee - chaine.prec.z) * 0.08 + entre(-0.12, 0.12), -0.3, 0.3)
			local reste = objectif - chaine.prec.haut
			local montee = math.clamp(reste / (n - i + 1) + entre(-1.2, 1.2), -2, 1 + 3 * d)
			local partSerre = if precMobile then 0.5 else serre
			local avant = recette:sub(i - 1, i - 1)
			if avant == "R" then
				partSerre = math.min(partSerre, 0.3) -- on part d'un tapis qui ramène en arrière
			elseif avant == "H" or avant == "Z" then
				partSerre = math.min(partSerre, 0.55)
			end
			local hx, hz = demi * entre(0.9, 1.15), demi * entre(0.9, 1.15)
			local placee
			if c == "d" then
				local x, z = chaine.placer(dx, dz, videTenable(montee) * partSerre * entre(0.92, 1.05), hx, hz)
				placee = dallePas(x, chaine.prec.haut + montee, z, hx, hz, accent)
				chaine.ajouter(placee)
				precMobile = false
			elseif c == "T" or c == "R" then
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), 9, 2.8)
				local haut = chaine.prec.haut + montee
				placee =
					bloc(dChemin, "Pas", 18, 1.2, 5.6, x, haut, z, Color3.fromRGB(45, 45, 50), Enum.Material.Asphalt)
				contour(placee, if c == "R" then ROUGE else accent, 0.08)
				local direction = Vector3.new(if c == "T" then sens else -sens, 0, 0)
				placee:SetAttribute("Direction", direction)
				placee:SetAttribute("Vitesse", if c == "T" then 8 + 4 * d else 8 + 3 * d)
				etiqueter(placee, "TapisRoulant")
				-- Chevrons dans le sens du tapis, et rouleaux dessous.
				for k = -3, 3 do
					local chevron = fantome(
						bloc(
							dChemin,
							"Chevron",
							0.6,
							0.05,
							2.4,
							x + k * 2.4,
							haut + 0.05,
							z,
							if c == "R" then ROUGE else JAUNE,
							Enum.Material.Neon
						)
					)
					chevron.CFrame = chevron.CFrame * CFrame.Angles(0, if direction.X > 0 then 0 else math.pi, 0)
				end
				for k = -4, 4 do
					cylindre(
						dMachines,
						"Rouleau",
						5.4,
						1,
						CFrame.new(x + k * 2, haut - 1.2 - 1.2 - 0.5, z) * CFrame.Angles(0, math.pi / 2, 0),
						ACIER,
						Enum.Material.Metal
					)
				end
				support(x, haut - 3.4, z, 9, 2.8)
				chaine.ajouter(placee)
				precMobile = false
			elseif c == "H" then
				nbHelices += 1
				local x, z = chaine.placer(dx, dz, videTenable(math.min(montee, 0.5)) * 0.45, 11, 2.6)
				local haut = chaine.prec.haut + math.min(montee, 0.5)
				placee = bloc(
					dChemin,
					"Pas",
					22,
					1.2,
					5.2,
					x,
					haut,
					z,
					Color3.fromRGB(200, 205, 215),
					Enum.Material.DiamondPlate
				)
				contour(placee, accent, 0.09)
				placee:SetAttribute("Vitesse", (if nbHelices % 2 == 0 then -1 else 1) * (36 + 24 * d))
				placee:SetAttribute("Decalage", 0)
				etiqueter(placee, "Helice")
				-- Moyeu (plat, sur l'hélice : il tourne avec), bouts jaunes et noirs ; axe fixe dessous.
				local moyeu = fantome(
					cylindre(
						placee,
						"Moyeu",
						0.3,
						3,
						CFrame.new(x, haut + 0.15, z) * biblio.DEBOUT,
						JAUNE,
						Enum.Material.Metal
					)
				)
				moyeu.CanCollide = false
				for _, s in { -1, 1 } do
					fantome(bloc(placee, "Bout", 2, 0.05, 5.2, x + s * 10, haut + 0.05, z, JAUNE, Enum.Material.Neon))
				end
				cylindre(
					dMachines,
					"Axe",
					haut - 2.4 - SOL,
					2.2,
					CFrame.new(x, (haut - 2.4 + SOL) / 2, z) * biblio.DEBOUT,
					ACIER_SOMBRE,
					Enum.Material.Metal
				)
				cylindre(
					dMachines,
					"Carter",
					2,
					6,
					CFrame.new(x, SOL + 1, z) * biblio.DEBOUT,
					JAUNE,
					Enum.Material.Metal
				)
				-- L'emprise est la même à chaque demi-tour : on repart de l'autre bout.
				chaine.ajouter(placee)
				precMobile = true
				phase = 0
			elseif c == "M" then
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), 10, 3.5)
				local haut = chaine.prec.haut + montee
				placee = dallePas(x, haut, z, 10, 3.5, ROUGE, Enum.Material.Metal)
				chaine.ajouter(placee)
				-- Le marteau : axe dans le sens de la rangée, il balaie la passerelle en travers.
				local pivot = Vector3.new(x, haut + 17, z)
				-- La tête (bloc posé par son dessus) passe de 2 à 7 studs au-dessus de la passerelle : elle balaie le joueur.
				local tete = bloc(dObstacles, "Marteau", 4, 5, 5, x, haut + 7, z, ACIER_SOMBRE, Enum.Material.Metal)
				tete:SetAttribute("Pivot", pivot)
				tete:SetAttribute("Axe", Vector3.new(1, 0, 0))
				tete:SetAttribute("Amplitude", 80)
				tete:SetAttribute("Periode", 4.2 - 0.4 * d)
				tete:SetAttribute("Decalage", (e * 0.8 + i * 0.37) % 4)
				etiqueter(tete, "Marteau")
				for _, s in { -1, 1 } do
					fantome(bloc(tete, "Bande", 0.2, 4.6, 5.2, x + s * 2.05, haut + 6.8, z, JAUNE, Enum.Material.Metal))
				end
				piece(tete, "Bras", 1, 10, 1, CFrame.new(x, haut + 12, z), ACIER, Enum.Material.Metal)
				-- Portique fixe, hors du plan de balayage.
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						piece(
							dMachines,
							"Montant",
							1,
							haut + 18 - SOL,
							1,
							CFrame.new(x + sx * 4.5, (haut + 18 + SOL) / 2, z + sz * 8),
							JAUNE,
							Enum.Material.Metal
						)
					end
					piece(
						dMachines,
						"Traverse",
						1,
						1,
						17,
						CFrame.new(x + sx * 4.5, haut + 18.5, z),
						JAUNE,
						Enum.Material.Metal
					)
				end
				cylindre(dMachines, "Axe", 9, 1.2, CFrame.new(pivot), ACIER, Enum.Material.Metal)
				precMobile = false
			elseif c == "Z" then
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), 4, 3.5)
				local haut = chaine.prec.haut + montee
				placee = dallePas(x, haut, z, 4, 3.5, ROUGE, Enum.Material.Metal)
				chaine.ajouter(placee)
				local haute, basse = Vector3.new(x, haut + 11, z), Vector3.new(x, haut + 1, z)
				local laser =
					fantome(bloc(dObstacles, "Laser", 0.4, 0.4, 7, x, haut + 11.2, z, ROUGE, Enum.Material.Neon))
				laser.CanCollide = false
				laser:SetAttribute("Depart", basse)
				laser:SetAttribute("Arrivee", haute)
				laser:SetAttribute("Periode", 3.2 - 0.4 * d)
				laser:SetAttribute("Decalage", (e + i * 0.5) % 3)
				etiqueter(laser, "Laser")
				for _, s in { -1, 1 } do
					local borne = piece(
						dMachines,
						"Emetteur",
						0.8,
						12,
						0.8,
						CFrame.new(x, haut + 6, z + s * 5.2),
						NOIR,
						Enum.Material.Metal
					)
					lumiere(borne, ROUGE, 10, 0.8)
				end
				precMobile = false
			elseif c == "E" then
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), 3.2, 3.2)
				placee = bloc(
					dChemin,
					"Pas",
					6.4,
					1.2,
					6.4,
					x,
					chaine.prec.haut + montee,
					z,
					ROUILLE,
					Enum.Material.CorrodedMetal
				)
				contour(placee, ROUGE, 0.08)
				placee:SetAttribute("DelaiChute", 0.5)
				placee:SetAttribute("DelaiRetour", 4)
				etiqueter(placee, "Effondrable")
				chaine.ajouter(placee)
				precMobile = false
			elseif c == "A" then
				local longueur = 14 + 4 * d
				local x, z = chaine.placer(dx, dz, videTenable(math.min(montee, 1)) * 0.5, 4, 4)
				local haut = chaine.prec.haut + math.min(montee, 1)
				placee = bloc(dChemin, "Pas", 8, 1.2, 8, x, haut, z, JAUNE, Enum.Material.Metal)
				contour(placee, NOIR, 0.1)
				local deplacement = Vector3.new(sens * longueur, 0, 0)
				placee:SetAttribute("Deplacement", deplacement)
				placee:SetAttribute("Periode", 6.5)
				placee:SetAttribute("Decalage", (e * 1.3) % 6.5)
				etiqueter(placee, "PlateformeMobile")
				-- Rail fixe dessous, sur toute la course.
				piece(
					dMachines,
					"Rail",
					longueur + 8,
					0.6,
					1,
					CFrame.new(x + deplacement.X / 2, haut - 1.2 - 1.5, z),
					ACIER_SOMBRE,
					Enum.Material.Metal
				)
				chaine.ajouter(placee, { x = x + deplacement.X, z = z, haut = haut, hx = 4, hz = 4 })
				precMobile, phase = true, 0
			end
		end
		-- Fin de rangée : une passerelle de caillebotis vers la rangée suivante, puis le checkpoint.
		local zSuivante = CZ + e * ECART_RANGEES
		local hb = if e == NB then 9 else 6
		while e < NB and zSuivante - chaine.prec.z > chaine.prec.hz + hb + 9 do
			local x, z = chaine.placer(0, 1, 5 + 2 * d, 3, 3)
			local p = dallePas(x, chaine.prec.haut + entre(-0.5, 1), z, 3, 3, accent, Enum.Material.DiamondPlate)
			chaine.ajouter(p)
			precMobile = false
		end
		-- Le checkpoint part déjà dans le sens de la rangée suivante : le virage se prend avant lui, pour que la
		-- passerelle et la première pièce de la rangée suivante soient de part et d'autre (sinon on le saute).
		local dzBalise = math.clamp((zSuivante - chaine.prec.z) * 0.08, -0.3, 0.3)
		local x, z = chaine.placer(if e < NB then -sens else sens, if e < NB then dzBalise else 0, 5, hb, hb)
		local montee = math.clamp(objectif - chaine.prec.haut, -1, 1.5)
		chaine.ajouter(balise(e, x, chaine.prec.haut + montee, z, if e == NB then ARRIVEE else ETAPES[e + 1][1]))
		precMobile = false
	end

	---------------------------------------------------------------------------------------------------------------
	-- La halle, autour du chemin.
	local x1, x2, z1, z2 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in dChemin:GetChildren() do
		if p:IsA("BasePart") and p.Name:match("^Pas") then
			local pos = p.CFrame.Position
			x1, x2 = math.min(x1, pos.X - 30), math.max(x2, pos.X + 30)
			z1, z2 = math.min(z1, pos.Z - 30), math.max(z2, pos.Z + 30)
		end
	end
	local HAUT = SOL + 100
	local mx, mz = (x1 + x2) / 2, (z1 + z2) / 2
	-- Sol de décor (sous la zone mortelle : on n'y marche jamais).
	biblio.decor(
		boite(dHalle, "Sol", x1, x2, SOL - 2, SOL, z1, z2, Color3.fromRGB(70, 72, 78), Enum.Material.DiamondPlate)
	)
	-- Zone mortelle juste au-dessus du sol : on y tombe, on revient au checkpoint.
	local vide = etiqueter(bloc(usine, "Vide", x2 - x1, 2, z2 - z1, mx, SOL + 4, mz, Color3.fromRGB(0, 0, 0)), "Mortel")
	vide.Transparency = 1
	vide.CanCollide = false
	vide.CanQuery = false
	vide.CastShadow = false
	-- Lignes jaunes au sol, le long des rangées.
	for e = 0, NB - 1 do
		local z = CZ + e * ECART_RANGEES
		for _, s in { -1, 1 } do
			piece(
				dHalle,
				"LigneSol",
				x2 - x1 - 20,
				0.05,
				0.6,
				CFrame.new(mx, SOL + 0.03, z + s * 16),
				JAUNE,
				Enum.Material.Neon
			).Transparency =
				0.3
		end
	end
	-- Murs : soubassement de brique, tôle au-dessus, fenêtres hautes.
	local function mur(nom: string, ax: number, az: number, bx: number, bz: number)
		local cx, cz = (ax + bx) / 2, (az + bz) / 2
		local l = math.max(math.abs(bx - ax), math.abs(bz - az))
		local enX = math.abs(bx - ax) > math.abs(bz - az)
		local sx, sz = if enX then l else 2, if enX then 2 else l
		piece(
			dHalle,
			nom .. "Brique",
			sx,
			20,
			sz,
			CFrame.new(cx, SOL + 10, cz),
			Color3.fromRGB(150, 70, 55),
			Enum.Material.Brick
		)
		piece(
			dHalle,
			nom .. "Tole",
			sx,
			HAUT - SOL - 20,
			sz,
			CFrame.new(cx, (HAUT + SOL + 20) / 2, cz),
			Color3.fromRGB(160, 168, 175),
			Enum.Material.CorrodedMetal
		)
		for k = 0, math.floor(l / 24) - 1 do
			local t = -l / 2 + 12 + k * 24
			local fx, fz = if enX then cx + t else cx, if enX then cz else cz + t
			local f = piece(
				dHalle,
				"Fenetre",
				if enX then 14 else 2.4,
				12,
				if enX then 2.4 else 14,
				CFrame.new(fx, HAUT - 22, fz),
				Color3.fromRGB(200, 225, 255),
				Enum.Material.Glass
			)
			f.Transparency = 0.4
			piece(
				dHalle,
				"Pilier",
				if enX then 2 else 3,
				HAUT - SOL,
				if enX then 3 else 2,
				CFrame.new(if enX then fx + 12 else fx, (HAUT + SOL) / 2, if enX then fz else fz + 12),
				ACIER_SOMBRE,
				Enum.Material.Metal
			)
		end
	end
	mur("MurNord", x1, z1, x2, z1)
	mur("MurSud", x1, z2, x2, z2)
	mur("MurOuest", x1, z1, x1, z2)
	mur("MurEst", x2, z1, x2, z2)
	-- Toit : fermes métalliques, verrières, lampes au sodium suspendues au-dessus des rangées.
	for z = z1 + 20, z2 - 10, 40 do
		piece(dHalle, "Ferme", x2 - x1, 2, 2, CFrame.new(mx, HAUT - 6, z), ACIER_SOMBRE, Enum.Material.Metal)
		piece(dHalle, "Entrait", x2 - x1, 1, 1, CFrame.new(mx, HAUT - 14, z), ACIER_SOMBRE, Enum.Material.Metal)
		for x = x1 + 20, x2 - 20, 30 do
			piece(dHalle, "Montant", 0.8, 8, 0.8, CFrame.new(x, HAUT - 10, z), ACIER_SOMBRE, Enum.Material.Metal)
		end
	end
	for z = z1, z2 - 40, 40 do
		piece(
			dHalle,
			"Toiture",
			x2 - x1,
			2,
			26,
			CFrame.new(mx, HAUT, z + 13),
			Color3.fromRGB(110, 115, 125),
			Enum.Material.CorrodedMetal
		)
		local verriere = piece(
			dHalle,
			"Verriere",
			x2 - x1,
			1,
			14,
			CFrame.new(mx, HAUT, z + 33),
			Color3.fromRGB(215, 235, 255),
			Enum.Material.Glass
		)
		verriere.Transparency = 0.55
		verriere.CastShadow = false
	end
	for e = 0, NB - 1 do
		local z = CZ + e * ECART_RANGEES
		for x = x1 + 25, x2 - 25, 45 do
			piece(dEclairage, "Chaine", 0.3, 16, 0.3, CFrame.new(x, HAUT - 13, z + 14), ACIER, Enum.Material.Metal)
			local lampe =
				piece(dEclairage, "Lampe", 3, 1, 3, CFrame.new(x, HAUT - 21.5, z + 14), SODIUM, Enum.Material.Neon)
			local spot = Instance.new("SpotLight")
			spot.Face = Enum.NormalId.Bottom
			spot.Angle = 75
			spot.Range = 60
			spot.Brightness = 1.6
			spot.Color = SODIUM
			spot.Parent = lampe
		end
	end
	-- Tuyauteries le long des murs, qui fument par endroits ; cuves et fûts au sol, loin du chemin.
	for _, zMur in { z1 + 4, z2 - 4 } do
		for k = 0, 2 do
			cylindre(
				dHalle,
				"Conduite",
				x2 - x1 - 8,
				2 - k * 0.4,
				CFrame.new(mx, SOL + 26 + k * 4, zMur),
				if k == 1 then ROUILLE else ACIER,
				Enum.Material.Metal
			)
		end
		for x = x1 + 30, x2 - 30, 60 do
			vapeur(boule(dHalle, "Fuite", 1, x, SOL + 30, zMur, ACIER, Enum.Material.Metal), 4)
		end
	end
	for _, xMur in { x1 + 6, x2 - 6 } do
		for z = z1 + 30, z2 - 30, 70 do
			cylindre(
				dHalle,
				"Cuve",
				18,
				10,
				CFrame.new(xMur, SOL + 9, z) * biblio.DEBOUT,
				Color3.fromRGB(190, 195, 200),
				Enum.Material.Metal
			)
			cylindre(
				dHalle,
				"Cerclage",
				0.6,
				10.4,
				CFrame.new(xMur, SOL + 14, z) * biblio.DEBOUT,
				JAUNE,
				Enum.Material.Metal
			)
			for f = 1, 3 do
				cylindre(
					dHalle,
					"Fut",
					3,
					2.2,
					CFrame.new(xMur + entre(-4, 4), SOL + 1.5, z + 8 + f * 2.6) * biblio.DEBOUT,
					if f == 2 then Color3.fromRGB(40, 110, 180) else ROUGE,
					Enum.Material.Metal
				)
			end
			piece(dHalle, "Palette", 4, 0.5, 4, CFrame.new(xMur, SOL + 0.25, z - 9), CAISSE, Enum.Material.WoodPlanks)
		end
	end

	-- Clins d'œil rennais : une caisse « La Janais » près du départ et une affiche de galette sur le mur nord.
	local caisse = piece(
		dHalle,
		"CaisseJanais",
		6,
		5,
		6,
		CFrame.new(CX - 16, SOL + 2.5, CZ - 14) * CFrame.Angles(0, 0.3, 0),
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
		CFrame.new(CX + 30, SOL + 28, z1 + 1.2),
		Color3.fromRGB(250, 240, 210),
		Enum.Material.Fabric
	)
	texte(Enum.NormalId.Back, "PAUSE GALETTE-SAUCISSE\n12 h 30", ROUGE, Color3.fromRGB(250, 240, 210)).Parent = affiche

	-- Au-dehors, au-dessus du toit : cheminées qui fument, qu'on voit par les verrières et de loin.
	for k = 1, 6 do
		local x = x1 + (x2 - x1) * k / 7
		local z = if k % 2 == 0 then z1 - 30 else z2 + 30
		local c = cylindre(
			dHalle,
			"Cheminee",
			160,
			12,
			CFrame.new(x, SOL + 80, z) * biblio.DEBOUT,
			Color3.fromRGB(150, 70, 55),
			Enum.Material.Brick
		)
		for b = 0, 1 do
			cylindre(
				dHalle,
				"Bague",
				2,
				12.6,
				CFrame.new(x, SOL + 130 + b * 20, z) * biblio.DEBOUT,
				ROUGE,
				Enum.Material.Metal
			)
		end
		vapeur(boule(dHalle, "Fumee", 2, x, SOL + 162, z, ACIER, Enum.Material.Metal), 8)
		c.CastShadow = true
	end

	-- Panneau du classement du monde, près du départ (src/serveur/Classement.luau remplit sa liste).
	biblio.tableau(
		usine,
		CX - 4,
		BASE,
		CZ - 19,
		Enum.NormalId.Back,
		"TableauTemps_usine",
		"MEILLEURS TEMPS · USINE",
		JAUNE,
		true
	)

	biblio.calibrerSurfaces(usine)
	return usine
end
