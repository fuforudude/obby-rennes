-- Les réglages du kit tels que le jeu les voit (kit/src/Partage/Reglages.luau fusionné avec src/partage/ReglagesKit.luau,
-- monté sous le nom ReglagesJeu) : les décisions du jeu sont appliquées, et les contraintes du jeu sur les obstacles du
-- kit tiennent (spec 2026-12-15-agrandissement-vague2, critère 3).
return function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ReglagesKit = require(ReplicatedStorage.Kit.Partage.Reglages)
	local Reglages = require(ReplicatedStorage.Partage.Reglages)
	local Surcharges = require(ReplicatedStorage.Partage.ReglagesKit)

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
end
