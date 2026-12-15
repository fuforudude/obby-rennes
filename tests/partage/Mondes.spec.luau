-- La liste des mondes (src/partage/Mondes.luau) : l'ordre de traversée, les identifiants stables que gardent la
-- sauvegarde et les classements, et la validation d'une étape (valeur venue d'une sauvegarde ou d'un client).
return function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Mondes = require(ReplicatedStorage.Partage.Mondes)
	local Etapes = require(ReplicatedStorage.Partage.Etapes)
	local Reglages = require(ReplicatedStorage.Partage.Reglages)

	describe("liste des mondes", function()
		it("tuto, tour, ciel, usine, dans cet ordre (mondes à la suite)", function()
			local ids = {}
			for i, monde in Mondes.liste() do
				expect(monde.numero).to.equal(i)
				table.insert(ids, monde.id)
			end
			expect(table.concat(ids, ",")).to.equal("tuto,tour,ciel,usine")
			expect(Mondes.nombre()).to.equal(4)
			expect(Mondes.premier().id).to.equal("tuto")
		end)

		it("le monde 1 est le tuto actuel : ses checkpoints sont ceux d'Etapes (0..NB_ETAPES)", function()
			local tuto = Mondes.obtenir("tuto") :: any
			expect(tuto.nbEtapes).to.equal(Reglages.NB_ETAPES)
			expect(tuto.nbEtapes + 1).to.equal(Etapes.nombre())
			expect(tuto.type).to.equal("parcours")
		end)

		it("la tour est de type tour, avec 4 à 6 checkpoints entre le pied et le sommet (critère 2)", function()
			local tour = Mondes.obtenir("tour") :: any
			expect(tour.type).to.equal("tour")
			local intermediaires = tour.nbEtapes - 1 -- ni le pied (0) ni le sommet (nbEtapes)
			expect(intermediaires >= 4 and intermediaires <= 6).to.equal(true)
		end)

		it("Ciel et Usine sont des parcours d'environ 12 checkpoints (critères 13 et 14)", function()
			for _, id in { "ciel", "usine" } do
				local monde = Mondes.obtenir(id) :: any
				expect(monde.type).to.equal("parcours")
				expect(monde.nbEtapes).to.equal(12)
			end
			expect((Mondes.obtenir("ciel") :: any).nom).to.equal("Ciel")
			expect((Mondes.obtenir("usine") :: any).nom).to.equal("Usine")
		end)

		it("identifiants uniques et stables, noms non vides", function()
			local vus = {}
			for _, monde in Mondes.liste() do
				expect(vus[monde.id]).to.equal(nil)
				vus[monde.id] = true
				expect(string.match(monde.id, "^[a-z]+$")).to.equal(monde.id)
				expect(#monde.nom > 0).to.equal(true)
				expect(monde.nbEtapes >= 1).to.equal(true)
			end
		end)

		it("la liste et ses mondes sont en lecture seule", function()
			expect(table.isfrozen(Mondes.liste())).to.equal(true)
			expect(table.isfrozen(Mondes.premier())).to.equal(true)
		end)
	end)

	describe("obtenir et suivant", function()
		it("le monde suivant donne le titre de la transition (critère 1)", function()
			expect((Mondes.suivant("tuto") :: any).id).to.equal("tour")
			expect((Mondes.suivant("tour") :: any).nom).to.equal("Ciel")
			expect((Mondes.suivant("ciel") :: any).id).to.equal("usine")
		end)

		it("pas de monde après le dernier", function()
			expect(Mondes.suivant("usine")).never.to.be.ok()
		end)

		it("refuse un identifiant inconnu ou qui n'est pas une chaîne", function()
			expect(Mondes.obtenir("glace")).never.to.be.ok()
			expect(Mondes.obtenir(3)).never.to.be.ok()
			expect(Mondes.obtenir(nil)).never.to.be.ok()
			expect(Mondes.suivant("glace")).never.to.be.ok()
		end)
	end)

	describe("étapes d'un monde", function()
		it("accepte chaque checkpoint de 0 à nbEtapes", function()
			for _, monde in Mondes.liste() do
				for etape = 0, monde.nbEtapes do
					expect(Mondes.etapeValide(monde.id, etape)).to.equal(true)
				end
			end
		end)

		it("refuse une étape hors du monde, décimale, NaN ou pas un nombre", function()
			expect(Mondes.etapeValide("ciel", 13)).to.equal(false)
			expect(Mondes.etapeValide("ciel", -1)).to.equal(false)
			expect(Mondes.etapeValide("ciel", 2.5)).to.equal(false)
			expect(Mondes.etapeValide("ciel", 0 / 0)).to.equal(false)
			expect(Mondes.etapeValide("ciel", math.huge)).to.equal(false)
			expect(Mondes.etapeValide("ciel", "3")).to.equal(false)
			expect(Mondes.etapeValide("glace", 0)).to.equal(false)
		end)

		it("l'arrivée d'un monde est son dernier checkpoint", function()
			expect(Mondes.estArrivee("tuto", Reglages.NB_ETAPES)).to.equal(true)
			expect(Mondes.estArrivee("ciel", 12)).to.equal(true)
			expect(Mondes.estArrivee("ciel", 11)).to.equal(false)
			expect(Mondes.estArrivee("glace", 12)).to.equal(false)
		end)
	end)
end
