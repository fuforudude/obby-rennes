--!strict
-- Les mesures envoyées à Roblox (AnalyticsService, visibles dans le Creator Hub) : l'entonnoir « première partie » et
-- les morts par étape. Règles pures et testées : src/partage/Mesures.luau.
-- Roblox n'accepte les envois que d'un serveur de place publiée : rien ne part de Studio.
-- Un testeur n'a pas de suivi, et Parcours et Ascension disent si le joueur a volé : aucune mesure d'un vol
-- (ReglesMesures.estMesure). Seul champ ajouté : le numéro d'étape ; jamais d'identifiant ni de nom de joueur.
-- Un entonnoir tient 100 étapes au plus chez Roblox : l'onboarding (étapes 1 à 66) et un second, « MondesApresUsine »
-- (Jungle, Glace, Volcan), voir partage/Mesures.luau (ReglesMesures.entonnoirEtape).
-- Mondes (vague 1) : l'entonnoir suit les checkpoints de tous les mondes (ReglesMesures.etapeMonde) ; les morts par
-- étape restent celles du tuto (leurs libellés « Etape 07 » sont ceux du tableau de bord existant).
-- Une erreur ici n'atteint jamais l'appelant : chaque fonction publique tourne dans son propre fil.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Donnees = require(script.Parent.Donnees)
local Etapes = require(ReplicatedStorage.Partage.Etapes)
local Regles = require(ReplicatedStorage.Partage.Regles)
local ReglesMesures = require(ReplicatedStorage.Partage.Mesures)
local Reglages = require(ReplicatedStorage.Partage.Reglages)

-- Voir Parcours.luau : `pcall` d'une fonction qui ne rend rien, cast local pour les types.
local pcallAvecErreur: (...any) -> (boolean, any) = pcall :: any

local EVENEMENT_MORTS = "MortsParEtape"
local CHAMP_ETAPE = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
-- Identifiant de session du second entonnoir : un seul passage par joueur dans toute sa vie (comme l'onboarding),
-- donc une valeur fixe (Roblox ne suit que les 10 derniers identifiants par joueur et par entonnoir).
local SESSION_ENTONNOIR = "progression"

local suivis: { [Player]: ReglesMesures.Suivi } = {}
local prevenu = false

--- Un envoi à Roblox : jamais depuis Studio, jamais d'erreur pour l'appelant, et un seul avertissement par serveur.
local function envoyer(fonction: () -> ())
	if RunService:IsStudio() then
		return
	end
	local ok, erreur = pcallAvecErreur(fonction)
	if not ok and not prevenu then
		prevenu = true
		warn(`[Mesures] envoi en échec (les suivants ne sont plus signalés) : {erreur}`)
	end
end

local function nomEtape(etape: number): string
	if etape == ReglesMesures.ARRIVEE_EN_JEU then
		return "Arrivée en jeu"
	elseif etape == ReglesMesures.etapePied(Reglages.NB_ETAPES) then
		return "Pied de la tour"
	elseif etape == ReglesMesures.etapeSommet(Reglages.NB_ETAPES) then
		return "Sommet de la tour"
	end
	local monde, numeroMonde = ReglesMesures.etapeVersMonde(etape, Reglages.NB_ETAPES)
	if monde then
		return `{monde.nom} : checkpoint {numeroMonde}`
	end
	local numero = etape - ReglesMesures.ARRIVEE_EN_JEU
	local infos = Etapes.obtenir(numero)
	return `Checkpoint {numero}` .. (if infos then ` : {infos.zone}` else "")
end

local function franchir(joueur: Player, etape: number)
	local suivi = suivis[joueur]
	if suivi and ReglesMesures.franchir(suivi, etape) then
		local entonnoir, pas = ReglesMesures.entonnoirEtape(etape, Reglages.NB_ETAPES)
		if entonnoir == nil then
			envoyer(function()
				AnalyticsService:LogOnboardingFunnelStepEvent(joueur, pas, nomEtape(etape))
			end)
			return
		end
		-- Un joueur déjà dans le second entonnoir a fini le premier : on le lui marque (une seule fois, `franchir` dédoublonne).
		franchir(joueur, ReglesMesures.derniereEtapePremier(Reglages.NB_ETAPES))
		envoyer(function()
			AnalyticsService:LogFunnelStepEvent(joueur, entonnoir, SESSION_ENTONNOIR, pas, nomEtape(etape))
		end)
	end
end

local function envoyerMorts(joueur: Player, envoi: ReglesMesures.Envoi?)
	if envoi then
		envoyer(function()
			AnalyticsService:LogCustomEvent(joueur, EVENEMENT_MORTS, envoi.morts, {
				[CHAMP_ETAPE] = ReglesMesures.libelleEtape(envoi.etape),
			})
		end)
	end
end

--- Le suivi du joueur s'il est mesuré en ce moment (`vol` : il a volé pendant cette course), sinon nil.
local function suiviMesure(joueur: Player, vol: boolean): ReglesMesures.Suivi?
	return if ReglesMesures.estMesure(Reglages.TESTEURS, joueur.UserId, vol) then suivis[joueur] else nil
end

local function suivre(joueur: Player)
	if not suivis[joueur] and ReglesMesures.estMesure(Reglages.TESTEURS, joueur.UserId, false) then
		suivis[joueur] = ReglesMesures.nouveauSuivi()
		franchir(joueur, ReglesMesures.ARRIVEE_EN_JEU)
	end
end

local Mesures = {}

--- Le joueur vient de valider (ou d'acheter) ce checkpoint de ce monde, ou d'entrer dans ce monde (checkpoint 0 : le
--- pied de la tour en est une étape). `vol`, ici et plus bas : il a volé pendant cette course.
function Mesures.checkpoint(joueur: Player, idMonde: string, numero: number, vol: boolean)
	task.spawn(function()
		local suivi = suiviMesure(joueur, vol)
		if not suivi then
			return
		end
		local etape = ReglesMesures.etapeMonde(idMonde, numero, Reglages.NB_ETAPES)
		if etape then
			franchir(joueur, etape)
		end
		if idMonde == "tuto" then
			envoyerMorts(joueur, ReglesMesures.changerEtape(suivi, numero))
		end
	end)
end

--- Le joueur vient de mourir dans ce monde, son dernier checkpoint étant `etape` (seules celles du tuto sont comptées).
function Mesures.mort(joueur: Player, idMonde: string, etape: number, vol: boolean)
	if idMonde ~= "tuto" then
		return
	end
	task.spawn(function()
		local suivi = suiviMesure(joueur, vol)
		if suivi then
			envoyerMorts(joueur, ReglesMesures.mort(suivi, etape))
		end
	end)
end

function Mesures.demarrer()
	Players.PlayerAdded:Connect(suivre)
	for _, joueur in Players:GetPlayers() do
		suivre(joueur)
	end
	Donnees.surChargement(function(joueur: Player, donnees: Regles.Donnees)
		franchir(joueur, ReglesMesures.dejaAtteinte(donnees, Reglages.NB_ETAPES))
	end)
	Players.PlayerRemoving:Connect(function(joueur)
		local suivi = suivis[joueur]
		suivis[joueur] = nil
		if suivi then
			envoyerMorts(joueur, ReglesMesures.partir(suivi))
		end
	end)
end

return Mesures
