--!strict
-- Tous les textes de l'interface, en un seul endroit pour pouvoir les traduire.
-- (Les noms de zone des panneaux du décor viennent de src/partage/Etapes.luau.)
--- Les mots d'un bouton de coupure du son : son nom, puis son état quand il joue et quand il est coupé.
export type BoutonSon = { nom: string, actif: string, coupe: string }

local Textes = {
	chargement = "…",
	recommencer = "Recommencer",
	recommencerConfirmer = "Sûr ? Encore une fois",
	passerEtape = "Passer l'étape (R$)",

	-- Écran de transition entre la fin du tuto et l'ascension.
	transitionTitre = "L'Ascension",
	transitionTuto = "Tuto",
	transitionNouveauRecord = "Nouveau record",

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

--- La ligne sous « L'Ascension » : « Tuto 1:23.46 », puis « · Nouveau record » s'il y a lieu.
function Textes.transitionLigne(temps: string, record: boolean): string
	local ligne = `{Textes.transitionTuto} {temps}`
	if record then
		ligne ..= `  ·  {Textes.transitionNouveauRecord}`
	end
	return ligne
end

return table.freeze(Textes)
