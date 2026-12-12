-- La validation serveur d'un « j'ai été touché » : un refus par raison (mauvais type, pas un événement, attributs
-- invalides, joueur mort, danger pas actif, trop loin), le cas accepté, et la cadence des signalements telle que le
-- service l'appelle (Signalement.traiter).
return function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Signalement = require(ReplicatedStorage.Partage.Signalement)

	-- Une chute : période 10 s, danger de 2 s à partir de t = 2 (donc actif pour t de 2 à 4, 12 à 14...), 20 studs de
	-- haut, posée en (0, 5, 0). Son trajet va donc de (0, 5, 0) à (0, 25, 0).
	local ATTRIBUTS_CHUTE = {
		Type = "Chute",
		Periode = 10,
		Decalage = 2,
		Preavis = 1.5,
		DureeChute = 2,
		Hauteur = 20,
	}
	-- Un passage de (0, 5, 0) à (100, 5, 0), même cycle.
	local ATTRIBUTS_PASSAGE = {
		Type = "Passage",
		Periode = 10,
		Decalage = 2,
		Preavis = 1.5,
		DureePassage = 2,
		Depart = Vector3.new(0, 5, 0),
		Arrivee = Vector3.new(100, 5, 0),
	}

	-- Une entrée valide : joueur vivant au pied de la chute, danger actif.
	local function entree(modif: { [string]: any }?)
		local e: { [string]: any } = {
			objetValide = true,
			avecTag = true,
			attributs = ATTRIBUTS_CHUTE,
			heureServeur = 3, -- danger actif (phase 1 sur 2 s)
			tolerance = 1,
			vivant = true,
			position = Vector3.new(5, 6, 0),
			posee = Vector3.new(0, 5, 0),
			demiTaille = 2,
			distanceMax = 40,
		}
		for cle, valeur in modif or {} do
			e[cle] = valeur
		end
		if e.position == false then
			e.position = nil -- « pas de personnage »
		end
		return e
	end

	local function raison(modif: { [string]: any }?)
		local ok, pourquoi = Signalement.valider(entree(modif))
		return ok, pourquoi
	end

	it("accepte un joueur vivant, près de la trajectoire, pendant le danger", function()
		local ok, pourquoi = raison()
		expect(ok).to.equal(true)
		expect(pourquoi).never.to.be.ok()
	end)

	it("accepte aussi un passage, en n'importe quel point de son segment", function()
		local ok =
			raison({ attributs = ATTRIBUTS_PASSAGE, posee = Vector3.new(0, 5, 0), position = Vector3.new(80, 6, 0) })
		expect(ok).to.equal(true)
	end)

	it("refuse un objet qui n'est pas une Instance de la carte (mauvais type)", function()
		local ok, pourquoi = raison({ objetValide = false })
		expect(ok).to.equal(false)
		expect(pourquoi).to.equal("objet_invalide")
	end)

	it("refuse un objet sans le tag Evenement", function()
		local ok, pourquoi = raison({ avecTag = false })
		expect(ok).to.equal(false)
		expect(pourquoi).to.equal("pas_un_evenement")
	end)

	it("refuse un objet aux attributs invalides", function()
		local ok, pourquoi = raison({ attributs = { Type = "Chute", Periode = 10 } })
		expect(ok).to.equal(false)
		expect(pourquoi).to.equal("attributs_invalides")
		ok, pourquoi = raison({ attributs = { Type = "Tornade" } })
		expect(ok).to.equal(false)
		expect(pourquoi).to.equal("attributs_invalides")
	end)

	it("refuse un joueur mort ou sans personnage", function()
		local ok, pourquoi = raison({ vivant = false })
		expect(ok).to.equal(false)
		expect(pourquoi).to.equal("joueur_mort")
		ok, pourquoi = raison({ position = false })
		expect(ok).to.equal(false)
		expect(pourquoi).to.equal("joueur_mort")
	end)

	it("refuse quand le danger n'est pas actif, même à la tolérance près", function()
		-- t = 8 : phase 6, en pleine attente (fin du danger à 4, plus la tolérance de 1 s : 5).
		local ok, pourquoi = raison({ heureServeur = 8 })
		expect(ok).to.equal(false)
		expect(pourquoi).to.equal("danger_inactif")
	end)

	it("accepte juste hors de la fenêtre si c'est dans la tolérance réseau", function()
		-- t = 4,5 : le danger a fini il y a 0,5 s ; t = 1,5 : il commence dans 0,5 s.
		local ok = raison({ heureServeur = 4.5 })
		expect(ok).to.equal(true)
		ok = raison({ heureServeur = 1.5 })
		expect(ok).to.equal(true)
		local refus = raison({ heureServeur = 5.5 })
		expect(refus).to.equal(false)
	end)

	it("refuse un joueur trop loin de la trajectoire", function()
		-- Distance max 40 + demi-taille 2 : à 100 studs de la chute, c'est trop loin.
		local ok, pourquoi = raison({ position = Vector3.new(100, 6, 0) })
		expect(ok).to.equal(false)
		expect(pourquoi).to.equal("trop_loin")
	end)

	it("mesure la distance au segment du passage, pas à son point de départ", function()
		-- À 80 studs du départ mais sur le trajet : accepté ; à 30 studs au-dessus du trajet : au-delà de 42.
		local passage = { attributs = ATTRIBUTS_PASSAGE, posee = Vector3.new(0, 5, 0) }
		local ok = raison({
			attributs = passage.attributs,
			posee = passage.posee,
			position = Vector3.new(80, 6, 0),
			distanceMax = 10,
			demiTaille = 0,
		})
		expect(ok).to.equal(true)
		local refus, pourquoi = raison({
			attributs = passage.attributs,
			posee = passage.posee,
			position = Vector3.new(80, 36, 0),
			distanceMax = 10,
			demiTaille = 0,
		})
		expect(refus).to.equal(false)
		expect(pourquoi).to.equal("trop_loin")
	end)

	it("tropSouvent ne refuse jamais le premier signalement", function()
		expect(Signalement.tropSouvent(0, nil, 0.5)).to.equal(false)
		expect(Signalement.tropSouvent(1, 0.6, 0.5)).to.equal(true)
		expect(Signalement.tropSouvent(1, 0.5, 0.5)).to.equal(false)
	end)

	-- La cadence : exactement comme le service l'appelle, avec une table `derniers` qui vit entre les appels.
	describe("traiter (cadence + validation, comme le service)", function()
		local DELAI = 0.5
		local function traiter(derniers: { [any]: number }, cle: any, instant: number, modif: { [string]: any }?)
			local ok, pourquoi = Signalement.traiter(derniers, cle, instant, DELAI, function()
				return entree(modif)
			end)
			return ok, pourquoi
		end

		it(
			"accepte le premier signalement d'un joueur (non-régression : la cadence ne se refuse pas elle-même)",
			function()
				local derniers = {}
				local ok, pourquoi = traiter(derniers, "A", 100)
				expect(ok).to.equal(true)
				expect(pourquoi).never.to.be.ok()
			end
		)

		it("refuse un second signalement dans le délai minimal", function()
			local derniers = {}
			expect(traiter(derniers, "A", 100)).to.equal(true)
			local ok, pourquoi = traiter(derniers, "A", 100.3)
			expect(ok).to.equal(false)
			expect(pourquoi).to.equal("trop_souvent")
		end)

		it("accepte à nouveau une fois le délai écoulé", function()
			local derniers = {}
			expect(traiter(derniers, "A", 100)).to.equal(true)
			expect(traiter(derniers, "A", 100.5)).to.equal(true)
		end)

		it("un joueur n'en gêne pas un autre", function()
			local derniers = {}
			expect(traiter(derniers, "A", 100)).to.equal(true)
			expect(traiter(derniers, "B", 100.1)).to.equal(true)
		end)

		it("note l'heure même quand la validation refuse (un spam invalide reste limité)", function()
			local derniers = {}
			local ok, pourquoi = traiter(derniers, "A", 100, { avecTag = false })
			expect(ok).to.equal(false)
			expect(pourquoi).to.equal("pas_un_evenement")
			expect(derniers.A).to.equal(100)
			local _, suite = traiter(derniers, "A", 100.2)
			expect(suite).to.equal("trop_souvent")
		end)

		it("un refus de cadence ne repousse pas l'heure notée", function()
			local derniers = {}
			traiter(derniers, "A", 100)
			traiter(derniers, "A", 100.4) -- refusé : la fenêtre reste calée sur 100
			expect(derniers.A).to.equal(100)
			expect(traiter(derniers, "A", 100.5)).to.equal(true)
		end)

		it(
			"n'évalue pas l'entrée quand la cadence refuse (les rafales sont écartées avant de rassembler)",
			function()
				local derniers = {}
				traiter(derniers, "A", 100)
				local appels = 0
				Signalement.traiter(derniers, "A", 100.1, DELAI, function()
					appels += 1
					return entree()
				end)
				expect(appels).to.equal(0)
			end
		)

		it("rend la raison de validation quand la cadence passe", function()
			local ok, pourquoi = traiter({}, "A", 100, { position = Vector3.new(100, 6, 0) })
			expect(ok).to.equal(false)
			expect(pourquoi).to.equal("trop_loin")
		end)
	end)

	-- Le laser : le client voit le contact sur sa position et son rayon affiché, le serveur vérifie la plausibilité.
	describe("laser (ToucheParLaser) : le client signale, le serveur vérifie la plausibilité", function()
		-- Un rayon long sur Z (demi-taille 0,25 × 0,25 × 10) qui balaie de x = 0 à x = 20 en 2 s puis revient (période
		-- 4 s) : à t = 1 il est en x = 10.
		local ATTRIBUTS_LASER = {
			Depart = Vector3.new(0, 100, 0),
			Arrivee = Vector3.new(20, 100, 0),
			Periode = 4,
			Decalage = 0,
		}

		-- Une entrée valide : touché à t = 1 en (10, 100, 3), le serveur voit le joueur un peu en retard, à 1,5 stud.
		local function entreeLaser(modif: { [string]: any }?)
			local e: { [string]: any } = {
				objetValide = true,
				avecTag = true,
				attributs = ATTRIBUTS_LASER,
				rotation = CFrame.identity,
				demi = Vector3.new(0.25, 0.25, 10),
				position = Vector3.new(10, 100, 3),
				heure = 1,
				heureServeur = 1.2,
				vivant = true,
				positionServeur = Vector3.new(11.5, 100, 3),
				marge = Vector3.new(0.8, 2, 0.8),
				toleranceHeure = 1,
				ecartPosition = 16,
				toleranceRayon = 1,
			}
			for cle, valeur in modif or {} do
				e[cle] = valeur
			end
			if e.positionServeur == false then
				e.positionServeur = nil -- « pas de personnage »
			end
			return e
		end

		local function raisonLaser(modif: { [string]: any }?)
			local ok, pourquoi = Signalement.validerLaser(entreeLaser(modif) :: any)
			return ok, pourquoi
		end

		local function refuse(modif: { [string]: any }, attendue: string)
			local ok, pourquoi = raisonLaser(modif)
			expect(ok).to.equal(false)
			expect(pourquoi).to.equal(attendue)
		end

		it(
			"accepte un contact plausible : joueur vivant, près de sa position serveur, rayon là à cette heure",
			function()
				local ok, pourquoi = raisonLaser()
				expect(ok).to.equal(true)
				expect(pourquoi).never.to.be.ok()
			end
		)

		it("accepte le bord du rayon, marges comprises (le corps déborde de son centre)", function()
			expect((raisonLaser({ position = Vector3.new(10 + 0.25 + 0.8 + 0.9, 100, 3) }))).to.equal(true)
		end)

		it("refuse un objet qui n'est pas une BasePart de la carte (mauvais type)", function()
			refuse({ objetValide = false }, "objet_invalide")
		end)

		it("refuse une pièce sans le tag Laser", function()
			refuse({ avecTag = false }, "pas_un_laser")
		end)

		it("refuse un laser aux attributs invalides", function()
			refuse({ attributs = { Depart = Vector3.zero } }, "attributs_invalides")
		end)

		it("refuse une position qui n'est pas un Vector3, ou abîmée (NaN, infinie)", function()
			refuse({ position = "ici" }, "arguments_invalides")
			refuse({ position = 3 }, "arguments_invalides")
			refuse({ position = Vector3.new(0 / 0, 100, 3) }, "arguments_invalides")
			refuse({ position = Vector3.new(10, math.huge, 3) }, "arguments_invalides")
		end)

		it("refuse une heure qui n'est pas un nombre fini", function()
			refuse({ heure = "1" }, "arguments_invalides")
			refuse({ heure = 0 / 0 }, "arguments_invalides")
			refuse({ heure = math.huge }, "arguments_invalides")
		end)

		it("refuse un joueur mort ou sans personnage", function()
			refuse({ vivant = false }, "joueur_mort")
			refuse({ positionServeur = false }, "joueur_mort")
		end)

		it("refuse une heure trop loin de l'heure du serveur (au-delà de la tolérance réseau)", function()
			refuse({ heureServeur = 2.5 }, "heure_invalide")
			refuse({ heureServeur = -0.5 }, "heure_invalide")
		end)

		it("refuse une position signalée trop loin de celle que le serveur connaît", function()
			refuse({ positionServeur = Vector3.new(30, 100, 3) }, "trop_loin")
		end)

		it("refuse quand le rayon n'était pas là à l'heure signalée", function()
			-- À t = 2 le rayon est en x = 20, à 10 studs du point signalé.
			refuse({ heure = 2, heureServeur = 2 }, "rayon_absent")
			-- Au-delà de la marge et de la tolérance : 10 + 0,25 + 0,8 + 1 = 12,05.
			refuse({ position = Vector3.new(12.2, 100, 3) }, "rayon_absent")
		end)

		it("le rayon suit la rotation de la pièce", function()
			-- Tourné d'un quart de tour, le grand côté passe sur X : à 3 studs sur Z, on est hors du rayon.
			refuse({ rotation = CFrame.Angles(0, math.rad(90), 0) }, "rayon_absent")
		end)

		describe("traiterLaser (cadence + validation, comme le service)", function()
			local DELAI = 0.5
			local function traiter(derniers: { [any]: number }, instant: number, modif: { [string]: any }?)
				local ok, pourquoi = Signalement.traiterLaser(derniers, "A", instant, DELAI, function()
					return entreeLaser(modif) :: any
				end)
				return ok, pourquoi
			end

			it("accepte le premier signalement, refuse le suivant dans le délai (trop souvent)", function()
				local derniers = {}
				expect(traiter(derniers, 100)).to.equal(true)
				local ok, pourquoi = traiter(derniers, 100.2)
				expect(ok).to.equal(false)
				expect(pourquoi).to.equal("trop_souvent")
				expect(traiter(derniers, 100.5)).to.equal(true)
			end)

			it("note l'heure même quand la validation refuse (un spam invalide reste limité)", function()
				local derniers = {}
				local _, pourquoi = traiter(derniers, 100, { avecTag = false })
				expect(pourquoi).to.equal("pas_un_laser")
				local _, suite = traiter(derniers, 100.1)
				expect(suite).to.equal("trop_souvent")
			end)
		end)
	end)
end
