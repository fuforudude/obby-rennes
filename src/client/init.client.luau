--!strict
-- Point d'entrée du client : démarre les événements de la carte, l'affichage des obstacles (lasers, pointes ; puis
-- ceux des mondes après la tour, qui viennent du kit : hélices, plateformes, tapis, vents, blocs, marteaux et
-- mécaniques des thèmes, avec le signalement de leurs contacts mortels), les capacités de déplacement,
-- l'interface (Interface/), puis les sons, puis l'ambiance des mondes habillés par un thème du kit (Ambiance). Un
-- message en file n'est remis qu'à la première connexion d'un remote : EtatCourse et CapaciteDebloquee arrivent
-- d'abord à Capacites (démarré avant l'interface) ; EtatAscension et Arrivee, écoutés par l'interface et par les sons
-- seulement, arrivent d'abord à l'interface, d'où les sons en dernier.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ambiance = require(script.Ambiance)
local Capacites = require(script.Capacites)
local Evenements = require(script.Evenements)
local Hud = require(script.Interface.Hud)
local Kit = require(ReplicatedStorage.Kit.Client.Obstacles) -- kit/src/Client/Obstacles.luau
local Obstacles = require(script.Obstacles)
local Sons = require(script.Sons)

Evenements.demarrer()
Obstacles.demarrer()
Kit.demarrer()
Capacites.demarrer()
Hud.demarrer()
Sons.demarrer()
Ambiance.demarrer()
