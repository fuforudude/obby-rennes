--!strict
-- Les panneaux du décor : chaque pièce taguée `PanneauAnecdote` (attribut `Numero`, 0 à 15) porte un SurfaceGui avec
-- deux TextLabel : `Titre` et `Corps`. Le client n'écrit que le nom du lieu dans `Titre` (texte simple, sans RichText :
-- la taille du texte est réglée par la carte) ; `Corps` reste vide et caché (plus d'anecdote ni de vanne sur le
-- décor). Les panneaux ajoutés plus tard (carte en streaming, génération tardive) sont pris en charge. Si la carte est
-- une ancienne version (un seul label `Texte`), on prévient une fois et on ignore.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Etapes = require(ReplicatedStorage.Partage.Etapes)

local TAG = "PanneauAnecdote"
local NOM_TITRE = "Titre"
local NOM_CORPS = "Corps"

local Panneaux = {}

local monte = false
local avertiAncienneCarte = false
-- Les connexions de chaque panneau, coupées quand il disparaît (stream-out, destruction, retrait du tag).
local connexions: { [Instance]: { RBXScriptConnection } } = {}

local function oublier(panneau: Instance)
	local liste = connexions[panneau]
	if liste then
		for _, c in liste do
			c:Disconnect()
		end
		connexions[panneau] = nil
	end
end

--- Écrit le nom du lieu dans le TextLabel « Titre » du panneau, et vide et cache « Corps ». Rend `true` si « Titre » est là.
local function remplir(panneau: Instance): boolean
	local numero = panneau:GetAttribute("Numero")
	if typeof(numero) ~= "number" then
		return false
	end
	local titre = panneau:FindFirstChild(NOM_TITRE, true)
	if not (titre and titre:IsA("TextLabel")) then
		-- Ancienne carte (label `Texte` seul) : on prévient une fois. Sinon, le SurfaceGui n'est pas encore arrivé.
		local ancien = panneau:FindFirstChild("Texte", true)
		if ancien and ancien:IsA("TextLabel") and not avertiAncienneCarte then
			avertiAncienneCarte = true
			warn(`[Panneaux] {panneau:GetFullName()} : label « Texte » sans « Titre » (ancienne carte), ignoré`)
		end
		return false
	end
	local corps = panneau:FindFirstChild(NOM_CORPS, true)
	if corps and corps:IsA("TextLabel") then
		corps.Text = ""
		corps.Visible = false
	end
	local etape = Etapes.obtenir(numero)
	if etape then
		titre.RichText = false
		titre.Text = etape.zone
	end
	return true
end

local function suivre(panneau: Instance)
	if connexions[panneau] then
		return
	end
	local liste: { RBXScriptConnection } = {}
	connexions[panneau] = liste
	local function essayer()
		remplir(panneau)
	end
	-- Le SurfaceGui, son TextLabel ou l'attribut peuvent arriver après la pièce : on réécrit quand ils apparaissent.
	table.insert(liste, panneau.DescendantAdded:Connect(essayer))
	table.insert(liste, panneau:GetAttributeChangedSignal("Numero"):Connect(essayer))
	table.insert(
		liste,
		panneau.Destroying:Connect(function()
			oublier(panneau)
		end)
	)
	essayer()
end

function Panneaux.monter()
	if monte then
		return
	end
	monte = true
	CollectionService:GetInstanceAddedSignal(TAG):Connect(suivre)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(oublier)
	for _, panneau in CollectionService:GetTagged(TAG) do
		suivre(panneau)
	end
end

--- Les panneaux sont dans le décor : ils s'affichent d'eux-mêmes. Rien à montrer ou cacher à l'écran.
function Panneaux.afficher() end
function Panneaux.cacher() end

return Panneaux
