-- Les obstacles des nouveaux mondes, côté règles pures (src/partage/ObstaclesMondes.luau) : lecture des attributs de
-- la carte (défauts, bornes, refus) et position / rotation / état à l'heure serveur, la même pour le client qui anime,
-- le serveur qui juge et les contrôles de carte. Critères 7 à 12 de docs/specs/2026-12-14-agrandissement-vague1.md.
return function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local O = require(ReplicatedStorage.Partage.ObstaclesMondes)

	-- Les tests passent leurs valeurs pour rester indépendants de l'équilibrage (sauf le bloc « défauts du jeu »).
	local D = {
		heliceVitesse = 45,
		heliceVitesseMax = 90,
		plateformePeriode = 6,
		plateformeVitesseMax = 12,
		tapisVitesse = 10,
		tapisVitesseMax = 14,
		ventVitesse = 12,
		ventVitesseMax = 15,
		blocPeriode = 4,
		blocAbsence = 1.5,
		blocClignotement = 1,
		marteauPoussee = 60,
		marteauPousseeMax = 65,
	}
	local T0 = 1765700000 -- une heure serveur réaliste (secondes depuis 1970) : la précision doit tenir

	local function proche(a: number, b: number): boolean
		return math.abs(a - b) < 1e-4
	end
	local function procheV(a: Vector3, b: Vector3): boolean
		return (a - b).Magnitude < 1e-3
	end

	describe("défauts du jeu", function()
		local Reglages = require(ReplicatedStorage.Partage.Reglages)

		it("sont complets, finis et positifs", function()
			local n = 0
			for _, valeur in O.defauts() do
				n += 1
				expect(type(valeur)).to.equal("number")
				expect(valeur > 0 and valeur < math.huge).to.equal(true)
			end
			expect(n).to.equal(13)
		end)

		it("le bloc clignote environ 1 s et la variante s'effondre 0,5 s après le contact (critère 10)", function()
			expect(O.defauts().blocClignotement).to.equal(1)
			expect(Reglages.EFFONDRABLE_DELAI).to.equal(0.5)
		end)

		it("le marteau pousse comme les poussoirs, jamais au-dessus du dash (critère 11)", function()
			expect(O.defauts().marteauPoussee).to.equal(Reglages.PIEGE_POUSSEE)
			expect(O.defauts().marteauPousseeMax < Reglages.DASH_VITESSE).to.equal(true)
		end)

		it("chaque obstacle bien décrit est accepté avec les défauts du jeu", function()
			local d = O.defauts()
			expect(O.heliceDepuisAttributs({}, d)).to.be.ok()
			expect(O.plateformeDepuisAttributs({ Deplacement = Vector3.new(0, 0, 16) }, d)).to.be.ok()
			expect(O.tapisDepuisAttributs({ Direction = Vector3.xAxis }, d)).to.be.ok()
			expect(O.ventDepuisAttributs({ Direction = Vector3.xAxis }, d)).to.be.ok()
			expect(O.blocDepuisAttributs({}, d)).to.be.ok()
			expect(O.marteauDepuisAttributs({
				Pivot = Vector3.new(0, 20, 0),
				Axe = Vector3.xAxis,
				Amplitude = 60,
				Periode = 3,
			}, d)).to.be.ok()
		end)
	end)

	describe("hélice (critère 7)", function()
		it("prend la vitesse par défaut et un décalage nul si la carte ne dit rien", function()
			local p = O.heliceDepuisAttributs({}, D) :: any
			expect(p.vitesse).to.equal(45)
			expect(p.decalage).to.equal(0)
		end)

		it("tourne à vitesse régulière : un demi-tour en 180 / vitesse secondes", function()
			local p = O.heliceDepuisAttributs({ Vitesse = 45, Decalage = T0 }, D) :: any
			expect(proche(O.angleHelice(T0, p), 0)).to.equal(true)
			expect(proche(O.angleHelice(T0 + 1, p), 45)).to.equal(true)
			expect(proche(O.angleHelice(T0 + 4, p), 180)).to.equal(true)
			expect(proche(O.angleHelice(T0 + 9, p), 45)).to.equal(true) -- un tour + 1 s
		end)

		it("une vitesse négative tourne dans l'autre sens", function()
			local p = O.heliceDepuisAttributs({ Vitesse = -45 }, D) :: any
			expect(proche(O.angleHelice(1, p), 315)).to.equal(true)
		end)

		it("tourne sur elle-même autour de la verticale, sans se déplacer", function()
			local p = O.heliceDepuisAttributs({ Vitesse = 90 }, D) :: any
			local pose = CFrame.new(10, 5, 0)
			local apres = O.poseHelice(pose, 1, p) -- 90° anti-horaire vu de dessus
			expect(procheV(apres.Position, pose.Position)).to.equal(true)
			-- Le bout en +X passe en -Z (rotation autour de +Y, main droite).
			expect(procheV(apres:PointToWorldSpace(Vector3.new(4, 0, 0)), Vector3.new(10, 5, -4))).to.equal(true)
			expect(procheV(O.vitesseAngulaireHelice(p), Vector3.new(0, math.pi / 2, 0))).to.equal(true)
		end)

		it("refuse une vitesse nulle, trop rapide ou qui n'est pas un nombre", function()
			expect(O.heliceDepuisAttributs({ Vitesse = 0 }, D)).never.to.be.ok()
			expect(O.heliceDepuisAttributs({ Vitesse = 91 }, D)).never.to.be.ok()
			expect(O.heliceDepuisAttributs({ Vitesse = -91 }, D)).never.to.be.ok()
			expect(O.heliceDepuisAttributs({ Vitesse = "vite" }, D)).never.to.be.ok()
			expect(O.heliceDepuisAttributs({ Vitesse = 0 / 0 }, D)).never.to.be.ok()
			expect(O.heliceDepuisAttributs({ Decalage = math.huge }, D)).never.to.be.ok()
		end)
	end)

	describe("plateforme mobile (critère 8)", function()
		local attributs = { Deplacement = Vector3.new(0, 0, 20), Periode = 8, Decalage = T0 }

		it("va de sa pose à l'autre bout et revient, un aller-retour par période", function()
			local p = O.plateformeDepuisAttributs(attributs, D) :: any
			local pose = CFrame.new(0, 50, 0)
			expect(procheV(O.posePlateforme(pose, T0, p).Position, Vector3.new(0, 50, 0))).to.equal(true)
			expect(procheV(O.posePlateforme(pose, T0 + 2, p).Position, Vector3.new(0, 50, 10))).to.equal(true)
			expect(procheV(O.posePlateforme(pose, T0 + 4, p).Position, Vector3.new(0, 50, 20))).to.equal(true)
			expect(procheV(O.posePlateforme(pose, T0 + 8, p).Position, Vector3.new(0, 50, 0))).to.equal(true)
		end)

		it("sans à-coup : vitesse nulle aux deux bouts, de pointe au milieu", function()
			local p = O.plateformeDepuisAttributs(attributs, D) :: any
			expect(procheV(O.vitessePlateforme(T0, p), Vector3.zero)).to.equal(true)
			expect(procheV(O.vitessePlateforme(T0 + 4, p), Vector3.zero)).to.equal(true)
			expect(procheV(O.vitessePlateforme(T0 + 2, p), Vector3.new(0, 0, 20 * math.pi / 8))).to.equal(true)
		end)

		it("sa vitesse est la dérivée de sa position (de quoi emporter le joueur)", function()
			local p = O.plateformeDepuisAttributs(attributs, D) :: any
			local pose = CFrame.new()
			local dt = 1e-3
			local t = T0 + 1.3
			local estimee = (O.posePlateforme(pose, t + dt, p).Position - O.posePlateforme(pose, t - dt, p).Position)
				/ (2 * dt)
			expect((estimee - O.vitessePlateforme(t, p)).Magnitude < 0.05).to.equal(true)
		end)

		it("garde sa rotation de pose (elle glisse, elle ne tourne pas)", function()
			local p = O.plateformeDepuisAttributs(attributs, D) :: any
			local pose = CFrame.new(1, 2, 3) * CFrame.Angles(0, math.rad(30), 0)
			local apres = O.posePlateforme(pose, T0 + 3, p)
			expect(procheV(apres.LookVector, pose.LookVector)).to.equal(true)
		end)

		it("prend la période par défaut si la carte ne la donne pas", function()
			local p = O.plateformeDepuisAttributs({ Deplacement = Vector3.new(10, 0, 0) }, D) :: any
			expect(p.periode).to.equal(6)
			expect(p.decalage).to.equal(0)
		end)

		it("refuse un trajet absent, nul, ou trop rapide pour être transporté", function()
			expect(O.plateformeDepuisAttributs({}, D)).never.to.be.ok()
			expect(O.plateformeDepuisAttributs({ Deplacement = Vector3.zero }, D)).never.to.be.ok()
			expect(O.plateformeDepuisAttributs({ Deplacement = 20 }, D)).never.to.be.ok()
			-- 40 studs en 6 s : pointe à 20,9 studs/s > 12
			expect(O.plateformeDepuisAttributs({ Deplacement = Vector3.new(40, 0, 0) }, D)).never.to.be.ok()
			expect(O.plateformeDepuisAttributs({ Deplacement = Vector3.xAxis, Periode = 0 }, D)).never.to.be.ok()
			expect(O.plateformeDepuisAttributs({ Deplacement = Vector3.xAxis, Periode = -2 }, D)).never.to.be.ok()
		end)
	end)

	describe("tapis roulant et vent (critère 9)", function()
		it("le tapis entraîne dans sa direction, ramenée à l'horizontale et à l'unité", function()
			local p = O.tapisDepuisAttributs({ Direction = Vector3.new(0, 5, -3), Vitesse = 8 }, D) :: any
			expect(procheV(p.direction, Vector3.new(0, 0, -1))).to.equal(true)
			expect(p.vitesse).to.equal(8)
		end)

		it("le vent pousse dans sa direction, à sa vitesse par défaut si la carte ne la donne pas", function()
			local p = O.ventDepuisAttributs({ Direction = Vector3.new(2, 0, 0) }, D) :: any
			expect(procheV(p.direction, Vector3.xAxis)).to.equal(true)
			expect(p.vitesse).to.equal(12)
		end)

		it("refuse une direction absente, nulle ou verticale", function()
			expect(O.tapisDepuisAttributs({}, D)).never.to.be.ok()
			expect(O.tapisDepuisAttributs({ Direction = Vector3.zero }, D)).never.to.be.ok()
			expect(O.ventDepuisAttributs({ Direction = Vector3.yAxis }, D)).never.to.be.ok()
			expect(O.ventDepuisAttributs({ Direction = "est" }, D)).never.to.be.ok()
		end)

		it("refuse une vitesse nulle, négative ou au-dessus de la borne", function()
			expect(O.tapisDepuisAttributs({ Direction = Vector3.xAxis, Vitesse = 15 }, D)).never.to.be.ok()
			expect(O.tapisDepuisAttributs({ Direction = Vector3.xAxis, Vitesse = 0 }, D)).never.to.be.ok()
			expect(O.ventDepuisAttributs({ Direction = Vector3.xAxis, Vitesse = 15 }, D)).to.be.ok()
			expect(O.ventDepuisAttributs({ Direction = Vector3.xAxis, Vitesse = 15.01 }, D)).never.to.be.ok()
			expect(O.ventDepuisAttributs({ Direction = Vector3.xAxis, Vitesse = -5 }, D)).never.to.be.ok()
		end)
	end)

	describe("bloc qui disparaît (critère 10)", function()
		-- Période 4 s, absent 1,5 s à partir de T0, clignote de T0 + 3 à T0 + 4 (la seconde avant de disparaître).
		local p = O.blocDepuisAttributs({ Decalage = T0 }, D) :: any

		it("disparaît à Decalage pendant DureeAbsence, puis revient", function()
			expect((O.etatBloc(T0, p))).to.equal("absent")
			expect((O.etatBloc(T0 + 1.4, p))).to.equal("absent")
			expect((O.etatBloc(T0 + 1.5, p))).to.equal("present")
			expect((O.etatBloc(T0 + 2.9, p))).to.equal("present")
		end)

		it("clignote pendant la seconde qui précède sa disparition, selon un rythme régulier", function()
			local e, progression = O.etatBloc(T0 + 3.5, p)
			expect(e).to.equal("clignote")
			expect(proche(progression, 0.5)).to.equal(true)
			expect((O.etatBloc(T0 + 4, p))).to.equal("absent") -- cycle suivant
			expect((O.etatBloc(T0 - 0.5, p))).to.equal("clignote") -- et le précédent
		end)

		it("prend les durées de la carte quand elle les donne", function()
			local q = O.blocDepuisAttributs({ Periode = 6, DureeAbsence = 2 }, D) :: any
			expect(q.periode).to.equal(6)
			expect(q.absence).to.equal(2)
			expect(q.clignotement).to.equal(1)
		end)

		it("refuse un cycle où il n'aurait pas le temps d'être présent entre clignotement et absence", function()
			expect(O.blocDepuisAttributs({ Periode = 2.5, DureeAbsence = 1.5 }, D)).never.to.be.ok()
			expect(O.blocDepuisAttributs({ Periode = 2, DureeAbsence = 1.5 }, D)).never.to.be.ok()
		end)

		it("refuse des durées nulles, négatives ou qui ne sont pas des nombres", function()
			expect(O.blocDepuisAttributs({ Periode = 0 }, D)).never.to.be.ok()
			expect(O.blocDepuisAttributs({ DureeAbsence = -1 }, D)).never.to.be.ok()
			expect(O.blocDepuisAttributs({ Periode = "lent" }, D)).never.to.be.ok()
			expect(O.blocDepuisAttributs({ Decalage = 0 / 0 }, D)).never.to.be.ok()
		end)
	end)

	describe("marteau (critère 11)", function()
		-- Pendule sous un pivot à 20 studs, qui balance autour de l'axe X, de 60° de part et d'autre, en 4 s.
		local attributs = {
			Pivot = Vector3.new(0, 20, 0),
			Axe = Vector3.new(2, 0, 0),
			Amplitude = 60,
			Periode = 4,
			Decalage = T0,
		}
		local pose = CFrame.new(0, 10, 0) -- la tête du marteau, 10 studs sous le pivot

		it(
			"balaie le passage à rythme régulier : pose à Decalage, au bout de sa course un quart de période après",
			function()
				local p = O.marteauDepuisAttributs(attributs, D) :: any
				expect(procheV(p.axe, Vector3.xAxis)).to.equal(true)
				expect(proche(O.angleMarteau(T0, p), 0)).to.equal(true)
				expect(proche(O.angleMarteau(T0 + 1, p), 60)).to.equal(true)
				expect(proche(O.angleMarteau(T0 + 3, p), -60)).to.equal(true)
				expect(procheV(O.poseMarteau(pose, T0, p).Position, pose.Position)).to.equal(true)
			end
		)

		it("tourne autour du pivot : la tête reste à la même distance", function()
			local p = O.marteauDepuisAttributs(attributs, D) :: any
			local tete = O.poseMarteau(pose, T0 + 1, p).Position
			expect(proche((tete - p.pivot).Magnitude, 10)).to.equal(true)
			-- +60° autour de +X (main droite) : le bas (0, -10, 0) part vers -Z.
			expect(procheV(tete, Vector3.new(0, 20 - 10 * math.cos(math.rad(60)), -10 * math.sin(math.rad(60))))).to.equal(
				true
			)
		end)

		it("pousse dans le sens où il passe, à l'horizontale", function()
			local p = O.marteauDepuisAttributs(attributs, D) :: any
			-- En T0 la tête passe au point bas en allant vers -Z (angle croissant).
			expect(procheV(O.directionPoussee(T0, p, pose.Position) :: Vector3, -Vector3.zAxis)).to.equal(true)
			-- Au retour (T0 + 2), vers +Z.
			expect(procheV(O.directionPoussee(T0 + 2, p, pose.Position) :: Vector3, Vector3.zAxis)).to.equal(true)
		end)

		it("au bout de sa course, pousse dans le sens où il repart", function()
			local p = O.marteauDepuisAttributs(attributs, D) :: any
			local tete = O.poseMarteau(pose, T0 + 1, p).Position -- à +60° (côté -Z), il va repartir vers +Z
			local d = O.directionPoussee(T0 + 1, p, tete) :: Vector3
			expect(d).to.be.ok()
			expect(d.Z > 0 and proche(d.Y, 0)).to.equal(true)
		end)

		it(
			"prend la poussée des poussoirs par défaut et plafonne une poussée trop forte (pousse sans tuer)",
			function()
				expect((O.marteauDepuisAttributs(attributs, D) :: any).poussee).to.equal(60)
				local fort = table.clone(attributs)
				fort.Poussee = 500
				expect((O.marteauDepuisAttributs(fort, D) :: any).poussee).to.equal(65)
			end
		)

		it("refuse un pivot ou un axe absents, un axe nul, une amplitude ou une période absurdes", function()
			local function sans(cle: string, valeur: any)
				local a = table.clone(attributs)
				a[cle] = valeur
				return O.marteauDepuisAttributs(a, D)
			end
			expect(sans("Pivot", nil)).never.to.be.ok()
			expect(sans("Axe", nil)).never.to.be.ok()
			expect(sans("Axe", Vector3.zero)).never.to.be.ok()
			expect(sans("Amplitude", 0)).never.to.be.ok()
			expect(sans("Amplitude", 181)).never.to.be.ok()
			expect(sans("Periode", 0)).never.to.be.ok()
			expect(sans("Periode", nil)).never.to.be.ok()
			expect(sans("Poussee", -1)).never.to.be.ok()
			expect(sans("Decalage", "midi")).never.to.be.ok()
		end)
	end)

	describe("marteau : contact jugé par le serveur (critère 11)", function()
		local attributs = {
			Pivot = Vector3.new(0, 20, 0),
			Axe = Vector3.xAxis,
			Amplitude = 60,
			Periode = 4,
			Decalage = T0,
		}
		local pose = CFrame.new(0, 10, 0) -- la tête, une boîte de 2 × 2 × 2 sous le pivot
		local demi = Vector3.new(1, 1, 1)
		local marge = Vector3.new(0.8, 2, 0.8)
		local function poussee(t: number, point: Vector3, a: any?): Vector3?
			local p = O.marteauDepuisAttributs(a or attributs, D) :: any
			return O.pousseeMarteau(O.poseMarteau(pose, t, p), demi, t, p, point, marge)
		end

		it("le joueur touché est poussé à la vitesse des poussoirs, dans le sens où passe le marteau", function()
			local v = poussee(T0, Vector3.new(0, 10, 0)) :: Vector3
			expect(v).to.be.ok()
			expect(procheV(v, Vector3.new(0, 0, -60))).to.equal(true)
		end)

		it("au bout de sa course, il pousse dans le sens où il repart", function()
			local p = O.marteauDepuisAttributs(attributs, D) :: any
			local tete = O.poseMarteau(pose, T0 + 1, p).Position
			local v = poussee(T0 + 1, tete) :: Vector3
			expect(v).to.be.ok()
			expect(v.Z > 0 and proche(v.Y, 0) and proche(v.Magnitude, 60)).to.equal(true)
		end)

		it("refus : un joueur hors de la tête (à côté) n'est pas poussé", function()
			expect(poussee(T0, Vector3.new(0, 10, 5))).never.to.be.ok()
			expect(poussee(T0, Vector3.new(5, 10, 0))).never.to.be.ok()
		end)

		it("refus : là où était le marteau au repos, mais il est ailleurs à cet instant", function()
			expect(poussee(T0 + 1, Vector3.new(0, 10, 0))).never.to.be.ok()
		end)

		it("refus : une position abîmée (NaN) ne touche rien", function()
			expect(poussee(T0, Vector3.new(0 / 0, 10, 0))).never.to.be.ok()
		end)

		it("une poussée trop forte demandée par la carte est ramenée au plafond (pousse sans tuer)", function()
			local fort = table.clone(attributs)
			fort.Poussee = 500
			local v = poussee(T0, Vector3.new(0, 10, 0), fort) :: Vector3
			expect(proche(v.Magnitude, 65)).to.equal(true)
		end)
	end)

	describe("bloc qui disparaît : apparence (critère 10)", function()
		local p = O.blocDepuisAttributs({ Decalage = T0 }, D) :: any
		local FREQUENCE = 4

		it("absent : invisible et traversable", function()
			local solide, estompe = O.apparenceBloc(T0 + 0.5, p, FREQUENCE)
			expect(solide).to.equal(false)
			expect(estompe).to.equal(1)
		end)

		it("présent : solide et normal", function()
			local solide, estompe = O.apparenceBloc(T0 + 2, p, FREQUENCE)
			expect(solide).to.equal(true)
			expect(estompe).to.equal(0)
		end)

		it("clignote en restant solide pendant la seconde qui précède sa disparition", function()
			local allume, eteint = 0, 0
			for i = 0, 99 do
				local solide, estompe = O.apparenceBloc(T0 + 3 + i / 100, p, FREQUENCE)
				expect(solide).to.equal(true)
				if estompe == 0 then
					allume += 1
				else
					expect(estompe).to.equal(O.ESTOMPE_CLIGNOTEMENT)
					eteint += 1
				end
			end
			expect(allume > 20 and eteint > 20).to.equal(true)
		end)
	end)

	describe("transport par script, repli de l'hélice et de la plateforme (critères 7 et 8)", function()
		it("la plateforme emporte le joueur de son déplacement exact", function()
			local avant, apres = CFrame.new(0, 50, 0), CFrame.new(0, 50, 1.5)
			local joueur = CFrame.new(2, 53, -1)
			expect(procheV(O.emporter(avant, apres, joueur).Position, Vector3.new(2, 53, 0.5))).to.equal(true)
		end)

		it("l'hélice fait tourner le joueur avec elle autour de son centre, sans glisser", function()
			local p = O.heliceDepuisAttributs({ Vitesse = 90 }, D) :: any
			local pose = CFrame.new(10, 5, 0)
			local joueur = CFrame.new(14, 8, 0) -- au bord, en +X
			local apres = O.emporter(O.poseHelice(pose, 0, p), O.poseHelice(pose, 1, p), joueur)
			expect(procheV(apres.Position, Vector3.new(10, 8, -4))).to.equal(true)
			-- Son regard tourne aussi d'un quart de tour : il garde sa place par rapport à l'hélice.
			expect(procheV(apres.LookVector, (CFrame.Angles(0, math.pi / 2, 0) * joueur).LookVector)).to.equal(true)
		end)

		it("une pièce immobile ne déplace pas le joueur", function()
			local pose = CFrame.new(3, 4, 5) * CFrame.Angles(0, 1, 0)
			local joueur = CFrame.new(1, 2, 3)
			expect(procheV(O.emporter(pose, pose, joueur).Position, joueur.Position)).to.equal(true)
		end)
	end)

	describe("transport et surveillance anti-triche (bornes maximales du jeu)", function()
		-- Ces mondes viennent après la tour, qui exige les trois capacités : le joueur les a toutes. Le pire cas
		-- d'une fenêtre de surveillance : son meilleur déplacement à la main, plus tout le transport de la fenêtre.
		local Capacites = require(ReplicatedStorage.Partage.Capacites)
		local Reglages = require(ReplicatedStorage.Partage.Reglages)
		local TOUTES = { course = true, doubleSaut = true, dash = true }
		local W = Reglages.SURVEILLANCE_FENETRE
		local mainH = Capacites.distanceMax(TOUTES, W)
		local mainV = Capacites.monteeMax(TOUTES, W)
		local function verdictH(transport: number): string?
			return Capacites.evaluerDeplacement(TOUTES, mainH + transport, 0, W)
		end

		it("la plateforme la plus rapide permise ne fait pas ramener le joueur (à plat ou en montée)", function()
			expect(verdictH(Reglages.PLATEFORME_VITESSE_MAX * W)).never.to.be.ok()
			local v = Capacites.evaluerDeplacement(TOUTES, 0, mainV + Reglages.PLATEFORME_VITESSE_MAX * W, W)
			expect(v).never.to.be.ok()
		end)

		it("l'hélice la plus rapide et la plus grande permises ne font pas ramener le joueur", function()
			-- Sur une fenêtre, l'hélice emporte au plus d'un diamètre (et au plus de vitesse au bord × fenêtre).
			local rayon = Reglages.HELICE_RAYON_MAX
			local bord = math.rad(Reglages.HELICE_VITESSE_MAX) * rayon
			expect(verdictH(math.min(bord * W, 2 * rayon))).never.to.be.ok()
		end)

		it("le tapis le plus rapide permis ne fait pas ramener le joueur", function()
			expect(verdictH(Reglages.TAPIS_VITESSE_MAX * W)).never.to.be.ok()
		end)

		it("le vent le plus fort permis (15 studs/s, décision du 2026-12-14) ne fait pas ramener le joueur", function()
			expect(Reglages.VENT_VITESSE_MAX).to.equal(15)
			expect(Reglages.VENT_VITESSE <= Reglages.VENT_VITESSE_MAX).to.equal(true)
			expect(verdictH(Reglages.VENT_VITESSE_MAX * W)).never.to.be.ok()
			local d = O.defauts()
			expect(O.ventDepuisAttributs({ Direction = Vector3.xAxis, Vitesse = 15 }, d)).to.be.ok()
			expect(O.ventDepuisAttributs({ Direction = Vector3.xAxis, Vitesse = 15.5 }, d)).never.to.be.ok()
		end)

		it("le contrôle n'est pas creux : un transport deux fois plus rapide ferait ramener le joueur", function()
			expect(verdictH(2 * Reglages.PLATEFORME_VITESSE_MAX * W)).to.equal("horizontal")
		end)

		it("le rayon d'une hélice se lit sur sa taille (demi-diagonale horizontale)", function()
			expect(proche(O.rayonHelice(Vector3.new(6, 1, 8)), 5)).to.equal(true)
			expect(proche(O.rayonHelice(Vector3.new(20, 40, 0)), 10)).to.equal(true)
		end)
	end)
end
