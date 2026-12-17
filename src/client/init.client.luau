--!strict
-- Point d'entrée du client : démarre les événements de la carte, l'affichage des obstacles (lasers, pointes), les
-- capacités de déplacement, l'interface (Interface/), puis les sons. Un message en file n'est remis qu'à la première
-- connexion d'un remote : EtatCourse et CapaciteDebloquee arrivent d'abord à Capacites (démarré avant l'interface) ;
-- EtatAscension et Arrivee, écoutés par l'interface et par les sons seulement, arrivent d'abord à l'interface, d'où les
-- sons en dernier parmi les contrôleurs du jeu.
-- Le kit (obstacles des mondes après la tour : hélices, plateformes, tapis, vents, blocs, marteaux et mécaniques des
-- thèmes, avec le signalement de leurs contacts mortels) et l'ambiance des thèmes viennent en dernier, chacun gardé
-- par xpcall comme les services du serveur (serveur/init.server.luau) : une panne du kit (module absent, erreur au
-- chargement ou au démarrage) est signalée dans la console sans priver le joueur de l'interface, des capacités ni des sons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Capacites = require(script.Capacites)
local Evenements = require(script.Evenements)
local Hud = require(script.Interface.Hud)
local Obstacles = require(script.Obstacles)
local Sons = require(script.Sons)

Evenements.demarrer()
Obstacles.demarrer()
Capacites.demarrer()
Hud.demarrer()
Sons.demarrer()

-- `xpcall` d'une fonction qui ne rend rien : cast local pour que le vérificateur de types admette `(ok, erreur)`.
local xpcallAvecErreur: (...any) -> (boolean, any) = xpcall :: any

--- Lance `demarrage` sans que son échec n'atteigne la suite : nom et erreur dans la console.
local function garder(nom: string, demarrage: () -> ())
	local ok, erreur = xpcallAvecErreur(demarrage, debug.traceback)
	if not ok then
		warn(`[Client] {nom} : chargement ou demarrer() a échoué : {erreur}`)
	end
end

garder("Kit", function()
	-- Le kit : kit/src/Client/Obstacles.luau (`require` à l'intérieur de la garde : un module absent ne tue pas le client).
	require(ReplicatedStorage.Kit.Client.Obstacles).demarrer()
end)
garder("Ambiance", function()
	-- Ambiance du thème du kit à l'entrée d'un monde à thème (Jungle, Glace, Volcan).
	require(script.Ambiance).demarrer()
end)
