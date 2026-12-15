-- Construction « Usine » : le monde 4 (specs docs/specs/2026-12-14-agrandissement-vague1.md, critère 14, et
-- docs/specs/2026-12-15-agrandissement-vague2.md, critères 4 à 7 ; contrats docs/contrats-mondes.md).
-- `return function(R, biblio) … return modele end`, appelé par outils/monde/generer.luau.
-- Contrôle : outils/monde/verifier-mondes.luau (sauts tenables à la pose réelle des obstacles, fenêtres de passage,
-- zigzag d'étages qui montent).
--
-- Ambiance : une grande halle d'usine en activité, métal, vapeur et lampes au sodium, le jour qui tombe des verrières.
-- Palette : gris acier, jaune sécurité, orange sodium, rouge alarme, bleu cyan des balises. Matières : tôle à
-- pastilles, métal, métal rouillé, béton, planches des caisses.
-- Forme : un zigzag de ETAGES étages qui montent. Chaque étage est une mezzanine de trois étapes, parcourue dans un
-- sens le long de x ; au bout, après son checkpoint, un escalier de service (cage jaune) monte de HAUTEUR_ETAGE et
-- ramène au-dessus, DZ studs plus loin en z, dans l'autre sens. D'en haut, on voit les étages déjà faits.
-- Le chemin (pièces « Pas<rang> ») compte 24 étapes, de plus en plus dures en dents de scie (chaque étage repart un
-- peu plus facile que la fin du précédent) : hélices (« Helice »), tapis roulants (« TapisRoulant », dans le sens puis
-- à contre-sens), marteaux (« Marteau », ils poussent sans tuer), lasers (« Laser », déjà connus de la tour),
-- plateformes qui s'effondrent (« Effondrable ») et chariots (« PlateformeMobile »). Les étapes 1 à 12 sont celles de
-- la vague 1 (mêmes noms, mêmes recettes : les checkpoints 0..11 gardent leur rang pour les joueurs migrés).
-- Checkpoints : tag « Checkpoint », attributs « Numero » (0..24) et « Monde » = « usine ».
-- Chutes : une zone mortelle sous toute la halle, et sous chaque étage à partir du deuxième une nappe mortelle
-- invisible (« Palier<étage> ») 2,5 studs sous son chemin, trouée seulement autour de l'escalier qui y monte : une
-- chute ne pose jamais le joueur sur un étage déjà franchi, elle le renvoie au checkpoint. Chaque nappe passe à plus
-- de HAUTEUR_LIBRE_NAPPE au-dessus de tout le chemin qu'elle couvre (double saut compris : vérifié à la génération).
-- Grandes échelles : la halle, ses fermes et ses verrières, les cheminées au-dehors, les mezzanines suspendues et
-- les cages d'escalier ; moyennes : machines, piles de caisses, tuyauteries, portiques des marteaux ; petites : fûts,
-- palettes, chevrons des tapis, lampes. Clins d'œil rennais rares : une caisse « La Janais » (l'usine automobile au
-- sud de Rennes) et une affiche de galette.
-- Rien de ce qui touche le chemin n'est solide hors du chemin : le décor est fantôme, sous les pièces ou loin d'elles.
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
	local ETAGES, PAR_ETAGE = 8, 3 -- 8 étages de 3 étapes : les 24 étapes de src/partage/Mondes.luau
	local DZ = 30 -- d'un étage au suivant, en z : on voit les étages faits en contrebas
	local HAUTEUR_ETAGE = 26 -- d'un étage au suivant ; le chemin d'un étage reste entre sa base et BANDE au-dessus
	local BANDE = 2
	-- Nappe mortelle d'un étage : dessus NAPPE sous la base de l'étage. Sous elle, le chemin couvert garde au moins
	-- HAUTEUR_LIBRE_NAPPE de vide : double saut (2 × 7,2 studs, src/partage/Capacites.luau) + corps (5) + marge.
	local NAPPE, HAUTEUR_LIBRE_NAPPE = 2.5, 20
	local function lane(etage: number): number
		return CZ + (etage - 1) * DZ
	end
	local function baseEtage(etage: number): number
		return BASE + (etage - 1) * HAUTEUR_ETAGE
	end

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
	-- Ce qui porte une pièce du chemin, 1,2 stud sous elle : pile de caisses, machine, fût, ou rien (pièce suspendue)
	-- au rez-de-chaussée ; une console d'acier jusqu'au longeron de la mezzanine (`pied`) aux étages, et dans les
	-- escaliers de service.
	local pied, escalier = SOL, false
	local function support(x: number, bas: number, z: number, hx: number, hz: number)
		local y = bas - 1.2
		if pied > SOL or escalier then
			if y - pied > 0.5 then
				piece(
					dMachines,
					"Console",
					0.8,
					y - pied,
					0.8,
					CFrame.new(x, (y + pied) / 2, z),
					ACIER_SOMBRE,
					Enum.Material.Metal
				)
			end
			piece(
				dMachines,
				"Gousset",
				math.min(hx * 2 - 0.6, 4),
				0.4,
				math.min(hz * 2 - 0.6, 4),
				CFrame.new(x, y - 0.2, z),
				JAUNE,
				Enum.Material.Metal
			)
			return
		end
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

	local NB = ETAGES * PAR_ETAGE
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
			haut - 1.4 - 1.2 - pied - 0.6,
			h * 2 - 1,
			CFrame.new(x, (haut - 3.2 + pied) / 2 - 0.4, z),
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
		-- Vague 2 : étages 5 à 8.
		{ "Entrepôt", "ddTdAdTdd" },
		{ "Laminoir", "dRdTdMdRdd" },
		{ "Fonderie", "dMdHdZdEdMdd" },
		{ "Atelier de peinture", "ddZdTdAdd" },
		{ "Soudure", "dHdRdMdZdd" },
		{ "Chaufferie", "dMdEdHdZdRdd" },
		{ "Magasin de pièces", "dTdAdHdZdd" },
		{ "Turbines géantes", "dHdHdMdEdRdd" },
		{ "Salle de contrôle", "dZdMdHdAdZdEdd" },
		{ "Passerelles", "dAdTdHdMdRdd" },
		{ "Toiture", "dHdZdMdEdRdAdd" },
		{ "Dernière ronde", "dMdHdZdEdRdAdMdHdd" },
	}
	assert(#ETAPES == NB, `{#ETAPES} étapes pour {NB} checkpoints`)
	local ARRIVEE = "Fin de service"
	local chaine = Chaine.nouvelle()
	local videTenable = Chaine.videTenable
	-- Par étage : l'étendue en x de son chemin hors escalier (décor) ; la boîte de l'escalier qui y monte, marge
	-- comprise (le trou de sa nappe).
	local etendue: { { x1: number, x2: number } } = {}
	local trous: { [number]: { x1: number, x2: number, z1: number, z2: number } } = {}
	local etage = 1
	local function ajouter(part, emprise: any?)
		chaine.ajouter(part, emprise)
		if not escalier then
			local ex = etendue[etage] or { x1 = math.huge, x2 = -math.huge }
			local p = part.CFrame.Position
			ex.x1, ex.x2 = math.min(ex.x1, p.X - part.Size.X / 2), math.max(ex.x2, p.X + part.Size.X / 2)
			etendue[etage] = ex
		end
		return part
	end
	--- La montée d'un saut sur l'étage : `voulue`, sans sortir de la bande de l'étage (base .. base + BANDE).
	local function dansBande(voulue: number): number
		local base = baseEtage(etage)
		return math.clamp(chaine.prec.haut + voulue, base, base + BANDE) - chaine.prec.haut
	end
	--- La dérive en z d'un saut : un peu au hasard, ramenée vers l'axe de l'étage.
	local function versAxe(au: number?): number
		return math.clamp((lane(etage) - chaine.prec.z) * 0.08 + (au or entre(-0.12, 0.12)), -0.3, 0.3)
	end

	--- L'escalier de service au bout de l'étage : trois paliers dans le sens de l'étage, deux vers l'étage suivant
	--- (en z), deux dans l'autre sens, en montant d'un étage. Il part après le checkpoint de fin d'étage, dans le
	--- même sens : le virage se prend après la balise, jamais sur elle (sinon on la saute).
	local function escalierDeService(sens: number, accent)
		escalier = true
		local cible = baseEtage(etage + 1)
		local DIRS = { sens, sens, sens, 0, 0, -sens, -sens }
		local marche = (cible - chaine.prec.haut) / #DIRS
		local b = { x1 = math.huge, x2 = -math.huge, z1 = math.huge, z2 = -math.huge }
		for k, dx in DIRS do
			local dz = 0
			if dx == 0 then
				dz = 1
			elseif k > 5 then
				dz = math.clamp((lane(etage + 1) - chaine.prec.z) * 0.08, -0.3, 0.3)
			end
			local x, z = chaine.placer(dx, dz, videTenable(marche) * 0.45, 3, 3)
			local haut = if k == #DIRS then cible else chaine.prec.haut + marche
			ajouter(dallePas(x, haut, z, 3, 3, accent, Enum.Material.DiamondPlate))
			b.x1, b.x2 = math.min(b.x1, x - 3), math.max(b.x2, x + 3)
			b.z1, b.z2 = math.min(b.z1, z - 3), math.max(b.z2, z + 3)
		end
		escalier = false
		-- Cage jaune autour de l'escalier : quatre poteaux, des ceintures, le numéro de l'étage d'arrivée.
		local bas, sommet = baseEtage(etage) - 4, cible + 7
		local cx1, cx2, cz1, cz2 = b.x1 - 2, b.x2 + 2, b.z1 - 2, b.z2 + 2
		for _, cx in { cx1, cx2 } do
			for _, cz in { cz1, cz2 } do
				piece(
					dMachines,
					"PoteauCage",
					1,
					sommet - bas,
					1,
					CFrame.new(cx, (sommet + bas) / 2, cz),
					JAUNE,
					Enum.Material.Metal
				)
			end
		end
		for y = bas + 8, sommet, 9 do
			for _, cz in { cz1, cz2 } do
				piece(
					dMachines,
					"Ceinture",
					cx2 - cx1,
					0.4,
					0.4,
					CFrame.new((cx1 + cx2) / 2, y, cz),
					NOIR,
					Enum.Material.Metal
				)
			end
			for _, cx in { cx1, cx2 } do
				piece(
					dMachines,
					"Ceinture",
					0.4,
					0.4,
					cz2 - cz1,
					CFrame.new(cx, y, (cz1 + cz2) / 2),
					JAUNE,
					Enum.Material.Metal
				)
			end
		end
		local panneau = piece(
			dMachines,
			"PanneauNiveau",
			10,
			3,
			0.3,
			CFrame.new((cx1 + cx2) / 2, sommet + 2, cz1),
			JAUNE,
			Enum.Material.Metal
		)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			texte(face, `NIVEAU {etage + 1}`, NOIR, JAUNE).Parent = panneau
		end
		trous[etage + 1] = { x1 = b.x1 - 3, x2 = b.x2 + 3, z1 = b.z1 - 3, z2 = b.z2 + 3 }
	end

	local depart = balise(0, CX, BASE, CZ, "Usine")
	ajouter(depart)

	local precMobile = false
	local nbHelices = 0
	for e, etape in ETAPES do
		local nom, recette = etape[1], etape[2]
		etage = (e - 1) // PAR_ETAGE + 1
		local rang = (e - 1) % PAR_ETAGE -- place de l'étape dans son étage (0, 1, 2)
		-- Dents de scie : chaque étage repart un cran plus dur que le début du précédent et durcit sur ses étapes.
		local d = 0.1 * (etage - 1) + 0.15 * rang
		local accent = ACCENTS[(e - 1) % #ACCENTS + 1]
		local sens = if etage % 2 == 1 then 1 else -1 -- étages alternés
		pied = if etage == 1 then SOL else baseEtage(etage) - 4
		local serre = 0.38 + 0.46 * d
		local demi = 4.4 - 1.2 * d
		local n = #recette
		for i = 1, n do
			local c = recette:sub(i, i)
			local dx = sens
			local dz = versAxe()
			local montee = dansBande(entre(-1.5, 1.5))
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
				ajouter(placee)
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
				ajouter(placee)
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
					haut - 2.4 - pied,
					2.2,
					CFrame.new(x, (haut - 2.4 + pied) / 2, z) * biblio.DEBOUT,
					ACIER_SOMBRE,
					Enum.Material.Metal
				)
				cylindre(
					dMachines,
					"Carter",
					2,
					-- Aux étages, le carter est près de l'hélice : il ne dépasse pas sa largeur (verifier-bords).
					if pied > SOL then 5 else 6,
					CFrame.new(x, pied + 1, z) * biblio.DEBOUT,
					JAUNE,
					Enum.Material.Metal
				)
				-- L'emprise est la même à chaque demi-tour : on repart de l'autre bout.
				ajouter(placee)
				precMobile = true
			elseif c == "M" then
				local x, z = chaine.placer(dx, dz, videTenable(montee) * math.min(partSerre, 0.6), 10, 3.5)
				local haut = chaine.prec.haut + montee
				placee = dallePas(x, haut, z, 10, 3.5, ROUGE, Enum.Material.Metal)
				ajouter(placee)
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
							haut + 18 - pied,
							1,
							CFrame.new(x + sx * 4.5, (haut + 18 + pied) / 2, z + sz * 8),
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
				ajouter(placee)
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
				ajouter(placee)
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
				ajouter(placee, { x = x + deplacement.X, z = z, haut = haut, hx = 4, hz = 4 })
				precMobile = true
			end
		end
		-- Fin d'étape : le checkpoint, dans le sens de l'étage ; au bout de l'étage, l'escalier qui monte au suivant.
		local hb = if e == NB then 9 else 6
		local x, z = chaine.placer(sens, versAxe(0), 5, hb, hb)
		ajouter(
			balise(e, x, chaine.prec.haut + dansBande(entre(-0.5, 1)), z, if e == NB then ARRIVEE else ETAPES[e + 1][1])
		)
		precMobile = false
		if rang == PAR_ETAGE - 1 and e < NB then
			escalierDeService(sens, accent)
		end
	end

	---------------------------------------------------------------------------------------------------------------
	-- La halle, autour du chemin.
	local x1, x2, z1, z2, plusHaut = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	for _, p in dChemin:GetChildren() do
		if p:IsA("BasePart") and p.Name:match("^Pas") then
			local pos = p.CFrame.Position
			x1, x2 = math.min(x1, pos.X - 30), math.max(x2, pos.X + 30)
			z1, z2 = math.min(z1, pos.Z - 30), math.max(z2, pos.Z + 30)
			plusHaut = math.max(plusHaut, pos.Y)
		end
	end
	local HAUT = plusHaut + 45 -- au-dessus des portiques du dernier étage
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
	-- Nappes mortelles des étages (voir l'en-tête) : toute la halle, sauf la boîte de l'escalier qui monte à l'étage.
	-- Après « Vide » : la carte cassée « sans-vide » (outils/monde/casser-mondes.luau) retire la première zone mortelle.
	local dPaliers = dossier("Paliers")
	local function nappe(nom: string, ax1: number, ax2: number, az1: number, az2: number, dessus: number)
		if ax2 - ax1 < 0.1 or az2 - az1 < 0.1 then
			return
		end
		local n = etiqueter(
			bloc(dPaliers, nom, ax2 - ax1, 1, az2 - az1, (ax1 + ax2) / 2, dessus, (az1 + az2) / 2, NOIR),
			"Mortel"
		)
		n.Transparency = 1
		n.CanCollide = false
		n.CanQuery = false
		n.CastShadow = false
	end
	for f = 2, ETAGES do
		local t, dessus, nom = trous[f], baseEtage(f) - NAPPE, `Palier{f}`
		local tx1, tx2 = math.max(x1, t.x1), math.min(x2, t.x2)
		nappe(nom, x1, tx1, z1, z2, dessus)
		nappe(nom, tx2, x2, z1, z2, dessus)
		nappe(nom, tx1, tx2, z1, math.max(z1, t.z1), dessus)
		nappe(nom, tx1, tx2, math.min(z2, t.z2), z2, dessus)
	end
	-- Vérifié à la génération : aucune pièce du chemin ne frôle une nappe hors de son trou (pieds au-dessus, ou
	-- HAUTEUR_LIBRE_NAPPE de vide dessous, emprise balayée des hélices et course des chariots comprises).
	for _, p in dChemin:GetChildren() do
		if p:IsA("BasePart") and p.Name:match("^Pas") then
			local pos, t = p.CFrame.Position, p.Size
			local rx = if p:HasTag("Helice") then math.sqrt(t.X ^ 2 + t.Z ^ 2) / 2 else t.X / 2
			local rz = if p:HasTag("Helice") then rx else t.Z / 2
			local px1, px2, pz1, pz2 = pos.X - rx, pos.X + rx, pos.Z - rz, pos.Z + rz
			local course = p:GetAttribute("Deplacement")
			if course then
				px1, px2 = math.min(px1, px1 + course.X), math.max(px2, px2 + course.X)
			end
			local haut = pos.Y + t.Y / 2
			for f = 2, ETAGES do
				local tr, dessus = trous[f], baseEtage(f) - NAPPE
				local dansTrou = px1 >= tr.x1 and px2 <= tr.x2 and pz1 >= tr.z1 and pz2 <= tr.z2
				assert(
					dansTrou or haut - t.Y >= dessus + 0.5 or haut <= dessus - 1 - HAUTEUR_LIBRE_NAPPE,
					`{p.Name} frôle la nappe Palier{f} (dessus {haut}, nappe {dessus})`
				)
			end
		end
	end
	-- Lignes jaunes au sol, entre les axes des étages.
	for f = 0, ETAGES do
		piece(
			dHalle,
			"LigneSol",
			x2 - x1 - 20,
			0.05,
			0.6,
			CFrame.new(mx, SOL + 0.03, CZ - DZ / 2 + f * DZ),
			JAUNE,
			Enum.Material.Neon
		).Transparency =
			0.3
	end
	-- Mezzanines des étages : deux longerons sous le chemin, des traverses, des tirants jusqu'au toit.
	for f = 2, ETAGES do
		local ex, y, l = etendue[f], baseEtage(f) - 4, lane(f)
		local ax1, ax2 = ex.x1 - 4, ex.x2 + 4
		for _, s in { -12, 12 } do
			piece(
				dHalle,
				"Longeron",
				ax2 - ax1,
				1.6,
				1,
				CFrame.new((ax1 + ax2) / 2, y, l + s),
				ACIER_SOMBRE,
				Enum.Material.Metal
			)
			for x = ax1 + 8, ax2 - 8, 48 do
				piece(
					dHalle,
					"Tirant",
					0.4,
					HAUT - y,
					0.4,
					CFrame.new(x, (HAUT + y) / 2, l + s),
					ACIER,
					Enum.Material.Metal
				)
			end
		end
		for x = ax1 + 4, ax2 - 4, 16 do
			piece(dHalle, "Traverse", 0.8, 0.8, 24, CFrame.new(x, y, l), JAUNE, Enum.Material.Metal)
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
	-- Lampes au sodium : accrochées sous la mezzanine du dessus (au toit pour le dernier étage), à côté du chemin.
	for f = 1, ETAGES do
		local z, y = lane(f) + 15, baseEtage(f) + 18.5
		local accroche = if f < ETAGES then baseEtage(f + 1) - 4 else HAUT
		for x = etendue[f].x1 + 10, etendue[f].x2 - 10, 45 do
			piece(
				dEclairage,
				"Chaine",
				0.3,
				accroche - y,
				0.3,
				CFrame.new(x, (accroche + y) / 2, z),
				ACIER,
				Enum.Material.Metal
			)
			local lampe = piece(dEclairage, "Lampe", 3, 1, 3, CFrame.new(x, y, z), SODIUM, Enum.Material.Neon)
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
		-- Une conduite par étage, à hauteur de mezzanine.
		for f = 2, ETAGES do
			cylindre(
				dHalle,
				"Conduite",
				x2 - x1 - 8,
				1.4,
				CFrame.new(mx, baseEtage(f) + 10, zMur),
				if f % 2 == 0 then ROUILLE else ACIER,
				Enum.Material.Metal
			)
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
		local longueur = HAUT - SOL + 60 -- elles dépassent du toit
		local c = cylindre(
			dHalle,
			"Cheminee",
			longueur,
			12,
			CFrame.new(x, SOL + longueur / 2, z) * biblio.DEBOUT,
			Color3.fromRGB(150, 70, 55),
			Enum.Material.Brick
		)
		for b = 0, 1 do
			cylindre(
				dHalle,
				"Bague",
				2,
				12.6,
				CFrame.new(x, SOL + longueur - 30 + b * 20, z) * biblio.DEBOUT,
				ROUGE,
				Enum.Material.Metal
			)
		end
		vapeur(boule(dHalle, "Fumee", 2, x, SOL + longueur + 2, z, ACIER, Enum.Material.Metal), 8)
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
