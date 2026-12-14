-- Le chemin d'un monde « parcours » (Ciel, Usine…), pour les générateurs : chaque pièce où l'on pose les pieds est
-- nommée « Pas<rang> » (rang 1, 2, 3… dans l'ordre où on les franchit), ce que lit outils/monde/verifier-mondes.luau,
-- et posée à un vide voulu de la précédente. Règles de saut : le modèle prudent de la tour (CONTROLE_ASCENSION_* de
-- src/partage/Reglages.luau), le même que celui du contrôle. Aucun tirage aléatoire ici.
return function(R, B)
	local Vector3 = R.Vector3
	local Reglages = B.Reglages

	local MONTEE_MAX = Reglages.CONTROLE_MONTEE_DOUBLE
	local VIDE_PLAT = math.min(
		Reglages.CONTROLE_ASCENSION_VIDE_MAX,
		Reglages.CONTROLE_VIDE * Reglages.COURSE_FACTEUR + Reglages.CONTROLE_DASH_VIDE
	)

	local Chaine = {}

	--- Le vide tenable (studs) d'un saut qui monte de `montee` (négatif : descend), trois capacités en main.
	function Chaine.videTenable(montee: number): number
		local v = VIDE_PLAT * (1 - Reglages.CONTROLE_ASCENSION_PERTE * math.max(0, montee) / MONTEE_MAX)
		if montee < 0 then
			v += math.min(Reglages.CONTROLE_ASCENSION_BONUS_DESCENTE, -montee / Reglages.CONTROLE_DESCENTE_PAS)
		end
		return v
	end

	--- Un nouveau chemin. `prec` : la dernière pièce posée, en boîte alignée { x, z, haut, hx, hz }.
	function Chaine.nouvelle()
		local c = { rang = 0, prec = nil :: any }

		--- Le centre (x, z) d'une boîte de demi-tailles (hx, hz) posée dans la direction (dx, dz) depuis `depuis`
		--- (par défaut la pièce précédente), à `vide` studs de vide horizontal entre les bords.
		function c.placer(dx: number, dz: number, vide: number, hx: number, hz: number, depuis: any?): (number, number)
			local a = depuis or c.prec
			local m = math.sqrt(dx * dx + dz * dz)
			dx, dz = dx / m, dz / m
			local function videA(t: number): number
				local gx = math.max(0, math.abs(dx * t) - (a.hx + hx))
				local gz = math.max(0, math.abs(dz * t) - (a.hz + hz))
				return math.sqrt(gx * gx + gz * gz)
			end
			local bas, haut = 0, 1000
			for _ = 1, 60 do
				local milieu = (bas + haut) / 2
				if videA(milieu) < vide then
					bas = milieu
				else
					haut = milieu
				end
			end
			return a.x + dx * haut, a.z + dz * haut
		end

		--- Range une pièce dans le chemin (nom « Pas<rang> ») et en fait la précédente (emprise donnée, ou celle de
		--- la pièce, alignée sur les axes).
		function c.ajouter(part, emprise: any?)
			c.rang += 1
			part.Name = string.format("Pas%03d", c.rang)
			local p = part.CFrame.Position
			c.prec = emprise
				or {
					x = p.X,
					z = p.Z,
					haut = p.Y + part.Size.Y / 2,
					hx = part.Size.X / 2,
					hz = part.Size.Z / 2,
				}
			return part
		end

		return c
	end

	-- Un vecteur unitaire horizontal à partir d'un angle (radians, 0 = +X, sens anti-horaire vu de dessus = vers -Z).
	function Chaine.direction(angle: number)
		return Vector3.new(math.cos(angle), 0, -math.sin(angle))
	end

	return Chaine
end
