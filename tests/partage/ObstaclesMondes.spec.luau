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
		ventVitesseMax = 30,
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
			expect(O.ventDepuisAttributs({ Direction = Vector3.xAxis, Vitesse = 31 }, D)).never.to.be.ok()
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
end
