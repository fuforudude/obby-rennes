-- Usage : lune run outils/monde/verifier-mondes.luau [carte.rbxm ...] [chantier=chantier.luau] (défaut : les cartes du
-- registre outils/monde/monde.json dont le contrôle est ce fichier ; après lune run outils/monde/generer.luau ;
-- `chantier=` remplace outils/monde/chantier.luau, ne sert qu'aux cartes cassées).
--
-- Contrôle des mondes « parcours » qui suivent la tour (Ciel, Usine… : spec 2026-12-14-agrandissement-vague1,
-- critères 13 à 16 ; contrats dans docs/contrats-mondes.md). Le joueur y arrive avec les trois capacités.
-- - La racine porte l'attribut « Monde », l'identifiant d'un monde de src/partage/Mondes.luau de type « parcours ».
-- - Le chemin : les pièces nommées « Pas<rang> » (rangs 1..N sans trou), dans l'ordre où on les franchit. Le premier
--   est le checkpoint 0, le dernier le checkpoint nbEtapes ; les checkpoints (tag Checkpoint, Numero, Monde) sont
--   tous sur le chemin, dans l'ordre, et ne bougent pas, ne disparaissent pas et ne sont menacés par rien.
-- - Chaque saut du chemin (Pas<i> -> Pas<i+1>) tient dans le modèle prudent de la tour (CONTROLE_ASCENSION_* de
--   src/partage/Reglages.luau, trois capacités) au moins FENETRE_MIN secondes d'affilée par cycle, sur une
--   simulation de 120 s. Les obstacles qui bougent y sont à leur pose de l'instant, calculée par les fonctions pures
--   du kit (kit/src/Partage/Obstacles.luau : hélice, plateforme mobile, bloc qui disparaît, absent = pas de saut) : on
--   juge donc la pose réelle, pas l'union de la course. Un saut qui traverse un vent, ou qui part d'un tapis
--   roulant, doit passer avec et sans la dérive (vitesse × durée du vol) : le joueur ne sait pas d'avance combien
--   il en subira.
-- - Un saut entre deux pièces fixes n'est barré par aucun solide (arcs rejoués, couloirs.luau) ; un saut vers ou
--   depuis une pièce qui bouge non plus, rejoué une fois par seconde à la pose de l'instant si un solide est à portée.
-- - Aucun checkpoint ne se saute : sans sa pièce, le suivant est hors d'atteinte (graphe des sauts tenables).
-- - Hélice d'au plus HELICE_RAYON_MAX de rayon ; aucun tapis sous un vent ; la course d'une hélice ou d'une
--   plateforme mobile ne traverse aucun solide fixe.
-- - Chaque obstacle a des attributs que le jeu accepte (les mêmes fonctions de lecture : un attribut refusé ici
--   serait refusé en jeu) et ses propres règles : marteau et laser laissent au moins FENETRE_MIN secondes de
--   passage libre par cycle sur chaque pièce du chemin qu'ils menacent, le marteau ne rentre pas dans la pièce qu'il
--   survole ; un bloc qui disparaît reste au moins PRESENCE_MIN secondes ; un tapis remonté à contre-sens laisse le
--   joueur avancer ; un vent sur le chemin se remonte à la marche ; deux pièces qui s'effondrent ne se suivent pas.
-- - Pas de plafond bas (CONTROLE_HAUTEUR_LIBRE) au-dessus du chemin, ni de décor solide qui monte d'en dessous dans le
--   volume du joueur (QA du 2026-12-22 : le cône du Volcan devenu solide), et une zone mortelle sous tout le chemin
--   (une chute ramène vite au checkpoint ; une nappe de lave `NiveauLave` en est une).
-- - Mécaniques des thèmes du kit (kit/docs/contrats-kit.md), par leurs fonctions pures : attributs acceptés par la
--   lecture du kit (préavis d'au moins PREAVIS_MIN compris) ; zones mortelles (Chute, NiveauLave, Projectile) et
--   rouleau qui pousse : fenêtre de passage libre comme le marteau, jamais sur un checkpoint ; plateforme qui coule :
--   jamais un checkpoint, et le saut qui en part se juge depuis son fond ; geyser posé sur une pièce : il porte le saut
--   qui en part jusqu'à la hauteur de son jet (avec une marge), dans les sauts du chemin comme dans les balises qu'on
--   saute ; sol glissant à l'arrivée d'un saut : assez long dans le sens du saut pour s'arrêter en freinant.
-- - Forme (monde fini, hors chantier : outils/monde/chantier.luau) : un zigzag d'au moins ETAGES_MIN étages qui
--   montent (spec 2026-12-15-agrandissement-vague2, critère 5).
-- - Bifurcations (outils/monde/Etages.luau) : un dossier aux attributs Depart et Retour (rangs des pièces Pas où le
--   chemin court part et revient) contient les pièces « Bis<rang> » (1..m sans trou) ; aucun checkpoint entre Depart
--   et Retour (les deux chemins mènent au même checkpoint), aucun sur une pièce Bis, et le chemin court l'est
--   vraiment. Chaque chemin est jugé comme le chemin principal (sauts, obstacles, zone mortelle, plafonds) ; les
--   pièces Bis comptent dans le graphe des balises qu'on saute. Le premier saut du chemin risqué, bord à bord de la
--   fourche (Pas<Depart>) à Bis001, a au plus VIDE_FOURCHE studs de vide (double saut seul).
-- - Longueur du chemin (somme des distances à plat entre les centres des Pas successifs, méthode de la QA) : affichée
--   pour chaque monde, au moins LONGUEUR_MIN pour un monde refait avec le catalogue des étages (une pièce Pas dans un
--   dossier à l'attribut Forme).
-- - Variété (mondes refaits, spec vague 2b, critères 11 et 13) : chaque pièce Pas est dans un étage (dossier à
--   l'attribut Forme, une forme d'Etages.FORMES), au moins FORMES_MIN formes, jamais deux étages de même forme
--   d'affilée, au moins une bifurcation ; jamais plus de SAUTS_IDENTIQUES_MAX sauts identiques d'affilée (même
--   obstacle à l'arrivée, même vide à ECART_IDENTIQUE près).
-- - Chutes (mondes refaits, spec « Forme d'un monde ») : d'une pièce Pas ou Bis, on ne tombe pas sur une pièce du
--   chemin d'un tronçon déjà franchi (checkpoint plus petit) d'un autre étage (que le sien et celui de son
--   checkpoint), à moins de MARGE_CHUTE studs à plat,
--   sans zone mortelle entre les deux (nappe de garde : Etages.garder).
-- - Chemin replié : deux pièces Pas qui ne se suivent pas ne se superposent pas (le centre de l'une à CORPS_CHUTE de
--   l'emprise de l'autre, dessus à moins d'HAUTEUR_CORPS l'un de l'autre).
-- - Étages qui tournent (mondes refaits, spec vague 2c, critères 17 à 19 ; docs/contrats-mondes.md) :
--   aucune ligne droite de plus de SEGMENT_MAX studs dans un étage, ni sur le chemin Pas entier d'un étage au suivant
--   (tolérance plafonnée à SEGMENT_ECART_MAX), aucun étage étiré au-delà d'ETIREMENT_MAX, au moins
--   TYPES_MIN types d'obstacles du kit sur le chemin. Dans un monde refait, les étages du zigzag sont ses dossiers
--   d'étage (un étage qui tourne fait des demi-tours sans changer d'étage).
-- - Décor principal (QA du 2026-12-18) : l'élément principal du décor de chaque monde (DECOR_PRINCIPAL : île, halle,
--   gouffre, cirque, cône) existe et porte au moins une pièce ; s'il est empilé en couches (COUCHES_DECOR : les
--   couronnes du cône), aucune ne manque, ni entre deux ni tout en bas ou tout en haut (QA du 2026-12-22), couches et
--   coiffe (remparts du cratère) sont solides et chaque surface où l'on se poserait est sous une peau mortelle.
-- Code de sortie 1 au moindre défaut.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local Physique = require("./physique")
local Chantier = require("./chantier")
local Formes = require("./formes")
local Couloirs = require("./couloirs")
local Reglages = Physique.Reglages
local Mondes = Physique.charger("Mondes")
local OM = Physique.kit("Partage.Obstacles")
local ReglagesKit = Physique.kit("Partage.Reglages")
local Pieges = Physique.charger("Pieges")
local D = OM.defauts()
local Rouleau = Physique.kit("Partage.Mecaniques.Rouleau")
local Coulant = Physique.kit("Partage.Mecaniques.Coulant")
local Geyser = Physique.kit("Partage.Mecaniques.Geyser")
local SolGlissant = Physique.kit("Partage.Mecaniques.SolGlissant")
-- Les mécaniques des thèmes, lues par le registre du kit (OM.LECTEURS) ; les mortelles ont une zone (OM.ZONES).
local MECANIQUES_THEMES = { "Chute", "Rouleau", "Coulant", "NiveauLave", "Geyser", "Projectile", "SolGlissant" }

local FENETRE_MIN = 1.2 -- s : comme la tour (verifier-ascension.luau)
local PRESENCE_MIN = 2 -- s : un bloc qui disparaît porte le joueur au moins ce temps par cycle
local DUREE, PAS = 120, 0.05 -- simulation
local COULOIR_MIN = 0.1 -- part d'arcs libres exigée entre deux pièces fixes (comme verifier-sauts.luau)
local HAUTEUR_CORPS = 5
local MARGE_CORPS = 0.8 -- le corps déborde de son centre (Reglages.EVENEMENT_MARGE_HORIZONTALE)
local TOUTES = Physique.TOUTES
-- Geyser : on ne compte que cette part de la hauteur théorique du jet (V² / 2g au-dessus de la colonne), pour la marge.
local GEYSER_PART = 0.8
-- Sol glissant : vitesse d'arrivée d'un saut (course) et vitesse voulue en freinant (la même, à contre-sens).
local VITESSE_ARRIVEE = 16 * Reglages.COURSE_FACTEUR
-- Zigzag : au moins ETAGES_MIN étages ; un demi-tour compte dès DEMI_TOUR studs parcourus à contre-sens sur l'axe
-- principal ; un étage monte d'au moins ETAGE_MONTEE studs (hauteur moyenne de ses pièces) au-dessus du précédent.
local ETAGES_MIN, DEMI_TOUR, ETAGE_MONTEE = 6, 12, 4
-- Variété des étages (spec 2026-12-15-agrandissement-vague2, « Vague 2b ») : imposée aux mondes refaits avec le
-- catalogue outils/monde/Etages.luau, reconnus à leurs étages (une pièce Pas dans un dossier à l'attribut Forme).
local LONGUEUR_MIN = 6000 -- studs : 15 à 25 min de jeu (critère 12)
local FORMES_MIN = 4
local SAUTS_IDENTIQUES_MAX, ECART_IDENTIQUE = 3, 0.1
local MARGE_CHUTE = 6 -- studs à plat autour d'une pièce d'où l'on tombe (un saut debout manqué : CONTROLE_VIDE 6,5)
local CORPS_CHUTE = 1 -- demi-largeur du tronc qui tombe (HumanoidRootPart, 2 studs) : il touche ce qui est à 1 stud
-- Volume du joueur au-dessus d'une pièce du chemin : un solide qui y monte de plus de MARCHE studs (au-delà, il se heurte,
-- comme SAILLIE de verifier-bords.luau) et y rentre de plus de BORD_VOLUME studs à plat (un mur qui affleure le bord ne
-- gêne pas).
local MARCHE, BORD_VOLUME = 0.5, 0.5
local Etages = require("./Etages")(roblox, require("./biblio")(roblox))
local FORMES = Etages.FORMES
-- Premier saut du chemin risqué d'une bifurcation, bord à bord depuis la fourche (dernière pièce sûre commune) : au plus
-- Etages.VIDE_FOURCHE studs, à l'arrondi près (QA en jeu du 2026-12-18 : il se fait au double saut seul, sans tiret).
local VIDE_FOURCHE = Etages.VIDE_FOURCHE + 0.01

-- Étages qui tournent (spec vague 2c, critères 17 à 19 ; règle écrite dans docs/contrats-mondes.md). Mesures des
-- cartes de la vague 2b (outils/monde/Etages.luau sans plan) : les formes compactes réussies (spirale, tour, épingles)
-- ont des lignes droites de 56 à 165 studs et un étirement de 1,1 à 2,6 ; les étages longs que la QA refuse, des lignes
-- de 590 à 910 studs et un étirement de 6,4 à 38.
-- Segment droit : une suite de pièces consécutives d'un étage (les Pas, ou les Bis d'une bifurcation) dont aucun centre
-- ne s'écarte de la corde (du premier au dernier centre, à plat) de plus de max(SEGMENT_ECART, corde × tan
-- SEGMENT_ANGLE). Sa corde ne dépasse pas SEGMENT_MAX.
local SEGMENT_MAX = 200 -- studs : « environ 200 », décision de Titouan (vague 2c)
-- Une file de dalles qui ondule d'un pied ou deux, ou d'îlots à moins de 12 studs de part et d'autre de l'axe, reste
-- une ligne droite vue d'en haut ; un arc de moins de 286 studs de rayon tourne de plus de 40° sur 200 studs, il se voit.
local SEGMENT_ECART = 12
local SEGMENT_ANGLE = math.rad(5)
-- Chemin entier (relecture du 2026-12-18, décision de Titouan « les casser ») : la même mesure sur toutes les pièces
-- Pas dans l'ordre, frontières d'étages comprises, tolérance plafonnée à SEGMENT_ECART_MAX. Sans plafond, une bande
-- d'étages alignés le long d'un mur (dalles à 30 studs de part et d'autre de l'axe) se voit « droite » sur 1 120 studs ;
-- 20 studs : une file qui garde le même cap d'un étage au suivant. Le chemin risqué d'une bifurcation n'est pas jugé
-- (exception décidée par Titouan : c'est un raccourci).
local SEGMENT_ECART_MAX = 20
-- Étirement d'un étage : max, sur les directions du plan (tous les 2°), de son étendue au sol dans cette direction
-- divisée par son étendue dans la direction perpendiculaire (emprises des pièces Pas et Bis : le rapport des côtés de
-- son rectangle englobant le mieux orienté). Un L, un Z ou un U de tronçons d'au plus 130 studs mesure 1 à 3,5 ; un
-- escalier de plus de trois tronçons, ou une file, dépasse 4.
local ETIREMENT_MAX = 4
local TYPES_MIN = 7 -- types d'obstacles du kit sur le chemin d'un monde (critère 19)
-- Le décor principal de chaque monde, chemin depuis sa racine (QA en jeu du 2026-12-18 : le cône du Volcan,
-- Decor.Massif, était vide, et le chemin flottait sur une mer de lave plate). Il doit exister et porter au moins une
-- pièce. Un monde « parcours » absent de cette table est refusé : nouveau monde = son décor principal ici.
local DECOR_PRINCIPAL = {
	ciel = "Decor.IleCentrale", -- l'île du château
	usine = "Decor.Halle", -- la halle de l'aciérie
	jungle = "Decor.Gouffre", -- le cénote
	glace = "Decor.Cirque", -- les falaises du fjord
	volcan = "Decor.Massif", -- le cône
}
-- Décor principal empilé en couches (QA en jeu du 2026-12-22 : une couronne du cône du Volcan manquait, on voyait le
-- ciel au travers ; puis le cône devenu solide sous une peau mortelle) : `couche`, nom des couches dans le décor
-- principal ; de la plus basse à la plus haute, chacune commence au plus haut au dessus de la précédente (aucun vide
-- entre deux couches), la pile va des attributs `CouchesBas` à `CouchesHaut` du décor principal (hauteurs voulues par le
-- générateur : une couche manquante tout en bas ou tout en haut se voit). `coiffe` (chemin depuis la racine) et
-- `pieceCoiffe` : les pièces qui la coiffent (remparts du cratère). Couches et coiffe sont solides (CanCollide), et
-- chaque surface où l'on se poserait (marche d'une couche non recouverte par la suivante, dessus d'un rempart) est sous
-- une peau mortelle (tag Mortel) du dossier `peaux` : toucher le cône renvoie au checkpoint.
local COUCHES_DECOR = {
	volcan = { couche = "Couronne", coiffe = "Decor.Cratere", pieceCoiffe = "Rempart", peaux = "Lave.Peaux" },
}
-- Une peau mortelle couvre un point posé à PEAU_SONDE au-dessus de la surface (le pied du joueur qui s'y pose).
local PEAU_SONDE = 0.2
local TYPES_KIT = {
	OM.TAG_HELICE,
	OM.TAG_PLATEFORME,
	OM.TAG_TAPIS,
	OM.TAG_VENT,
	OM.TAG_BLOC,
	OM.TAG_MARTEAU,
	OM.TAG_EFFONDRABLE,
	table.unpack(MECANIQUES_THEMES),
}
--- La plus longue ligne droite d'une suite de points (à plat) : corde, et rangs de ses deux bouts. `ecartMax` plafonne la
--- tolérance (chemin entier).
local function segmentDroit(points: { Vector3 }, ecartMax: number?): (number, number, number)
	local meilleure, de, a = 0, 1, 1
	for i = 1, #points do
		for j = i + 1, #points do
			local p, q = points[i], points[j]
			local corde = math.sqrt((q.X - p.X) ^ 2 + (q.Z - p.Z) ^ 2)
			if corde <= meilleure then
				continue
			end
			local tol = math.min(math.max(SEGMENT_ECART, corde * math.tan(SEGMENT_ANGLE)), ecartMax or math.huge)
			local ux, uz = (q.X - p.X) / corde, (q.Z - p.Z) / corde
			local droit = true
			for k = i + 1, j - 1 do
				local vx, vz = points[k].X - p.X, points[k].Z - p.Z
				if math.abs(vx * uz - vz * ux) > tol then
					droit = false
					break
				end
			end
			if droit then
				meilleure, de, a = corde, i, j
			end
		end
	end
	return meilleure, de, a
end

--- Étirement d'un nuage de points au sol (voir ETIREMENT_MAX).
local function etirement(coins: { Vector3 }): number
	local function etendue(deg: number): number
		local ux, uz = math.cos(math.rad(deg)), math.sin(math.rad(deg))
		local mn, mx = math.huge, -math.huge
		for _, c in coins do
			local v = c.X * ux + c.Z * uz
			mn, mx = math.min(mn, v), math.max(mx, v)
		end
		return mx - mn
	end
	local pire = 1
	for deg = 0, 178, 2 do
		pire = math.max(pire, etendue(deg) / math.max(1e-6, etendue(deg + 90)))
	end
	return pire
end
do -- les contrôles ne sont pas creux : une file droite, un L, un rectangle tourné.
	local file, l = {}, {}
	for k = 0, 30 do
		table.insert(file, Vector3.new(k * 10, 0, if k % 2 == 0 then 8 else -8))
	end
	for k = 0, 14 do
		table.insert(l, Vector3.new(k * 10, 0, 0))
		table.insert(l, Vector3.new(140, 0, k * 10 + 10))
	end
	table.sort(l, function(p, q)
		return p.X + p.Z < q.X + q.Z
	end)
	assert(math.abs(segmentDroit(file) - 300) < 1, "segment droit : file de 300 studs")
	assert(segmentDroit(l) < 160, `segment droit : L de deux tronçons de 140 ({segmentDroit(l)})`)
	-- Plafond : une bande de 600 studs qui ondule de ±25 est droite sans plafond (tolérance 52), pas avec (20).
	local bande = {}
	for k = 0, 30 do
		table.insert(bande, Vector3.new(k * 20, 0, if k % 2 == 0 then 25 else -25))
	end
	assert(segmentDroit(bande) > 590, "segment droit : bande ondulée sans plafond")
	assert(segmentDroit(bande, SEGMENT_ECART_MAX) < 100, "segment droit : bande ondulée, tolérance plafonnée")
	local rect = {}
	for _, c in { { -50, -10 }, { 50, -10 }, { 50, 10 }, { -50, 10 } } do
		local a = math.rad(30)
		table.insert(
			rect,
			Vector3.new(c[1] * math.cos(a) - c[2] * math.sin(a), 0, c[1] * math.sin(a) + c[2] * math.cos(a))
		)
	end
	assert(math.abs(etirement(rect) - 5) < 0.2, `étirement d'un rectangle 100 × 20 tourné : {etirement(rect)}`)
end

local MONTEE_MAX = Reglages.CONTROLE_MONTEE_DOUBLE
local VIDE_PLAT = math.min(
	Reglages.CONTROLE_ASCENSION_VIDE_MAX,
	Reglages.CONTROLE_VIDE * Reglages.COURSE_FACTEUR + Reglages.CONTROLE_DASH_VIDE
)
local function videTenable(montee: number): number
	local v = VIDE_PLAT * (1 - Reglages.CONTROLE_ASCENSION_PERTE * math.max(0, montee) / MONTEE_MAX)
	if montee < 0 then
		v += math.min(Reglages.CONTROLE_ASCENSION_BONUS_DESCENTE, -montee / Reglages.CONTROLE_DESCENTE_PAS)
	end
	return v
end

local fichiers = {}
for _, a in process.args do
	local autre = string.match(a, "^chantier=(.+)$")
	if autre then
		Chantier.liste = require("@lune/luau").load(fs.readFile(autre), { debugName = autre })()
	else
		table.insert(fichiers, a)
	end
end
if #fichiers == 0 then
	for _, entree in serde.decode("json", fs.readFile("outils/monde/monde.json")) :: any do
		if entree.controle == "outils/monde/verifier-mondes.luau" then
			table.insert(fichiers, entree.sortie)
		end
	end
	table.sort(fichiers)
end

local defauts = 0
local function defaut(message: string)
	defauts += 1
	print("  DÉFAUT : " .. message)
end

---------------------------------------------------------------------------------------------------------------
-- Géométrie : l'emprise au sol d'une pièce tournée autour de la verticale est un quadrilatère convexe.
type Forme = { coins: { Vector3 }, haut: number, bas: number }

local function forme(cf, taille): Forme
	local coins = {}
	for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local p = cf * Vector3.new(c[1] * taille.X / 2, 0, c[2] * taille.Z / 2)
		table.insert(coins, Vector3.new(p.X, 0, p.Z))
	end
	return { coins = coins, haut = cf.Position.Y + taille.Y / 2, bas = cf.Position.Y - taille.Y / 2 }
end

local function decaler(f: Forme, d: Vector3): Forme
	local coins = {}
	for _, c in f.coins do
		table.insert(coins, c + Vector3.new(d.X, 0, d.Z))
	end
	return { coins = coins, haut = f.haut, bas = f.bas }
end

local function centre(f: Forme): Vector3
	local s = Vector3.new(0, 0, 0)
	for _, c in f.coins do
		s += c
	end
	return s / #f.coins
end

local function projeter(coins, axe): (number, number)
	local mn, mx = math.huge, -math.huge
	for _, c in coins do
		local v = c.X * axe.X + c.Z * axe.Z
		mn, mx = math.min(mn, v), math.max(mx, v)
	end
	return mn, mx
end

local function seCroisent(a: Forme, b: Forme): boolean
	for _, f in { a, b } do
		for i = 1, #f.coins do
			local p, q = f.coins[i], f.coins[i % #f.coins + 1]
			local axe = Vector3.new(-(q.Z - p.Z), 0, q.X - p.X)
			local a1, a2 = projeter(a.coins, axe)
			local b1, b2 = projeter(b.coins, axe)
			if a2 < b1 or b2 < a1 then
				return false
			end
		end
	end
	return true
end

local function distanceSegment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local l2 = ab.X * ab.X + ab.Z * ab.Z
	local t = if l2 > 0 then math.clamp(((p.X - a.X) * ab.X + (p.Z - a.Z) * ab.Z) / l2, 0, 1) else 0
	local dx, dz = p.X - (a.X + ab.X * t), p.Z - (a.Z + ab.Z * t)
	return math.sqrt(dx * dx + dz * dz)
end

--- Vide horizontal entre deux emprises (0 si elles se chevauchent).
local function vide(a: Forme, b: Forme): number
	if seCroisent(a, b) then
		return 0
	end
	local d = math.huge
	for _, f in { { a, b }, { b, a } } do
		local x, y = f[1], f[2]
		for _, p in x.coins do
			for i = 1, #y.coins do
				d = math.min(d, distanceSegment(p, y.coins[i], y.coins[i % #y.coins + 1]))
			end
		end
	end
	return d
end

local function sautTient(a: Forme, b: Forme): boolean
	local montee = b.haut - a.haut
	return montee <= MONTEE_MAX and vide(a, b) <= videTenable(montee)
end

-- La plus courte des plus longues fenêtres (s) sur toutes les tranches [t0, t0 + tranche] de la simulation.
local function fenetreGarantie(possible: { boolean }, tranche: number): number
	local libres, debut = {}, nil
	for i, ok in possible do
		local t = (i - 1) * PAS
		if ok and not debut then
			debut = t
		elseif not ok and debut then
			table.insert(libres, { debut, t })
			debut = nil
		end
	end
	if debut then
		table.insert(libres, { debut, DUREE })
	end
	local garantie = math.huge
	local t0 = 0
	while t0 + tranche <= DUREE do
		local meilleure = 0
		for _, f in libres do
			meilleure = math.max(meilleure, math.min(f[2], t0 + tranche) - math.max(f[1], t0))
		end
		garantie = math.min(garantie, meilleure)
		t0 += 0.25
	end
	return garantie
end

local function aabbSeCroisent(mn1, mx1, mn2, mx2): boolean
	return mn1.X <= mx2.X and mx1.X >= mn2.X and mn1.Y <= mx2.Y and mx1.Y >= mn2.Y and mn1.Z <= mx2.Z and mx1.Z >= mn2.Z
end

local function aabb(cf, taille): (Vector3, Vector3)
	local r, u, l = cf.XVector, cf.YVector, cf.ZVector
	local e = Vector3.new(
		math.abs(r.X) * taille.X / 2 + math.abs(u.X) * taille.Y / 2 + math.abs(l.X) * taille.Z / 2,
		math.abs(r.Y) * taille.X / 2 + math.abs(u.Y) * taille.Y / 2 + math.abs(l.Y) * taille.Z / 2,
		math.abs(r.Z) * taille.X / 2 + math.abs(u.Z) * taille.Y / 2 + math.abs(l.Z) * taille.Z / 2
	)
	return cf.Position - e, cf.Position + e
end

--- Distance (studs) pour s'arrêter sur un sol glissant d'inertie `tau` en arrivant à `v0` et en freinant à contre-sens
--- à `vm` : la vitesse suit v(t) = -vm + (v0 + vm) e^(-t/tau) (SolGlissant.vitesseSurGlace), nulle en
--- t = tau ln(1 + v0/vm) ; la distance est l'intégrale jusque-là.
local function freinage(v0: number, vm: number, tau: number): number
	return tau * v0 - vm * tau * math.log(1 + v0 / vm)
end
-- 24 studs/s, inertie 0,8 : 5,9 studs ; inertie 3 : 22,1.
assert(math.abs(freinage(24, 24, 0.8) - 24 * 0.8 * (1 - math.log(2))) < 1e-9 and freinage(24, 24, 3) > 22)

--- Hauteur (studs, au-dessus du dessus de la pièce où il est posé) où le jet d'un geyser porte le joueur, avec la marge
--- GEYSER_PART : le haut de la colonne, plus V² / 2g (kit/docs/contrats-kit.md, « Geyser »).
local function leveeGeyser(hautColonne: number, vitesse: number): number
	return hautColonne + GEYSER_PART * vitesse * vitesse / (2 * Physique.G)
end
assert(math.abs(leveeGeyser(8, 90) - (8 + 0.8 * 8100 / 392.4)) < 1e-9)

--- Les étages d'un chemin (positions des pièces dans l'ordre) : l'axe principal est celui où le chemin s'étale le plus
--- (analyse en composantes principales sur le plan) ; un étage finit quand le chemin a reculé de DEMI_TOUR studs sur cet
--- axe depuis le point le plus avancé de l'étage. Rend la hauteur moyenne (dessus des pièces) de chaque étage.
local function etages(points: { Vector3 }): { number }
	local n = #points
	if n < 2 then
		return {}
	end
	local mx, mz = 0, 0
	for _, p in points do
		mx += p.X / n
		mz += p.Z / n
	end
	local sxx, szz, sxz = 0, 0, 0
	for _, p in points do
		sxx += (p.X - mx) ^ 2
		szz += (p.Z - mz) ^ 2
		sxz += (p.X - mx) * (p.Z - mz)
	end
	local angle = 0.5 * math.atan2(2 * sxz, sxx - szz)
	local ax, az = math.cos(angle), math.sin(angle)
	local function s(p: Vector3): number
		return p.X * ax + p.Z * az
	end
	local liste, somme, compte = {}, points[1].Y, 1
	local sens, extreme = 0, s(points[1])
	for i = 2, n do
		local v = s(points[i])
		if sens == 0 then
			if math.abs(v - extreme) >= DEMI_TOUR then
				sens = if v > extreme then 1 else -1
			end
			extreme = if sens == 0 then extreme else v
		elseif (v - extreme) * sens > 0 then
			extreme = v
		elseif (extreme - v) * sens >= DEMI_TOUR then
			table.insert(liste, somme / compte)
			somme, compte, sens, extreme = 0, 0, -sens, v
		end
		somme += points[i].Y
		compte += 1
	end
	table.insert(liste, somme / compte)
	return liste
end
do -- le contrôle n'est pas creux : 6 allers-retours de 40 studs qui montent de 10 à chaque étage ; une ligne droite.
	local zigzag, droite = {}, {}
	for e = 0, 5 do
		for k = 0, 4 do
			local x = if e % 2 == 0 then k * 10 else 40 - k * 10
			table.insert(zigzag, Vector3.new(x, e * 10, e * 0.5))
		end
	end
	for k = 0, 30 do
		table.insert(droite, Vector3.new(k * 10, k, 0))
	end
	local z = etages(zigzag)
	assert(#z == 6 and z[6] > z[5] + 5, `zigzag : {#z} étages`)
	assert(#etages(droite) == 1)
end

---------------------------------------------------------------------------------------------------------------
-- Une pièce du chemin : sa forme et sa présence à l'instant t (pose des fonctions du kit), et sa période. `coule` :
-- plateforme qui s'enfonce sous le joueur (Coulant), dont on part depuis le fond (`depart`).
type Piece = {
	part: any,
	nom: string,
	rang: number,
	mobile: boolean,
	periode: number,
	a: (number) -> (Forme, boolean),
	coule: boolean,
	depart: Forme?,
}

local function lirePiece(d, rang: number): Piece?
	local nom = d:GetFullName()
	local attributs = d:GetAttributes()
	local pose, taille = d.CFrame, d.Size
	if math.abs(pose.YVector.Y) < 0.999 then
		defaut(`{nom} : pièce du chemin penchée (on ne pose les pieds que sur de l'horizontal)`)
	end
	local fixe = forme(pose, taille)
	local piece: Piece = {
		part = d,
		nom = nom,
		rang = rang,
		mobile = false,
		periode = 0,
		a = function()
			return fixe, true
		end,
		coule = false,
		depart = nil,
	}
	if d:HasTag(OM.TAG_HELICE) then
		local p = OM.heliceDepuisAttributs(attributs, D)
		if not p then
			defaut(`{nom} : hélice aux attributs refusés par le jeu (Vitesse {tostring(attributs.Vitesse)})`)
			return nil
		end
		if math.min(taille.X, taille.Z) < 4 then
			defaut(`{nom} : hélice de moins de 4 studs de large, on n'y tient pas`)
		end
		piece.mobile, piece.periode = true, 180 / math.abs(p.vitesse) -- symétrique : même emprise tous les demi-tours
		piece.a = function(t)
			return forme(OM.poseHelice(pose, t, p), taille), true
		end
	elseif d:HasTag(OM.TAG_PLATEFORME) then
		local p = OM.plateformeDepuisAttributs(attributs, D)
		if not p then
			defaut(`{nom} : plateforme mobile aux attributs refusés par le jeu (Deplacement, Periode)`)
			return nil
		end
		piece.mobile, piece.periode = true, p.periode
		piece.a = function(t)
			return forme(OM.posePlateforme(pose, t, p), taille), true
		end
	elseif d:HasTag(OM.TAG_BLOC) then
		local p = OM.blocDepuisAttributs(attributs, D)
		if not p then
			defaut(`{nom} : bloc qui disparaît aux attributs refusés par le jeu (Periode, DureeAbsence)`)
			return nil
		end
		if p.periode - p.absence < PRESENCE_MIN then
			defaut(
				string.format(
					"%s : bloc présent %.1f s par cycle (%.1f s au moins attendues)",
					nom,
					p.periode - p.absence,
					PRESENCE_MIN
				)
			)
		end
		piece.mobile, piece.periode = true, p.periode
		piece.a = function(t)
			return fixe, (OM.etatBloc(t, p)) ~= "absent"
		end
	elseif d:HasTag(Coulant.TAG) then
		local p = Coulant.lire(attributs)
		if p then
			piece.coule = true
			piece.depart = forme(pose - Vector3.new(0, p.profondeur, 0), taille)
		end
	elseif d:HasTag(OM.TAG_EFFONDRABLE) then
		local p = OM.effondrableDepuisAttributs(attributs, D)
		if not p or p.delaiRetour < FENETRE_MIN or p.delaiRetour > 8 then
			defaut(
				`{nom} : Effondrable, DelaiRetour {tostring(attributs.DelaiRetour)} (de {FENETRE_MIN} à 8 s attendues)`
			)
		end
	end
	return piece
end

---------------------------------------------------------------------------------------------------------------
local function verifierCarte(fichier: string)
	local racine = roblox.deserializeModel(fs.readFile(fichier))[1]
	local idMonde = racine:GetAttribute("Monde")
	local monde = Mondes.obtenir(idMonde)
	print(`\n== {fichier} : monde {tostring(idMonde)} ==`)
	if not monde or monde.type ~= "parcours" then
		defaut(`{fichier} : la racine doit porter l'attribut Monde d'un monde « parcours » de Mondes.luau`)
		return
	end

	-- Le décor principal : présent, et pas vide.
	local cheminDecor = DECOR_PRINCIPAL[idMonde]
	if not cheminDecor then
		defaut(`monde {idMonde} : décor principal non déclaré (DECOR_PRINCIPAL de verifier-mondes.luau)`)
	else
		local objet = racine
		for nom in string.gmatch(cheminDecor, "[^%.]+") do
			objet = objet and objet:FindFirstChild(nom)
		end
		local nbDecor = 0
		for _, d in if objet then objet:GetDescendants() else {} do
			if d:IsA("BasePart") then
				nbDecor += 1
			end
		end
		print(`décor principal {racine.Name}.{cheminDecor} : {nbDecor} pièces`)
		local regle = COUCHES_DECOR[idMonde]
		if regle and nbDecor > 0 then -- un décor vide est déjà refusé
			local function sous(chemin: string)
				local o = racine
				for n in string.gmatch(chemin, "[^%.]+") do
					o = o and o:FindFirstChild(n)
				end
				return o
			end
			local nomCouche = regle.couche
			local couches = {}
			for _, d in objet:GetChildren() do
				if d:IsA("BasePart") and d.Name == nomCouche then
					local mn, mx = aabb(d.CFrame, d.Size)
					table.insert(couches, { part = d, f = Formes.lire(d), bas = mn.Y, haut = mx.Y })
				end
			end
			table.sort(couches, function(a, b)
				return a.bas < b.bas
			end)
			if #couches == 0 then
				defaut(`{racine.Name}.{cheminDecor} : aucune couche « {nomCouche} »`)
			end
			for k = 2, #couches do
				if couches[k].bas > couches[k - 1].haut + 0.01 then
					defaut(
						string.format(
							"%s.%s : couche manquante, vide de y %.0f à %.0f entre deux « %s »",
							racine.Name,
							cheminDecor,
							couches[k - 1].haut,
							couches[k].bas,
							nomCouche
						)
					)
				end
			end
			local bas, haut = objet:GetAttribute("CouchesBas"), objet:GetAttribute("CouchesHaut")
			if typeof(bas) ~= "number" or typeof(haut) ~= "number" then
				defaut(
					`{racine.Name}.{cheminDecor} : attributs CouchesBas et CouchesHaut attendus (hauteurs de la pile)`
				)
			elseif #couches > 0 then
				if couches[1].bas > bas + 0.01 then
					defaut(
						string.format(
							"%s.%s : couche manquante tout en bas, la pile commence à y %.0f au lieu de %.0f",
							racine.Name,
							cheminDecor,
							couches[1].bas,
							bas
						)
					)
				end
				local sommet = -math.huge
				for _, c in couches do
					sommet = math.max(sommet, c.haut)
				end
				if sommet < haut - 0.01 then
					defaut(
						string.format(
							"%s.%s : couche manquante tout en haut, la pile finit à y %.0f au lieu de %.0f",
							racine.Name,
							cheminDecor,
							sommet,
							haut
						)
					)
				end
			end
			print(`décor principal : {#couches} couches « {nomCouche} » empilées`)
			-- Solides, et sous leur peau mortelle.
			local peaux = {}
			local dossierPeaux = sous(regle.peaux)
			for _, d in if dossierPeaux then dossierPeaux:GetDescendants() else {} do
				if d:IsA("BasePart") and d:HasTag("Mortel") then
					table.insert(peaux, Formes.lire(d))
				end
			end
			local function couvert(p): boolean
				for _, f in peaux do
					if Formes.distance(f, p.X, p.Y, p.Z) == 0 then
						return true
					end
				end
				return false
			end
			local coiffe = {}
			local dossierCoiffe = sous(regle.coiffe)
			for _, d in if dossierCoiffe then dossierCoiffe:GetChildren() else {} do
				if d:IsA("BasePart") and d.Name == regle.pieceCoiffe then
					table.insert(coiffe, d)
				end
			end
			if #coiffe == 0 then
				defaut(
					`{racine.Name}.{regle.coiffe} : aucune pièce « {regle.pieceCoiffe} » (coiffe du décor principal)`
				)
			end
			-- Une pièce dont un point de surface n'est pas couvert : un défaut, au premier point trouvé.
			local function sansPeau(quoi: string, surface: string, points: { Vector3 })
				for _, p in points do
					if not couvert(p) then
						defaut(
							string.format(
								"%s : %s sans peau mortelle en (%.0f, %.0f, %.0f) (%s)",
								quoi,
								surface,
								p.X,
								p.Y,
								p.Z,
								regle.peaux
							)
						)
						return
					end
				end
			end
			for _, c in couches do
				local d = c.part
				local quoi = string.format("%s (y %.0f)", d:GetFullName(), c.bas)
				if not d.CanCollide then
					defaut(`{quoi} : se traverse (CanCollide=false), le décor principal est solide`)
				end
				-- Marche : le dessus de la couche (cylindre debout), là où aucune autre couche ne le recouvre.
				local r, centre = c.f.hy, c.f.c
				local points = {}
				for _, part in { 0.98, 0.75, 0.5, 0.25 } do
					for k = 0, 23 do
						local a = k / 24 * 2 * math.pi
						local p = Vector3.new(
							centre.X + math.cos(a) * r * part,
							c.haut + PEAU_SONDE,
							centre.Z + math.sin(a) * r * part
						)
						local recouvert = false
						for _, autre in couches do
							if autre ~= c and Formes.distance(autre.f, p.X, p.Y, p.Z) == 0 then
								recouvert = true
								break
							end
						end
						if not recouvert then
							table.insert(points, p)
						end
					end
				end
				sansPeau(quoi, "marche", points)
			end
			for _, d in coiffe do
				if not d.CanCollide then
					defaut(
						`{d:GetFullName()} : se traverse (CanCollide=false), la coiffe du décor principal est solide`
					)
				end
				local points = {}
				for _, u in { -0.45, 0, 0.45 } do
					for _, v in { -0.45, 0, 0.45 } do
						table.insert(
							points,
							d.CFrame * Vector3.new(u * d.Size.X, d.Size.Y / 2 + PEAU_SONDE, v * d.Size.Z)
						)
					end
				end
				sansPeau(d:GetFullName(), "dessus", points)
			end
			print(
				`décor principal : {#couches} couches et {#coiffe} « {regle.pieceCoiffe} » solides, {#peaux} peaux mortelles`
			)
		end
		if nbDecor == 0 then
			defaut(
				`{racine.Name}.{cheminDecor} : décor principal {if objet then "vide" else "absent"} (aucune pièce)`
			)
		end
	end

	local parRang: { [number]: any } = {}
	-- Pièces Bis<rang> de chaque bifurcation, par nom complet du dossier (une instance relue n'est pas la même clé).
	local bisParDossier: { [string]: { dossier: any, pieces: { [number]: any } } } = {}
	local fixes = {} -- solides qui ne bougent pas (couloirs, plafonds)
	local mortels = {}
	local vents, tapis, marteaux, lasers = {}, {}, {}, {}
	local zonesMortelles, rouleaux, geysers, glissants = {}, {}, {}, {} -- mécaniques des thèmes du kit
	local listeTapis = {} -- { part, f, haut }
	local mouvants = {} -- hélices et plateformes mobiles : { part, periode, pose(t) -> CFrame }
	local nbParts = 0
	for _, d in racine:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		nbParts += 1
		if not d.Anchored then
			defaut(`{d:GetFullName()} : pièce non ancrée`)
		end
		local rang = d.Name:match("^Pas(%d+)$")
		if rang then
			local n = tonumber(rang) :: number
			if parRang[n] then
				defaut(`deux pièces Pas{rang} : {parRang[n]:GetFullName()} et {d:GetFullName()}`)
			end
			parRang[n] = d
		end
		local rangBis = d.Name:match("^Bis(%d+)$")
		if rangBis then
			local dossierBis = d.Parent
			while dossierBis and dossierBis ~= racine and dossierBis:GetAttribute("Depart") == nil do
				dossierBis = dossierBis.Parent
			end
			if not dossierBis or dossierBis == racine then
				defaut(`{d:GetFullName()} : pièce Bis hors d'un dossier de bifurcation (attributs Depart et Retour)`)
			else
				local cle = dossierBis:GetFullName()
				bisParDossier[cle] = bisParDossier[cle] or { dossier = dossierBis, pieces = {} }
				bisParDossier[cle].pieces[tonumber(rangBis) :: number] = d
			end
		end
		if d:HasTag("Mortel") then
			table.insert(mortels, d)
		end
		-- Mécaniques des thèmes : la lecture du kit (celle du jeu) les accepte-t-elle ?
		for _, tag in MECANIQUES_THEMES do
			if d:HasTag(tag) then
				local p = OM.LECTEURS[tag](d:GetAttributes())
				if not p then
					defaut(`{d:GetFullName()} : {tag} aux attributs refusés par le jeu (kit/docs/contrats-kit.md)`)
				elseif OM.ZONES[tag] then
					table.insert(zonesMortelles, { part = d, tag = tag, p = p })
					if tag == "NiveauLave" then
						table.insert(mortels, d) -- une nappe de lave sous le chemin ramène au checkpoint
					end
				elseif tag == Rouleau.TAG then
					table.insert(rouleaux, { part = d, p = p })
				elseif tag == Geyser.TAG then
					table.insert(geysers, { part = d, p = p })
				elseif tag == SolGlissant.TAG then
					glissants[d] = p
				end
			end
		end
		if d:HasTag(OM.TAG_VENT) then
			local p = OM.ventDepuisAttributs(d:GetAttributes(), D)
			if not p then
				defaut(`{d:GetFullName()} : vent aux attributs refusés par le jeu (Direction, Vitesse)`)
			elseif d.CanCollide then
				defaut(`{d:GetFullName()} : un vent se traverse, il ne doit pas avoir de collision`)
			else
				local mn, mx = aabb(d.CFrame, d.Size)
				table.insert(vents, { part = d, p = p, f = forme(d.CFrame, d.Size), mn = mn, mx = mx })
			end
		end
		if d:HasTag(OM.TAG_TAPIS) then
			local p = OM.tapisDepuisAttributs(d:GetAttributes(), D)
			if not p then
				defaut(`{d:GetFullName()} : tapis roulant aux attributs refusés par le jeu (Direction, Vitesse)`)
			else
				tapis[d:GetFullName()] = p
				local _, mx = aabb(d.CFrame, d.Size)
				table.insert(listeTapis, { part = d, f = forme(d.CFrame, d.Size), haut = mx.Y })
			end
		end
		if d:HasTag(OM.TAG_HELICE) then
			local rayon = OM.rayonHelice(d.Size)
			if rayon > ReglagesKit.HELICE_RAYON_MAX then
				defaut(
					string.format(
						"%s : hélice de %.1f studs de rayon (%d au plus, HELICE_RAYON_MAX : au-delà, la surveillance "
							.. "ramène le joueur emporté)",
						d:GetFullName(),
						rayon,
						ReglagesKit.HELICE_RAYON_MAX
					)
				)
			end
			local p = OM.heliceDepuisAttributs(d:GetAttributes(), D)
			if p then
				local pose = d.CFrame
				table.insert(mouvants, {
					part = d,
					periode = 180 / math.abs(p.vitesse), -- même boîte tous les demi-tours
					pose = function(t)
						return OM.poseHelice(pose, t, p)
					end,
				})
			end
		elseif d:HasTag(OM.TAG_PLATEFORME) then
			local p = OM.plateformeDepuisAttributs(d:GetAttributes(), D)
			if p then
				local pose = d.CFrame
				table.insert(mouvants, {
					part = d,
					periode = p.periode,
					pose = function(t)
						return OM.posePlateforme(pose, t, p)
					end,
				})
			end
		end
		if d:HasTag(OM.TAG_MARTEAU) then
			local p = OM.marteauDepuisAttributs(d:GetAttributes(), D)
			if not p then
				defaut(`{d:GetFullName()} : marteau aux attributs refusés par le jeu (Pivot, Axe, Amplitude, Periode)`)
			else
				table.insert(marteaux, { part = d, p = p })
			end
		end
		if d:HasTag("Laser") then
			local p = Pieges.laserDepuisAttributs(d:GetAttributes())
			if not p then
				defaut(`{d:GetFullName()} : laser aux attributs refusés par le jeu (Depart, Arrivee, Periode)`)
			else
				table.insert(lasers, { part = d, p = p })
			end
		end
		local bouge = d:HasTag(OM.TAG_HELICE)
			or d:HasTag(OM.TAG_PLATEFORME)
			or d:HasTag(OM.TAG_BLOC)
			or d:HasTag(OM.TAG_MARTEAU)
			or d:HasTag("Effondrable")
			or d:HasTag("Laser")
			or d:HasTag(Rouleau.TAG)
			or d:HasTag(Coulant.TAG)
		for _, tag in d:GetTags() do
			bouge = bouge or OM.ZONES[tag] ~= nil
		end
		local ancetre = d.Parent
		while ancetre and ancetre ~= racine do
			if ancetre:IsA("BasePart") then
				bouge = true -- pièce portée par un obstacle : elle le suit
			end
			ancetre = ancetre.Parent
		end
		if d.CanCollide and not bouge and not d:HasTag("Mortel") then
			table.insert(fixes, d)
		end
	end
	print(`{nbParts} pièces`)

	-- Un tapis sous un vent : deux poussées qui s'ajoutent, que ni le jeu ni ce contrôle ne savent régler ensemble.
	for _, t in listeTapis do
		for _, v in vents do
			if seCroisent(t.f, v.f) and v.mn.Y <= t.haut + HAUTEUR_CORPS and v.mx.Y >= t.haut then
				defaut(
					`{t.part:GetFullName()} : tapis roulant sous le vent {v.part:GetFullName()} (ils se chevauchent)`
				)
			end
		end
	end

	-- La course d'une hélice ou d'une plateforme mobile ne traverse aucun solide fixe (elle y emporterait le joueur,
	-- ou le moteur la bloquerait) : sa boîte à chaque instant d'un cycle, contre les solides à portée.
	for _, m in mouvants do
		local taille = m.part.Size
		local poses = {}
		local mn, mx = aabb(m.pose(0), taille)
		for k = 0, math.floor(m.periode / PAS) do
			local cf = m.pose(k * PAS)
			local a1, a2 = aabb(cf, taille)
			mn, mx = mn:Min(a1), mx:Max(a2)
			table.insert(poses, cf)
		end
		for _, s in fixes do
			local s1, s2 = aabb(s.CFrame, s.Size)
			if aabbSeCroisent(mn, mx, s1, s2) then
				local o = Formes.obb(s.CFrame, s.Size)
				for k, cf in poses do
					if Formes.obbSeCroisent(Formes.obb(cf, taille), o, 0.05) then
						defaut(
							string.format(
								"%s : sa course traverse le solide fixe %s (à %.2f s)",
								m.part:GetFullName(),
								s:GetFullName(),
								(k - 1) * PAS
							)
						)
						break
					end
				end
			end
		end
	end

	-- Le chemin.
	local chemin: { Piece } = {}
	local n = 0
	for rang in parRang do
		n = math.max(n, rang)
	end
	for rang = 1, n do
		local d = parRang[rang]
		if not d then
			defaut(`pièce Pas{rang} absente (rangs 1..{n} sans trou)`)
			return
		end
		if not (d.CanCollide and d.CanQuery) or d:HasTag("Mortel") or d.Transparency >= 1 then
			defaut(
				`{d:GetFullName()} : pièce du chemin qui ne porte pas (collision, requête, transparence ou mortelle)`
			)
		end
		local piece = lirePiece(d, rang)
		if not piece then
			return
		end
		table.insert(chemin, piece)
	end
	if #chemin < 2 then
		defaut("chemin vide (aucune pièce Pas<rang>)")
		return
	end

	-- Checkpoints : sur le chemin, dans l'ordre, fixes.
	local dernier = -1
	local rangDe: { [number]: number } = {}
	for _, piece in chemin do
		local d = piece.part
		if d:HasTag("Checkpoint") then
			local numero = d:GetAttribute("Numero")
			if d:GetAttribute("Monde") ~= idMonde then
				defaut(`{piece.nom} : checkpoint sans attribut Monde = « {idMonde} »`)
			end
			if typeof(numero) ~= "number" or numero ~= dernier + 1 then
				defaut(`{piece.nom} : checkpoint {tostring(numero)} après le {dernier} (ordre du chemin)`)
			end
			if piece.mobile or piece.coule or d:HasTag("Effondrable") then
				defaut(`{piece.nom} : checkpoint sur une pièce qui bouge, disparaît ou s'effondre`)
			end
			dernier = if typeof(numero) == "number" then numero else dernier
			rangDe[dernier] = piece.rang
		end
	end
	if not chemin[1].part:HasTag("Checkpoint") or chemin[1].part:GetAttribute("Numero") ~= 0 then
		defaut(`le chemin commence par {chemin[1].nom}, pas par le checkpoint 0`)
	end
	local fin = chemin[#chemin].part
	local arrivee = Chantier.dernierCheckpoint(monde)
	if not fin:HasTag("Checkpoint") or fin:GetAttribute("Numero") ~= arrivee then
		defaut(`le chemin finit par {chemin[#chemin].nom}, pas par le checkpoint {arrivee} (l'arrivée)`)
	end
	for _, d in racine:GetDescendants() do
		if d:HasTag("Checkpoint") and not d.Name:match("^Pas%d+$") then
			defaut(`{d:GetFullName()} : checkpoint hors du chemin`)
		end
	end

	-- Bifurcations : chemin court de la pièce Pas<Depart> à la pièce Pas<Retour>, par les pièces Bis.
	local function longueurPlat(liste: { Piece }): number
		local l = 0
		for i = 2, #liste do
			local a, b = liste[i - 1].part.CFrame.Position, liste[i].part.CFrame.Position
			l += math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
		end
		return l
	end
	type Branche = { dossier: any, nom: string, pieces: { Piece } }
	local branches: { Branche } = {}
	local piecesBis: { Piece } = {}
	local departBis: { [Piece]: number } = {} -- rang de la pièce Pas où part le chemin d'une pièce Bis
	for nom, bifurcation in bisParDossier do
		local dossierBis, parRangBis = bifurcation.dossier, bifurcation.pieces
		local depart, retour = dossierBis:GetAttribute("Depart"), dossierBis:GetAttribute("Retour")
		if
			typeof(depart) ~= "number"
			or typeof(retour) ~= "number"
			or not chemin[depart]
			or not chemin[retour]
			or depart >= retour
		then
			defaut(
				`{nom} : bifurcation de Pas{tostring(depart)} à Pas{tostring(retour)} (deux rangs du chemin, le départ avant le retour)`
			)
			continue
		end
		local m = 0
		for r in parRangBis do
			m = math.max(m, r)
		end
		local liste: { Piece } = { chemin[depart] }
		local complet = true
		for r = 1, m do
			local d = parRangBis[r]
			if not d then
				defaut(`{nom} : pièce Bis{r} absente (rangs 1..{m} sans trou)`)
				complet = false
				break
			end
			if not (d.CanCollide and d.CanQuery) or d:HasTag("Mortel") or d.Transparency >= 1 then
				defaut(
					`{d:GetFullName()} : pièce du chemin qui ne porte pas (collision, requête, transparence ou mortelle)`
				)
			end
			if d:HasTag("Checkpoint") then
				defaut(`{d:GetFullName()} : checkpoint sur un chemin de bifurcation (il n'en a pas)`)
			end
			local piece = lirePiece(d, 0)
			if not piece then
				complet = false
				break
			end
			table.insert(liste, piece)
			table.insert(piecesBis, piece)
			departBis[piece] = depart
		end
		if not complet then
			continue
		end
		table.insert(liste, chemin[retour])
		local videFourche = vide(liste[1].a(0), liste[2].a(0))
		print(
			string.format(
				"%s : premier saut du chemin risqué %s -> %s, %.2f studs de vide",
				nom,
				liste[1].part.Name,
				liste[2].part.Name,
				videFourche
			)
		)
		if videFourche > VIDE_FOURCHE then
			defaut(
				string.format(
					"%s : premier saut du chemin risqué (%s -> %s) de %.2f studs de vide, %d au plus (double saut seul, sans tiret)",
					nom,
					liste[1].part.Name,
					liste[2].part.Name,
					videFourche,
					Etages.VIDE_FOURCHE
				)
			)
		end
		for rang = depart + 1, retour - 1 do
			if chemin[rang].part:HasTag("Checkpoint") then
				defaut(
					`{nom} : le checkpoint {chemin[rang].part:GetAttribute("Numero")} ({chemin[rang].part.Name}) est entre la fourche et la jonction : les deux chemins doivent mener au même checkpoint`
				)
			end
		end
		local principal = {}
		for rang = depart, retour do
			table.insert(principal, chemin[rang])
		end
		local court, long = longueurPlat(liste), longueurPlat(principal)
		print(
			string.format(
				"%s : Pas%03d -> Pas%03d, chemin sûr %.0f studs (%d pièces), chemin risqué %.0f studs (%d pièces)",
				nom,
				depart,
				retour,
				long,
				#principal - 2,
				court,
				m
			)
		)
		if court >= long then
			defaut(
				string.format(
					"%s : le chemin risqué (%.0f studs) n'est pas plus court que le sûr (%.0f)",
					nom,
					court,
					long
				)
			)
		end
		table.insert(branches, { dossier = dossierBis, nom = nom, pieces = liste })
	end
	-- Toutes les pièces où l'on pose les pieds : le chemin et les chemins de bifurcation.
	local toutes: { Piece } = table.clone(chemin)
	for _, piece in piecesBis do
		table.insert(toutes, piece)
	end

	-- Dérive d'un saut a -> b : vents traversés, tapis de départ.
	local barrages = {}
	for _, d in fixes do
		table.insert(barrages, Formes.lire(d))
	end
	local function derive(a: Forme, b: Forme, depart: Piece): Vector3?
		local montee = b.haut - a.haut
		local duree = Physique.tempsVol(montee, TOUTES)
		if duree < 0 then
			return nil
		end
		local total = Vector3.new(0, 0, 0)
		local ca, cb = centre(a), centre(b)
		for _, v in vents do
			local y1, y2 = math.min(a.haut, b.haut), math.max(a.haut, b.haut) + Physique.HAUTEUR_DOUBLE
			local horsBoite = math.max(ca.X, cb.X) < v.mn.X
				or math.min(ca.X, cb.X) > v.mx.X
				or math.max(ca.Z, cb.Z) < v.mn.Z
				or math.min(ca.Z, cb.Z) > v.mx.Z
			if not horsBoite and v.mx.Y >= y1 and v.mn.Y <= y2 then
				-- La part du vol passée dans le vent : celle du trajet (de centre à centre) au-dessus de sa zone.
				local dedans = 0
				for k = 0, 20 do
					local p = ca:Lerp(cb, k / 20)
					local point = { coins = { p, p, p, p }, haut = 0, bas = 0 }
					if seCroisent(point, v.f) then
						dedans += 1
					end
				end
				total += v.p.direction * v.p.vitesse * duree * dedans / 21
			end
		end
		-- Un tapis ne pousse plus en l'air : il ne laisse que son élan, que le dash efface (il impose sa vitesse,
		-- src/client/Capacites.luau). On le compte sur la durée d'un saut simple en courant.
		local t = tapis[depart.nom]
		local dureeSimple = Physique.tempsVol(montee, Physique.CAPACITES.course)
		if t and dureeSimple > 0 then
			total += t.direction * t.vitesse * dureeSimple
		end
		return if total.Magnitude > 0 then total else nil
	end
	-- Geysers posés sur une forme : la plus haute levée (au-dessus de son dessus) d'un jet dont la colonne part de ce
	-- dessus (pied à 1,5 stud près) et recouvre son emprise.
	local function levee(f: Forme): number
		local meilleure = 0
		for _, g in geysers do
			local cf, taille = g.part.CFrame, g.part.Size
			local pied = cf.Position.Y - taille.Y / 2
			if math.abs(pied - f.haut) <= 1.5 and seCroisent(forme(cf, taille), f) then
				meilleure = math.max(meilleure, leveeGeyser(pied + taille.Y - f.haut, g.p.vitesse))
			end
		end
		return meilleure
	end
	-- Le saut tient-il, au besoin porté par un geyser du départ (montée jusqu'à sa levée, vide à plat sans perte) ?
	local function sautPorte(a: Forme, b: Forme): boolean
		if sautTient(a, b) then
			return true
		end
		local montee = b.haut - a.haut
		return montee > 0 and montee <= levee(a) and vide(a, b) <= VIDE_PLAT
	end
	local function sautAvecDerive(a: Forme, b: Forme, depart: Piece): boolean
		if not sautPorte(a, b) then
			return false
		end
		local d = derive(a, b, depart)
		-- Le joueur vise en amont : il doit atteindre `b` décalée de la dérive, vers lui.
		return d == nil or sautPorte(a, decaler(b, -d))
	end

	-- L'emprise d'une forme en boîte alignée sur les axes (ce que prend couloirs.luau).
	local function rect(f: Forme)
		local mnx, mxx = projeter(f.coins, Vector3.new(1, 0, 0))
		local mnz, mxz = projeter(f.coins, Vector3.new(0, 0, 1))
		return { x1 = mnx, x2 = mxx, z1 = mnz, z2 = mxz, haut = f.haut }
	end

	-- Les sauts, du chemin et de chaque bifurcation.
	local plusSerre, nomSerre = math.huge, ""
	local function verifierSauts(liste: { Piece })
		for i = 1, #liste - 1 do
			local pa, pb = liste[i], liste[i + 1]
			local intitule = `saut {pa.part.Name} -> {pb.part.Name}`
			if pa.part:HasTag("Effondrable") and pb.part:HasTag("Effondrable") then
				defaut(`{pa.nom} et {pb.nom} : deux pièces qui s'effondrent de suite`)
			end
			if not pa.mobile and not pb.mobile then
				local fa, fb = pa.depart or pa.a(0), pb.a(0)
				if not sautAvecDerive(fa, fb, pa) then
					defaut(
						string.format(
							"%s impossible : vide %.2f, montée %+.1f (tenable %.2f)%s",
							intitule,
							vide(fa, fb),
							fb.haut - fa.haut,
							videTenable(fb.haut - fa.haut),
							if derive(fa, fb, pa) then ", avec la dérive d'un vent ou d'un tapis" else ""
						)
					)
					continue
				end
				local part = Couloirs.partLibre(rect(fa), rect(fb), TOUTES, barrages, COULOIR_MIN)
				if part < COULOIR_MIN then
					defaut(string.format("%s barré : %.0f %% d'arcs libres seulement", intitule, part * 100))
				elseif part < plusSerre then
					plusSerre, nomSerre = part, intitule
				end
			else
				local tranche = math.max(pa.periode, pb.periode) + 2
				local possible = {}
				for k = 0, math.floor(DUREE / PAS) do
					local t = k * PAS
					local fa, la = pa.a(t)
					local fb, lb = pb.a(t)
					possible[k + 1] = la and lb and sautAvecDerive(fa, fb, pa)
				end
				-- Couloir : aux instants où le saut tient, aucun solide fixe ne doit le barrer. Rejoué une fois par
				-- seconde au plus (c'est cher), et seulement si un solide est à portée des courses des deux pièces.
				local zone = {
					x1 = math.huge,
					x2 = -math.huge,
					z1 = math.huge,
					z2 = -math.huge,
					bas = math.huge,
					haut = -math.huge,
				}
				for k = 0, 24 do
					for _, pc in { pa, pb } do
						local r = rect((pc.a(tranche * k / 24)))
						zone.x1, zone.x2 = math.min(zone.x1, r.x1), math.max(zone.x2, r.x2)
						zone.z1, zone.z2 = math.min(zone.z1, r.z1), math.max(zone.z2, r.z2)
						zone.bas, zone.haut = math.min(zone.bas, r.haut), math.max(zone.haut, r.haut)
					end
				end
				local proches = {}
				for _, s in barrages do
					if
						s.part ~= pa.part
						and s.part ~= pb.part
						and s.mn.X <= zone.x2 + 1
						and s.mx.X >= zone.x1 - 1
						and s.mn.Z <= zone.z2 + 1
						and s.mx.Z >= zone.z1 - 1
						and s.mn.Y <= zone.haut + Physique.HAUTEUR_DOUBLE + 6
						and s.mx.Y >= zone.bas - 2
					then
						table.insert(proches, s)
					end
				end
				if #proches > 0 then
					local libre, dernier = true, -math.huge
					for k, ok in possible do
						if ok and (k - 1) * PAS - dernier >= 1 then
							dernier = (k - 1) * PAS
							local fa = pa.a(dernier)
							local fb = pb.a(dernier)
							libre = Couloirs.partLibre(rect(fa), rect(fb), TOUTES, proches, COULOIR_MIN) >= COULOIR_MIN
						end
						possible[k] = ok and libre
					end
				end
				local garantie = fenetreGarantie(possible, tranche)
				print(
					string.format(
						"%s : possible %.2f s d'affilée au moins par cycle%s",
						intitule,
						garantie,
						if #proches > 0 then ` ({#proches} solide(s) à portée, couloir rejoué)` else ""
					)
				)
				if garantie < FENETRE_MIN then
					defaut(
						string.format(
							"%s : possible %.2f s par cycle (%.1f s au moins)",
							intitule,
							garantie,
							FENETRE_MIN
						)
					)
				end
			end
		end
	end
	verifierSauts(chemin)
	for _, b in branches do
		verifierSauts(b.pieces)
	end
	if plusSerre < math.huge then
		print(string.format("couloirs : le plus serré garde %.0f %% d'arcs libres (%s)", plusSerre * 100, nomSerre))
	end

	-- Balises qu'on saute : le jeu ne compte un checkpoint que si l'on a touché le précédent. Si un saut tenable
	-- (modèle prudent, trois capacités, à un instant quelconque pour ce qui bouge) mène d'avant la balise k à après
	-- elle sans la toucher, la balise k + 1, les suivantes et l'arrivée ne comptent plus. Graphe des sauts : pièces
	-- du chemin et décor fixe horizontal (on peut s'y poser en route) ; sans la pièce de la balise k, la balise k + 1
	-- doit être hors d'atteinte depuis le départ. La balise 0 est le départ (on y arrive téléporté). Ni dérive (vent,
	-- tapis) ni décor penché n'y sont comptés.
	type Noeud = {
		nom: string,
		rang: number?,
		mobile: boolean,
		a: (number) -> (Forme, boolean),
		x1: number,
		x2: number,
		z1: number,
		z2: number,
		bas: number,
		haut: number,
	}
	local noeuds: { Noeud } = {}
	local function ajouterNoeud(nom: string, rang: number?, mobile: boolean, periode: number, a)
		local n: Noeud = {
			nom = nom,
			rang = rang,
			mobile = mobile,
			a = a,
			x1 = math.huge,
			x2 = -math.huge,
			z1 = math.huge,
			z2 = -math.huge,
			bas = math.huge,
			haut = -math.huge,
		}
		for k = 0, if mobile then 24 else 0 do
			local f = a(periode * k / 24)
			local mnx, mxx = projeter(f.coins, Vector3.new(1, 0, 0))
			local mnz, mxz = projeter(f.coins, Vector3.new(0, 0, 1))
			n.x1, n.x2, n.z1, n.z2 = math.min(n.x1, mnx), math.max(n.x2, mxx), math.min(n.z1, mnz), math.max(n.z2, mxz)
			n.bas, n.haut = math.min(n.bas, f.haut), math.max(n.haut, f.haut)
		end
		table.insert(noeuds, n)
	end
	local surChemin = {}
	for _, piece in chemin do
		surChemin[piece.part] = true
		ajouterNoeud(piece.part.Name, piece.rang, piece.mobile, piece.periode, piece.a)
	end
	for _, piece in piecesBis do
		surChemin[piece.part] = true
		ajouterNoeud(piece.part.Name, nil, piece.mobile, piece.periode, piece.a)
	end
	for _, d in fixes do
		if not surChemin[d] and math.abs(d.CFrame.YVector.Y) >= 0.999 then
			local f = forme(d.CFrame, d.Size)
			ajouterNoeud(d:GetFullName(), nil, false, 0, function()
				return f, true
			end)
		end
	end
	local portee = VIDE_PLAT + Reglages.CONTROLE_ASCENSION_BONUS_DESCENTE
	local function relie(u: Noeud, v: Noeud): boolean
		local gx = math.max(0, math.max(u.x1, v.x1) - math.min(u.x2, v.x2))
		local gz = math.max(0, math.max(u.z1, v.z1) - math.min(u.z2, v.z2))
		if gx * gx + gz * gz > portee * portee or v.bas - u.haut > math.max(MONTEE_MAX, levee(u.a(0))) then
			return false
		end
		if not (u.mobile or v.mobile) then
			return sautPorte(u.a(0), v.a(0))
		end
		for k = 0, math.floor(DUREE / 0.1) do
			local fu, lu = u.a(k * 0.1)
			local fv, lv = v.a(k * 0.1)
			if lu and lv and sautPorte(fu, fv) then
				return true
			end
		end
		return false
	end
	local voisins: { { number } } = {}
	for i, u in noeuds do
		voisins[i] = {}
		for j, v in noeuds do
			if i ~= j and relie(u, v) then
				table.insert(voisins[i], j)
			end
		end
	end
	for k = 1, arrivee - 1 do
		local r, suivant = rangDe[k], rangDe[k + 1]
		if not (r and suivant) then
			continue
		end
		local via = { [1] = 0 }
		local file = { 1 }
		local i = 1
		while file[i] and not via[suivant] do
			for _, j in voisins[file[i]] do
				if j ~= r and not via[j] then
					via[j] = file[i]
					table.insert(file, j)
				end
			end
			i += 1
		end
		if via[suivant] then
			-- Le saut qui franchit la balise : le premier, depuis le départ, qui arrive après elle sur le chemin.
			local suite = { suivant }
			while suite[1] ~= 1 do
				table.insert(suite, 1, via[suite[1]])
			end
			local de, vers = suite[1], suite[#suite]
			for x = 2, #suite do
				local rang = noeuds[suite[x]].rang
				if rang and rang > r then
					de, vers = suite[x - 1], suite[x]
					break
				end
			end
			defaut(
				`checkpoint {k} ({chemin[r].part.Name}) sautable : saut {noeuds[de].nom} -> {noeuds[vers].nom}, `
					.. `on atteint le checkpoint {k + 1} sans le toucher`
			)
		end
	end
	print(`balises : graphe de {#noeuds} pièces (chemin et décor fixe horizontal)`)

	-- Obstacles qui menacent une pièce du chemin : marteaux et lasers, fenêtre de passage libre.
	-- `utile` : un obstacle qui ne menace aucune pièce est un défaut (sauf la lave, qui peut n'être qu'un fond mortel).
	type Menace = { nom: string, tag: string, periode: number, a: (number) -> (Vector3, Vector3), utile: boolean? }
	local menaces: { [Piece]: { Menace } } = {}
	local function corps(piece: Piece): (Vector3, Vector3)
		local f = piece.a(0)
		local mnx, mxx = projeter(f.coins, Vector3.new(1, 0, 0))
		local mnz, mxz = projeter(f.coins, Vector3.new(0, 0, 1))
		return Vector3.new(mnx - MARGE_CORPS, f.haut, mnz - MARGE_CORPS),
			Vector3.new(mxx + MARGE_CORPS, f.haut + HAUTEUR_CORPS, mxz + MARGE_CORPS)
	end
	local function menacer(m: Menace)
		local touchees = 0
		for _, piece in toutes do
			local mn, mx = corps(piece)
			for k = 0, math.floor(m.periode / PAS) do
				local a1, a2 = m.a(k * PAS)
				if aabbSeCroisent(a1, a2, mn, mx) then
					menaces[piece] = menaces[piece] or {}
					table.insert(menaces[piece], m)
					touchees += 1
					break
				end
			end
		end
		if touchees == 0 and m.utile ~= false then
			defaut(`{m.nom} : ne menace aucune pièce du chemin (obstacle inutile, ou mal placé)`)
		end
	end
	local VIDE_MN, VIDE_MX = Vector3.one * math.huge, -Vector3.one * math.huge -- boîte vide : aucune menace
	for _, z in zonesMortelles do
		local d, p, zone = z.part, z.p, OM.ZONES[z.tag]
		local pose, taille = d.CFrame, d.Size
		menacer({
			nom = d:GetFullName(),
			tag = z.tag,
			periode = p.periode,
			utile = z.tag ~= "NiveauLave",
			a = function(t)
				local cf, demi = zone(pose, taille, t, p)
				if not cf then
					return VIDE_MN, VIDE_MX
				end
				return aabb(cf, demi * 2)
			end,
		})
	end
	for _, rl in rouleaux do
		local d, p = rl.part, rl.p
		local pose, taille = d.CFrame, d.Size
		menacer({
			nom = d:GetFullName(),
			tag = Rouleau.TAG,
			periode = p.periode,
			a = function(t)
				if (Rouleau.etatRouleau(t, p)) ~= "roule" then
					return VIDE_MN, VIDE_MX -- immobile au départ : il ne pousse pas
				end
				return aabb(Rouleau.centreRouleau(pose, t, p), taille)
			end,
		})
	end
	for _, mt in marteaux do
		local d, p = mt.part, mt.p
		local pose, taille = d.CFrame, d.Size
		local nom = d:GetFullName()
		menacer({
			nom = nom,
			tag = OM.TAG_MARTEAU,
			periode = p.periode,
			a = function(t)
				return aabb(OM.poseMarteau(pose, t, p), taille)
			end,
		})
		-- Il balaie le passage, sans entrer dans la pièce qu'il survole.
		for _, piece in toutes do
			local f = piece.a(0)
			local mnx, mxx = projeter(f.coins, Vector3.new(1, 0, 0))
			local mnz, mxz = projeter(f.coins, Vector3.new(0, 0, 1))
			local mn, mx = Vector3.new(mnx, f.bas, mnz), Vector3.new(mxx, f.haut - 0.2, mxz)
			for k = 0, math.floor(p.periode / PAS) do
				local a1, a2 = aabb(OM.poseMarteau(pose, k * PAS, p), taille)
				if aabbSeCroisent(a1, a2, mn, mx) then
					defaut(`{nom} : sa tête rentre dans {piece.nom}`)
					break
				end
			end
		end
	end
	for _, lz in lasers do
		local d, p = lz.part, lz.p
		local taille, rotation = d.Size, d.CFrame.Rotation
		if d.CanCollide or d.CanTouch or d.CanQuery then
			defaut(`{d:GetFullName()} : un laser n'est ni solide, ni touchable (CanTouch), ni interrogeable (CanQuery)`)
		end
		menacer({
			nom = d:GetFullName(),
			tag = "Laser",
			periode = p.periode,
			a = function(t)
				return aabb(CFrame.new(Pieges.positionLaser(t, p)) * rotation, taille)
			end,
		})
	end
	for piece, liste in menaces do
		if piece.part:HasTag("Checkpoint") then
			defaut(`{piece.nom} : checkpoint menacé par {liste[1].nom} (on y réapparaît)`)
		end
		local mn, mx = corps(piece)
		local pmax = 0
		for _, m in liste do
			pmax = math.max(pmax, m.periode)
		end
		local possible = {}
		for k = 0, math.floor(DUREE / PAS) do
			local libre = true
			for _, m in liste do
				local a1, a2 = m.a(k * PAS)
				if aabbSeCroisent(a1, a2, mn, mx) then
					libre = false
					break
				end
			end
			possible[k + 1] = libre
		end
		local garantie = fenetreGarantie(possible, pmax + 2)
		print(
			string.format(
				"%s : %d obstacle(s), passage libre %.2f s au moins par cycle",
				piece.part.Name,
				#liste,
				garantie
			)
		)
		if garantie < FENETRE_MIN then
			defaut(
				string.format("%s : passage libre %.2f s par cycle (%.1f s au moins)", piece.nom, garantie, FENETRE_MIN)
			)
		end
	end

	-- Tapis à contre-sens et vents sur le chemin et ses bifurcations : le joueur avance encore à la marche.
	local listes = { chemin }
	for _, br in branches do
		table.insert(listes, br.pieces)
	end
	local marche = Physique.vitesseSol(0)
	for _, liste in listes do
		for i, piece in liste do
			local t = tapis[piece.nom]
			local suivante = liste[i + 1]
			if t and suivante then
				local sens = centre(suivante.a(0)) - centre(piece.a(0))
				sens = Vector3.new(sens.X, 0, sens.Z).Unit
				local contre = -t.direction:Dot(sens) * t.vitesse
				if contre > marche - 4 then
					defaut(
						string.format(
							"%s : tapis à contre-sens à %.1f studs/s, on n'avance plus à la marche",
							piece.nom,
							contre
						)
					)
				end
			end
		end
	end
	for _, v in vents do
		if v.p.vitesse > 0.75 * marche then
			for _, piece in toutes do
				local f = piece.a(0)
				if seCroisent(f, v.f) and v.mn.Y <= f.haut + HAUTEUR_CORPS and v.mx.Y >= f.haut then
					defaut(
						string.format(
							"%s : vent de %.0f studs/s sur %s, on ne le remonte plus à la marche",
							v.part:GetFullName(),
							v.p.vitesse,
							piece.nom
						)
					)
					break
				end
			end
		end
	end

	-- Sol glissant à l'arrivée d'un saut : assez long dans le sens du saut pour s'arrêter en freinant dès l'atterrissage.
	for _, liste in listes do
		for i = 2, #liste do
			local piece = liste[i]
			local p = glissants[piece.part]
			if p then
				local sens = centre(piece.a(0)) - centre(liste[i - 1].a(0))
				sens = Vector3.new(sens.X, 0, sens.Z)
				if sens.Magnitude > 0 then
					local mn, mx = projeter(piece.a(0).coins, sens.Unit)
					local besoin = freinage(VITESSE_ARRIVEE, VITESSE_ARRIVEE, p.inertie) + Physique.MARGE_BORD
					if mx - mn < besoin then
						defaut(
							string.format(
								"%s : sol glissant de %.1f studs dans le sens du saut, il en faut %.1f pour s'arrêter (Inertie %.1f)",
								piece.nom,
								mx - mn,
								besoin,
								p.inertie
							)
						)
					end
				end
			end
		end
	end

	-- Monde refait avec le catalogue des étages : une pièce Pas au moins dans un étage (dossier à l'attribut Forme).
	local function etageDe(part)
		local a = part.Parent
		while a and a ~= racine do
			if a:GetAttribute("Forme") ~= nil then
				return a
			end
			a = a.Parent
		end
		return nil
	end
	local refait = false
	for _, piece in chemin do
		refait = refait or etageDe(piece.part) ~= nil
	end

	-- Forme du monde : un zigzag d'étages qui montent (pas pour une carte en chantier, qui garde sa forme d'avant).
	if Chantier.enCours(monde.id) then
		print(`forme : monde en construction (outils/monde/chantier.luau), zigzag pas encore exigé`)
	else
		local points = {}
		for _, piece in chemin do
			local f = piece.a(0)
			local c = centre(f)
			table.insert(points, Vector3.new(c.X, f.haut, c.Z))
		end
		local liste = etages(points)
		if refait then
			-- Monde refait : ses étages sont ses dossiers d'étage (Etages.luau), dans l'ordre du chemin ; un étage qui tourne
			-- (vague 2c) a des demi-tours qui ne sont pas des changements d'étage.
			liste = {}
			local cle, somme, compte = nil, 0, 0
			for k, piece in chemin do
				local e = etageDe(piece.part)
				local nom = if e then e:GetFullName() else nil
				if nom ~= cle and compte > 0 then
					table.insert(liste, somme / compte)
					somme, compte = 0, 0
				end
				cle = nom
				somme += points[k].Y
				compte += 1
			end
			table.insert(liste, somme / compte)
		end
		local montent = #liste > 0
		for e = 2, #liste do
			montent = montent and liste[e] >= liste[e - 1] + ETAGE_MONTEE
		end
		local hauteurs = {}
		for _, h in liste do
			table.insert(hauteurs, string.format("%.0f", h))
		end
		print(`forme : {#liste} étages, hauteurs moyennes {table.concat(hauteurs, ", ")}`)
		if #liste < ETAGES_MIN or not montent then
			defaut(
				`zigzag : {#liste} étages (hauteurs moyennes {table.concat(hauteurs, ", ")}), {ETAGES_MIN} étages qui montent `
					.. `d'au moins {ETAGE_MONTEE} studs chacun attendus`
			)
		end
	end

	-- Plafonds bas et zone mortelle.
	local hauteurLibre = Reglages.CONTROLE_HAUTEUR_LIBRE
	for _, piece in toutes do
		local f = piece.a(0)
		for _, s in fixes do
			if s == piece.part then
				continue
			end
			local fs_ = forme(s.CFrame, s.Size)
			local _, sy = aabb(s.CFrame, s.Size)
			local dessous = s.CFrame.Position.Y - (sy.Y - s.CFrame.Position.Y)
			if dessous > f.haut + 0.01 and dessous < f.haut + hauteurLibre and vide(f, fs_) == 0 then
				local recouvre = false
				-- Chevauchement d'au moins un demi-stud (un bord qui affleure ne gêne pas).
				for _, c in fs_.coins do
					recouvre = recouvre or vide({ coins = { c, c, c, c }, haut = 0, bas = 0 }, f) == 0
				end
				if recouvre or seCroisent(decaler(fs_, Vector3.new(0.5, 0, 0)), f) then
					defaut(
						string.format(
							"plafond bas : %s à %.1f au-dessus de %s",
							s:GetFullName(),
							dessous - f.haut,
							piece.nom
						)
					)
				end
			end
		end
	end
	-- Décor solide dans le volume du joueur (QA du 2026-12-22, cône du Volcan solide) : ce que le plafond bas ne voit
	-- pas, un solide fixe hors du chemin qui part de plus bas que le dessus de la pièce et monte dans la colonne de
	-- HAUTEUR_LIBRE studs au-dessus d'elle (cône, rocher, mur). Volume du joueur : son emprise (BORD_VOLUME en retrait), de
	-- MARCHE à HAUTEUR_LIBRE au-dessus d'elle ; un bloc s'y juge par intersection exacte des boîtes, une autre forme
	-- (cylindre, boule, coin : Formes.distance) par points, au pas de la moitié de sa plus petite dimension (relecture
	-- du 2026-12-22 : au pas d'un stud, un solide de moins d'un stud d'épaisseur passait entre les points).
	for _, piece in toutes do
		local f = piece.a(0)
		local c1, c2, c4 = f.coins[1], f.coins[2], f.coins[4]
		local lu, lv = (c2 - c1).Magnitude, (c4 - c1).Magnitude
		local x1, x2 = projeter(f.coins, Vector3.new(1, 0, 0))
		local z1, z2 = projeter(f.coins, Vector3.new(0, 0, 1))
		local y1, y2 = f.haut + MARCHE, f.haut + hauteurLibre
		for _, b in barrages do
			if
				b.part == piece.part
				or b.part.Name:match("^Pas%d+$")
				or b.part.Name:match("^Bis%d+$")
				or b.mn.Y > f.haut + 0.01
				or b.mx.Y < y1
				or b.mn.X > x2
				or b.mx.X < x1
				or b.mn.Z > z2
				or b.mx.Z < z1
			then
				continue
			end
			local trouve: Vector3? = nil
			-- Retrait de BORD_VOLUME, jamais plus de la moitié de la pièce (une pièce de moins d'un stud de large).
			local bu, bv = math.min(BORD_VOLUME, lu / 2), math.min(BORD_VOLUME, lv / 2)
			if b.forme == "Bloc" then
				-- Bloc : intersection exacte de deux boîtes orientées (un mur plus fin que tout pas d'échantillonnage est vu).
				local eu, ev, haut = (c2 - c1).Unit, (c4 - c1).Unit, Vector3.new(0, 1, 0)
				local milieu = c1 + (c2 - c1) / 2 + (c4 - c1) / 2
				local volume = {
					c = Vector3.new(milieu.X, (y1 + y2) / 2, milieu.Z),
					axes = { eu, haut, ev },
					h = { lu / 2 - bu, (y2 - y1) / 2, lv / 2 - bv },
				}
				if Formes.obbSeCroisent(volume, { c = b.c, axes = { b.r, b.u, b.l }, h = { b.hx, b.hy, b.hz } }) then
					local d = b.c - volume.c
					trouve = volume.c
						+ eu * math.clamp(d:Dot(eu), -volume.h[1], volume.h[1])
						+ ev * math.clamp(d:Dot(ev), -volume.h[3], volume.h[3])
				end
			else
				-- Boule, cylindre, coin : points de l'emprise et de la colonne, à un pas d'au plus la moitié de la plus
				-- petite dimension du solide (0,1 stud au moins, un stud et un demi-stud au plus), sur la seule part du
				-- volume du joueur que couvre la boîte englobante du solide (le pas fin ne coûte que là).
				local pas = math.clamp(math.min(b.hx, b.hy, b.hz), 0.1, 1)
				local eu, ev = (c2 - c1).Unit, (c4 - c1).Unit
				local u1, u2, v1, v2 = math.huge, -math.huge, math.huge, -math.huge
				for _, x in { b.mn.X, b.mx.X } do
					for _, z in { b.mn.Z, b.mx.Z } do
						local d = Vector3.new(x - c1.X, 0, z - c1.Z)
						u1, u2 = math.min(u1, d:Dot(eu)), math.max(u2, d:Dot(eu))
						v1, v2 = math.min(v1, d:Dot(ev)), math.max(v2, d:Dot(ev))
					end
				end
				u1, u2 = math.max(u1, bu), math.min(u2, lu - bu)
				v1, v2 = math.max(v1, bv), math.min(v2, lv - bv)
				local ya, yb = math.max(y1, b.mn.Y), math.min(y2, b.mx.Y)
				if u1 <= u2 and v1 <= v2 and ya <= yb then
					local nu, nv = math.max(1, math.ceil((u2 - u1) / pas)), math.max(1, math.ceil((v2 - v1) / pas))
					local pasY = math.min(0.5, pas)
					local ny = math.max(1, math.ceil((yb - ya) / pasY))
					for i = 0, nu do
						for j = 0, nv do
							local p = c1 + eu * (u1 + (u2 - u1) * i / nu) + ev * (v1 + (v2 - v1) * j / nv)
							for k = 0, ny do
								local y = ya + (yb - ya) * k / ny
								if Formes.distance(b, p.X, y, p.Z) == 0 then
									trouve = Vector3.new(p.X, y, p.Z)
									break
								end
							end
							if trouve then
								break
							end
						end
						if trouve then
							break
						end
					end
				end
			end
			if trouve then
				defaut(
					string.format(
						"solide dans le volume du joueur : %s monte à %.1f studs au-dessus de %s (en %.0f, %.0f)",
						b.nom,
						b.mx.Y - f.haut,
						piece.nom,
						trouve.X,
						trouve.Z
					)
				)
			end
		end
	end

	local plusBas = math.huge
	for _, piece in toutes do
		plusBas = math.min(plusBas, piece.a(0).haut)
	end
	for _, piece in toutes do
		local c = centre(piece.a(0))
		local dessous = false
		for _, m in mortels do
			local mn, mx = aabb(m.CFrame, m.Size)
			if c.X >= mn.X and c.X <= mx.X and c.Z >= mn.Z and c.Z <= mx.Z and mx.Y < plusBas - 5 then
				dessous = true
			end
		end
		if not dessous then
			defaut(`{piece.nom} : aucune zone mortelle dessous (une chute doit ramener vite au checkpoint)`)
		end
	end

	-- Longueur du chemin (méthode de la QA : centres des Pas successifs, à plat).
	local longueur = longueurPlat(chemin)
	print(
		string.format(
			"longueur du chemin : %.0f studs (%.1f min à la marche, sans les sauts ni l'attente)%s",
			longueur,
			longueur / 16 / 60,
			if refait then `, {LONGUEUR_MIN} au moins` else " (pas encore imposée : monde pas refait)"
		)
	)
	if refait and longueur < LONGUEUR_MIN then
		defaut(string.format("longueur du chemin : %.0f studs, %d au moins (critère 12)", longueur, LONGUEUR_MIN))
	end

	-- Chemin replié : deux pièces Pas qui ne se suivent pas ne se superposent pas, même presque (vague 2c : la pièce qui
	-- suivait la jonction d'une bifurcation se posait dessus). Superposées : qui se tient au centre de l'une touche
	-- l'autre de son tronc (son emprise à CORPS_CHUTE près) et l'a dans le corps ou sous les pieds (dessus à moins
	-- d'HAUTEUR_CORPS l'un de l'autre). Mesuré sur les cinq mondes (dessus à moins de 5 studs) : jonctions fautives à 1,4
	-- et 4,5 studs de centre à centre ; une fois corrigées, les plus proches (pied de tour, retour après une pièce qui
	-- bouge) à 10,7 studs, loin du seuil.
	do
		local formes = {}
		for i, piece in chemin do
			formes[i] = piece.a(0)
		end
		local function point(c: Vector3): Forme
			return { coins = { c, c, c, c }, haut = 0, bas = 0 }
		end
		for i = 1, #chemin - 2 do
			local fa = formes[i]
			local ca = centre(fa)
			for j = i + 2, #chemin do
				local fb = formes[j]
				local cb = centre(fb)
				local denivele = math.abs(fb.haut - fa.haut)
				if denivele < HAUTEUR_CORPS and (ca - cb).Magnitude < 40 then
					local d = math.min(vide(point(ca), fb), vide(point(cb), fa))
					if d <= CORPS_CHUTE then
						defaut(
							string.format(
								"%s et %s, qui ne se suivent pas, se superposent (centres à %.1f studs, dénivelé %.1f) : le chemin se replie",
								chemin[i].part.Name,
								chemin[j].part.Name,
								(ca - cb).Magnitude,
								denivele
							)
						)
					end
				end
			end
		end
	end

	-- Variété des étages (mondes refaits avec outils/monde/Etages.luau).
	if refait then
		local formeConnue = {}
		for _, f in FORMES do
			formeConnue[f] = true
		end
		local suite, vus, horsEtage = {}, {}, {}
		for _, piece in chemin do
			local e = etageDe(piece.part)
			if not e then
				table.insert(horsEtage, piece.part.Name)
			elseif #suite == 0 or suite[#suite]:GetFullName() ~= e:GetFullName() then
				if vus[e:GetFullName()] then
					defaut(`{e:GetFullName()} : le chemin y revient après en être sorti (un étage d'un seul tenant)`)
				end
				vus[e:GetFullName()] = true
				table.insert(suite, e)
			end
		end
		if #horsEtage > 0 then
			defaut(
				`{#horsEtage} pièce(s) du chemin hors de tout étage (dossier à l'attribut Forme), dont {horsEtage[1]}`
			)
		end
		local distinctes, noms = {}, {}
		local nbDistinctes = 0
		for k, e in suite do
			local f = e:GetAttribute("Forme")
			table.insert(noms, `{e.Name}:{tostring(f)}`)
			if not formeConnue[f] then
				defaut(`{e:GetFullName()} : forme « {tostring(f)} » inconnue (Etages.FORMES)`)
			elseif not distinctes[f] then
				distinctes[f] = true
				nbDistinctes += 1
			end
			if k > 1 and suite[k - 1]:GetAttribute("Forme") == f then
				defaut(`étages {suite[k - 1].Name} et {e.Name} de même forme « {tostring(f)} » d'affilée`)
			end
			if f == "bifurcation" then
				local a = false
				for _, b in branches do
					a = a or b.dossier:IsDescendantOf(e)
				end
				if not a then
					defaut(
						`{e:GetFullName()} : étage « bifurcation » sans chemin risqué valide (dossier Bifurcation)`
					)
				end
			end
		end
		print(`formes : {nbDistinctes} différentes, {table.concat(noms, " ")}`)
		if nbDistinctes < FORMES_MIN then
			defaut(`{nbDistinctes} formes d'étage, {FORMES_MIN} au moins (critère 11)`)
		end
		if #branches == 0 then
			defaut("aucune bifurcation (critère 11)")
		end

		-- Sauts identiques : même obstacle à l'arrivée (tags de la pièce et de ce qui la menace), même vide.
		local function obstacle(piece: Piece): string
			local tags = piece.part:GetTags()
			for _, m in menaces[piece] or {} do
				table.insert(tags, m.tag)
			end
			table.sort(tags)
			return if #tags == 0 then "dalle" else table.concat(tags, "+")
		end
		for _, liste in listes do
			local cle, ecart, debut, n = nil, 0, 1, 0
			for i = 1, #liste - 1 do
				local pa, pb = liste[i], liste[i + 1]
				local e = vide(pa.depart or pa.a(0), pb.a(0))
				local c = obstacle(pb)
				if c == cle and math.abs(e - ecart) <= ECART_IDENTIQUE * math.max(ecart, e) then
					n += 1
				else
					cle, ecart, debut, n = c, e, i, 1
				end
				if n == SAUTS_IDENTIQUES_MAX + 1 then
					defaut(
						string.format(
							"%d sauts identiques d'affilée de %s à %s (%s, vide %.1f à %d %% près) : varier l'obstacle ou l'écart",
							n,
							liste[debut].part.Name,
							pb.part.Name,
							cle,
							ecart,
							ECART_IDENTIQUE * 100
						)
					)
				end
			end
		end

		-- Chutes sur un tronçon franchi (spec, « Forme d'un monde ») : qui tombe d'une pièce P ne doit pas se poser sur
		-- une pièce Q d'un tronçon déjà franchi (checkpoint plus petit) : il repartirait d'avant son checkpoint au lieu
		-- d'y être renvoyé. Q est sous P, à moins de MARGE_CHUTE studs à plat de son emprise (un saut debout manqué,
		-- CONTROLE_VIDE : on ne compte ni l'élan de la course ni le dash, hors modèle), et une zone mortelle (Mortel,
		-- nappe de lave) dont le dessus est entre les deux doit couvrir tout ce bout de Q (points d'un stud : le corps,
		-- de CORPS_CHUTE de demi-largeur, la touche), sauf là où une pièce fixe du chemin entre les deux arrête la chute
		-- (c'est alors la paire P, R qui compte). Toléré :
		-- Q de l'étage de P, ou de celui du checkpoint de P (la spire d'en dessous d'une spirale ou d'une tour, même
		-- juste après le checkpoint qui la couronne : on retombe d'un tour au plus, une perte de temps).
		local function tronconDe(rang: number): number
			local t = -1
			for k, r in rangDe do
				if r <= rang and k > t then
					t = k
				end
			end
			return t
		end
		type Chute = {
			piece: Piece,
			troncon: number,
			etage: any,
			poses: { Forme },
			bas: number,
			haut: number,
			arrete: boolean,
		}
		local chutes: { Chute } = {}
		for _, piece in toutes do
			local poses = {}
			for k = 0, if piece.mobile then 11 else 0 do
				table.insert(poses, (piece.a(piece.periode * k / 12)))
			end
			local bas, haut = math.huge, -math.huge
			for _, f in poses do
				bas, haut = math.min(bas, f.haut), math.max(haut, f.haut)
			end
			table.insert(chutes, {
				piece = piece,
				troncon = tronconDe(departBis[piece] or piece.rang),
				etage = etageDe(piece.part),
				poses = poses,
				bas = bas,
				haut = haut,
				arrete = not (piece.mobile or piece.coule or piece.part:HasTag("Effondrable")),
			})
		end
		local fonds = {}
		for _, m in mortels do
			local cf, taille = m.CFrame, m.Size
			if m:IsA("Part") and m.Shape.Name == "Cylinder" and math.abs(cf.XVector.Y) > 0.999 then
				-- Disque à plat (peau du cône du Volcan) : son carré inscrit ; sa boîte entière couvrirait des chutes
				-- que le disque ne couvre pas.
				local cote = math.min(taille.Y, taille.Z) / math.sqrt(2)
				cf, taille = CFrame.new(cf.Position), Vector3.new(cote, taille.X, cote)
			end
			table.insert(fonds, { f = forme(cf, taille), haut = cf.Position.Y + taille.Y / 2 })
		end
		local function boite(poses: { Forme }, marge: number)
			local x1, x2, z1, z2 = math.huge, -math.huge, math.huge, -math.huge
			for _, f in poses do
				local a1, a2 = projeter(f.coins, Vector3.new(1, 0, 0))
				local b1, b2 = projeter(f.coins, Vector3.new(0, 0, 1))
				x1, x2, z1, z2 = math.min(x1, a1), math.max(x2, a2), math.min(z1, b1), math.max(z2, b2)
			end
			return x1 - marge, x2 + marge, z1 - marge, z2 + marge
		end
		local nbChutes = 0
		for _, p in chutes do
			local px1, px2, pz1, pz2 = boite(p.poses, MARGE_CHUTE)
			for _, q in chutes do
				if
					q.troncon >= p.troncon
					or q.etage == p.etage
					or q.etage == etageDe(chemin[rangDe[p.troncon]].part)
					or q.haut >= p.bas
				then
					continue
				end
				local qx1, qx2, qz1, qz2 = boite(q.poses, 0)
				local x1, x2, z1, z2 = math.max(px1, qx1), math.min(px2, qx2), math.max(pz1, qz1), math.min(pz2, qz2)
				if x1 > x2 or z1 > z2 then
					continue
				end
				local trou = nil
				for x = x1, x2 + 0.5, 1 do
					for z = z1, z2 + 0.5, 1 do
						local c = Vector3.new(math.min(x, x2), 0, math.min(z, z2))
						local point: Forme = { coins = { c, c, c, c }, haut = 0, bas = 0 }
						local surQ, presP, couvert = false, false, false
						for _, f in q.poses do
							surQ = surQ or vide(point, f) == 0
						end
						for _, f in p.poses do
							presP = presP or vide(point, f) <= MARGE_CHUTE
						end
						for _, m in fonds do
							couvert = couvert
								or (m.haut > q.haut and m.haut <= p.bas and vide(point, m.f) <= CORPS_CHUTE)
						end
						for _, r in chutes do
							if couvert then
								break
							end
							couvert = r ~= p
								and r.arrete
								and r.haut > q.haut
								and r.haut <= p.bas
								and vide(point, r.poses[1]) <= CORPS_CHUTE
						end
						if surQ and presP and not couvert then
							trou = c
							break
						end
					end
					if trou then
						break
					end
				end
				if trou then
					nbChutes += 1
					defaut(
						string.format(
							"chute sur un tronçon franchi : de %s (checkpoint %d) on tombe sur %s (checkpoint %d, %.0f studs plus bas, en %.0f, %.0f) sans zone mortelle entre les deux",
							p.piece.nom,
							p.troncon,
							q.piece.part.Name,
							q.troncon,
							p.bas - q.haut,
							trou.X,
							trou.Z
						)
					)
				end
			end
		end
		print(`chutes sur un tronçon franchi : {nbChutes}`)
	end

	-- Étages qui tournent et obstacles variés (spec vague 2c, critères 17 à 19), mondes refaits.
	if refait then
		local parEtage, ordre = {}, {}
		for _, piece in toutes do
			local e = etageDe(piece.part)
			if e then
				local cle = e:GetFullName()
				if not parEtage[cle] then
					parEtage[cle] = { etage = e, pas = {}, coins = {} }
					table.insert(ordre, cle)
				end
				if piece.rang > 0 then
					table.insert(parEtage[cle].pas, piece)
				end
				for _, c in piece.a(0).coins do
					table.insert(parEtage[cle].coins, c)
				end
			end
		end
		table.sort(ordre, function(a, b)
			return (parEtage[a].etage:GetAttribute("Numero") or 0) < (parEtage[b].etage:GetAttribute("Numero") or 0)
		end)
		local function centres(liste: { Piece }): { Vector3 }
			local pts = {}
			for _, piece in liste do
				table.insert(pts, piece.part.CFrame.Position)
			end
			return pts
		end
		local resume = {}
		for _, cle in ordre do
			local E = parEtage[cle]
			table.sort(E.pas, function(a, b)
				return a.rang < b.rang
			end)
			local suites = { E.pas }
			for _, br in branches do
				if br.dossier:IsDescendantOf(E.etage) then
					table.insert(suites, { table.unpack(br.pieces, 2, #br.pieces - 1) }) -- les Bis seules
				end
			end
			local plusLong = 0
			for _, suite in suites do
				local corde, de, a = segmentDroit(centres(suite))
				plusLong = math.max(plusLong, corde)
				if corde > SEGMENT_MAX then
					defaut(
						string.format(
							"%s : segment droit de %.0f studs de %s à %s (%d au plus, critère 17)",
							cle,
							corde,
							suite[de].part.Name,
							suite[a].part.Name,
							SEGMENT_MAX
						)
					)
				end
			end
			local r = etirement(E.coins)
			if r > ETIREMENT_MAX then
				defaut(
					string.format(
						"%s : étage étiré, %.1f fois plus long que large (%d au plus, critère 18)",
						cle,
						r,
						ETIREMENT_MAX
					)
				)
			end
			table.insert(
				resume,
				string.format("%s:%s %.0f/%.1f", E.etage.Name, tostring(E.etage:GetAttribute("Forme")), plusLong, r)
			)
		end
		print(
			`étages (ligne droite la plus longue en studs / étirement) : {table.concat(resume, " ")}, {SEGMENT_MAX} et {ETIREMENT_MAX} au plus`
		)
		-- Chemin entier, frontières d'étages comprises (pièces Pas seules : voir SEGMENT_ECART_MAX).
		local corde, de, a = segmentDroit(centres(chemin), SEGMENT_ECART_MAX)
		print(
			string.format(
				"ligne droite la plus longue sur le chemin entier : %.0f studs (Pas%d à Pas%d), %d au plus",
				corde,
				de,
				a,
				SEGMENT_MAX
			)
		)
		if corde > SEGMENT_MAX then
			defaut(
				string.format(
					"chemin entier : segment droit de %.0f studs de %s à %s, d'un étage au suivant (%d au plus, critère 17)",
					corde,
					chemin[de].part.Name,
					chemin[a].part.Name,
					SEGMENT_MAX
				)
			)
		end

		-- Types d'obstacles du kit sur le chemin : ceux de ses pièces, de ce qui les menace, des vents qu'on traverse.
		local types = {}
		local function noter(tag: string)
			if table.find(TYPES_KIT, tag) then
				types[tag] = true
			end
		end
		for _, piece in toutes do
			for _, tag in piece.part:GetTags() do
				noter(tag)
			end
			for _, m in menaces[piece] or {} do
				noter(m.tag)
			end
		end
		for _, v in vents do
			for _, liste in listes do
				for i = 1, #liste - 1 do
					local a, b = liste[i].a(0), liste[i + 1].a(0)
					local ca, cb = centre(a), centre(b)
					for k = 0, 20 do
						local p = ca:Lerp(cb, k / 20)
						-- Les coins sont à plat : la hauteur des pieds suit celle des dessus, le corps doit être dans le vent.
						local y = a.haut + (b.haut - a.haut) * k / 20
						local dedans = v.mn.Y <= y + HAUTEUR_CORPS and v.mx.Y >= y
						if dedans and seCroisent({ coins = { p, p, p, p }, haut = 0, bas = 0 }, v.f) then
							noter(OM.TAG_VENT)
						end
					end
				end
			end
		end
		local noms = {}
		for tag in types do
			table.insert(noms, tag)
		end
		table.sort(noms)
		print(`types d'obstacles du kit sur le chemin : {#noms} ({table.concat(noms, ", ")}), {TYPES_MIN} au moins`)
		if #noms < TYPES_MIN then
			defaut(`{#noms} types d'obstacles du kit sur le chemin, {TYPES_MIN} au moins (critère 19)`)
		end
	end

	-- Durée : de quoi tenir 8 à 12 minutes (repère, pas un défaut).
	print(
		string.format(
			"%d pièces de chemin, %d checkpoints, %d obstacles mobiles ou mortels",
			#chemin,
			dernier + 1,
			#marteaux + #lasers + #vents + #zonesMortelles + #rouleaux + #geysers
		)
	)
end

for _, fichier in fichiers do
	verifierCarte(fichier)
end
print(`\ndéfauts : {defauts}`)
if defauts > 0 then
	process.exit(1)
end
