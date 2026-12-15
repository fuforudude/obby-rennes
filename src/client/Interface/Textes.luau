--!strict
-- Tous les textes de l'interface, en un seul endroit pour pouvoir les traduire.
-- (Les noms de zone des panneaux du décor viennent de src/partage/Etapes.luau.)
--- Les mots d'un bouton de coupure du son : son nom, puis son état quand il joue et quand il est coupé.
export type BoutonSon = { nom: string, actif: string, coupe: string }

local Textes = {
	chargement = "…",
	recommencer = "Recommencer ce monde", -- ramène au début du monde en cours (les mondes passés restent acquis)
	recommencerConfirmer = "Sûr ? Recommencer ce monde",
	passerEtape = "Passer l'étape (R$)",

	-- Fin d'un monde : « Ciel terminé ! » (bandeau), puis l'écran de transition au nom du monde suivant.
	finMondeNouveauRecord = "Nouveau record",
	finMondeNonClasse = "non classé",
	-- Les mondes dont le nom est féminin (« Usine terminée ! ») : par identifiant (partage/Mondes).
	mondesFeminins = { usine = true } :: { [string]: boolean },

	-- Affichage au sommet de la tour (Sommet.luau).
	sommetTitre = "Sommet !",
	sommetNouveauRecord = "Nouveau record",
	sommetNonClasse = "non classé",

	-- Les capacités : le nom court sur la pastille (toujours lisible, sans icône sur mesure) et l'annonce.
	capaciteCourte = { course = "Course", doubleSaut = "Saut ×2", dash = "Dash" },
	annonceTitre = {
		course = "Course débloquée !",
		doubleSaut = "Double saut débloqué !",
		dash = "Dash débloqué !",
	},
	annonceBouton = "le bouton", -- sur mobile, à la place du nom de la touche

	-- Mode vol (testeurs) : les deux lignes de la mention.
	volActif = "Vol actif",
	volNonClasse = "Partie non classée",

	-- Panneau des testeurs (Testeur.luau) : l'entrée du menu en coin.
	testeur = "Testeur",

	-- Entrées de coupure du son dans le menu en coin (BoutonsSons.luau).
	musique = { nom = "Musique", actif = "activée", coupe = "coupée" } :: BoutonSon,
	effets = { nom = "Effets", actif = "actifs", coupe = "coupés" } :: BoutonSon,
}

--- « Double saut débloqué !  ·  Espace », ou « … · le bouton » sur mobile (`touche` absent). Vide si la capacité
--- est inconnue.
function Textes.annonce(capacite: string, touche: string?): string
	local titre = (Textes.annonceTitre :: { [string]: string })[capacite]
	if not titre then
		return ""
	end
	return `{titre}  ·  {touche or Textes.annonceBouton}`
end

--- « Ciel · 4/24 » : le nom du monde et l'étape (Affichage.etapeMonde).
function Textes.etapeMonde(nom: string, etape: string): string
	return `{nom} · {etape}`
end

--- « Ciel terminé !  ·  1:23.46  ·  Nouveau record » : le temps et le statut ("record" ou "nonClasse") n'y sont que
--- s'il y a lieu. `id` sert à l'accord (« Usine terminée »).
function Textes.finMonde(id: string, nom: string, temps: string?, statut: string?): string
	local ligne = `{nom} {if Textes.mondesFeminins[id] then "terminée" else "terminé"} !`
	if temps then
		ligne ..= `  ·  {temps}`
	end
	if statut == "record" then
		ligne ..= `  ·  {Textes.finMondeNouveauRecord}`
	elseif statut == "nonClasse" then
		ligne ..= `  ·  {Textes.finMondeNonClasse}`
	end
	return ligne
end

--- « Sommet !  ·  1:23.46  ·  Nouveau record » : le temps et le statut ("record" ou "nonClasse") n'y sont que s'il y a lieu.
function Textes.sommet(temps: string?, statut: string?): string
	local ligne = Textes.sommetTitre
	if temps then
		ligne ..= `  ·  {temps}`
	end
	if statut == "record" then
		ligne ..= `  ·  {Textes.sommetNouveauRecord}`
	elseif statut == "nonClasse" then
		ligne ..= `  ·  {Textes.sommetNonClasse}`
	end
	return ligne
end

--- « Musique » sur une ligne et « activée » dessous ; coupé : le nom barré (RichText) et « coupée ».
function Textes.boutonSon(son: BoutonSon, coupe: boolean): string
	if coupe then
		return `<s>{son.nom}</s>\n{son.coupe}`
	end
	return `{son.nom}\n{son.actif}`
end

--- La ligne sous le titre de la transition : « Ciel 1:23.46 », puis « · Nouveau record » ou « · non classé » s'il y a lieu.
function Textes.transitionLigne(nom: string, temps: string?, statut: string?): string
	local ligne = nom
	if temps then
		ligne ..= ` {temps}`
	end
	if statut == "record" then
		ligne ..= `  ·  {Textes.finMondeNouveauRecord}`
	elseif statut == "nonClasse" then
		ligne ..= `  ·  {Textes.finMondeNonClasse}`
	end
	return ligne
end

return table.freeze(Textes)
