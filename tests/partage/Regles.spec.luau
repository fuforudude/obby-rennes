-- Règles du parcours : validation des checkpoints, classement, records, temps, données sauvegardées, achats.
return function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Regles = require(ReplicatedStorage.Partage.Regles)

	describe("un checkpoint ne compte que s'il est le suivant", function()
		it("valide le checkpoint suivant", function()
			expect(Regles.peutValider(3, 4, 15)).to.equal(true)
		end)
		it("ignore un checkpoint déjà atteint", function()
			expect(Regles.peutValider(5, 5, 15)).to.equal(false)
			expect(Regles.peutValider(5, 2, 15)).to.equal(false)
		end)
		it("refuse de sauter des étapes en coupant", function()
			expect(Regles.peutValider(3, 6, 15)).to.equal(false)
		end)
		it("refuse un checkpoint au-delà de l'arrivée", function()
			expect(Regles.peutValider(15, 16, 15)).to.equal(false)
		end)
	end)

	describe("le classement ne retient que les parcours d'une traite", function()
		it("classe une course complète sans passage", function()
			expect(Regles.estClassable(Regles.nouvelleCourse(100), 200, 45)).to.equal(true)
		end)
		it("ne classe pas une course avec une étape passée en payant", function()
			local course = Regles.nouvelleCourse(100)
			course.passages = 1
			expect(Regles.estClassable(course, 200, 45)).to.equal(false)
		end)
		it("ne classe pas une course reprise d'une ancienne session", function()
			expect(Regles.estClassable(Regles.courseReprise(100), 200, 45)).to.equal(false)
		end)
		it("ne classe pas un temps impossible (trop rapide)", function()
			expect(Regles.estClassable(Regles.nouvelleCourse(100), 20, 45)).to.equal(false)
		end)
		it("ne classe pas une course où le joueur a volé (mode testeur)", function()
			local course = Regles.nouvelleCourse(100)
			course.vol = true
			expect(Regles.estClassable(course, 200, 45)).to.equal(false)
		end)
		it("« Recommencer » rend la course classable : la course neuve n'a pas volé", function()
			local volee = Regles.nouvelleCourse(100)
			volee.vol = true
			local neuve = Regles.nouvelleCourse(500)
			expect(neuve.vol).to.equal(false)
			expect(Regles.estClassable(neuve, 200, 45)).to.equal(true)
			expect(Regles.courseReprise(500).vol).to.equal(false)
		end)
	end)

	describe("l'aura d'une course où l'on a volé", function()
		it("compte tant que le joueur n'a pas volé", function()
			expect(Regles.auraCompte(Regles.nouvelleCourse(0))).to.equal(true)
		end)
		it("ne compte plus après un vol : ni gain ni perte, rien ne part au classement de l'aura", function()
			local course = Regles.nouvelleCourse(0)
			course.vol = true
			expect(Regles.auraCompte(course)).to.equal(false)
		end)
	end)

	describe("records", function()
		it("le premier temps est un record", function()
			expect(Regles.estRecord(0, 180)).to.equal(true)
		end)
		it("un temps plus rapide bat le record, un plus lent non", function()
			expect(Regles.estRecord(180, 170)).to.equal(true)
			expect(Regles.estRecord(180, 190)).to.equal(false)
		end)
	end)

	describe("affichage des temps", function()
		it("formate minutes, secondes et centièmes", function()
			expect(Regles.formaterTemps(247.25)).to.equal("4:07.25")
			expect(Regles.formaterTemps(0)).to.equal("0:00.00")
			expect(Regles.formaterTemps(59.999)).to.equal("1:00.00")
		end)
		it("convertit en millisecondes entières pour le classement", function()
			expect(Regles.versMillisecondes(12.3456)).to.equal(12346)
		end)
	end)

	describe("données sauvegardées", function()
		it("des données absentes donnent un joueur neuf au départ", function()
			local d = Regles.migrer(nil, 15)
			expect(d.etape).to.equal(0)
			expect(d.meilleurTemps).to.equal(0)
			expect(#d.achats).to.equal(0)
		end)
		it("garde l'étape et le record d'anciennes données", function()
			local d = Regles.migrer({ etape = 7, meilleurTemps = 312.5, achats = { "a1" } }, 15)
			expect(d.etape).to.equal(7)
			expect(d.meilleurTemps).to.equal(312.5)
			expect(d.achats[1]).to.equal("a1")
		end)
		it("ramène une étape abîmée dans les bornes", function()
			-- 99 est ramené à l'arrivée du tuto (15) : le tuto est fini, le joueur passe au pied de la tour.
			expect(Regles.migrer({ etape = 99 }, 15).monde).to.equal("tour")
			expect(Regles.migrer({ etape = 99 }, 15).etape).to.equal(0)
			expect(Regles.migrer({ etape = -3 }, 15).etape).to.equal(0)
			expect(Regles.migrer({ etape = 0 / 0 }, 15).etape).to.equal(0)
			expect(Regles.migrer({ etape = "7" }, 15).etape).to.equal(0)
		end)
	end)

	describe("aura : plus on va loin sans tomber, plus on en gagne", function()
		local bareme = {
			AURA_BASE = 100,
			AURA_SERIE_MAX = 10,
			AURA_PERTE_CHUTE = 50,
			AURA_ARRIVEE = 1000,
			AURA_SANS_CHUTE = 5000,
		}
		it("le premier checkpoint d'une série rapporte la base", function()
			expect(Regles.gainCheckpoint(1, bareme)).to.equal(100)
		end)
		it("chaque checkpoint enchaîné sans tomber rapporte plus que le précédent", function()
			expect(Regles.gainCheckpoint(3, bareme)).to.equal(300)
			expect(Regles.gainCheckpoint(4, bareme) > Regles.gainCheckpoint(3, bareme)).to.equal(true)
		end)
		it("le multiplicateur est plafonné", function()
			expect(Regles.gainCheckpoint(14, bareme)).to.equal(1000)
		end)
		it("une chute coûte un peu d'aura, jamais sous zéro", function()
			expect(Regles.auraApresChute(500, bareme)).to.equal(450)
			expect(Regles.auraApresChute(20, bareme)).to.equal(0)
		end)
		it("un parcours entier sans tomber rapporte le gros bonus", function()
			expect(Regles.gainArrivee(Regles.nouvelleCourse(0), bareme)).to.equal(6000)
		end)
		it("pas de gros bonus après une chute, un passage payant ou une reprise", function()
			local tombee = Regles.nouvelleCourse(0)
			tombee.chutes = 1
			local payee = Regles.nouvelleCourse(0)
			payee.passages = 1
			expect(Regles.gainArrivee(tombee, bareme)).to.equal(1000)
			expect(Regles.gainArrivee(payee, bareme)).to.equal(1000)
			expect(Regles.gainArrivee(Regles.courseReprise(0), bareme)).to.equal(1000)
		end)
		it("affiche l'aura avec des espaces entre les milliers", function()
			expect(Regles.formaterAura(0)).to.equal("0")
			expect(Regles.formaterAura(950)).to.equal("950")
			expect(Regles.formaterAura(12345)).to.equal("12 345")
			expect(Regles.formaterAura(123456)).to.equal("123 456")
		end)
		it("garde l'aura sauvegardée et écarte une valeur abîmée", function()
			expect(Regles.migrer({ aura = 4200 }, 15).aura).to.equal(4200)
			expect(Regles.migrer({ aura = -3 }, 15).aura).to.equal(0)
			expect(Regles.migrer({ aura = 0 / 0 }, 15).aura).to.equal(0)
			expect(Regles.migrer({}, 15).aura).to.equal(0)
		end)
	end)

	describe("capacités et ascension dans les données sauvegardées", function()
		it("un joueur neuf n'a aucune capacité et aucun record d'ascension", function()
			local d = Regles.donneesNeuves()
			expect(next(d.capacites)).never.to.be.ok()
			expect(d.paliers).never.to.be.ok() -- plus de paliers : le champ n'existe plus
			expect(d.meilleureHauteur).to.equal(0)
			expect(d.meilleurTempsAscension).to.equal(0)
		end)

		it("un joueur existant reçoit les nouveaux champs vides sans rien perdre", function()
			local d = Regles.migrer({ etape = 9, meilleurTemps = 300, aura = 4200, achats = { "a1" } }, 15)
			expect(d.etape).to.equal(9)
			expect(d.meilleurTemps).to.equal(300)
			expect(d.aura).to.equal(4200)
			expect(d.achats[1]).to.equal("a1")
			expect(next(d.capacites)).never.to.be.ok()
			expect(d.meilleureHauteur).to.equal(0)
			expect(d.meilleurTempsAscension).to.equal(0)
		end)

		it("garde les capacités débloquées", function()
			local d = Regles.migrer({ capacites = { course = true, dash = true } }, 15)
			expect(d.capacites.course).to.equal(true)
			expect(d.capacites.dash).to.equal(true)
			expect(d.capacites.doubleSaut).never.to.be.ok()
		end)

		it("n'invente pas une capacité à partir de données abîmées", function()
			local d = Regles.migrer({ capacites = { course = false, dash = "oui", [7] = true } }, 15)
			expect(next(d.capacites)).never.to.be.ok()
			expect(next(Regles.migrer({ capacites = "course" }, 15).capacites)).never.to.be.ok()
		end)

		it("accepte sans planter d'anciennes données qui contiennent des paliers, et les ignore", function()
			-- Les paliers ont disparu avec la tour exigeante : une sauvegarde d'avant se charge quand même, sans
			-- rien perdre du reste, et le champ ne revient pas dans les données actuelles.
			local d = Regles.migrer({
				etape = 15,
				tutoFini = true,
				aura = 4200,
				paliers = { 3, 1, 3 },
				meilleureHauteur = 190,
			}, 15)
			expect(d.paliers).never.to.be.ok()
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
			expect(d.aura).to.equal(4200)
			expect(d.meilleureHauteur).to.equal(190)
		end)

		it("accepte aussi un champ paliers abîmé d'une vieille sauvegarde", function()
			expect(Regles.migrer({ paliers = "3", aura = 10 }, 15).aura).to.equal(10)
			expect(Regles.migrer({ paliers = { 0, -2, 0 / 0 } }, 15).paliers).never.to.be.ok()
			expect(Regles.migrer({ paliers = 7, etape = 4 }, 15).etape).to.equal(4)
		end)

		it("garde la meilleure hauteur et le meilleur temps d'ascension", function()
			local d = Regles.migrer({ meilleureHauteur = 182.7, meilleurTempsAscension = 73.5 }, 15)
			expect(d.meilleureHauteur).to.equal(182)
			expect(d.meilleurTempsAscension).to.equal(73.5)
		end)

		it("écarte une hauteur ou un temps d'ascension abîmés", function()
			expect(Regles.migrer({ meilleureHauteur = -40 }, 15).meilleureHauteur).to.equal(0)
			expect(Regles.migrer({ meilleureHauteur = 0 / 0 }, 15).meilleureHauteur).to.equal(0)
			expect(Regles.migrer({ meilleureHauteur = math.huge }, 15).meilleureHauteur).to.equal(0)
			expect(Regles.migrer({ meilleurTempsAscension = "73" }, 15).meilleurTempsAscension).to.equal(0)
			expect(Regles.migrer({ meilleurTempsAscension = -1 }, 15).meilleurTempsAscension).to.equal(0)
		end)
	end)

	describe("le tuto fini ouvre l'ascension, et « Recommencer » ne la referme pas (tutoFini)", function()
		it("un joueur neuf n'a pas fini le tuto", function()
			expect(Regles.donneesNeuves().tutoFini).to.equal(false)
		end)

		it("un joueur existant arrivé au bout du tuto le reçoit à true", function()
			expect(Regles.migrer({ etape = 15 }, 15).tutoFini).to.equal(true)
			expect(Regles.migrer({ etape = 99 }, 15).tutoFini).to.equal(true) -- étape abîmée, ramenée à 15
		end)

		it("un joueur existant en route le reçoit à false", function()
			expect(Regles.migrer({ etape = 14 }, 15).tutoFini).to.equal(false)
			expect(Regles.migrer({ etape = 0 }, 15).tutoFini).to.equal(false)
			expect(Regles.migrer({}, 15).tutoFini).to.equal(false)
			expect(Regles.migrer(nil, 15).tutoFini).to.equal(false)
		end)

		it("garde tutoFini quand l'étape est repartie à 0 après « Recommencer »", function()
			local d = Regles.migrer({ etape = 0, tutoFini = true }, 15)
			expect(d.tutoFini).to.equal(true)
			expect(d.etape).to.equal(0)
		end)

		it("n'invente pas tutoFini à partir d'une valeur abîmée", function()
			expect(Regles.migrer({ etape = 3, tutoFini = "oui" }, 15).tutoFini).to.equal(false)
			expect(Regles.migrer({ etape = 3, tutoFini = 1 }, 15).tutoFini).to.equal(false)
			expect(Regles.migrer({ etape = 3, tutoFini = {} }, 15).tutoFini).to.equal(false)
		end)

		it("un tutoFini à false ne referme pas l'ascension d'un joueur arrivé au bout", function()
			expect(Regles.migrer({ etape = 15, tutoFini = false }, 15).tutoFini).to.equal(true)
		end)
	end)

	describe("un achat n'est jamais donné deux fois", function()
		it("reconnaît un achat déjà traité", function()
			local achats = {}
			Regles.memoriserAchat(achats, "x", 100)
			expect(Regles.achatDejaTraite(achats, "x")).to.equal(true)
			expect(Regles.achatDejaTraite(achats, "y")).to.equal(false)
		end)
		it("ne garde que les achats les plus récents", function()
			local achats = {}
			for i = 1, 5 do
				Regles.memoriserAchat(achats, tostring(i), 3)
			end
			expect(#achats).to.equal(3)
			expect(achats[1]).to.equal("3")
			expect(achats[3]).to.equal("5")
		end)
	end)

	describe("sauvegardes versionnées : migrer lit `version` et applique les migrations dans l'ordre", function()
		-- Une sauvegarde v1 telle qu'écrite par le jeu avant cette version : tous les champs de Regles.Donnees v1.
		local function sauvegardeV1(): { [string]: any }
			return {
				version = 1,
				etape = 7,
				tutoFini = true,
				meilleurTemps = 251.37,
				aura = 18450,
				achats = { "achat-1", "achat-2" },
				capacites = { course = true, doubleSaut = true, dash = true },
				meilleureHauteur = 214,
				meilleurTempsAscension = 96.4,
			}
		end

		it("une sauvegarde v1 réelle migre sans perdre un seul champ", function()
			local d = Regles.migrer(sauvegardeV1(), 15)
			expect(d.version).to.equal(Regles.VERSION_DONNEES)
			-- Tuto fini : la migration 2 -> 3 le met au pied de la tour (monde 2, checkpoint 0).
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
			expect(d.tutoFini).to.equal(true)
			expect(d.meilleurTemps).to.equal(251.37)
			expect(d.aura).to.equal(18450)
			expect(#d.achats).to.equal(2)
			expect(d.achats[1]).to.equal("achat-1")
			expect(d.achats[2]).to.equal("achat-2")
			expect(d.capacites.course).to.equal(true)
			expect(d.capacites.doubleSaut).to.equal(true)
			expect(d.capacites.dash).to.equal(true)
			expect(d.meilleureHauteur).to.equal(214)
			expect(d.meilleurTempsAscension).to.equal(96.4)
		end)

		it("la migration 1 -> 2 range les records d'une sauvegarde v1 dans la première tour", function()
			local d = Regles.migrer(sauvegardeV1(), 15)
			expect(d.versionTour).to.equal(1)
			expect(next(d.anciensRecordsTour)).never.to.be.ok()
		end)

		it("une sauvegarde sans version (ou abîmée) est lue comme une v1", function()
			local sans = sauvegardeV1()
			sans.version = nil
			expect(Regles.migrer(sans, 15).versionTour).to.equal(1)
			expect(Regles.migrer(sans, 15).aura).to.equal(18450)
			local abimee = sauvegardeV1()
			abimee.version = "deux"
			expect(Regles.migrer(abimee, 15).meilleureHauteur).to.equal(214)
		end)

		it("ne modifie pas la table lue (la migration travaille sur une copie)", function()
			local brutes = sauvegardeV1()
			Regles.migrer(brutes, 15)
			expect(brutes.version).to.equal(1)
			expect(brutes.versionTour).never.to.be.ok()
		end)

		it("relit une sauvegarde déjà à la version actuelle sans rien changer", function()
			local une = Regles.migrer(sauvegardeV1(), 15)
			local deux = Regles.migrer(une, 15)
			expect(deux.version).to.equal(Regles.VERSION_DONNEES)
			expect(deux.versionTour).to.equal(1)
			expect(deux.aura).to.equal(18450)
			expect(deux.meilleureHauteur).to.equal(214)
		end)

		it("un joueur neuf est à la version actuelle, sur la première tour", function()
			local d = Regles.donneesNeuves()
			expect(d.version).to.equal(Regles.VERSION_DONNEES)
			expect(d.versionTour).to.equal(1)
			expect(next(d.anciensRecordsTour)).never.to.be.ok()
		end)

		it("garde les records archivés et écarte ceux qui sont abîmés", function()
			local brutes = sauvegardeV1()
			brutes.version = 2
			brutes.versionTour = 3
			brutes.anciensRecordsTour = {
				["1"] = { meilleureHauteur = 190.6, meilleurTempsAscension = 80 },
				["2"] = { meilleureHauteur = -4, meilleurTempsAscension = 0 / 0 },
				["x"] = "abîmé",
				[7] = { meilleureHauteur = 50, meilleurTempsAscension = 50 },
			}
			local d = Regles.migrer(brutes, 15)
			expect(d.versionTour).to.equal(3)
			expect(d.anciensRecordsTour["1"].meilleureHauteur).to.equal(190)
			expect(d.anciensRecordsTour["1"].meilleurTempsAscension).to.equal(80)
			expect(d.anciensRecordsTour["2"].meilleureHauteur).to.equal(0)
			expect(d.anciensRecordsTour["2"].meilleurTempsAscension).to.equal(0)
			expect(d.anciensRecordsTour["x"]).never.to.be.ok()
			expect((d.anciensRecordsTour :: any)[7]).never.to.be.ok()
		end)

		it("estPlusRecente : une sauvegarde d'une version plus haute que le code est reconnue", function()
			local brutes = sauvegardeV1()
			brutes.version = Regles.VERSION_DONNEES + 1
			expect(Regles.estPlusRecente(brutes)).to.equal(true)
			brutes.version = Regles.VERSION_DONNEES + 0.5
			expect(Regles.estPlusRecente(brutes)).to.equal(true)
		end)

		it("estPlusRecente : version actuelle, ancienne, absente ou abîmée ne le sont pas", function()
			local brutes = sauvegardeV1()
			brutes.version = Regles.VERSION_DONNEES
			expect(Regles.estPlusRecente(brutes)).to.equal(false)
			brutes.version = 1
			expect(Regles.estPlusRecente(brutes)).to.equal(false)
			brutes.version = nil
			expect(Regles.estPlusRecente(brutes)).to.equal(false)
			brutes.version = "99"
			expect(Regles.estPlusRecente(brutes)).to.equal(false)
			brutes.version = 0 / 0
			expect(Regles.estPlusRecente(brutes)).to.equal(false)
			brutes.version = math.huge
			expect(Regles.estPlusRecente(brutes)).to.equal(false)
			expect(Regles.estPlusRecente(nil)).to.equal(false)
			expect(Regles.estPlusRecente("abîmé")).to.equal(false)
			expect(Regles.estPlusRecente(Regles.donneesNeuves())).to.equal(false)
		end)

		it("une version de tour abîmée garde les records (lue comme la première tour)", function()
			local brutes = sauvegardeV1()
			brutes.version = 2
			brutes.versionTour = "1"
			local d = Regles.migrer(brutes, 15)
			expect(d.versionTour).to.equal(1)
			expect(d.meilleureHauteur).to.equal(214)
		end)
	end)

	describe("version de tour : la changer fait repartir les records de tour à vide, sans toucher au reste", function()
		local function joueurDeLaTour1()
			return Regles.migrer({
				version = 1,
				etape = 15,
				tutoFini = true,
				meilleurTemps = 250,
				aura = 9000,
				achats = { "a" },
				capacites = { course = true, dash = true },
				meilleureHauteur = 214,
				meilleurTempsAscension = 96.4,
			}, 15)
		end

		it("version 1 : les records de tour sont conservés tels quels", function()
			local d = joueurDeLaTour1()
			Regles.appliquerVersionTour(d, 1)
			expect(d.versionTour).to.equal(1)
			expect(d.meilleureHauteur).to.equal(214)
			expect(d.meilleurTempsAscension).to.equal(96.4)
			expect(next(d.anciensRecordsTour)).never.to.be.ok()
		end)

		it("version 2 : records de tour vides, le reste intact", function()
			local d = joueurDeLaTour1()
			Regles.appliquerVersionTour(d, 2)
			expect(d.versionTour).to.equal(2)
			expect(d.meilleureHauteur).to.equal(0)
			expect(d.meilleurTempsAscension).to.equal(0)
			-- parcours, aura, capacités : rien ne bouge
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
			expect(d.tutoFini).to.equal(true)
			expect(d.meilleurTemps).to.equal(250)
			expect(d.aura).to.equal(9000)
			expect(d.achats[1]).to.equal("a")
			expect(d.capacites.course).to.equal(true)
			expect(d.capacites.dash).to.equal(true)
		end)

		it("version 2 : les anciens records restent stockés, rangés sous leur version", function()
			local d = joueurDeLaTour1()
			Regles.appliquerVersionTour(d, 2)
			expect(d.anciensRecordsTour["1"].meilleureHauteur).to.equal(214)
			expect(d.anciensRecordsTour["1"].meilleurTempsAscension).to.equal(96.4)
		end)

		it(
			"survit à l'aller-retour par la sauvegarde : relue, la tour 2 garde ses records et l'archive reste",
			function()
				local d = joueurDeLaTour1()
				Regles.appliquerVersionTour(d, 2)
				d.meilleureHauteur = 30 -- un premier record sur la nouvelle tour
				local relue = Regles.migrer(d, 15)
				Regles.appliquerVersionTour(relue, 2)
				expect(relue.meilleureHauteur).to.equal(30)
				expect(relue.anciensRecordsTour["1"].meilleureHauteur).to.equal(214)
			end
		)

		it("profil d'une tour plus récente que le serveur : rien n'est archivé ni remis à zéro", function()
			local d = joueurDeLaTour1()
			d.versionTour = 3
			d.meilleureHauteur = 120
			d.meilleurTempsAscension = 70
			d.anciensRecordsTour["2"] = { meilleureHauteur = 300, meilleurTempsAscension = 60 }
			Regles.appliquerVersionTour(d, 2) -- ancien serveur pendant un déploiement
			expect(d.versionTour).to.equal(3)
			expect(d.meilleureHauteur).to.equal(120)
			expect(d.meilleurTempsAscension).to.equal(70)
			expect(d.anciensRecordsTour["2"].meilleureHauteur).to.equal(300)
			expect(d.anciensRecordsTour["2"].meilleurTempsAscension).to.equal(60)
			expect(d.anciensRecordsTour["3"]).never.to.be.ok()
		end)

		it(
			"une archive déjà présente est fusionnée (plus grande hauteur, meilleur temps), jamais écrasée",
			function()
				local d = joueurDeLaTour1() -- 214 studs, 96.4 s
				d.anciensRecordsTour["1"] = { meilleureHauteur = 250, meilleurTempsAscension = 120 }
				Regles.appliquerVersionTour(d, 2)
				expect(d.anciensRecordsTour["1"].meilleureHauteur).to.equal(250)
				expect(d.anciensRecordsTour["1"].meilleurTempsAscension).to.equal(96.4)

				local e = joueurDeLaTour1()
				e.meilleurTempsAscension = 0 -- jamais arrivé au sommet sur ce profil
				e.anciensRecordsTour["1"] = { meilleureHauteur = 100, meilleurTempsAscension = 80 }
				Regles.appliquerVersionTour(e, 2)
				expect(e.anciensRecordsTour["1"].meilleureHauteur).to.equal(214)
				expect(e.anciensRecordsTour["1"].meilleurTempsAscension).to.equal(80)

				local f = joueurDeLaTour1()
				f.anciensRecordsTour["1"] = { meilleureHauteur = 50, meilleurTempsAscension = 0 }
				Regles.appliquerVersionTour(f, 2)
				expect(f.anciensRecordsTour["1"].meilleureHauteur).to.equal(214)
				expect(f.anciensRecordsTour["1"].meilleurTempsAscension).to.equal(96.4)
			end
		)

		it("version de tour abîmée dans la sauvegarde : records archivés sous la tour 1, pas perdus", function()
			for _, abimee in { "deux", -1, 0, 1.5, 0 / 0 } do
				local brutes = {
					version = 2,
					etape = 3,
					meilleureHauteur = 214,
					meilleurTempsAscension = 96.4,
					versionTour = abimee,
				}
				local d = Regles.migrer(brutes, 15)
				Regles.appliquerVersionTour(d, 2)
				expect(d.versionTour).to.equal(2)
				expect(d.meilleureHauteur).to.equal(0)
				expect(d.anciensRecordsTour["1"].meilleureHauteur).to.equal(214)
				expect(d.anciensRecordsTour["1"].meilleurTempsAscension).to.equal(96.4)
			end
		end)

		it("un joueur sans record de tour n'archive rien", function()
			local d = Regles.donneesNeuves()
			Regles.appliquerVersionTour(d, 2)
			expect(d.versionTour).to.equal(2)
			expect(next(d.anciensRecordsTour)).never.to.be.ok()
		end)
	end)

	-- Sauvegarde v3 (spec 2026-12-14-agrandissement-vague1, docs/contrats-mondes.md) : le monde atteint, l'étape dans ce
	-- monde, les records par monde. Changement irréversible pour les joueurs : chaque cas de la migration est ici.
	describe("sauvegarde v3 : migration v2 -> v3 (mondes à la suite)", function()
		-- Une sauvegarde v2 telle qu'écrite par le jeu d'avant les mondes : tous les champs de Regles.Donnees v2.
		local function sauvegardeV2(champs: { [string]: any }?): { [string]: any }
			local brutes: { [string]: any } = {
				version = 2,
				etape = 9,
				tutoFini = false,
				meilleurTemps = 251.37,
				aura = 18450,
				achats = { "achat-1", "achat-2", "achat-3" },
				capacites = { course = true, doubleSaut = true },
				meilleureHauteur = 214,
				meilleurTempsAscension = 96.4,
				versionTour = 1,
				anciensRecordsTour = { ["0"] = { meilleureHauteur = 12, meilleurTempsAscension = 300 } },
			}
			for cle, valeur in champs or {} do
				brutes[cle] = valeur
			end
			return brutes
		end

		-- Tout ce qu'une v2 portait, hors `etape` (qui change de sens) : rien ne doit manquer après la migration.
		local function verifierChampsV2(d: any)
			expect(d.meilleurTemps).to.equal(251.37)
			expect(d.aura).to.equal(18450)
			expect(#d.achats).to.equal(3)
			expect(d.achats[1]).to.equal("achat-1")
			expect(d.achats[2]).to.equal("achat-2")
			expect(d.achats[3]).to.equal("achat-3")
			expect(d.capacites.course).to.equal(true)
			expect(d.capacites.doubleSaut).to.equal(true)
			expect(d.capacites.dash).never.to.be.ok()
			expect(d.meilleureHauteur).to.equal(214)
			expect(d.meilleurTempsAscension).to.equal(96.4)
			expect(d.versionTour).to.equal(1)
			expect(d.anciensRecordsTour["0"].meilleureHauteur).to.equal(12)
			expect(d.anciensRecordsTour["0"].meilleurTempsAscension).to.equal(300)
		end

		it(
			"une sauvegarde v2 arrive à la version actuelle : un ancien serveur refuse la sauvegarde migrée",
			function()
				expect(Regles.migrer(sauvegardeV2(), 15).version).to.equal(Regles.VERSION_DONNEES)
				-- Le mécanisme existant : un serveur refuse toute sauvegarde de version plus haute que la sienne.
				expect(Regles.estPlusRecente({ version = Regles.VERSION_DONNEES + 1 })).to.equal(true)
				expect(Regles.estPlusRecente({ version = Regles.VERSION_DONNEES })).to.equal(false)
			end
		)

		it("un joueur neuf est dans le tuto, au départ, sans record de monde", function()
			local d = Regles.donneesNeuves()
			expect(d.monde).to.equal("tuto")
			expect(d.etape).to.equal(0)
			expect(next(d.recordsMondes)).never.to.be.ok()
		end)

		it("un joueur du tuto garde son étape (monde tuto) et tous ses champs", function()
			local d = Regles.migrer(sauvegardeV2(), 15)
			expect(d.monde).to.equal("tuto")
			expect(d.etape).to.equal(9)
			expect(d.tutoFini).to.equal(false)
			expect(next(d.recordsMondes)).never.to.be.ok()
			verifierChampsV2(d)
		end)

		it("un joueur du tuto au départ reste au départ du tuto", function()
			local d = Regles.migrer(sauvegardeV2({ etape = 0 }), 15)
			expect(d.monde).to.equal("tuto")
			expect(d.etape).to.equal(0)
		end)

		it("un joueur au dernier checkpoint avant l'arrivée reste dans le tuto", function()
			local d = Regles.migrer(sauvegardeV2({ etape = 14 }), 15)
			expect(d.monde).to.equal("tuto")
			expect(d.etape).to.equal(14)
		end)

		it("tuto fini : pied de la tour (monde tour, checkpoint 0), sans rien perdre", function()
			local d = Regles.migrer(sauvegardeV2({ etape = 15, tutoFini = true }), 15)
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
			expect(d.tutoFini).to.equal(true)
			verifierChampsV2(d)
		end)

		it("tuto fini puis « Recommencer » (il rejouait le tuto) : pied de la tour aussi", function()
			local d = Regles.migrer(sauvegardeV2({ etape = 4, tutoFini = true }), 15)
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
			expect(d.tutoFini).to.equal(true)
		end)

		it("arrivée du tuto sans le champ tutoFini (sauvegarde d'avant le champ) : pied de la tour", function()
			local brutes = sauvegardeV2({ etape = 15 })
			brutes.tutoFini = nil
			local d = Regles.migrer(brutes, 15)
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
			expect(d.tutoFini).to.equal(true)
		end)

		it("un tutoFini abîmé ne fait pas passer à la tour", function()
			for _, abime in { "oui", 1, {} } do
				local d = Regles.migrer(sauvegardeV2({ etape = 3, tutoFini = abime }), 15)
				expect(d.monde).to.equal("tuto")
				expect(d.etape).to.equal(3)
				expect(d.tutoFini).to.equal(false)
			end
		end)

		it("une étape abîmée d'un joueur du tuto revient au départ du tuto", function()
			for _, abimee in { 0 / 0, "7", -3, {} } do
				local d = Regles.migrer(sauvegardeV2({ etape = abimee }), 15)
				expect(d.monde).to.equal("tuto")
				expect(d.etape).to.equal(0)
			end
			expect(Regles.migrer(sauvegardeV2({ etape = 6.7 }), 15).etape).to.equal(6)
		end)

		it("une sauvegarde v1 passe aussi par 1 -> 2 -> 3", function()
			local enRoute = Regles.migrer({ version = 1, etape = 7, aura = 10 }, 15)
			expect(enRoute.monde).to.equal("tuto")
			expect(enRoute.etape).to.equal(7)
			expect(enRoute.versionTour).to.equal(1)
			local fini = Regles.migrer({ version = 1, etape = 2, tutoFini = true, aura = 10 }, 15)
			expect(fini.monde).to.equal("tour")
			expect(fini.etape).to.equal(0)
			expect(fini.aura).to.equal(10)
		end)

		it("ne modifie pas la table lue (la migration travaille sur une copie)", function()
			local brutes = sauvegardeV2({ etape = 15, tutoFini = true })
			Regles.migrer(brutes, 15)
			expect(brutes.version).to.equal(2)
			expect(brutes.etape).to.equal(15)
			expect(brutes.monde).never.to.be.ok()
			expect(brutes.recordsMondes).never.to.be.ok()
		end)

		it("relire une sauvegarde déjà migrée ne change rien (aller-retour par ProfileStore)", function()
			for _, champs in { {}, { etape = 15, tutoFini = true } } do
				local une = Regles.migrer(sauvegardeV2(champs), 15)
				local deux = Regles.migrer(une, 15)
				expect(deux.monde).to.equal(une.monde)
				expect(deux.etape).to.equal(une.etape)
				expect(deux.tutoFini).to.equal(une.tutoFini)
				verifierChampsV2(deux)
			end
		end)

		it("chargement complet (migration puis tour 2) : records de la tour 1 archivés, le reste intact", function()
			local Reglages = require(ReplicatedStorage.Partage.Reglages)
			expect(Reglages.VERSION_TOUR).to.equal(2)
			local d = Regles.migrer(sauvegardeV2({ etape = 15, tutoFini = true }), 15)
			Regles.appliquerVersionTour(d, Reglages.VERSION_TOUR)
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
			expect(d.versionTour).to.equal(2)
			expect(d.meilleureHauteur).to.equal(0)
			expect(d.meilleurTempsAscension).to.equal(0)
			expect(d.anciensRecordsTour["1"].meilleureHauteur).to.equal(214)
			expect(d.anciensRecordsTour["1"].meilleurTempsAscension).to.equal(96.4)
			expect(d.anciensRecordsTour["0"].meilleureHauteur).to.equal(12)
			expect(d.meilleurTemps).to.equal(251.37)
			expect(d.aura).to.equal(18450)
			expect(#d.achats).to.equal(3)
			expect(d.capacites.doubleSaut).to.equal(true)
		end)
	end)

	describe("sauvegarde v3 : lecture des champs des mondes", function()
		local function v3(champs: { [string]: any }): { [string]: any }
			local brutes: { [string]: any } = { version = 3, etape = 0, tutoFini = true, monde = "tuto", aura = 5 }
			for cle, valeur in champs do
				brutes[cle] = valeur
			end
			return brutes
		end

		it("garde le monde et l'étape d'un joueur des mondes suivants", function()
			local d = Regles.migrer(v3({ monde = "ciel", etape = 5 }), 15)
			expect(d.monde).to.equal("ciel")
			expect(d.etape).to.equal(5)
			expect(d.aura).to.equal(5)
		end)

		it("un joueur au-delà du tuto a forcément fini le tuto", function()
			local d = Regles.migrer(v3({ monde = "usine", etape = 3, tutoFini = false }), 15)
			expect(d.tutoFini).to.equal(true)
		end)

		it("l'étape est bornée par les checkpoints de son monde", function()
			expect(Regles.migrer(v3({ monde = "ciel", etape = -2 }), 15).etape).to.equal(0)
			expect(Regles.migrer(v3({ monde = "tour", etape = 2.9 }), 15).etape).to.equal(2)
			expect(Regles.migrer(v3({ monde = "ciel", etape = 0 / 0 }), 15).etape).to.equal(0)
		end)

		it(
			"sauvegardé à l'arrivée d'un monde (serveur arrêté pendant la transition) : départ du monde suivant",
			function()
				local tuto = Regles.migrer(v3({ monde = "tuto", etape = 15 }), 15)
				expect(tuto.monde).to.equal("tour")
				expect(tuto.etape).to.equal(0)
				local tour = Regles.migrer(v3({ monde = "tour", etape = 6 }), 15)
				expect(tour.monde).to.equal("ciel")
				expect(tour.etape).to.equal(0)
				local ciel = Regles.migrer(v3({ monde = "ciel", etape = 12 }), 15)
				expect(ciel.monde).to.equal("usine")
				expect(ciel.etape).to.equal(0)
			end
		)

		it(
			"une sauvegarde à la version actuelle dont le monde est un nom inconnu vient d'un serveur plus récent : jamais migrée ni réécrite",
			function()
				-- Un monde ajouté par un serveur plus récent : le redéduire renverrait le joueur au pied de la tour et la
				-- sauvegarde suivante écraserait sa progression. Donnees.luau ne touche pas une sauvegarde plus récente.
				local function actuelle(monde: string)
					return v3({ version = Regles.VERSION_DONNEES, monde = monde, etape = 5 })
				end
				for _, nom in { "lune", "inconnu", "" } do
					expect(Regles.estPlusRecente(actuelle(nom))).to.equal(true)
				end
				for _, connu in { "tuto", "tour", "ciel", "usine", "jungle", "glace", "volcan" } do
					expect(Regles.estPlusRecente(actuelle(connu))).to.equal(false)
				end
			end
		)

		it(
			"un monde abîmé (pas une chaîne) est redéduit comme à la migration (tuto fini : pied de la tour)",
			function()
				expect(Regles.estPlusRecente(v3({ monde = 42 }))).to.equal(false)
				for _, abime in { 42, {}, true } :: { any } do
					local fini = Regles.migrer(v3({ monde = abime, etape = 5, tutoFini = true }), 15)
					expect(fini.monde).to.equal("tour")
					expect(fini.etape).to.equal(0)
					local enRoute = Regles.migrer(v3({ monde = abime, etape = 5, tutoFini = false }), 15)
					expect(enRoute.monde).to.equal("tuto")
					expect(enRoute.etape).to.equal(5)
				end
			end
		)

		it("garde les records des mondes et écarte ceux qui sont abîmés", function()
			local d = Regles.migrer(
				v3({
					version = Regles.VERSION_DONNEES,
					recordsMondes = {
						ciel = 412.5,
						usine = 0 / 0,
						glace = 300,
						lune = 250, -- monde pas encore connu de ce code : gardé, rien ne se perd
						autre = -4,
						infini = math.huge,
						texte = "300",
						[3] = 200,
					},
				}),
				15
			)
			expect(d.recordsMondes.ciel).to.equal(412.5)
			expect(d.recordsMondes.glace).to.equal(300)
			expect(d.recordsMondes.lune).to.equal(250)
			expect(d.recordsMondes.usine).never.to.be.ok()
			expect(d.recordsMondes.autre).never.to.be.ok()
			expect(d.recordsMondes.infini).never.to.be.ok()
			expect(d.recordsMondes.texte).never.to.be.ok()
			expect((d.recordsMondes :: any)[3]).never.to.be.ok()
			expect(next(Regles.migrer(v3({ recordsMondes = "abîmé" }), 15).recordsMondes)).never.to.be.ok()
		end)
	end)

	-- Sauvegarde v4 (spec 2026-12-15-agrandissement-vague2, critère 9) : Ciel et Usine doublés, mondes 5 à 7.
	describe("sauvegarde v4 : migration v3 -> v4 (mondes doublés, Jungle, Glace, Volcan)", function()
		local function v3(champs: { [string]: any }): { [string]: any }
			local brutes: { [string]: any } = {
				version = 3,
				monde = "ciel",
				etape = 7,
				tutoFini = true,
				meilleurTemps = 251.37,
				aura = 18450,
				achats = { "a1", "a2" },
				capacites = { course = true, doubleSaut = true, dash = true },
				meilleureHauteur = 180,
				meilleurTempsAscension = 88.5,
				versionTour = 2,
				anciensRecordsTour = { ["1"] = { meilleureHauteur = 214, meilleurTempsAscension = 96.4 } },
				recordsMondes = { ciel = 412.5, usine = 530.25 },
			}
			for cle, valeur in champs do
				brutes[cle] = valeur
			end
			return brutes
		end

		it("la version du schéma est 4 : un ancien serveur (v3) refuse une sauvegarde v4", function()
			expect(Regles.VERSION_DONNEES).to.equal(4)
			expect(Regles.donneesNeuves().version).to.equal(4)
			expect(Regles.migrer(v3({}), 15).version).to.equal(4)
			expect(Regles.estPlusRecente({ version = 5 })).to.equal(true)
			expect(Regles.estPlusRecente({ version = 4 })).to.equal(false)
		end)

		it("un joueur au checkpoint 7 du Ciel réapparaît au checkpoint 7 du nouveau Ciel", function()
			local d = Regles.migrer(v3({ monde = "ciel", etape = 7 }), 15)
			expect(d.monde).to.equal("ciel")
			expect(d.etape).to.equal(7)
		end)

		it("progression gardée : monde et checkpoint de chaque monde avant l'ancienne arrivée", function()
			for _, cas in
				{ { "tuto", 9 }, { "tour", 3 }, { "ciel", 0 }, { "ciel", 11 }, { "usine", 0 }, { "usine", 11 } }
			do
				local d = Regles.migrer(v3({ monde = cas[1], etape = cas[2], tutoFini = cas[1] ~= "tuto" }), 15)
				expect(d.monde).to.equal(cas[1])
				expect(d.etape).to.equal(cas[2])
			end
		end)

		it("un joueur à l'Usine terminée (ancienne arrivée, checkpoint 12) débloque la Jungle", function()
			local d = Regles.migrer(v3({ monde = "usine", etape = 12 }), 15)
			expect(d.monde).to.equal("jungle")
			expect(d.etape).to.equal(0)
			expect(d.tutoFini).to.equal(true)
		end)

		it("un joueur sauvegardé à l'ancienne arrivée du Ciel passe au départ de l'Usine", function()
			local d = Regles.migrer(v3({ monde = "ciel", etape = 12 }), 15)
			expect(d.monde).to.equal("usine")
			expect(d.etape).to.equal(0)
		end)

		it("les records perso de Ciel et Usine sont remis à zéro, les autres gardés", function()
			local d = Regles.migrer(v3({ recordsMondes = { ciel = 412.5, usine = 530.25, lune = 99 } }), 15)
			expect(Regles.recordMonde(d, "ciel")).to.equal(0)
			expect(Regles.recordMonde(d, "usine")).to.equal(0)
			expect(d.recordsMondes.lune).to.equal(99)
			expect(Regles.recordMonde(d, "tuto")).to.equal(251.37)
			expect(Regles.recordMonde(d, "tour")).to.equal(88.5)
		end)

		it("rien d'autre ne bouge : aura, achats, capacités, records de tour", function()
			local d = Regles.migrer(v3({}), 15)
			expect(d.aura).to.equal(18450)
			expect(#d.achats).to.equal(2)
			expect(d.capacites.course and d.capacites.doubleSaut and d.capacites.dash).to.equal(true)
			expect(d.meilleureHauteur).to.equal(180)
			expect(d.versionTour).to.equal(2)
			expect(d.anciensRecordsTour["1"].meilleurTempsAscension).to.equal(96.4)
			expect(d.tutoFini).to.equal(true)
		end)

		it("ne modifie pas la table lue, ni ses records (la migration travaille sur une copie)", function()
			local brutes = v3({ monde = "usine", etape = 12 })
			Regles.migrer(brutes, 15)
			expect(brutes.version).to.equal(3)
			expect(brutes.monde).to.equal("usine")
			expect(brutes.etape).to.equal(12)
			expect(brutes.recordsMondes.ciel).to.equal(412.5)
		end)

		it("relire une sauvegarde v4 ne change rien : les records de Ciel et Usine du nouveau monde restent", function()
			local une = Regles.migrer(v3({}), 15)
			Regles.noterRecord(une, "ciel", 700)
			local deux = Regles.migrer(une, 15)
			expect(deux.monde).to.equal("ciel")
			expect(deux.etape).to.equal(7)
			expect(Regles.recordMonde(deux, "ciel")).to.equal(700)
		end)

		it("une étape ou des records abîmés ne cassent pas la migration", function()
			expect(Regles.migrer(v3({ monde = "usine", etape = 0 / 0 }), 15).monde).to.equal("usine")
			expect(Regles.migrer(v3({ monde = "usine", etape = "12" }), 15).monde).to.equal("usine")
			expect(next(Regles.migrer(v3({ recordsMondes = "abîmé" }), 15).recordsMondes)).never.to.be.ok()
		end)
	end)

	describe("passage au monde suivant", function()
		local function joueur(monde: string, etape: number)
			local d = Regles.donneesNeuves()
			d.monde = monde
			d.etape = etape
			d.aura = 777
			return d
		end

		it("à l'arrivée du tuto, le joueur passe au pied de la tour (checkpoint 0 de la tour)", function()
			local d = joueur("tuto", 15)
			local entre = Regles.avancerSiArrivee(d)
			expect((entre :: any).id).to.equal("tour")
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
			expect(d.tutoFini).to.equal(true)
			expect(d.aura).to.equal(777)
		end)

		it("au sommet de la tour, le joueur passe au départ du Ciel, puis de l'Usine", function()
			local d = joueur("tour", 6)
			expect((Regles.avancerSiArrivee(d) :: any).id).to.equal("ciel")
			expect(d.etape).to.equal(0)
			d.etape = 24
			expect((Regles.avancerSiArrivee(d) :: any).id).to.equal("usine")
			expect(d.monde).to.equal("usine")
			expect(d.etape).to.equal(0)
		end)

		it("puis Jungle, Glace et Volcan, dans cet ordre (critère 4)", function()
			local d = joueur("usine", 24)
			for _, id in { "jungle", "glace", "volcan" } do
				expect((Regles.avancerSiArrivee(d) :: any).id).to.equal(id)
				expect(d.etape).to.equal(0)
				d.etape = 24
			end
		end)

		it("le dernier monde (Volcan) n'a pas de suivant : le joueur reste à l'arrivée", function()
			local d = joueur("volcan", 24)
			expect(Regles.avancerSiArrivee(d)).never.to.be.ok()
			expect(d.monde).to.equal("volcan")
			expect(d.etape).to.equal(24)
		end)

		it("l'ancienne arrivée de Ciel (checkpoint 12) n'est plus une arrivée", function()
			local d = joueur("ciel", 12)
			expect(Regles.avancerSiArrivee(d)).never.to.be.ok()
			expect(d.monde).to.equal("ciel")
		end)

		it("pas à l'arrivée : rien ne bouge", function()
			local d = joueur("ciel", 11)
			expect(Regles.avancerSiArrivee(d)).never.to.be.ok()
			expect(d.monde).to.equal("ciel")
			expect(d.etape).to.equal(11)
		end)

		it("le monde d'un joueur est lu dans la liste ; abîmé, c'est le premier", function()
			expect(Regles.monde(joueur("ciel", 0)).id).to.equal("ciel")
			expect(Regles.monde(joueur("abîmé", 0)).id).to.equal("tuto")
		end)
	end)

	describe("« Recommencer » ramène au checkpoint 0 du monde en cours, mondes franchis acquis", function()
		local function joueurAvance(monde: string, etape: number)
			local d = Regles.donneesNeuves()
			d.monde = monde
			d.etape = etape
			d.tutoFini = monde ~= "tuto"
			d.aura = 12345
			d.meilleurTemps = 250
			d.meilleureHauteur = 190
			d.meilleurTempsAscension = 95
			d.recordsMondes = { ciel = 400 }
			d.capacites = { course = true, doubleSaut = true }
			return d
		end

		it("dans le Ciel : départ du Ciel, et rien d'autre ne bouge", function()
			local d = joueurAvance("ciel", 7)
			Regles.recommencer(d)
			expect(d.monde).to.equal("ciel")
			expect(d.etape).to.equal(0)
			expect(d.tutoFini).to.equal(true)
			expect(d.aura).to.equal(12345)
			expect(d.meilleurTemps).to.equal(250)
			expect(d.meilleureHauteur).to.equal(190)
			expect(d.meilleurTempsAscension).to.equal(95)
			expect(d.recordsMondes.ciel).to.equal(400)
			expect(d.capacites.doubleSaut).to.equal(true)
		end)

		it("dans la tour : retour au pied de la tour, pas au tuto", function()
			local d = joueurAvance("tour", 4)
			Regles.recommencer(d)
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
		end)

		it("dans le tuto : départ du tuto", function()
			local d = joueurAvance("tuto", 7)
			Regles.recommencer(d)
			expect(d.monde).to.equal("tuto")
			expect(d.etape).to.equal(0)
			expect(d.tutoFini).to.equal(false)
		end)

		it("à l'arrivée d'un monde (pendant la transition) : c'est le monde suivant qui recommence", function()
			local d = joueurAvance("tuto", 15)
			Regles.recommencer(d)
			expect(d.monde).to.equal("tour")
			expect(d.etape).to.equal(0)
		end)

		it("à l'arrivée du dernier monde : départ de ce monde", function()
			local d = joueurAvance("volcan", 24)
			Regles.recommencer(d)
			expect(d.monde).to.equal("volcan")
			expect(d.etape).to.equal(0)
		end)
	end)

	describe("records et classements par monde", function()
		it("le tuto garde meilleurTemps, la tour meilleurTempsAscension, les suivants recordsMondes", function()
			local d = Regles.donneesNeuves()
			d.meilleurTemps = 250
			d.meilleurTempsAscension = 95
			d.recordsMondes.ciel = 400
			expect(Regles.recordMonde(d, "tuto")).to.equal(250)
			expect(Regles.recordMonde(d, "tour")).to.equal(95)
			expect(Regles.recordMonde(d, "ciel")).to.equal(400)
			expect(Regles.recordMonde(d, "usine")).to.equal(0)
		end)

		it("noter un record ne touche que le monde concerné", function()
			local d = Regles.donneesNeuves()
			Regles.noterRecord(d, "ciel", 380)
			expect(d.recordsMondes.ciel).to.equal(380)
			expect(d.meilleurTemps).to.equal(0)
			expect(d.meilleurTempsAscension).to.equal(0)
			Regles.noterRecord(d, "tuto", 200)
			Regles.noterRecord(d, "tour", 90)
			expect(d.meilleurTemps).to.equal(200)
			expect(d.meilleurTempsAscension).to.equal(90)
			expect(d.recordsMondes.tuto).never.to.be.ok()
			expect(d.recordsMondes.tour).never.to.be.ok()
			expect(d.recordsMondes.ciel).to.equal(380)
		end)

		it(
			"Ciel et Usine ont de nouveaux classements (_v2), les autres mondes leur premier (_v1) (critère 10)",
			function()
				expect(Regles.nomClassementMonde("ciel")).to.equal("TempsMonde_ciel_v2")
				expect(Regles.nomClassementMonde("usine")).to.equal("TempsMonde_usine_v2")
				expect(Regles.nomClassementMonde("jungle")).to.equal("TempsMonde_jungle_v1")
				expect(Regles.nomClassementMonde("glace")).to.equal("TempsMonde_glace_v1")
				expect(Regles.nomClassementMonde("volcan")).to.equal("TempsMonde_volcan_v1")
			end
		)

		it("temps minimal classable : celui du tuto, celui de la tour, celui des nouveaux mondes", function()
			local reglages = {
				TEMPS_MIN_CLASSABLE = 45,
				ASCENSION_TEMPS_MIN_CLASSABLE = 15,
				MONDE_TEMPS_MIN_CLASSABLE = { ciel = 39, usine = 42 },
			}
			expect(Regles.tempsMinClassable("tuto", reglages)).to.equal(45)
			expect(Regles.tempsMinClassable("tour", reglages)).to.equal(15)
			expect(Regles.tempsMinClassable("ciel", reglages)).to.equal(39)
			expect(Regles.tempsMinClassable("usine", reglages)).to.equal(42)
		end)

		it("un monde sans plancher n'est jamais classé (outils/tests/verifier-planchers.luau l'exige)", function()
			local reglages =
				{ TEMPS_MIN_CLASSABLE = 45, ASCENSION_TEMPS_MIN_CLASSABLE = 15, MONDE_TEMPS_MIN_CLASSABLE = {} }
			expect(Regles.tempsMinClassable("lune", reglages)).to.equal(math.huge)
		end)

		it("le plancher d'un monde : la longueur au plus court entre ses checkpoints, à la vitesse plafond", function()
			-- 3 checkpoints alignés tous les 100 studs, dalles de 10 × 10 (rayon 7,07) : 100 - 2 × 7,07 - 4 (largeur du
			-- personnage) = 81,86 studs par écart, à 60 studs/s.
			local cp = function(x: number)
				return { x = x, z = 0, tailleX = 10, tailleZ = 10 }
			end
			local t = Regles.plancherMonde({ cp(0), cp(100), cp(200) }, 60)
			expect(math.abs(t - 2 * (100 - 2 * math.sqrt(50) - 4) / 60) < 1e-6).to.equal(true)
			-- Deux dalles qui se touchent : aucun écart négatif.
			expect(Regles.plancherMonde({ cp(0), cp(5) }, 60)).to.equal(0)
		end)

		it(
			"chaque monde après la tour a son plancher (calé sur sa carte par outils/tests/verifier-planchers)",
			function()
				local Reglages = require(ReplicatedStorage.Partage.Reglages)
				for _, id in { "ciel", "usine" } do
					local plancher = Reglages.MONDE_TEMPS_MIN_CLASSABLE[id]
					expect(type(plancher)).to.equal("number")
					expect(plancher > 20).to.equal(true)
				end
			end
		)

		it("une alerte de la surveillance rend la course non classable, dans tous les mondes", function()
			local course = Regles.nouvelleCourse(0)
			expect(course.suspect).to.equal(false)
			course.suspect = true
			expect(Regles.estClassable(course, 600, 60)).to.equal(false)
			expect(Regles.courseReprise(0).suspect).to.equal(false)
		end)

		it("une alerte ne suit pas le joueur dans le monde suivant (une course neuve, un chrono neuf)", function()
			local ancienne = Regles.nouvelleCourse(0)
			ancienne.suspect = true
			expect(Regles.courseSuivante(ancienne, 500).suspect).to.equal(false)
		end)

		it(
			"record classable d'un monde : du checkpoint 0 au dernier, sans « Passer l'étape » ni vol ni reprise",
			function()
				local course = Regles.nouvelleCourse(0)
				expect(Regles.estClassable(course, 120, 60)).to.equal(true)
				course.passages = 1
				expect(Regles.estClassable(course, 120, 60)).to.equal(false)
				local volee = Regles.nouvelleCourse(0)
				volee.vol = true
				expect(Regles.estClassable(volee, 120, 60)).to.equal(false)
				expect(Regles.estClassable(Regles.courseReprise(0), 120, 60)).to.equal(false)
			end
		)
	end)

	describe("« Passer l'étape » par monde (règle à confirmer : pas dans la tour)", function()
		local function joueur(monde: string, etape: number)
			local d = Regles.donneesNeuves()
			d.monde = monde
			d.etape = etape
			return d
		end

		it("passe à l'étape suivante du monde en cours (tuto, Ciel, Usine)", function()
			expect(Regles.peutPasserEtape(joueur("tuto", 0))).to.equal(true)
			expect(Regles.peutPasserEtape(joueur("tuto", 14))).to.equal(true)
			expect(Regles.peutPasserEtape(joueur("ciel", 23))).to.equal(true)
			expect(Regles.peutPasserEtape(joueur("usine", 3))).to.equal(true)
		end)

		it("rien à passer à l'arrivée d'un monde", function()
			expect(Regles.peutPasserEtape(joueur("tuto", 15))).to.equal(false)
			expect(Regles.peutPasserEtape(joueur("ciel", 24))).to.equal(false)
			expect(Regles.peutPasserEtape(joueur("usine", 24))).to.equal(false)
			expect(Regles.peutPasserEtape(joueur("volcan", 24))).to.equal(false)
		end)

		it("jamais dans la tour : on y monte par ses propres moyens", function()
			for etape = 0, 6 do
				expect(Regles.peutPasserEtape(joueur("tour", etape))).to.equal(false)
			end
		end)
	end)

	describe("course du monde suivant", function()
		it("un monde nouveau a son propre chrono, parti au moment où on y entre", function()
			local ancienne = Regles.nouvelleCourse(10)
			ancienne.passages = 2
			ancienne.chutes = 4
			ancienne.serie = 3
			local course = Regles.courseSuivante(ancienne, 500)
			expect(course.debut).to.equal(500)
			expect(course.passages).to.equal(0)
			expect(course.chutes).to.equal(0)
			expect(course.serie).to.equal(0)
			expect(course.reprise).to.equal(false)
			expect(course.vol).to.equal(false)
		end)

		it("un vol suit le joueur jusqu'à « Recommencer », même dans le monde suivant", function()
			local ancienne = Regles.nouvelleCourse(10)
			ancienne.vol = true
			expect(Regles.courseSuivante(ancienne, 500).vol).to.equal(true)
			expect(Regles.courseSuivante(nil, 500).vol).to.equal(false)
		end)
	end)

	describe("achat « Passer l'étape » (ProcessReceipt)", function()
		local function essai(passe: boolean, sauve: boolean, deja: { string }?)
			local d = Regles.donneesNeuves()
			d.achats = deja or {}
			local appels = { passer = 0, sauver = 0 }
			local decision = Regles.traiterAchat(d, "achat-1", 100, function()
				appels.passer += 1
				return passe
			end, function()
				appels.sauver += 1
				return sauve
			end)
			return decision, d, appels
		end

		it("étape donnée et sauvegardée : achat accordé et mémorisé", function()
			local decision, d = essai(true, true)
			expect(decision).to.equal("accorde")
			expect(Regles.achatDejaTraite(d.achats, "achat-1")).to.equal(true)
		end)

		it(
			"aucune étape à passer (tour, arrivée, pas chargé) : pas accordé, pas mémorisé, rien de sauvé",
			function()
				local decision, d, appels = essai(false, true)
				expect(decision).to.equal("plusTard")
				expect(Regles.achatDejaTraite(d.achats, "achat-1")).to.equal(false)
				expect(appels.sauver).to.equal(0)
			end
		)

		it("sauvegarde ratée : pas accordé (Roblox redemandera)", function()
			local decision = essai(true, false)
			expect(decision).to.equal("plusTard")
		end)

		it("achat déjà traité : accordé sans redonner l'étape", function()
			local decision, _, appels = essai(true, true, { "achat-1" })
			expect(decision).to.equal("accorde")
			expect(appels.passer).to.equal(0)
			-- Déjà donné mais pas encore sauvegardé (sauvegarde ratée au premier essai) : on attend qu'elle passe.
			expect((essai(true, false, { "achat-1" }))).to.equal("plusTard")
		end)
	end)

	describe("transition vers le monde suivant", function()
		-- Un joueur en pleine forme au bout de l'attente : tout est réuni pour le placer.
		local function etat(modif: { [string]: boolean }?): Regles.EtatTransition
			local e: { [string]: boolean } = {
				enLigne = true,
				personnageIdentique = true,
				vivant = true,
				racinePresente = true,
			}
			for cle, valeur in modif or {} do
				e[cle] = valeur
			end
			return e :: any
		end

		it("place le joueur au départ du monde suivant quand rien n'a changé pendant l'attente", function()
			expect(Regles.transitionDoitPlacer(etat())).to.equal(true)
		end)

		it("ne place pas un joueur parti pendant l'attente", function()
			expect(Regles.transitionDoitPlacer(etat({ enLigne = false }))).to.equal(false)
		end)

		it("ne place pas un personnage remplacé (sa réapparition l'a déjà fait passer)", function()
			expect(Regles.transitionDoitPlacer(etat({ personnageIdentique = false }))).to.equal(false)
		end)

		it("ne place pas un joueur mort pendant le fondu : sa réapparition le fera passer", function()
			expect(Regles.transitionDoitPlacer(etat({ vivant = false }))).to.equal(false)
		end)

		it("ne place pas un personnage sans racine (le placement attendrait la racine)", function()
			expect(Regles.transitionDoitPlacer(etat({ racinePresente = false }))).to.equal(false)
		end)

		it("le délai de transition entre mondes est un réglage positif et court", function()
			local Reglages = require(ReplicatedStorage.Partage.Reglages)
			expect(type(Reglages.TRANSITION_MONDE)).to.equal("number")
			expect(Reglages.TRANSITION_MONDE > 0 and Reglages.TRANSITION_MONDE <= 5).to.equal(true)
			expect(Reglages.TRANSITION_ASCENSION > 0 and Reglages.TRANSITION_ASCENSION <= 5).to.equal(true)
		end)
	end)

	describe("téléportation d'un testeur (critère 19)", function()
		local function joueurAvance(monde: string, etape: number, tutoFini: boolean)
			local d = Regles.donneesNeuves()
			d.monde = monde
			d.etape = etape
			d.tutoFini = tutoFini
			d.aura = 12345
			d.meilleurTemps = 250
			d.meilleureHauteur = 190
			d.meilleurTempsAscension = 95
			d.recordsMondes = { ciel = 400 }
			d.capacites = { course = true, doubleSaut = true }
			return d
		end

		it("le monde choisi devient le monde en cours, à l'étape 0", function()
			local d = joueurAvance("tuto", 9, false)
			expect(Regles.teleportTesteur(d, "ciel")).to.equal(true)
			expect(d.monde).to.equal("ciel")
			expect(d.etape).to.equal(0)
		end)

		it("fonctionne vers chaque monde, depuis n'importe quel monde et n'importe quelle étape", function()
			for _, depuis in { { "tuto", 15 }, { "tour", 6 }, { "ciel", 24 }, { "usine", 3 }, { "volcan", 24 } } do
				for _, vers in { "tuto", "tour", "ciel", "usine", "jungle", "glace", "volcan" } do
					local d = joueurAvance(depuis[1], depuis[2], true)
					expect(Regles.teleportTesteur(d, vers)).to.equal(true)
					expect(d.monde).to.equal(vers)
					expect(d.etape).to.equal(0)
				end
			end
		end)

		it("rien d'autre ne bouge : aura, records, capacités, et tutoFini n'est jamais retiré", function()
			local d = joueurAvance("usine", 5, true)
			Regles.teleportTesteur(d, "tuto")
			expect(d.tutoFini).to.equal(true)
			expect(d.aura).to.equal(12345)
			expect(d.meilleurTemps).to.equal(250)
			expect(d.meilleureHauteur).to.equal(190)
			expect(d.meilleurTempsAscension).to.equal(95)
			expect(d.recordsMondes.ciel).to.equal(400)
			expect(d.capacites.doubleSaut).to.equal(true)
		end)

		it("tutoFini à false reste à false (la téléportation n'invente pas un tuto fini)", function()
			local d = joueurAvance("tuto", 4, false)
			Regles.teleportTesteur(d, "ciel")
			expect(d.tutoFini).to.equal(false)
		end)

		it("à l'arrivée d'un monde, le joueur va au départ du monde choisi, pas au suivant", function()
			local d = joueurAvance("tuto", 15, false)
			Regles.teleportTesteur(d, "tuto")
			expect(d.monde).to.equal("tuto")
			expect(d.etape).to.equal(0)
		end)

		it("monde inconnu ou pas une chaîne : refusé, données intactes", function()
			for _, mauvais in { "inexistant", "", 7, true, {} } do
				local d = joueurAvance("ciel", 7, true)
				expect(Regles.teleportTesteur(d, mauvais)).to.equal(false)
				expect(d.monde).to.equal("ciel")
				expect(d.etape).to.equal(7)
			end
		end)

		it(
			"la course de la téléportation est neuve, chrono lancé, et marquée comme un vol (non classable)",
			function()
				local course = Regles.courseTeleportTesteur(500)
				expect(course.debut).to.equal(500)
				expect(course.passages).to.equal(0)
				expect(course.serie).to.equal(0)
				expect(course.vol).to.equal(true)
				expect(Regles.estClassable(course, 9999, 0)).to.equal(false)
				expect(Regles.auraCompte(course)).to.equal(false)
			end
		)
	end)

	describe("classements relus : seulement les mondes où se trouve un joueur (quota de lecture DataStore)", function()
		local Mondes = require(ReplicatedStorage.Partage.Mondes)

		-- Les identifiants des mondes, un panneau de temps chacun (aura et hauteur sont les 2 généraux de `lectures`).
		local function panneaux(): { string }
			local ids = {}
			for _, monde in Mondes.liste() do
				table.insert(ids, monde.id)
			end
			return ids
		end

		-- Combien de panneaux sont relus ce tour-ci : 2 généraux + les mondes retenus.
		local function lectures(occupes: { [string]: boolean }): number
			local n = 2 -- aura et hauteur : toujours relus
			for _, id in panneaux() do
				if Regles.classementARelire(id, occupes) then
					n += 1
				end
			end
			return n
		end

		it("un classement général (sans monde) est toujours relu, même sans joueur", function()
			expect(Regles.classementARelire(nil, {})).to.equal(true)
		end)

		it("le panneau d'un monde est relu quand un joueur y est", function()
			expect(Regles.classementARelire("ciel", { ciel = true })).to.equal(true)
		end)

		it("le panneau d'un monde vide n'est pas relu", function()
			expect(Regles.classementARelire("volcan", { ciel = true })).to.equal(false)
			expect(Regles.classementARelire("tuto", {})).to.equal(false)
		end)

		it("les mondes occupés sont lus sur l'attribut des joueurs ; une valeur absurde est ignorée", function()
			local occupes = Regles.mondesOccupes({ "ciel", "ciel", "tour", 12, false, {}, "inconnu" })
			expect(occupes.ciel).to.equal(true)
			expect(occupes.tour).to.equal(true)
			expect(occupes.tuto).never.to.be.ok()
			expect(occupes.inconnu).never.to.be.ok()
		end)

		it("sans joueur : seulement les 2 classements généraux sont relus", function()
			expect(lectures(Regles.mondesOccupes({}))).to.equal(2)
		end)

		it("1 joueur : 3 lectures par tour, sous le quota 5 + 2 x 1 par minute", function()
			expect(lectures(Regles.mondesOccupes({ "ciel" }))).to.equal(3)
			expect(lectures(Regles.mondesOccupes({ "ciel" })) <= 5 + 2 * 1).to.equal(true)
		end)

		it("pour tout nombre de joueurs, une lecture par tour reste sous 5 + 2 x joueurs", function()
			local ids = panneaux()
			for nb = 1, 30 do
				local joueurs = {}
				for i = 1, nb do
					joueurs[i] = ids[(i - 1) % #ids + 1] -- chacun dans un monde différent tant qu'il y en a
				end
				expect(lectures(Regles.mondesOccupes(joueurs)) <= 5 + 2 * nb).to.equal(true)
			end
		end)
	end)
end
