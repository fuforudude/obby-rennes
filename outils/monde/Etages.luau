-- Catalogue commun des formes d'étage des mondes « parcours » (spec docs/specs/2026-12-15-agrandissement-vague2.md,
-- « Vague 2b », critères 11 à 14). Il pose le chemin (pièces « Pas<rang> », checkpoints, bifurcations) ; le monde lui
-- donne son thème (palette, dalles, balises, obstacles, décor). Contrôle : outils/monde/verifier-mondes.luau.
--
-- API (pour les générateurs des mondes) :
--   local Etages = require("./Etages")(R, biblio)
--   local res = Etages.construire({
--     racine = modele, monde = "jungle", nomDepart = "Jungle", arrivee = "Cœur du temple",
--     depart = Vector3 (centre du dessus du checkpoint 0), cap = Vector3 (direction de départ, horizontale),
--     theme = {
--       dalle = function(ctx) -> BasePart            -- pièce simple ; ctx.style = forme de l'étage, ou « carrefour »,
--                                                     -- « jonction » (bifurcation)
--       balise = function(ctx) -> BasePart           -- checkpoint = zone de repos (large, sans obstacle) ; ctx.numero,
--                                                     -- ctx.nom (la zone qui suit), ctx.final ; Etages pose tag et attributs
--       obstacles = { [lettre] = Obstacle },         -- voir plus bas ; « d » = dalle simple (theme.dalle)
--       decor = function(info) end?,                 -- appelé après chaque étage avec sa géométrie (info ci-dessous)
--     },
--     etages = { { forme = …, cap = Vector3?, montee = …, <paramètres de la forme>, etapes = { { nom, recette, d? } },
--                  risque = "…" (bifurcation : recette du chemin court) }, … },
--   })
--   -> res = { longueur, rang, arrivee = boîte, emprises = { boîtes }, etages = { info } }
--   Un étage peut porter `role` (« PassageMarquant », « DefiFinal ») : attribut Role de son dossier (spec, critère 14).
--
-- Formes (Etages.FORMES) et leurs paramètres (toutes : `cap`, direction principale, rejointe par un virage de
-- `virage` studs de rayon au début de l'étage ; `montee`, hauteur gagnée) :
--   couloir      plan, longueur, ondulation (écart latéral, 4), onde (80)
--   ilots        plan, longueur, largeur (zigzag latéral), pas (avance par îlot, 26), relief (hauteur gagnée puis
--                rendue un îlot sur deux, 0) : sauts dans plusieurs directions
--   spirale      rayon, tours, sens (±1) : autour d'un pilier ou d'un décor (info.centre, info.rayon)
--   tour         approche (ligne droite avant la montée), rayon, tours, sens : montée serrée, sauts courts
--   epingles     largeur (longueur d'une branche), branches, ecart (entre deux branches), sens : virages serrés
--   bifurcation  plan, longueur, corde (de la fourche à la jonction), ampleur (écart du chemin sûr), sens ; le chemin
--                « Pas » (sûr et long) contourne, le chemin court et risqué (`risque`) va tout droit : pièces « Bis<rang> »
--                dans un dossier « Bifurcation » (attributs Depart et Retour : rangs des pièces Pas où il part et
--                revient, sans checkpoint entre les deux)
-- Plan des étages longs (couloir, îlots, bifurcation ; spec vague 2c, critères 17 et 18 : obligatoire pour un monde
-- refait, verifier-mondes refuse une ligne droite de plus de 200 studs ou un étage étiré) : le corps de l'étage est
-- une suite de tronçons droits de TRONCON_MIN (50) à Etages.TRONCON_MAX (130) studs, reliés par des virages (arcs de
-- `rayonVirage` studs, 16) ; chaque tronçon reçoit le motif de la forme (ondulation, îlots à gauche, à droite et en
-- hauteur, fourche de la bifurcation sur le premier tronçon, dont la corde (au plus 180 : le chemin risqué y va droit)
-- s'ajoute à la limite).
--   plan = "L" | "Z" | "U" | "S" (Etages.PLANS), avec `longueur` (somme des tronçons) et `sensPlan` (+1 : premier
--          virage à droite, -1 : à gauche ; vu du joueur qui avance) :
--          L  deux tronçons, un virage de 90°                         (longueur <= 260)
--          Z  trois tronçons, virages opposés : repart dans le même sens, décalé  (longueur <= 390)
--          U  trois tronçons (38 %, 24 %, 38 %), deux virages du même côté : repart à contre-sens (longueur <= 342)
--          S  serpentin : n = longueur / 120 tronçons (au moins 3), virages deux à deux du même côté (droite, droite,
--             gauche, gauche…) : des méandres compacts, pour les longs étages (pas de limite de longueur)
--   plan = { 120, 90, 80, -45, 130 } : tronçons et virages explicites (longueur, angle en degrés, longueur, … ;
--          angle positif à droite), `longueur` ignorée.
--   Le cap de sortie de l'étage est celui du dernier tronçon (le suivant y raccorde le sien par son virage d'entrée).
--   Sans `plan` : l'ancien tracé droit, refusé par le contrôle (gardé le temps de refaire les mondes).
-- Chaque étage est un dossier « Etage<n> » (attributs Forme et Numero) qui contient ses pièces du chemin ; deux étages
-- consécutifs n'ont jamais la même forme. Le checkpoint qui finit une étape est posé en ligne droite (jamais sur un
-- virage : sur la branche d'une épingle, au pied ou au sommet d'une tour), et la pièce qui le suit aussi.
--
-- Obstacle = {
--   taille = function(ctx) -> (long, large)   demi-tailles le long du chemin et en travers
--   poser = function(ctx) -> (BasePart, emprise?, etat?)   construit la pièce ; `emprise` (boîte { x, z, haut, hx,
--            hz }) : là où l'on repart (plateforme mobile) ; `etat` ({ mobile, phase, coule }) : lu par la pièce suivante
--   monteeMax = nombre?, serreMax = nombre?, serreFixe = nombre?, hauteur = function(ctx, haut) -> haut ?
--   bouge = true? (pièce qui bouge ou coule : jamais sur une bifurcation, dont les pièces sont posées à pas réguliers ;
--            la pièce suivante part tout droit)
--   aligne = true? (on y saute dans l'axe X ou Z de la dalle, et la pièce suivante part tout droit : pour ce qui la
--            balaie en travers, portique, tronc)
-- }
-- ctx (pour taille, poser, dalle, balise) : x, haut, z (centre du dessus), hx, hz (demi-tailles alignées sur les axes),
--   long, large, dir (direction du saut, unitaire), travers (horizontal, perpendiculaire à dir), exterieur (côté libre
--   en travers : à l'opposé du centre d'une spirale ou d'une tour), axe (« X » ou « Z » :
--   l'axe du chemin), d (difficulté 0..1), forme, style, etage, etape (numéro de l'étape en cours), dossier (où ranger
--   la pièce), prec (etat de la pièce précédente : mobile, phase, coule), indice (rang de la lettre dans la recette).
-- info (decor) : numero, forme, dossier, centre?, rayon?, bas, haut, pieces ({ boîtes }), params (la définition).
--
-- Les sauts : le modèle prudent du contrôle (biblio.chaine.videTenable). Le vide d'un saut vaut videTenable(montée) ×
-- serre (0,36 à 0,78 selon la difficulté, 0,5 après une pièce qui bouge) × un rythme qui varie d'un saut à l'autre
-- (jamais plus de 3 sauts identiques d'affilée). Aucun tirage aléatoire propre : le monde fixe sa graine
-- (math.randomseed) avant l'appel.
return function(R, biblio)
	local Instance, Vector3 = R.Instance, R.Vector3
	local Chaine = biblio.chaine
	local videTenable = Chaine.videTenable

	local Etages = {}
	Etages.FORMES = table.freeze({ "couloir", "spirale", "ilots", "tour", "epingles", "bifurcation" })

	local RYTHME = { 1, 0.78, 1.12, 0.9, 0.7, 1.05 } -- jamais 4 vides à 10 % près d'affilée
	local ENTREE, SORTIE = 20, 26 -- lignes droites au début et à la fin d'un étage (checkpoints)
	local AVANCE = 12 -- on vise le point du tracé à cette distance devant la pièce précédente
	-- Plans (vague 2c) : un tronçon droit d'au plus TRONCON_MAX studs ; avec l'entrée (ENTREE), la sortie (SORTIE) et
	-- l'arc d'un virage, la plus longue ligne droite d'un étage reste sous les 200 studs du contrôle (SEGMENT_MAX de
	-- verifier-mondes.luau).
	Etages.TRONCON_MAX = 130
	Etages.PLANS = table.freeze({ "L", "Z", "U", "S" })
	local TRONCON_MIN = 50 -- de quoi poser un checkpoint loin des deux virages
	local TRONCON_S = 120 -- longueur visée d'un tronçon du serpentin
	local VIRAGE_PLAN = 16 -- rayon des virages d'un plan
	local CORDE_MAX = 180 -- le chemin risqué d'une bifurcation va droit de la fourche à la jonction
	-- Par forme : montée max d'un saut, facteur des vides, demi-taille des dalles simples (le long, en travers).
	local STYLE = {
		couloir = { montee = 1.5, serre = 1, long = { 3.8, 6.5 }, large = { 3.4, 4.6 } },
		ilots = { montee = 1.5, serre = 1.08, long = { 2.6, 6.8 }, large = { 2.6, 6.8 } },
		spirale = { montee = 2.5, serre = 0.9, long = { 3.8, 4.8 }, large = { 3.8, 4.8 } },
		tour = { montee = 4, serre = 0.6, long = { 3, 3.6 }, large = { 3, 3.6 } },
		epingles = { montee = 2.5, serre = 0.85, long = { 3.6, 4.6 }, large = { 3.4, 4.2 } },
		bifurcation = { montee = 1.5, serre = 1, long = { 3.8, 5.5 }, large = { 3.6, 4.6 } },
	}

	local function entre(a: number, b: number): number
		return a + (b - a) * math.random()
	end
	local function plat(v)
		return Vector3.new(v.X, 0, v.Z)
	end
	local function unite(v)
		local p = plat(v)
		return if p.Magnitude > 1e-6 then p.Unit else Vector3.new(1, 0, 0)
	end
	-- Perpendiculaire horizontale à `u`, du côté `sens` (+1 : (-u.Z, 0, u.X)).
	local function cote(u, sens: number)
		return Vector3.new(-u.Z, 0, u.X) * sens
	end
	-- Angle signé (radians) pour tourner de `u` vers `v` (positif : vers cote(u, 1)).
	local function angleVers(u, v): number
		return math.atan2(u.X * v.Z - u.Z * v.X, u.X * v.X + u.Z * v.Z)
	end
	-- Vide horizontal entre deux boîtes alignées sur les axes.
	local function videEntre(a, b): number
		local gx = math.max(0, math.abs(a.x - b.x) - (a.hx + b.hx))
		local gz = math.max(0, math.abs(a.z - b.z) - (a.hz + b.hz))
		return math.sqrt(gx * gx + gz * gz)
	end

	---------------------------------------------------------------------------------------------------------------
	-- Le tracé d'un étage : une ligne brisée dense (un point tous les 2 studs), avec sa hauteur.
	local function traceur(depart, cap)
		local t = { points = { depart }, cumul = { 0 }, cap = unite(cap), longueur = 0, bornes = {} }
		local function ajouterPoint(p)
			local a = t.points[#t.points]
			t.longueur += plat(p - a).Magnitude
			table.insert(t.points, p)
			table.insert(t.cumul, t.longueur)
		end
		local function fin()
			return t.points[#t.points]
		end
		function t.droit(longueur: number, montee: number)
			local a = fin()
			local n = math.max(1, math.ceil(longueur / 2))
			for k = 1, n do
				ajouterPoint(a + t.cap * (longueur * k / n) + Vector3.new(0, montee * k / n, 0))
			end
		end
		-- Arc de rayon r qui tourne de `angle` (signé, positif vers cote(cap, 1)) ; rend son centre.
		function t.arc(r: number, angle: number, montee: number)
			local a, u = fin(), t.cap
			local w = cote(u, if angle >= 0 then 1 else -1)
			local c = a + w * r
			local n = math.max(2, math.ceil(r * math.abs(angle) / 2))
			local phi = math.abs(angle)
			for k = 1, n do
				local f = phi * k / n
				local p = c + (-w * math.cos(f) + u * math.sin(f)) * r
				ajouterPoint(Vector3.new(p.X, a.Y + montee * k / n, p.Z))
			end
			t.cap = unite(w * math.sin(phi) + u * math.cos(phi))
			return Vector3.new(c.X, a.Y, c.Z)
		end
		-- Une suite de points (déjà dans le monde), parcourue en ligne droite de l'un à l'autre.
		function t.par(points)
			for _, p in points do
				local a = fin()
				local n = math.max(1, math.ceil(plat(p - a).Magnitude / 2))
				for k = 1, n do
					ajouterPoint(a:Lerp(p, k / n))
				end
			end
			local m = #t.points
			t.cap = unite(t.points[m] - t.points[m - 1])
		end
		function t.borner(de: number, a: number)
			table.insert(t.bornes, { de, a })
		end
		function t.point(s: number)
			local pts, cu = t.points, t.cumul
			if s <= 0 then
				return pts[1]
			elseif s >= t.longueur then
				return pts[#pts] + t.cap * (s - t.longueur)
			end
			local bas, haut = 1, #pts
			while haut - bas > 1 do
				local m = (bas + haut) // 2
				if cu[m] <= s then
					bas = m
				else
					haut = m
				end
			end
			local l = cu[haut] - cu[bas]
			return if l > 0 then pts[bas]:Lerp(pts[haut], (s - cu[bas]) / l) else pts[haut]
		end
		function t.direction(s: number)
			if s >= t.longueur then
				return t.cap
			end
			return unite(t.point(s + 1) - t.point(math.max(0, s - 1)))
		end
		-- L'abscisse du point du tracé le plus proche de p (en 3D : une spire ne se confond pas avec la suivante), entre
		-- s0 - 4 et s0 + 90.
		function t.projeter(p, s0: number): number
			local meilleure, sm = math.huge, s0
			local s = math.max(0, s0 - 4)
			while s <= s0 + 90 do
				local q = t.point(s)
				local dy = (q.Y - p.Y) * 2
				local d = plat(q - p).Magnitude ^ 2 + dy * dy
				if d < meilleure then
					meilleure, sm = d, s
				end
				s += 0.5
			end
			return sm
		end
		return t
	end

	-- Les tronçons d'un plan (spec vague 2c) : longueurs et angles des virages (degrés, positif à droite).
	local function lirePlan(def): ({ number }, { number })
		local L, s, plan = def.longueur, def.sensPlan or 1, def.plan
		local liste
		if plan == "L" then
			liste = { L / 2, 90 * s, L / 2 }
		elseif plan == "Z" then
			liste = { L / 3, 90 * s, L / 3, -90 * s, L / 3 }
		elseif plan == "U" then
			liste = { L * 0.38, 90 * s, L * 0.24, 90 * s, L * 0.38 }
		elseif plan == "S" then
			-- Serpentin : virages deux à deux du même côté (droite, droite, gauche, gauche…), des méandres compacts.
			local n = math.max(3, math.ceil(L / TRONCON_S))
			liste = {}
			for k = 1, n do
				table.insert(liste, L / n)
				if k < n then
					table.insert(liste, 90 * (if (k - 1) % 4 < 2 then s else -s))
				end
			end
		elseif type(plan) == "table" then
			liste = plan
		else
			error(`plan d'étage inconnu « {tostring(plan)} » (Etages.PLANS ou une table de tronçons)`)
		end
		local longueurs, angles = {}, {}
		for k, v in liste do
			-- Le premier tronçon d'une bifurcation porte aussi la fourche (sa corde), qui n'est pas une ligne droite.
			local fourche = if def.forme == "bifurcation" and k == 1 then def.corde else 0
			if k % 2 == 0 then
				table.insert(angles, v)
			elseif v - fourche > Etages.TRONCON_MAX + 1e-6 or v - fourche < TRONCON_MIN then
				error(
					string.format(
						"étage « %s », plan %s : tronçon droit de %.0f studs, de %d à %d attendus (plus de virages, ou plan « S »)",
						def.forme,
						tostring(plan),
						v - fourche,
						TRONCON_MIN,
						Etages.TRONCON_MAX
					)
				)
			else
				table.insert(longueurs, v)
			end
		end
		assert(#angles == #longueurs - 1, "plan : { longueur, angle, longueur, …, longueur } attendu")
		return longueurs, angles
	end

	-- Le corps d'un étage long (couloir, îlots, bifurcation) qui suit un plan : chaque tronçon reçoit le motif de sa
	-- forme (ondulation, îlots de part et d'autre et en hauteur, fourche sur le premier tronçon), les virages sont des
	-- arcs de `rayonVirage` studs ; la montée se répartit sur la longueur. Les checkpoints tombent sur les tronçons, loin
	-- des virages.
	local function suivrePlan(t, def, M: number, geometrie)
		local longueurs, angles = lirePlan(def)
		local r = def.rayonVirage or VIRAGE_PLAN
		local total = 0
		for k, L in longueurs do
			total += L + (if angles[k] then r * math.rad(math.abs(angles[k])) else 0)
		end
		local forme = def.forme
		local signe = if math.random() < 0.5 then 1 else -1
		for k, L in longueurs do
			local m = M * L / total
			local a, u = t.points[#t.points], t.cap
			local v = cote(u, 1)
			local borne0 = t.longueur + 16
			if forme == "couloir" then
				local A, onde = def.ondulation or 4, def.onde or 80
				local pts = {}
				local n = math.ceil(L / 4)
				for i = 1, n do
					local s = L * i / n
					local lat = A * math.sin(2 * math.pi * s / onde) * math.sin(math.pi * s / L)
					table.insert(pts, a + u * s + v * lat + Vector3.new(0, m * i / n, 0))
				end
				t.par(pts)
			elseif forme == "ilots" then
				-- Les îlots partent à gauche, à droite et vers le haut (relief), jamais en file.
				local W, P, relief = def.largeur or 30, def.pas or 26, def.relief or 0
				local nb = math.max(2, math.floor(L / P))
				local pts = {}
				for i = 1, nb do
					local lat, haut = 0, 0
					-- Dans l'axe près d'un virage : un îlot de côté y ferait revenir le chemin sur ses pas.
					local virage = (i == 1 and k > 1) or (i == nb - 1 and k < #longueurs)
					if i < nb and not virage then
						signe = -signe
						lat = signe * W / 2 * entre(0.5, 1)
						haut = if i % 2 == 1 then relief else 0
					end
					table.insert(pts, a + u * (L * i / nb) + v * lat + Vector3.new(0, m * i / nb + haut, 0))
				end
				t.par(pts)
			elseif k == 1 then
				-- Bifurcation : la fourche sur le premier tronçon, le chemin risqué tout droit sur sa corde.
				local C, Wb = def.corde, def.ampleur or 40
				if C > CORDE_MAX then
					error(
						string.format(
							"bifurcation : corde de %.0f studs, %d au plus (le chemin risqué est droit)",
							C,
							CORDE_MAX
						)
					)
				end
				local w = cote(u, def.sens or 1)
				local pts = {}
				local n = math.ceil(C / 3)
				for i = 1, n do
					local f = i / n
					local lat = Wb * math.sqrt(math.sin(math.pi * f))
					table.insert(pts, a + u * (C * f) + w * lat + Vector3.new(0, m * C / L * f, 0))
				end
				t.par(pts)
				geometrie.jonction = t.longueur
				t.cap = u
				t.droit(L - C, m * (L - C) / L)
				borne0 = geometrie.jonction + 24
			else
				t.droit(L, m)
			end
			t.cap = u
			t.borner(borne0, t.longueur - 24)
			if angles[k] then
				local ang = math.rad(angles[k])
				t.arc(r, ang, M * r * math.abs(ang) / total)
			end
		end
	end

	-- Le tracé d'un étage de forme `def.forme`, depuis la balise `p0` (centre du dessus) dans la direction `cap`.
	-- Rend le tracé, l'abscisse du début du corps de la forme, et la géométrie utile au décor.
	local function tracer(def, p0, cap)
		local t = traceur(p0, cap)
		local M = def.montee or 0
		t.droit(ENTREE, 0)
		local geometrie = {}
		local capForme = if def.cap then unite(def.cap) else t.cap
		local tourne = angleVers(t.cap, capForme)
		if math.abs(tourne) > 0.05 then
			t.arc(def.virage or 14, tourne, 0)
		end
		local debut = t.longueur
		local forme = def.forme
		if def.plan then
			if forme ~= "couloir" and forme ~= "ilots" and forme ~= "bifurcation" then
				error(
					`plan « {tostring(def.plan)} » sur un étage « {forme} » : couloir, îlots ou bifurcation seulement`
				)
			end
			suivrePlan(t, def, M, geometrie)
		-- shortcut: tracés droits sans plan gardés pour Ciel, Usine, Glace et Volcan (refusés par verifier-mondes dès
		-- qu'un monde sort de A_REFAIRE) ; à retirer quand A_REFAIRE est vide.
		elseif forme == "couloir" then
			local L, A, onde = def.longueur, def.ondulation or 4, def.onde or 80
			local a, u = t.points[#t.points], t.cap
			local v = cote(u, 1)
			local pts = {}
			local n = math.ceil(L / 4)
			for k = 1, n do
				local s = L * k / n
				local lat = A * math.sin(2 * math.pi * s / onde) * math.sin(math.pi * s / L)
				table.insert(pts, a + u * s + v * lat + Vector3.new(0, M * k / n, 0))
			end
			t.par(pts)
			t.cap = u
			t.borner(debut + 30, t.longueur)
		elseif forme == "ilots" then
			local L, W, P = def.longueur, def.largeur or 30, def.pas or 26
			local a, u = t.points[#t.points], t.cap
			local v = cote(u, 1)
			local nb = math.max(2, math.floor(L / P))
			local pts = {}
			local signe = if math.random() < 0.5 then 1 else -1
			for k = 1, nb do
				local lat = 0
				if k < nb then
					signe = -signe
					lat = signe * W / 2 * entre(0.5, 1)
				end
				table.insert(pts, a + u * (L * k / nb) + v * lat + Vector3.new(0, M * k / nb, 0))
			end
			t.par(pts)
			t.cap = u
			t.borner(debut + 30, t.longueur)
		elseif forme == "spirale" then
			local angle = (def.sens or 1) * 2 * math.pi * def.tours
			geometrie.centre = t.arc(def.rayon, angle, M)
			geometrie.rayon = def.rayon
			t.borner(debut + 40, t.longueur)
		elseif forme == "tour" then
			local approche = def.approche or 30
			t.droit(approche, 0)
			-- Le checkpoint du milieu est au pied de la tour, à la fin de l'approche.
			t.borner(t.longueur - 12, t.longueur - 6)
			local angle = (def.sens or 1) * 2 * math.pi * def.tours
			geometrie.centre = t.arc(def.rayon, angle, M)
			geometrie.rayon = def.rayon
		elseif forme == "epingles" then
			local W, n, E = def.largeur, def.branches, def.ecart or 20
			local sens = def.sens or 1
			local total = n * W + (n - 1) * math.pi * E / 2
			local parStud = M / total
			for k = 1, n do
				local s0 = t.longueur
				t.droit(W, W * parStud)
				t.borner(s0 + 0.3 * W, s0 + 0.7 * W)
				if k < n then
					-- L'épingle tourne vers le côté `sens`, toujours le même : les branches s'empilent sur le côté.
					local signe = if k % 2 == 1 then sens else -sens
					t.arc(E / 2, signe * math.pi, math.pi * E / 2 * parStud)
				end
			end
		elseif forme == "bifurcation" then
			local L, C, Wb, sens = def.longueur, def.corde, def.ampleur or 40, def.sens or 1
			local a, u = t.points[#t.points], t.cap
			local v = cote(u, sens)
			local pts = {}
			local n = math.ceil(C / 3)
			for k = 1, n do
				local f = k / n
				-- Le chemin sûr part de côté (racine du sinus) : loin du chemin risqué dès la fourche.
				local lat = Wb * math.sqrt(math.sin(math.pi * f))
				table.insert(pts, a + u * (C * f) + v * lat + Vector3.new(0, M * C / L * f, 0))
			end
			t.par(pts)
			geometrie.jonction = t.longueur
			t.cap = u
			t.droit(L - C, M * (L - C) / L)
			t.borner(geometrie.jonction + 24, t.longueur)
		else
			error(`forme d'étage inconnue « {tostring(forme)} » (Etages.FORMES)`)
		end
		local finCorps = t.longueur
		t.droit(SORTIE, 0)
		t.borner(t.longueur - 2, t.longueur)
		return t, debut, finCorps, geometrie
	end

	---------------------------------------------------------------------------------------------------------------
	function Etages.construire(o)
		local theme = o.theme
		local obstacles = theme.obstacles or {}
		local etages = o.etages
		local nbEtapes = 0
		local noms = {}
		for _, def in etages do
			for _, e in def.etapes do
				nbEtapes += 1
				noms[nbEtapes] = e.nom or e[1]
			end
		end

		local chaine = Chaine.nouvelle()
		local emprises = {}
		local centres = {} -- centres des pièces Pas, dans l'ordre (longueur du chemin)
		local function ajouter(part, emprise)
			chaine.ajouter(part, emprise)
			chaine.prec.rang = chaine.rang
			table.insert(emprises, chaine.prec)
			table.insert(centres, part.CFrame.Position)
			return chaine.prec
		end

		local dossier = Instance.new("Folder")
		dossier.Name = "Etage1"
		local cap = unite(o.cap)
		local etatPrec = { mobile = false, coule = 0, phase = 0 }
		local numeroEtape = 0
		local rythme = 0
		local function prochainRythme(): number
			rythme += 1
			return RYTHME[(rythme - 1) % #RYTHME + 1]
		end

		local function contexte(x, haut, z, hx, hz, dir, extra)
			local ctx = {
				x = x,
				haut = haut,
				z = z,
				hx = hx,
				hz = hz,
				dir = dir,
				travers = cote(dir, 1),
				exterieur = cote(dir, 1),
				axe = if math.abs(dir.X) >= math.abs(dir.Z) then "X" else "Z",
				dossier = dossier,
				etape = numeroEtape,
				prec = etatPrec,
			}
			for k, v in extra do
				ctx[k] = v
			end
			return ctx
		end

		-- Le checkpoint 0.
		local function poserBalise(numero: number, x, haut, z, demi: number, dir, forme)
			local ctx = contexte(x, haut, z, demi, demi, dir, {
				numero = numero,
				nom = if numero == nbEtapes then o.arrivee elseif numero == 0 then o.nomDepart else noms[numero + 1],
				final = numero == nbEtapes,
				forme = forme,
				style = "balise",
			})
			local p = theme.balise(ctx)
			p:SetAttribute("Numero", numero)
			p:SetAttribute("Monde", o.monde)
			p:AddTag("Checkpoint")
			p.Parent = dossier
			return p
		end
		local p0 = poserBalise(0, o.depart.X, o.depart.Y, o.depart.Z, 9, cap, etages[1].forme)
		ajouter(p0)

		-- Taille d'une pièce (demi-tailles alignées sur les axes) selon la direction du saut.
		local function tailles(lettre: string, dir, ctxBase)
			local spec = obstacles[lettre]
			local long, large
			if spec and spec.taille then
				long, large = spec.taille(ctxBase)
			else
				local st = STYLE[ctxBase.forme]
				long, large = entre(st.long[1], st.long[2]), entre(st.large[1], st.large[2])
				if ctxBase.forme == "ilots" and math.random() < 0.5 then
					large = long -- îlots ronds ou carrés, petits et grands
				end
			end
			if math.abs(dir.X) >= math.abs(dir.Z) then
				return long, large, long, large
			end
			return large, long, long, large
		end

		-- Construit la pièce `lettre` à (x, haut, z).
		local function construirePiece(lettre: string, ctx)
			local spec = obstacles[lettre]
			if spec then
				local part, emprise, etat = spec.poser(ctx)
				return part, emprise, etat or { mobile = false, coule = 0, phase = 0 }
			end
			assert(lettre == "d", `lettre « {lettre} » sans obstacle dans le thème`)
			return theme.dalle(ctx), nil, { mobile = false, coule = 0, phase = 0 }
		end

		local infos = {}
		local longueurTotale = 0
		local precForme = nil
		for numeroEtage, def in etages do
			if def.forme == precForme then
				error(`étages {numeroEtage - 1} et {numeroEtage} de même forme « {def.forme} » (critère 11)`)
			end
			precForme = def.forme
			if numeroEtage > 1 then
				dossier = Instance.new("Folder")
				dossier.Name = `Etage{numeroEtage}`
			end
			dossier:SetAttribute("Forme", def.forme)
			dossier:SetAttribute("Numero", numeroEtage)
			if def.role then
				dossier:SetAttribute("Role", def.role) -- « PassageMarquant », « DefiFinal »
			end
			dossier.Parent = o.racine
			if numeroEtage == 1 then
				p0.Parent = dossier
			end
			local style = STYLE[def.forme]
			local prec0 = chaine.prec
			local t, debut, finCorps, geometrie = tracer(def, Vector3.new(prec0.x, prec0.haut, prec0.z), cap)
			local s = 0
			local capForce = cap -- la pièce qui suit un checkpoint part dans son alignement
			local piecesEtage = { prec0 }

			-- Une pièce du chemin principal.
			local function pas(lettre: string, d: number, indice: number, styleForce: string?)
				local spec = obstacles[lettre]
				local prec = chaine.prec
				local dir
				local vise = t.point(s + AVANCE)
				if capForce then
					dir = capForce
					capForce = nil
				else
					dir = unite(vise - Vector3.new(prec.x, 0, prec.z))
				end
				if spec and spec.aligne then
					-- L'axe se choisit sur le sens de la montée (le tracé), pas sur la correction d'un écart latéral.
					local sens = t.direction(s + AVANCE)
					dir = if math.abs(sens.X) >= math.abs(sens.Z)
						then Vector3.new(if sens.X >= 0 then 1 else -1, 0, 0)
						else Vector3.new(0, 0, if sens.Z >= 0 then 1 else -1)
				end
				local montee = math.clamp(vise.Y - prec.haut + entre(-0.4, 0.4), -1.5, style.montee)
				if spec and spec.monteeMax then
					montee = math.min(montee, spec.monteeMax)
				end
				local base = {
					d = d,
					forme = def.forme,
					style = styleForce or def.forme,
					etage = numeroEtage,
					indice = indice,
					dir = dir,
				}
				local hx, hz, long, large = tailles(lettre, dir, base)
				if styleForce == "carrefour" then
					hx, hz, long, large = 5.5, 5.5, 5.5, 5.5
				end
				local serre = (0.36 + 0.42 * d) * style.serre
				if etatPrec.mobile then
					serre = 0.5
				end
				if spec and spec.serreMax then
					serre = math.min(serre, spec.serreMax)
				end
				if spec and spec.serreFixe then
					serre = spec.serreFixe
				end
				local vide = videTenable(montee + etatPrec.coule) * serre * prochainRythme() * entre(0.96, 1.03)
				local x, z = chaine.placer(dir.X, dir.Z, vide, hx, hz)
				local haut = prec.haut + montee
				if spec and spec.hauteur then
					haut = spec.hauteur(base, haut)
				end
				local ctx = contexte(x, haut, z, hx, hz, dir, base)
				ctx.long, ctx.large = long, large
				if def.forme == "spirale" or def.forme == "tour" then
					ctx.exterieur = cote(dir, -(def.sens or 1)) -- à l'opposé du centre
				end
				local part, emprise, etat = construirePiece(lettre, ctx)
				part.Parent = part.Parent or dossier
				local e = ajouter(part, emprise)
				etatPrec = etat
				table.insert(piecesEtage, e)
				s = t.projeter(Vector3.new(e.x, e.haut, e.z), s)
				if spec and (spec.aligne or spec.bouge) then
					capForce = dir -- la suite part tout droit : rien ne balaie la pièce d'après
				end
				return e
			end

			-- Des pièces posées de `depuis` à la boîte `vers` (exclue), vides réguliers au rythme près : chemin risqué
			-- d'une bifurcation, ou fin du chemin sûr jusqu'à la jonction. Rend la liste des pièces à construire.
			local function planifier(depuis, vers, lettres: { string }, d: number)
				local lettresVar = table.clone(lettres)
				local rythmes = {}
				for k = 1, 40 do
					rythmes[k] = RYTHME[(rythme + k - 1) % #RYTHME + 1]
				end
				for _ = 1, 30 do
					local n = #lettresVar
					local formes = {}
					for k, lettre in lettresVar do
						local spec = obstacles[lettre]
						assert(
							not (spec and spec.bouge),
							`bifurcation : « {lettre} » bouge, interdit à pas réguliers`
						)
						local dir = unite(Vector3.new(vers.x - depuis.x, 0, vers.z - depuis.z))
						local hx, hz, long, large =
							tailles(lettre, dir, { d = d, forme = def.forme, indice = k, dir = dir })
						formes[k] = { hx = hx, hz = hz, long = long, large = large }
					end
					local function poser(g: number)
						local liste, prec = {}, depuis
						for k = 1, n do
							local f = formes[k]
							local dir = unite(Vector3.new(vers.x - prec.x, 0, vers.z - prec.z))
							local x, z = chaine.placer(dir.X, dir.Z, g * rythmes[k], f.hx, f.hz, prec)
							local haut = depuis.haut + (vers.haut - depuis.haut) * k / (n + 1)
							local b =
								{ x = x, z = z, haut = haut, hx = f.hx, hz = f.hz, dir = dir, lettre = lettresVar[k] }
							b.long, b.large = f.long, f.large
							table.insert(liste, b)
							prec = b
						end
						return liste, videEntre(prec, vers) - g * rythmes[n + 1]
					end
					local gMax = videTenable(math.abs(vers.haut - depuis.haut) / (n + 1)) * 0.8
					local _, resteMax = poser(gMax)
					local _, resteMin = poser(1.2)
					if resteMax > 0 then
						table.insert(lettresVar, "d") -- trop loin : une dalle de plus
					elseif resteMin < 0 then
						local retire = table.find(lettresVar, "d")
						if not retire then
							error(`bifurcation : trop de pièces pour {lettres} sur cette corde`)
						end
						table.remove(lettresVar, retire)
					else
						local bas, haut = 1.2, gMax
						for _ = 1, 50 do
							local m = (bas + haut) / 2
							local _, reste = poser(m)
							if reste > 0 then
								bas = m
							else
								haut = m
							end
						end
						rythme += n + 1
						return (poser(bas))
					end
				end
				error("bifurcation : impossible de répartir les pièces")
			end

			local function construirePlan(plan, d: number, parent, nommer)
				local liste = {}
				for k, b in plan do
					local ctx = contexte(b.x, b.haut, b.z, b.hx, b.hz, b.dir, {
						d = d,
						forme = def.forme,
						style = def.forme,
						etage = numeroEtage,
						indice = k,
					})
					ctx.long, ctx.large, ctx.dossier = b.long, b.large, parent
					etatPrec = { mobile = false, coule = 0, phase = 0 }
					local part = construirePiece(b.lettre, ctx)
					part.Parent = part.Parent or parent
					table.insert(liste, nommer(part, b))
				end
				return liste
			end

			local fourche, jonction
			local branche = nil
			local etapes = def.etapes
			for j, etape in etapes do
				numeroEtape += 1
				local recette = etape.recette or etape[2]
				local g = (numeroEtape - 1) / math.max(1, nbEtapes - 1)
				local d = etape.d or math.clamp(0.1 + 0.75 * g, 0, 1)
				local cible
				if j == #etapes then
					cible = t.longueur - 8
				else
					cible = debut + (finCorps - debut) * j / #etapes
					-- Le checkpoint tombe dans une borne de la forme (ligne droite).
					local meilleure, ecart = cible, math.huge
					for _, b in t.bornes do
						local c = math.clamp(cible, b[1], b[2])
						if math.abs(c - cible) < ecart then
							meilleure, ecart = c, math.abs(c - cible)
						end
					end
					cible = meilleure - 8
				end
				local indice = 0
				if def.forme == "bifurcation" and j == 1 then
					-- La fourche : la pièce qui suit le checkpoint, large, sans obstacle.
					fourche = pas("d", d, 0, "carrefour")
				end
				for lettre in string.gmatch(recette, ".") do
					indice += 1
					pas(lettre, d, indice)
				end
				if def.forme == "bifurcation" and j == 1 then
					-- Le chemin sûr rejoint la jonction ; le chemin risqué y va tout droit depuis la fourche.
					local J = t.point(geometrie.jonction)
					local vers = { x = J.X, z = J.Z, haut = J.Y, hx = 5.5, hz = 5.5 }
					if s > geometrie.jonction - 20 then
						error(
							`bifurcation de l'étage {numeroEtage} : recette du chemin sûr trop longue pour la corde`
						)
					end
					local plan = planifier(chaine.prec, vers, {}, d)
					construirePlan(plan, d, dossier, function(part)
						local e = ajouter(part)
						table.insert(piecesEtage, e)
						return part
					end)
					local dirJ = unite(Vector3.new(vers.x - chaine.prec.x, 0, vers.z - chaine.prec.z))
					local ctx = contexte(vers.x, vers.haut, vers.z, vers.hx, vers.hz, dirJ, {
						d = d,
						forme = def.forme,
						style = "jonction",
						etage = numeroEtage,
						indice = 0,
					})
					ctx.long, ctx.large = vers.hx, vers.hz
					etatPrec = { mobile = false, coule = 0, phase = 0 }
					local pj = theme.dalle(ctx)
					pj.Parent = pj.Parent or dossier
					jonction = ajouter(pj)
					table.insert(piecesEtage, jonction)
					s = t.projeter(Vector3.new(jonction.x, jonction.haut, jonction.z), s)
					local rangFourche, rangJonction = fourche.rang, chaine.rang
					-- Le chemin risqué, de la fourche à la jonction.
					branche = Instance.new("Folder")
					branche.Name = "Bifurcation"
					branche:SetAttribute("Depart", rangFourche)
					branche:SetAttribute("Retour", rangJonction)
					branche.Parent = dossier
					local lettres = {}
					for lettre in string.gmatch(def.risque, ".") do
						table.insert(lettres, lettre)
					end
					local dRisque = math.clamp(d + 0.3, 0, 1)
					local planRisque = planifier(fourche, jonction, lettres, dRisque)
					local rangBis = 0
					construirePlan(planRisque, dRisque, branche, function(part, b)
						rangBis += 1
						part.Name = string.format("Bis%03d", rangBis)
						table.insert(emprises, { x = b.x, z = b.z, haut = b.haut, hx = b.hx, hz = b.hz })
						return part
					end)
					etatPrec = { mobile = false, coule = 0, phase = 0 }
				end
				-- Des dalles jusqu'à la place du checkpoint.
				while s + AVANCE < cible do
					indice += 1
					pas("d", d, indice)
				end
				if s > cible + 24 then
					error(
						string.format(
							"étape %d (étage %d, %s) : recette trop longue pour la forme (%.0f studs de trop)",
							numeroEtape,
							numeroEtage,
							def.forme,
							s - cible
						)
					)
				end
				-- Le checkpoint, en ligne droite, et la pièce qui le suit dans son alignement.
				local dir = t.direction(math.max(s, cible))
				local prec = chaine.prec
				local final = numeroEtape == nbEtapes
				local hb = if final then 9 else 7
				local vise = t.point(s + AVANCE)
				local montee = math.clamp(vise.Y - prec.haut, -1, 1.5)
				local x, z = chaine.placer(dir.X, dir.Z, videTenable(montee + etatPrec.coule) * 0.5, hb, hb)
				local pb = poserBalise(numeroEtape, x, prec.haut + montee, z, hb, dir, def.forme)
				local e = ajouter(pb)
				table.insert(piecesEtage, e)
				etatPrec = { mobile = false, coule = 0, phase = 0 }
				capForce = dir
				cap = dir
				s = t.projeter(Vector3.new(e.x, e.haut, e.z), s)
			end
			if def.forme == "bifurcation" and not branche then
				error(`étage {numeroEtage} : bifurcation sans chemin risqué`)
			end

			local bas, haut = math.huge, -math.huge
			for _, e in piecesEtage do
				bas, haut = math.min(bas, e.haut), math.max(haut, e.haut)
			end
			local info = {
				numero = numeroEtage,
				forme = def.forme,
				dossier = dossier,
				centre = geometrie.centre,
				rayon = geometrie.rayon,
				bas = bas,
				haut = haut,
				pieces = piecesEtage,
				params = def,
				branche = branche,
			}
			table.insert(infos, info)
			if theme.decor then
				theme.decor(info)
			end
		end

		-- Longueur du chemin : la méthode du contrôle (centres des pièces Pas successives, à plat).
		for k = 2, #centres do
			longueurTotale += plat(centres[k] - centres[k - 1]).Magnitude
		end
		return {
			rang = chaine.rang,
			arrivee = chaine.prec,
			emprises = emprises,
			etages = infos,
			longueur = longueurTotale,
		}
	end

	---------------------------------------------------------------------------------------------------------------
	-- Nappes de garde communes (spec, « Forme d'un monde » ; contrôle « chute sur un tronçon franchi » de
	-- verifier-mondes.luau, même règle) : de la pièce P, on ne doit pas tomber sur une pièce Q d'un tronçon déjà
	-- franchi (checkpoint plus petit) d'un autre étage que celui de P et celui de son checkpoint, à moins de GARDE_MARGE
	-- studs à plat de P, sans zone mortelle entre les deux. À appeler une fois la carte finie (pièces du chemin et zones
	-- mortelles du monde posées) : pour chaque paire encore découverte, des bandes mortelles invisibles (« Garde »,
	-- dans `parent`, mailles d'un stud) couvrent ce qui manque. Elles restent à GARDE_SAUT studs au-dessus du chemin
	-- qu'elles couvrent (on ne les atteint pas d'en dessous ; une maille trop près d'une pièce plus basse est retirée,
	-- le tronc touche alors la pièce ou la maille voisine), à 3 studs sous les pièces à hauteur de P à moins de 13 studs
	-- (on en part, on y arrive), à 1,3 stud sous les pièces qu'elles frôlent, et loin du jet des geysers
	-- (`options.geysers` : { { x, z, haut } }, jet de GARDE_GEYSER studs) ; sinon la génération échoue.
	-- Aucun tirage aléatoire. Rend le nombre de bandes posées.
	local GARDE_MARGE = 6 -- comme le contrôle
	local GARDE_SAUT = 14.4 + 5 + 0.6 -- envol du double saut (outils/monde/physique.luau), le corps, du jeu
	local GARDE_GEYSER = 24.5 + 5 + 1 -- levée d'un jet de geyser (verifier-mondes), le corps, du jeu
	local GARDE_EPAISSEUR = 0.6
	local GARDE_CORPS = 1 -- demi-largeur du tronc (comme le contrôle, CORPS_CHUTE)
	local GARDE_PRES = 1.5 -- une pièce à moins d'1 stud du bord d'une maille (à son centre : 1 + 0,5), comme le Volcan
	local function aabbY(cf, taille): (number, number)
		local e = math.abs(cf.XVector.Y) * taille.X / 2
			+ math.abs(cf.YVector.Y) * taille.Y / 2
			+ math.abs(cf.ZVector.Y) * taille.Z / 2
		return cf.Position.Y - e, cf.Position.Y + e
	end
	function Etages.garder(racine, parent, options: { geysers: { any }? }?): number
		local pieces, mortels, checkpoints, etageCheckpoint = {}, {}, {}, {}
		for _, d in racine:GetDescendants() do
			if not d:IsA("BasePart") then
				continue
			end
			if d:HasTag("Mortel") or d:HasTag("NiveauLave") then
				local c, s = d.CFrame.Position, d.Size
				table.insert(mortels, {
					x1 = c.X - s.X / 2,
					x2 = c.X + s.X / 2,
					z1 = c.Z - s.Z / 2,
					z2 = c.Z + s.Z / 2,
					haut = c.Y + s.Y / 2,
				})
			end
			local rang = tonumber(d.Name:match("^Pas(%d+)$") or "")
			if not (rang or d.Name:match("^Bis%d+$")) then
				continue
			end
			if not rang then
				local f = d.Parent
				while f and f:GetAttribute("Depart") == nil do
					f = f.Parent
				end
				rang = (f :: any):GetAttribute("Depart")
			end
			local etage = d.Parent
			while etage and etage:GetAttribute("Forme") == nil do
				etage = etage.Parent
			end
			local cf, s = d.CFrame, d.Size
			local c = cf.Position
			local ex = math.abs(cf.XVector.X) * s.X / 2
				+ math.abs(cf.YVector.X) * s.Y / 2
				+ math.abs(cf.ZVector.X) * s.Z / 2
			local ez = math.abs(cf.XVector.Z) * s.X / 2
				+ math.abs(cf.YVector.Z) * s.Y / 2
				+ math.abs(cf.ZVector.Z) * s.Z / 2
			if d:HasTag("Helice") then
				ex = math.sqrt(s.X * s.X + s.Z * s.Z) / 2
				ez = ex
			end
			local haut = c.Y + s.Y / 2
			local p = {
				nom = d.Name,
				rang = rang,
				etage = etage,
				x1 = c.X - ex,
				x2 = c.X + ex,
				z1 = c.Z - ez,
				z2 = c.Z + ez,
				hautMin = haut,
				hautMax = haut,
				bas = c.Y - s.Y / 2,
				-- Fixe (ni ne bouge, ni ne disparaît, ni ne coule) : elle arrête la chute de qui tombe dessus.
				arrete = if d:HasTag("Helice")
						or d:HasTag("PlateformeMobile")
						or d:HasTag("BlocRythme")
						or d:HasTag("Effondrable")
						or d:HasTag("Coulant")
					then nil
					else cf,
				taille = s,
			}
			local dep = d:GetAttribute("Deplacement")
			if dep and d:HasTag("PlateformeMobile") then
				p.x1, p.x2 = math.min(p.x1, p.x1 + dep.X), math.max(p.x2, p.x2 + dep.X)
				p.z1, p.z2 = math.min(p.z1, p.z1 + dep.Z), math.max(p.z2, p.z2 + dep.Z)
				p.hautMin, p.hautMax = math.min(haut, haut + dep.Y), math.max(haut, haut + dep.Y)
				p.bas = math.min(p.bas, p.bas + dep.Y)
			end
			table.insert(pieces, p)
			if d:HasTag("Checkpoint") then
				checkpoints[rang] = d:GetAttribute("Numero")
				etageCheckpoint[d:GetAttribute("Numero")] = etage
			end
		end
		-- Le tronçon d'une pièce : le dernier checkpoint au rang de son départ ou avant.
		for _, p in pieces do
			p.troncon = -1
			for r, numero in checkpoints do
				if r <= p.rang and numero > p.troncon then
					p.troncon = numero
				end
			end
		end
		-- Distance à plat d'un point à une emprise : la pièce tournée si elle est fixe (ou une zone mortelle), sinon la
		-- boîte de sa course.
		local function distance(e, x: number, z: number): number
			local dx, dz
			local cf = e.arrete or e.cf
			if cf then
				local l = cf:PointToObjectSpace(Vector3.new(x, cf.Position.Y, z))
				dx, dz = math.abs(l.X) - e.taille.X / 2, math.abs(l.Z) - e.taille.Z / 2
			else
				dx, dz = math.max(e.x1 - x, x - e.x2), math.max(e.z1 - z, z - e.z2)
			end
			dx, dz = math.max(0, dx), math.max(0, dz)
			return math.sqrt(dx * dx + dz * dz)
		end
		local function ecart(a, b): number
			local gx = math.max(0, a.x1 - b.x2, b.x1 - a.x2)
			local gz = math.max(0, a.z1 - b.z2, b.z1 - a.z2)
			return math.sqrt(gx * gx + gz * gz)
		end
		local geysers = options and options.geysers or {}
		local nb = 0
		for _, p in pieces do
			for _, q in pieces do
				if
					q.troncon >= p.troncon
					or q.etage == p.etage
					or q.etage == etageCheckpoint[p.troncon]
					or q.hautMax >= p.hautMin
				then
					continue
				end
				local zone = {
					x1 = math.max(p.x1 - GARDE_MARGE, q.x1),
					x2 = math.min(p.x2 + GARDE_MARGE, q.x2),
					z1 = math.max(p.z1 - GARDE_MARGE, q.z1),
					z2 = math.min(p.z2 + GARDE_MARGE, q.z2),
				}
				if zone.x1 > zone.x2 or zone.z1 > zone.z2 then
					continue
				end
				-- Ce qui n'est pas encore couvert, point par point (un stud, comme le contrôle) : le corps (GARDE_CORPS de
				-- demi-largeur) n'y touche ni une zone mortelle entre les deux, ni une pièce fixe du chemin entre les deux
				-- (la chute s'y arrête : c'est une autre paire).
				local function couvert(x: number, z: number): boolean
					for _, m in mortels do
						if m.haut > q.hautMax and m.haut <= p.hautMin and distance(m, x, z) <= GARDE_CORPS then
							return true
						end
					end
					for _, r in pieces do
						if
							r ~= p
							and r.arrete
							and r.hautMax > q.hautMax
							and r.hautMax <= p.hautMin
							and distance(r, x, z) <= GARDE_CORPS
						then
							return true
						end
					end
					return false
				end
				local points = {}
				local trou = { x1 = math.huge, x2 = -math.huge, z1 = math.huge, z2 = -math.huge }
				for x = zone.x1, zone.x2 + 0.5, 1 do
					x = math.min(x, zone.x2)
					for z = zone.z1, zone.z2 + 0.5, 1 do
						z = math.min(z, zone.z2)
						if not couvert(x, z) then
							table.insert(points, { x = x, z = z })
							trou.x1, trou.x2 = math.min(trou.x1, x), math.max(trou.x2, x)
							trou.z1, trou.z2 = math.min(trou.z1, z), math.max(trou.z2, z)
						end
					end
				end
				if #points == 0 then
					continue
				end
				-- La hauteur du dessus de la nappe : sous les pièces à hauteur de P, loin au-dessus de celles qu'elle couvre.
				local dessus = p.hautMin - 3
				for _, r in pieces do
					if ecart(r, trou) < 13 and r.hautMax >= p.hautMin - 6 then
						dessus = math.min(dessus, r.hautMin - 3)
					end
				end
				-- Une maille d'un stud par point. Une pièce à moins de GARDE_PRES d'une maille doit passer loin dessous
				-- (GARDE_SAUT) ou au-dessus ; une pièce plus haute fait descendre la nappe, une plus basse retire la maille
				-- (le corps touche alors cette pièce ou la maille voisine) ; Q elle-même trop près : impossible.
				local gene = nil
				local mailles
				local refaire = true
				while refaire and not gene do
					refaire = false
					mailles = {}
					for _, pt in points do
						local garder = true
						for _, r in pieces do
							if distance(r, pt.x, pt.z) >= GARDE_PRES then
								continue
							end
							local dessous = r.hautMax + GARDE_SAUT <= dessus - GARDE_EPAISSEUR
							local dessusR = r.bas - 1.3 >= dessus and r.hautMin - 3 >= dessus
							if dessous or dessusR then
								continue
							elseif r == q then
								gene = q.nom
							elseif r.hautMin > q.hautMax + GARDE_SAUT + GARDE_EPAISSEUR + 3 then
								dessus = math.min(r.bas - 1.3, r.hautMin - 3)
								refaire = true
							else
								garder = false
							end
							break
						end
						if gene or refaire then
							break
						end
						for _, g in geysers do
							if
								math.abs(g.x - pt.x) < 3
								and math.abs(g.z - pt.z) < 3
								and g.haut + GARDE_GEYSER > dessus - GARDE_EPAISSEUR
							then
								gene = "un geyser"
							end
						end
						if garder then
							table.insert(mailles, pt)
						end
					end
				end
				if not gene and dessus - GARDE_EPAISSEUR < q.hautMax + GARDE_SAUT then
					gene = q.nom
				end
				-- Les mailles d'une même colonne qui se touchent forment une bande.
				local bandes = {}
				if not gene then
					table.sort(mailles, function(u, v)
						return if u.x == v.x then u.z < v.z else u.x < v.x
					end)
					for _, pt in mailles do
						local b = bandes[#bandes]
						if b and b.x == pt.x and pt.z - b.z2 <= 1.01 then
							b.z2 = pt.z
						else
							table.insert(bandes, { x = pt.x, z1 = pt.z, z2 = pt.z })
						end
					end
					for _, b in bandes do
						local n = Instance.new("Part")
						n.Name = "Garde"
						n.Anchored, n.CanCollide, n.CanQuery, n.CastShadow = true, false, false, false
						n.Transparency = 1
						n.Size = Vector3.new(1, GARDE_EPAISSEUR, b.z2 - b.z1 + 1)
						n.CFrame = R.CFrame.new(b.x, dessus - GARDE_EPAISSEUR / 2, (b.z1 + b.z2) / 2)
						n:AddTag("Mortel")
						n.Parent = parent
						table.insert(mortels, { cf = n.CFrame, taille = n.Size, haut = dessus })
						nb += 1
					end
					-- Ce que les mailles retirées laissent : le corps doit encore toucher une maille ou une pièce.
					for _, pt in points do
						if not couvert(pt.x, pt.z) then
							gene = string.format("un trou en (%.0f, %.0f) près d'une pièce trop proche", pt.x, pt.z)
							break
						end
					end
				end
				if gene then
					error(
						string.format(
							"nappe de garde impossible sous %s (tronçon %d) au-dessus de %s (tronçon %d) : gênée par %s",
							p.nom,
							p.troncon,
							q.nom,
							q.troncon,
							gene
						)
					)
				end
			end
		end
		return nb
	end

	return Etages
end
