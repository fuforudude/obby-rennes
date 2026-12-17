-- Les réglages du kit tels que le jeu les voit (kit/src/Partage/Reglages.luau fusionné avec src/partage/ReglagesKit.luau,
-- monté sous le nom ReglagesJeu) : les décisions du jeu sont appliquées, et les contraintes du jeu sur les obstacles du
-- kit tiennent (spec 2026-12-15-agrandissement-vague2, critère 3).
return function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ReglagesKit = require(ReplicatedStorage.Kit.Partage.Reglages)
	local Reglages = require(ReplicatedStorage.Partage.Reglages)
	local Surcharges = require(ReplicatedStorage.Partage.ReglagesKit)
	local Capacites = require(ReplicatedStorage.Partage.Capacites)

	describe("réglages propres au jeu (ReglagesJeu)", function()
		it("le vent est plafonné à 15 studs/s (décision du 2026-12-14)", function()
			expect(ReglagesKit.VENT_VITESSE_MAX).to.equal(15)
			expect(ReglagesKit.VENT_VITESSE <= ReglagesKit.VENT_VITESSE_MAX).to.equal(true)
		end)

		it("chaque surcharge du jeu est appliquée telle quelle par le kit", function()
			for nom, valeur in Surcharges do
				expect(ReglagesKit[nom]).to.equal(valeur)
			end
		end)

		it("le kit accepte les surcharges du jeu (aucun nom inconnu, aucune borne dépassée)", function()
			local ok = pcall(ReglagesKit.fusionner, ReglagesKit.DEFAUTS, Surcharges)
			expect(ok).to.equal(true)
		end)
	end)

	describe("contraintes du jeu sur les obstacles du kit", function()
		it("le marteau du kit pousse comme les poussoirs du jeu (même sensation)", function()
			expect(ReglagesKit.POUSSEE).to.equal(Reglages.PIEGE_POUSSEE)
			expect(ReglagesKit.POUSSEE_MAX).to.equal(Reglages.PIEGE_POUSSEE_MAX)
			expect(ReglagesKit.POUSSEE_DUREE).to.equal(Reglages.PIEGE_DUREE_POUSSEE)
			expect(ReglagesKit.POUSSEE_DELAI).to.equal(Reglages.PIEGE_DELAI_POUSSEE)
		end)

		it("une poussée du kit reste rattrapable par le dash (strictement sous DASH_VITESSE)", function()
			expect(ReglagesKit.POUSSEE_MAX < Reglages.DASH_VITESSE).to.equal(true)
		end)

		it("les contacts jugés par le kit ont les marges des lasers et des événements du jeu", function()
			expect(ReglagesKit.MARGE_CONTACT_HORIZONTALE).to.equal(Reglages.EVENEMENT_MARGE_HORIZONTALE)
			expect(ReglagesKit.MARGE_CONTACT_VERTICALE).to.equal(Reglages.EVENEMENT_MARGE_VERTICALE)
		end)

		it("le préavis clignote au rythme des événements du jeu", function()
			expect(ReglagesKit.CLIGNOTEMENT_FREQUENCE).to.equal(Reglages.EVENEMENT_CLIGNOTEMENT)
		end)
	end)

	-- La surveillance du jeu (Capacites.evaluerDeplacement, relevés sur SURVEILLANCE_FENETRE secondes) ramène un joueur
	-- qui se déplace plus vite que ses capacités ne le permettent, marge et tolérance comprises. Le kit déplace le
	-- joueur lui-même (hélice, plateforme, tapis, vent, poussée, geyser) : à la borne de chaque réglage, un joueur
	-- qui court (ou qui saute) de son côté ne doit jamais être ramené à tort. Les mondes du kit viennent après la tour,
	-- qui exige course, double saut et dash : le joueur de référence les a tous. Ne déplacent pas le joueur, donc pas
	-- listés : ROULEAU, LAVE, CHUTE, PROJECTILE (ils tuent), COULANT (descend, une chute n'est jamais refusée).
	describe("plafonds de mouvement du kit face à la surveillance anti-triche", function()
		local fenetre = Reglages.SURVEILLANCE_FENETRE
		local toutes: { [string]: boolean } = {}
		for _, nom in Capacites.TOUTES do
			toutes[nom] = true
		end
		local course = Capacites.PHYSIQUE_DEFAUT.vitesseMarche * Reglages.COURSE_FACTEUR

		-- Vitesses horizontales (studs/s) que le kit peut ajouter au joueur, à la borne de leur réglage.
		local function portes(): { [string]: number }
			return {
				HELICE_RAYON_MAX = ReglagesKit.HELICE_RAYON_MAX * math.rad(ReglagesKit.HELICE_VITESSE_MAX),
				PLATEFORME_VITESSE_MAX = ReglagesKit.PLATEFORME_VITESSE_MAX,
				TAPIS_VITESSE_MAX = ReglagesKit.TAPIS_VITESSE_MAX,
				VENT_VITESSE_MAX = ReglagesKit.VENT_VITESSE_MAX,
			}
		end

		for nom in portes() do
			it(`{nom} : un joueur qui court, emporté à la borne, n'est pas ramené par la surveillance`, function()
				local distance = (course + portes()[nom]) * fenetre
				expect(Capacites.evaluerDeplacement(toutes, distance, 0, fenetre)).never.to.be.ok()
			end)
		end

		it("POUSSEE_MAX : des poussées à la cadence maximale, en plus de la course, restent permises", function()
			local poussees = math.floor(fenetre / ReglagesKit.POUSSEE_DELAI) + 1
			local distance = course * fenetre + poussees * ReglagesKit.POUSSEE_MAX * ReglagesKit.POUSSEE_DUREE
			expect(Capacites.evaluerDeplacement(toutes, distance, 0, fenetre)).never.to.be.ok()
		end)

		it("GEYSER_VITESSE_MAX : l'envol après un jet à la borne, plus un saut, reste permis", function()
			local g = Capacites.PHYSIQUE_DEFAUT.gravite
			local montee = ReglagesKit.GEYSER_VITESSE_MAX ^ 2 / (2 * g) + Capacites.hauteurEnvol(toutes)
			expect(Capacites.evaluerDeplacement(toutes, 0, montee, fenetre)).never.to.be.ok()
		end)

		it(
			"PLATEFORME_VITESSE_MAX : une plateforme qui monte à sa borne, plus la meilleure montée à pied, reste permise",
			function()
				local montee = ReglagesKit.PLATEFORME_VITESSE_MAX * fenetre + Capacites.monteeMax(toutes, fenetre)
				expect(Capacites.evaluerDeplacement(toutes, 0, montee, fenetre)).never.to.be.ok()
			end
		)

		it("le contrôle est réel : une hélice de 40 studs de rayon à 90 °/s serait refusée", function()
			local distance = (course + 40 * math.rad(ReglagesKit.HELICE_VITESSE_MAX)) * fenetre
			expect(Capacites.evaluerDeplacement(toutes, distance, 0, fenetre)).to.equal("horizontal")
		end)
	end)
end
