-- Le panneau « Testeur » : qui le voit (la même règle que le vol, sur la MÊME liste `Reglages.TESTEURS`) et quels
-- boutons il montre (un par monde, dans l'ordre de traversée). La création des éléments se juge en jeu.
return function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local StarterPlayer = game:GetService("StarterPlayer")
	local Mondes = require(ReplicatedStorage.Partage.Mondes)
	local Reglages = require(ReplicatedStorage.Partage.Reglages)
	local ListeTesteur = require(StarterPlayer.StarterPlayerScripts.Client.Interface.ListeTesteur)

	local function identifiantAbsent(): number
		local plusGrand = 0
		for identifiant in Reglages.TESTEURS do
			plusGrand = math.max(plusGrand, identifiant)
		end
		return plusGrand + 1
	end

	describe("visible", function()
		it("est vrai pour chaque testeur de la liste du jeu", function()
			for identifiant in Reglages.TESTEURS do
				expect(ListeTesteur.visible(Reglages.TESTEURS, identifiant)).to.equal(true)
			end
		end)

		it("est faux pour un joueur hors liste, un identifiant absent ou abîmé, une liste absente", function()
			expect(ListeTesteur.visible(Reglages.TESTEURS, identifiantAbsent())).to.equal(false)
			expect(ListeTesteur.visible(Reglages.TESTEURS, nil)).to.equal(false)
			expect(ListeTesteur.visible(Reglages.TESTEURS, "648492337")).to.equal(false)
			expect(ListeTesteur.visible(nil, 648492337)).to.equal(false)
		end)
	end)

	describe("entrees", function()
		it("donne un bouton par monde, dans l'ordre, avec l'identifiant et le nom affiché", function()
			local entrees = ListeTesteur.entrees(Mondes.liste())
			expect(#entrees).to.equal(Mondes.nombre())
			for rang, monde in Mondes.liste() do
				expect(entrees[rang].id).to.equal(monde.id)
				expect(entrees[rang].nom).to.equal(monde.nom)
			end
			expect(entrees[1].nom).to.equal("Tuto")
			expect(entrees[2].nom).to.equal("L'Ascension")
		end)

		it("ne rend aucun bouton quand il n'y a aucun monde", function()
			expect(#ListeTesteur.entrees({})).to.equal(0)
		end)
	end)
end
