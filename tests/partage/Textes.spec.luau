-- Les phrases de l'interface (src/client/Interface/Textes.luau) : le HUD d'un monde, la fin d'un monde, la transition,
-- l'entrée « Recommencer ce monde » du menu.
return function()
	local StarterPlayer = game:GetService("StarterPlayer")
	local Textes = require(StarterPlayer.StarterPlayerScripts.Client.Interface.Textes)

	describe("le HUD d'un monde", function()
		it("« nom · étape/total »", function()
			expect(Textes.etapeMonde("Ciel", "4/12")).to.equal("Ciel · 4/12")
			expect(Textes.etapeMonde("Usine", "12/12")).to.equal("Usine · 12/12")
		end)
	end)

	describe("le bandeau de fin de monde", function()
		it("« Ciel terminé !  ·  temps  ·  Nouveau record »", function()
			expect(Textes.finMonde("ciel", "Ciel", "1:23.46", "record")).to.equal(
				"Ciel terminé !  ·  1:23.46  ·  Nouveau record"
			)
		end)
		it("non classé", function()
			expect(Textes.finMonde("ciel", "Ciel", "1:23.46", "nonClasse")).to.equal(
				"Ciel terminé !  ·  1:23.46  ·  non classé"
			)
		end)
		it("classé sans record : le temps seul ; sans temps : le titre seul", function()
			expect(Textes.finMonde("tuto", "Tuto", "2:00.00", nil)).to.equal("Tuto terminé !  ·  2:00.00")
			expect(Textes.finMonde("tuto", "Tuto", nil, nil)).to.equal("Tuto terminé !")
		end)
		it("s'accorde pour un monde féminin", function()
			expect(Textes.finMonde("usine", "Usine", "1:00.00", nil)).to.equal("Usine terminée !  ·  1:00.00")
		end)
	end)

	describe("la ligne de la transition", function()
		it("le monde fini, son temps, puis le statut", function()
			expect(Textes.transitionLigne("Ciel", "1:23.46", "record")).to.equal("Ciel 1:23.46  ·  Nouveau record")
			expect(Textes.transitionLigne("Ciel", "1:23.46", "nonClasse")).to.equal("Ciel 1:23.46  ·  non classé")
			expect(Textes.transitionLigne("Ciel", "1:23.46", nil)).to.equal("Ciel 1:23.46")
			expect(Textes.transitionLigne("Ciel", nil, nil)).to.equal("Ciel")
		end)
	end)

	describe("le menu", function()
		it("dit « Recommencer ce monde », et sa confirmation aussi", function()
			expect(Textes.recommencer).to.equal("Recommencer ce monde")
			expect(string.find(Textes.recommencerConfirmer, "Recommencer ce monde", 1, true) ~= nil).to.equal(true)
		end)
	end)
end
