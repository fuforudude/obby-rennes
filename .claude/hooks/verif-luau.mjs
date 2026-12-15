// Hook Stop : stylua --check et selene sur les seuls .luau modifiés depuis le dernier commit.
// Code 2 + stderr = Claude ne s'arrête pas et lit l'erreur ; sinon silence.
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { fileURLToPath } from "node:url";

const git = (cwd, ...args) =>
  spawnSync("git", ["-c", "core.quotepath=false", ...args], { cwd, encoding: "utf8" }).stdout ?? "";

export function fichiersLuauModifies(cwd) {
  const racine = git(cwd, "rev-parse", "--show-toplevel").trim();
  if (!racine) return { racine: cwd, fichiers: [] };
  const noms = [
    ...git(racine, "diff", "--name-only", "HEAD").split("\n"),
    ...git(racine, "ls-files", "--others", "--exclude-standard").split("\n"),
  ];
  const fichiers = [...new Set(noms)].filter((f) => f.endsWith(".luau") && existsSync(`${racine}/${f}`));
  return { racine, fichiers };
}

const lancerReel = (cmd, args, cwd) => {
  const r = spawnSync(cmd, args, { cwd, encoding: "utf8" });
  if (r.error?.code === "ENOENT") return { introuvable: true };
  return { code: r.status, sortie: `${r.stdout ?? ""}${r.stderr ?? ""}`.trim() };
};

// Renvoie { code, message } ; `lancer` est injectable pour les tests.
export function controler({ racine, fichiers }, lancer = lancerReel) {
  if (fichiers.length === 0) return { code: 0 };
  const erreurs = [];
  const manquants = [];
  const etapes = [
    ["stylua", ["--check", ...fichiers]],
    ["selene", fichiers.filter((f) => f.startsWith("src/"))],
  ];
  for (const [cmd, args] of etapes) {
    if (cmd === "selene" && args.length === 0) continue;
    const r = lancer(cmd, args, racine);
    if (r.introuvable) manquants.push(cmd);
    else if (r.code !== 0) erreurs.push(`${cmd} :\n${r.sortie}`);
  }
  if (manquants.length) console.error(`verif-luau : ${manquants.join(", ")} introuvable, contrôle ignoré.`);
  return erreurs.length ? { code: 2, message: erreurs.join("\n\n") } : { code: 0 };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  let entree = {};
  try {
    entree = JSON.parse(await new Promise((ok) => { let d = ""; process.stdin.on("data", (c) => (d += c)); process.stdin.on("end", () => ok(d || "{}")); }));
  } catch {}
  if (entree.stop_hook_active) process.exit(0);
  const r = controler(fichiersLuauModifies(entree.cwd ?? process.cwd()));
  if (r.message) console.error(r.message);
  process.exit(r.code);
}
