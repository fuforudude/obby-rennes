// Tout vérifier, d'une seule commande, dans l'ordre de la CI (.github/workflows/verifier.yml la lance telle quelle) :
// format, lint, types, tests, génération de la carte, carte commitée = carte générée, contrôles de carte, cartes
// cassées (chacune doit faire échouer son contrôle avec le bon message), construction Rojo.
// S'arrête au premier échec, dit lequel et affiche sa sortie ; code de sortie 1.
//   node outils/tout-verifier.mjs            tout (en local : lourd node outils/tout-verifier.mjs)
//   node outils/tout-verifier.mjs --cartes   seulement la génération, les contrôles de carte et les cartes cassées
//                                            (job « construire » de .github/workflows/publier.yml)
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const racine = join(dirname(fileURLToPath(import.meta.url)), "..");
const seulementCartes = process.argv.includes("--cartes");
const dossierCasse = join(racine, "build", "cartes-cassees");
const durees = [];
const DELAI_MAX_COMMANDE = 10 * 60; // secondes : au-delà, la commande est arrêtée. Durées mesurées (cartes à 24 étapes, machine chargée) : un contrôle de carte de monde 150 à 260 s, une carte cassée 40 à 50 s, les bords 100 s ; 300 s était trop juste

function lancer(commande, args) {
  const r = spawnSync(commande, args, {
    cwd: racine,
    encoding: "utf8",
    maxBuffer: 64 * 1024 * 1024,
    timeout: DELAI_MAX_COMMANDE * 1000,
  });
  if (r.error?.code === "ETIMEDOUT") {
    return {
      code: 124,
      sortie:
        `${r.stdout ?? ""}${r.stderr ?? ""}\n${commande} ${args.join(" ")} arrêté après ${DELAI_MAX_COMMANDE / 60} min ` +
        "sans finir : sans doute bloqué (boucle infinie ?), voir la sortie ci-dessus.",
    };
  }
  if (r.error) {
    return { code: 127, sortie: `${commande} introuvable (${r.error.message}) : « rokit install » à la racine ?` };
  }
  return { code: r.status ?? 1, sortie: `${r.stdout}${r.stderr}` };
}

function echouer(nom, sortie, raison) {
  console.log(sortie.trimEnd());
  console.error(`\nÉCHEC : ${nom}${raison ? ` (${raison})` : ""}`);
  process.exit(1);
}

/** Une étape : `faire` rend un message d'échec, ou rien si c'est bon. */
function etape(nom, faire) {
  const debut = performance.now();
  process.stdout.write(`${nom} … `);
  faire();
  const secondes = (performance.now() - debut) / 1000;
  durees.push([nom, secondes]);
  console.log(`ok (${secondes.toFixed(1)} s)`);
}

/** Une commande qui doit réussir. */
function reussir(nom, commande, args) {
  etape(nom, () => {
    const { code, sortie } = lancer(commande, args);
    if (code !== 0) {
      echouer(nom, sortie, `code ${code}`);
    }
  });
}

const node = process.execPath;
const lune = (script, ...args) => ["lune", ["run", script, ...args]];

if (!seulementCartes) {
  // Dépendances non commitées, nécessaires aux types (sourcemap Rojo) et à la construction.
  if (!existsSync(join(racine, "ServerPackages"))) {
    reussir("Dépendances Wally", "wally", ["install"]);
  }
  reussir("Format (StyLua)", "stylua", ["--check", "src", "tests", "outils"]);
  reussir("Lint (Selene)", "selene", ["src"]);
  reussir("Types Luau (luau-lsp)", node, ["outils/analyser-types.mjs"]);
  reussir("Tests de l'outil de publication (Node)", node, ["--test", "outils/publier.test.mjs"]);
  reussir("Tests des règles (Lune)", ...lune("outils/tests/lancer-specs.luau"));
}

// Carte commitée = carte générée. La génération est déterministe (deux générations donnent les mêmes octets) : on
// garde les .rbxm présents, on régénère, et tout octet changé est un défaut. Seul repli : si les octets diffèrent mais
// que l'empreinte (outils/monde/empreinte.luau, nombres arrondis à 0,01) est identique, c'est un écart de calcul
// flottant entre machines (Windows / Linux), pas une carte oubliée : accepté, avec un avertissement.
etape("Génération de la carte, carte commitée = carte générée", () => {
  const monde = join(racine, "monde");
  const lire = () =>
    new Map(
      readdirSync(monde)
        .filter((f) => f.endsWith(".rbxm"))
        .map((f) => [f, readFileSync(join(monde, f))]),
    );
  const avant = lire();
  const generation = lancer(...lune("outils/monde/generer.luau"));
  if (generation.code !== 0) {
    echouer("génération de la carte", generation.sortie, `code ${generation.code}`);
  }
  const apres = lire();
  const changes = [...new Set([...avant.keys(), ...apres.keys()])].filter(
    (f) => !avant.has(f) || !apres.has(f) || !avant.get(f).equals(apres.get(f)),
  );
  if (changes.length === 0) {
    return;
  }
  const commitee = join(racine, "build", "carte-commitee");
  rmSync(commitee, { recursive: true, force: true });
  mkdirSync(commitee, { recursive: true });
  for (const [f, octets] of avant) {
    writeFileSync(join(commitee, f), octets);
  }
  const empreinte = (sortie, dossier) => lancer(...lune("outils/monde/empreinte.luau", sortie, dossier));
  const e1 = empreinte("build/empreinte-commitee.txt", "build/carte-commitee");
  const e2 = empreinte("build/empreinte-generee.txt", "monde");
  if (e1.code !== 0 || e2.code !== 0) {
    echouer("empreinte de la carte", e1.sortie + e2.sortie);
  }
  const a = readFileSync(join(racine, "build/empreinte-commitee.txt"), "utf8");
  const b = readFileSync(join(racine, "build/empreinte-generee.txt"), "utf8");
  if (a !== b) {
    const la = a.split("\n");
    const lb = b.split("\n");
    const ecarts = la.filter((l) => !lb.includes(l)).map((l) => `- ${l}`);
    ecarts.push(...lb.filter((l) => !la.includes(l)).map((l) => `+ ${l}`));
    echouer(
      "carte commitée = carte générée",
      `${ecarts.slice(0, 40).join("\n")}${ecarts.length > 40 ? `\n… ${ecarts.length - 40} lignes de plus` : ""}\n` +
        `Régénérée : ${changes.join(", ")}. Comparer : git diff --no-index build/empreinte-commitee.txt build/empreinte-generee.txt`,
      "la carte commitée n'est pas celle que produisent les générateurs : commiter monde/ après generer.luau",
    );
  }
  process.stdout.write(`(octets différents pour ${changes.join(", ")}, empreinte identique : accepté) `);
});

reussir("Contrôle des contrats (tags, checkpoints 0..nbEtapes de chaque monde)", ...lune("outils/monde/verifier-contrats.luau"));
reussir("Contrôle des bords (ce qui paraît solide porte le joueur)", ...lune("outils/monde/verifier-bords.luau"));
// Planchers anti-triche des temps de monde (Reglages.MONDE_TEMPS_MIN_CLASSABLE) calés sur les checkpoints des cartes.
reussir("Planchers de temps des mondes (calés sur les cartes)", ...lune("outils/tests/verifier-planchers.luau"));
// Registre des cartes (outils/monde/monde.json, lu aussi par generer.luau et verifier-contrats.luau) : chaque carte
// nomme son contrôle de carte (« controle »), lancé ici sans argument (il lit ses cartes par défaut). Une carte sans
// contrôle, ou dont le contrôle n'existe pas, est refusée : ajouter une carte, c'est aussi la contrôler.
const registre = JSON.parse(readFileSync(join(racine, "outils/monde/monde.json"), "utf8"));
for (const [nom, entree] of Object.entries(registre)) {
  if (typeof entree.controle !== "string" || !existsSync(join(racine, entree.controle))) {
    echouer(
      "registre des cartes",
      "",
      `outils/monde/monde.json : la carte ${nom} n'a pas de « controle » existant (${entree.controle ?? "absent"})`,
    );
  }
  reussir(`Contrôle de la carte ${nom} (${entree.controle})`, ...lune(entree.controle));
}

// Cartes cassées : chacune est fabriquée à partir de la carte générée, puis passée à son contrôle, qui doit échouer
// (code non nul) en affichant chacun des messages attendus. Un contrôle qui échoue pour une autre raison ne prouve
// rien : le message compte autant que le code.
const PARCOURS = "monde/Parcours.rbxm";
const cassees = [
  ["casser-parcours", "course", "verifier-sauts", ["un chemin mène au bout sans course"]],
  ["casser-parcours", "dash", "verifier-sauts", ["un chemin mène au bout sans dash"]],
  ["casser-parcours", "double-saut", "verifier-sauts", ["un chemin mène au bout sans doubleSaut"]],
  ["casser-contrats", "sans-checkpoint-7", "verifier-contrats", ["aucun checkpoint de Numero 7"]],
  ["casser-contrats", "tag-inconnu", "verifier-contrats", ["tag inconnu « PiegeInconnu »"]],
  ["casser-contrats", "zone-10", "verifier-sauts", ["inatteignable : 10_Test/Checkpoint"]],
  ["casser-contrats", "table-courte", "verifier-contrats", ["la table des checkpoints a", "NB_ETAPES + 1"]],
  ["casser-contrats", "nom-de-zone", "verifier-contrats", ["zone n°3 : « Zone trafiquée »"]],
  ["casser-contrats", "lecteur-absent", "verifier-contrats", ["le lecteur du tag « Laser »", "LaserDisparu.luau"]],
  [
    "casser-ascension",
    "marches",
    "verifier-ascension",
    ["existe sans course", "existe sans doubleSaut", "existe sans dash"],
  ],
  ["casser-ascension", "lasers", "verifier-ascension", ["fenêtre de passage garantie"]],
  ["casser-ascension", "pieges", "verifier-ascension", ["attribut Repos 0.4"]],
  ["casser-ascension", "repos", "verifier-ascension", ["attribut Repos nil"]],
  ["casser-ascension", "poussee", "verifier-ascension", ["poussée 120 studs/s"]],
  ["casser-ascension", "balanciers", "verifier-ascension", ["couvre toute la dalle"]],
  ["casser-ascension", "mobiles", "verifier-ascension", ["par cycle"]],
  ["casser-ascension", "effondrables", "verifier-ascension", ["DelaiRetour 20 s"]],
  ["casser-ascension", "tournants", "verifier-ascension", ["pas plus rapide que le tuto"]],
  ["casser-ascension", "bouts", "verifier-ascension", ["BoutTournant : dépasse de la barre"]],
  ["casser-ascension", "tag-sans-simulateur", "verifier-ascension", ["tag « Fragile » sans simulateur"]],
  ["casser-bords", "bord", "verifier-bords", ["Lisere prolonge Ascension.Pied.PiedAscension"]],
  ["casser-bords", "traverse", "verifier-bords", ["GardeCorps, posée sur Parcours.4_LaTour.Balcon, se traverse"]],
  ["casser-bords", "invisible", "verifier-bords", ["GardeCorps : solide et invisible"]],
  ["casser-bords", "aplomb", "verifier-bords", ["Facade : habillage solide hors de l'aplomb"]],
  ["casser-bords", "penche", "verifier-bords", ["Cale : habillage solide penché"], "seul"],
  ["casser-bords", "rebord", "verifier-bords", ["Facade : on tient debout sur cet habillage"]],
  ["casser-bords", "maillage", "verifier-bords", ["GardeCorps : Part solide, sa collision peut s'écarter"], "seul"],
  ["casser-bords", "mobile", "verifier-bords", ["Lisere prolonge Ascension.Pied.PiedAscension"]],
  ["casser-bords", "toit", "verifier-bords", ["EclatVerriere prolonge Parcours.9_SupDeVinci.Encadrement"], "seul"],
  ["casser-bords", "exception", "verifier-bords", ["FaisceauEtage$ » inutile"], "seul"],
  ["casser-bords", "mur", "verifier-sauts", ["checkpoints inatteignables : 9, 10"]],
  ["casser-bords", "comble", "verifier-sauts", ["mortel trop proche : 7_Parlement/Comble"]],
  ["casser-bords", "balcon", "verifier-sauts", ["checkpoints inatteignables : 8, 9"]],
  ["casser-bords", "passage", "verifier-evenements", ["sa trajectoire traverse Evenements.Decor.Chaussee"]],
  [
    "casser-bords",
    "balancier",
    "verifier-evenements",
    ["PortillonValidation touche Evenements.Decor.PortiqueStation.Valideur"],
  ],
  ["casser-ascension", "mur", "verifier-ascension", ["saut PiedAscension -> Pas1_1 barré"]],
  ["casser-ascension", "mur-acces", "verifier-ascension", ["saut ArmoireDeLaVerriere -> PanneauDuToit barré"]],
  ["casser-ascension", "frole-mortel", "verifier-ascension", ["saut Pas1_5 -> Pas1_6 barré"]],
  ["casser-ascension", "passager", "verifier-ascension", ["PoutreDeTriche, elle ou son passager"]],
  ["casser-ascension", "laser-habillage", "verifier-ascension", ["traverse la dalle Ascension.Chemin."]],
  ["casser-ascension", "laser-touche", "verifier-ascension", ["ni touchable (CanTouch)"]],
  ["casser-ascension", "checkpoint-sautable", "verifier-ascension", ["checkpoint 3 (", ") sautable"], "seul"],
  ["casser-ascension", "checkpoint-tranche", "verifier-ascension", ["checkpoint 2 de la tour doit être dans la tranche 3"], "seul"],
  ["casser-ascension", "checkpoint-menace", "verifier-ascension", ["checkpoint 2 sur une dalle menacée"]],
  ["casser-mondes", "ecart", "verifier-mondes", ["saut Pas009 -> Pas010 impossible"]],
  ["casser-mondes", "checkpoint-fragile", "verifier-mondes", ["checkpoint sur une pièce qui bouge"], "seul"],
  ["casser-mondes", "marteau", "verifier-mondes", ["passage libre 0.55 s par cycle"], "seul"],
  ["casser-mondes", "sans-vide", "verifier-mondes", ["aucune zone mortelle dessous"]],
  ["casser-mondes", "checkpoint-sautable", "verifier-mondes", ["checkpoint 3 (", ") sautable"], "seul"],
  // Pas « seul » : l'hélice agrandie surplombe aussi un tronçon déjà franchi (chute sur un tronçon franchi).
  ["casser-mondes", "helice-large", "verifier-mondes", ["studs de rayon (15 au plus"]],
  ["casser-mondes", "tapis-vent", "verifier-mondes", ["tapis roulant sous le vent"], "seul"],
  ["casser-mondes", "course-solide", "verifier-mondes", ["sa course traverse le solide fixe Ciel.Pilier"], "seul"],
  ["casser-mondes", "mur-mobile", "verifier-mondes", ["couloir rejoué", "possible 0.00 s par cycle"], "seul"],
  ["casser-mondes", "sans-checkpoint-5", "verifier-contrats", ["monde ciel : aucun checkpoint de Numero 5"], "seul"],
  ["casser-mondes", "chute-checkpoint", "verifier-mondes", ["checkpoint menacé par Ciel.Stalactite"], "seul"],
  ["casser-mondes", "rouleau-checkpoint", "verifier-mondes", ["checkpoint menacé par Usine.Tronc"], "seul"],
  ["casser-mondes", "lave-haute", "verifier-mondes", ["checkpoint menacé par Usine.Lave"], "seul"],
  ["casser-mondes", "preavis-court", "verifier-mondes", ["Geyser aux attributs refusés par le jeu"], "seul"],
  ["casser-mondes", "coulant-checkpoint", "verifier-mondes", ["checkpoint sur une pièce qui bouge"], "seul"],
  ["casser-mondes", "coulant-profond", "verifier-mondes", ["saut Pas010 -> Pas011 impossible"], "seul"],
  ["casser-mondes", "glace-courte", "verifier-mondes", ["sol glissant de 8.5 studs dans le sens du saut"], "seul"],
  ["casser-mondes", "zigzag", "verifier-mondes", ["zigzag : 4 étages", "pas par le checkpoint 24"]],
  // Mondes refaits avec le catalogue des étages (outils/monde/Etages.luau, spec vague 2b) : tous les mondes à parcours,
  // pannes fabriquées sur la Jungle.
  ["casser-mondes", "bifurcation-saut", "verifier-mondes", ["saut Bis002 -> Bis003"]],
  ["casser-mondes", "bifurcation-checkpoint", "verifier-mondes", ["est entre la fourche et la jonction"]],
  ["casser-mondes", "sans-bifurcation", "verifier-mondes", ["aucune bifurcation"]],
  ["casser-mondes", "courte", "verifier-mondes", ["6000 au moins (critère 12)"]],
  ["casser-mondes", "formes-affilee", "verifier-mondes", ["Etage6 et Etage7 de même forme « tour » d'affilée"], "seul"],
  ["casser-mondes", "formes-pauvres", "verifier-mondes", ["3 formes d'étage, 4 au moins"], "seul"],
  ["casser-mondes", "sauts-identiques", "verifier-mondes", ["4 sauts identiques d'affilée de Pas008 à Pas012"]],
  ["casser-mondes", "bifurcation-raccourci", "verifier-mondes", ["checkpoint 12 (Pas191) sautable"]],
  [
    "casser-mondes",
    "chute-etage",
    "verifier-mondes",
    ["chute sur un tronçon franchi : de Jungle.Chemin.Etage3.Pas074 (checkpoint 5) on tombe sur Pas010 (checkpoint 0"],
  ],
  ["casser-mondes", "bis-vent", "verifier-mondes", ["vent de 13 studs/s sur Jungle.Chemin.Etage5.Bifurcation.Bis006"], "seul"],
  // Chemin replié (vague 2c) : le défaut de jonction des bifurcations, corrigé dans Etages.luau, ne doit pas revenir.
  ["casser-mondes", "jonction-repliee", "verifier-mondes", ["Pas189 et Pas191, qui ne se suivent pas, se superposent"]],
  // Étages qui tournent et obstacles variés (spec vague 2c, critères 17 à 19), sur la Jungle.
  ["casser-mondes", "segment-droit", "verifier-mondes", ["Jungle.Chemin.Etage1 : segment droit de"]],
  ["casser-mondes", "etage-etire", "verifier-mondes", ["Jungle.Chemin.Etage4 : étage étiré"]],
  [
    "casser-mondes",
    "obstacles-pauvres",
    "verifier-mondes",
    ["5 types d'obstacles du kit sur le chemin, 7 au moins (critère 19)"],
    "seul",
  ],
  // D'un étage au suivant (relecture du 2026-12-18, décision de Titouan « les casser »), sur l'Usine. Pas « seul » : la
  // file resserrée rend aussi un checkpoint sautable et des sauts identiques.
  ["casser-mondes", "entre-etages", "verifier-mondes", ["chemin entier : segment droit de"]],
  // Décor principal (QA en jeu du 2026-12-18 : le cône du Volcan était vide), sur le Volcan.
  ["casser-mondes", "massif-vide", "verifier-mondes", ["Volcan.Decor.Massif : décor principal vide"], "seul"],
  // Cône solide (QA du 2026-12-22) : aucun décor solide ne monte dans le volume du joueur au-dessus du chemin.
  [
    "casser-mondes",
    "cone-sur-chemin",
    "verifier-mondes",
    ["solide dans le volume du joueur : Volcan.Decor.Massif.RocherDuCone monte à 3.0 studs au-dessus de"],
    "seul",
  ],
  // Une couronne du cône manquait (QA du 2026-12-22) : aucune couche ne manque dans la pile.
  ["casser-mondes", "cone-troue", "verifier-mondes", ["Volcan.Decor.Massif : couche manquante, vide de y"], "seul"],
  // Relecture du 2026-12-22 (diff 8f23470..94d5cb4) : contrôles complétés.
  // Premier saut du chemin risqué d'une bifurcation au double saut seul (Etages.VIDE_FOURCHE), sur la Jungle.
  [
    "casser-mondes",
    "fourche-loin",
    "verifier-mondes",
    ["premier saut du chemin risqué (Pas178 -> Bis001) de", "studs de vide, 10 au plus (double saut seul, sans tiret)"],
    "seul",
  ],
  // Cône du Volcan solide et couvert de sa peau mortelle, pile complète du bas au haut.
  [
    "casser-mondes",
    "cone-traversable",
    "verifier-mondes",
    [
      "Volcan.Decor.Massif.Couronne (y 255) : se traverse (CanCollide=false)",
      "Volcan.Decor.Cratere.Rempart : se traverse (CanCollide=false)",
    ],
  ],
  [
    "casser-mondes",
    "cone-sans-peau",
    "verifier-mondes",
    [
      "Volcan.Decor.Massif.Couronne (y",
      ") : marche sans peau mortelle en",
      "Volcan.Decor.Cratere.Rempart : dessus sans peau mortelle en",
    ],
  ],
  [
    "casser-mondes",
    "cone-sans-bouts",
    "verifier-mondes",
    [
      "Volcan.Decor.Massif : couche manquante tout en bas, la pile commence à y 143 au lieu de 129",
      "Volcan.Decor.Massif : couche manquante tout en haut, la pile finit à y 467 au lieu de 475",
    ],
  ],
  // Volume du joueur jugé par intersection exacte : un mur de 0,2 stud, entre deux points de l'ancien échantillonnage.
  [
    "casser-mondes",
    "mur-fin",
    "verifier-mondes",
    ["solide dans le volume du joueur : Jungle.MurFin monte à 3.0 studs au-dessus de"],
    "seul",
  ],
  // Contrôle null : c'est la fabrique elle-même (la génération trafiquée) qui doit échouer avec le message.
  ["casser-ascension", "famille-inconnue", null, ["famille d'obstacle inconnue « Ascenseur »"]],
];
rmSync(dossierCasse, { recursive: true, force: true });
mkdirSync(dossierCasse, { recursive: true });
// « seul » : la panne ne doit produire que ce défaut-là.
for (const [fabrique, panne, controle, attendus, seul] of cassees) {
  etape(`Carte cassée ${fabrique} ${panne} refusée par ${controle ?? "la génération"}`, () => {
    const fichier = join("build", "cartes-cassees", `${fabrique}-${panne}.rbxm`);
    const f = lancer(...lune(`outils/monde/${fabrique}.luau`, panne, fichier));
    if (controle === null) {
      if (f.code === 0) {
        echouer(`générateur cassé ${fabrique} ${panne}`, f.sortie, "la génération l'accepte : elle ne prouve plus rien");
      }
      const manquants = attendus.filter((m) => !f.sortie.includes(m));
      if (manquants.length > 0) {
        echouer(
          `générateur cassé ${fabrique} ${panne}`,
          f.sortie,
          `la génération échoue, mais sans le message attendu : ${manquants.map((m) => `« ${m} »`).join(", ")}`,
        );
      }
      return;
    }
    if (f.code !== 0) {
      echouer(`fabrication de ${fabrique} ${panne}`, f.sortie, `code ${f.code}`);
    }
    // verifier-ascension lit le tuto en second argument (la salle de partiel) ; les autres n'en prennent qu'un.
    // Une panne peut aussi trafiquer la table du parcours (à côté de la carte, en .luau) ou les lecteurs de tags
    // (en .tags.luau).
    const args = controle === "verifier-ascension" ? [fichier, PARCOURS] : [fichier];
    const table = fichier.replace(/\.rbxm$/, ".luau");
    if (existsSync(join(racine, table))) {
      args.push(`parcours=${table}`);
    }
    const tags = fichier.replace(/\.rbxm$/, ".tags.luau");
    if (existsSync(join(racine, tags))) {
      args.push(`tags=${tags}`);
    }
    // Ou la liste des mondes en construction (outils/monde/chantier.luau), en .chantier.luau.
    const chantier = fichier.replace(/\.rbxm$/, ".chantier.luau");
    if (existsSync(join(racine, chantier))) {
      args.push(`chantier=${chantier}`);
    }
    const c = lancer(...lune(`outils/monde/${controle}.luau`, ...args));
    if (c.code === 0) {
      echouer(`carte cassée ${fabrique} ${panne}`, c.sortie, `${controle} l'accepte : il ne prouve plus rien`);
    }
    const manquants = attendus.filter((m) => !c.sortie.includes(m));
    if (manquants.length > 0) {
      echouer(
        `carte cassée ${fabrique} ${panne}`,
        c.sortie,
        `${controle} échoue, mais sans le message attendu : ${manquants.map((m) => `« ${m} »`).join(", ")}`,
      );
    }
    const nbDefauts = c.sortie.split("\n").filter((l) => l.includes("DÉFAUT :")).length;
    if (seul && nbDefauts !== 1) {
      echouer(`carte cassée ${fabrique} ${panne}`, c.sortie, `${nbDefauts} défauts, un seul attendu`);
    }
  });
}
rmSync(dossierCasse, { recursive: true, force: true });

if (!seulementCartes) {
  mkdirSync(join(racine, "build"), { recursive: true });
  reussir("Construction Rojo", "rojo", ["build", "default.project.json", "-o", "build/jeu.rbxl"]);
}

const total = durees.reduce((s, [, d]) => s + d, 0);
const casse = durees.filter(([n]) => n.startsWith("Carte cassée")).reduce((s, [, d]) => s + d, 0);
console.log(`\nTout est vert : ${durees.length} étapes en ${total.toFixed(1)} s (dont cartes cassées ${casse.toFixed(1)} s).`);
