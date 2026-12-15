-- Planchers de temps des mondes après la tour (Reglages.MONDE_TEMPS_MIN_CLASSABLE) calés sur les cartes : pour chaque
-- monde de src/partage/Mondes.luau après la tour, le plancher doit exister, rester sous le temps le plus court possible
-- sans alerte de la surveillance (Regles.plancherMonde sur ses checkpoints de monde/*.rbxm, à la vitesse plafond
-- Capacites.vitessePlafond avec MARGE), pour ne jamais refuser un joueur honnête, et ne pas tomber sous RESTE fois ce
-- temps, pour rester utile quand une carte s'allonge. Une carte qui change fait échouer ce contrôle : recaler le réglage
-- sur la valeur proposée. Un monde en construction (outils/monde/chantier.luau) n'est pas encore exigé : son plancher se
-- cale quand sa carte est finie (la tâche qui la construit retire sa ligne du chantier).
-- Usage (depuis la racine) : lune run outils/tests/verifier-planchers.luau ; code 1 au moindre défaut.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

-- Le tour de piste après une téléportation se mesure sur moins d'une fenêtre, un peu plus vite (59 studs/s sur 1,5 s) :
-- 10 % de marge sur la vitesse plafond couvrent ce cas et la gigue des relevés.
local MARGE = 1.1
local RESTE = 0.8

local Chantier = require("../monde/chantier")

-- Faux `game` minimal : les modules de src/partage ne demandent que ReplicatedStorage.Partage.
local cache = {}
local jeu
local function charger(chemin: string)
	if cache[chemin] == nil then
		local env = setmetatable({ game = jeu, require = charger }, { __index = _G })
		cache[chemin] = luau.load(fs.readFile(chemin), { debugName = chemin, environment = env })()
	end
	return cache[chemin]
end
local partage = setmetatable({}, {
	__index = function(_, nom)
		return `src/partage/{nom}.luau`
	end,
})
jeu = {
	GetService = function(_, nom)
		assert(nom == "ReplicatedStorage", nom)
		return { Partage = partage }
	end,
}
local Capacites = charger(partage.Capacites)
local Mondes = charger(partage.Mondes)
local Reglages = charger(partage.Reglages)
local Regles = charger(partage.Regles)

--- Le défaut d'un plancher, ou nil s'il est bon. `ideal` : le temps le plus court possible sans alerte.
local function defautPlancher(id: string, plancher: any, ideal: number): string?
	local propose = math.floor(ideal)
	if type(plancher) ~= "number" then
		return `{id} : pas de plancher dans Reglages.MONDE_TEMPS_MIN_CLASSABLE (proposé : {propose})`
	elseif plancher > ideal then
		return string.format(
			"%s : plancher %g au-dessus de %.1f s, refuserait un joueur honnête (proposé : %d)",
			id,
			plancher,
			ideal,
			propose
		)
	elseif plancher < RESTE * ideal then
		return string.format(
			"%s : plancher %g sous %.1f s, trop bas pour arrêter un tricheur (proposé : %d)",
			id,
			plancher,
			RESTE * ideal,
			propose
		)
	end
	return nil
end

-- Le contrôle n'est pas creux : il refuse un plancher absent, trop haut ou trop bas.
assert(defautPlancher("essai", nil, 40) and defautPlancher("essai", 41, 40) and defautPlancher("essai", 20, 40))
assert(defautPlancher("essai", 38, 40) == nil)

-- Checkpoints de chaque monde, d'après leur attribut `Monde` (absent = tuto).
local parMonde: { [string]: { [number]: any } } = {}
for _, fichier in fs.readDir("monde") do
	if string.match(fichier, "%.rbxm$") then
		for _, racine in roblox.deserializeModel(fs.readFile(`monde/{fichier}`)) do
			for _, d in racine:GetDescendants() do
				if d:IsA("BasePart") and d:HasTag("Checkpoint") then
					local id = d:GetAttribute("Monde") or "tuto"
					parMonde[id] = parMonde[id] or {}
					parMonde[id][d:GetAttribute("Numero")] = d
				end
			end
		end
	end
end

local vitesse = Capacites.vitessePlafond() * MARGE
local defauts = {}
local apresTour = false
for _, monde in Mondes.liste() do
	if apresTour and Chantier.enCours(monde.id) then
		print(`{monde.id} : en construction (outils/monde/chantier.luau), plancher pas encore exigé`)
	elseif apresTour then
		local points = {}
		for numero = 0, monde.nbEtapes do
			local cp = (parMonde[monde.id] or {})[numero]
			if cp == nil then
				table.insert(defauts, `{monde.id} : checkpoint {numero} absent de monde/ (plancher incalculable)`)
				break
			end
			local p = cp.CFrame.Position
			table.insert(points, { x = p.X, z = p.Z, tailleX = cp.Size.X, tailleZ = cp.Size.Z })
		end
		if #points == monde.nbEtapes + 1 then
			local ideal = Regles.plancherMonde(points, vitesse)
			local plancher = Reglages.MONDE_TEMPS_MIN_CLASSABLE[monde.id]
			local defaut = defautPlancher(monde.id, plancher, ideal)
			if defaut then
				table.insert(defauts, defaut)
			else
				print(
					string.format("%s : plancher %g s (au plus court sans alerte : %.1f s)", monde.id, plancher, ideal)
				)
			end
		end
	end
	apresTour = apresTour or monde.id == "tour"
end

for _, defaut in defauts do
	print(`DÉFAUT : {defaut}`)
end
process.exit(if #defauts == 0 then 0 else 1)
