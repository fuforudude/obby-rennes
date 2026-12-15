import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { controler, fichiersLuauModifies } from "./verif-luau.mjs";

const hook = join(import.meta.dirname, "verif-luau.mjs");
const depot = () => {
  const d = mkdtempSync(join(tmpdir(), "verif-luau-"));
  const g = (...a) => execFileSync("git", ["-c", "user.name=t", "-c", "user.email=t@t", ...a], { cwd: d });
  g("init", "-q");
  mkdirSync(join(d, "src"));
  writeFileSync(join(d, "src/a.luau"), "local a = 1\n");
  g("add", ".");
  g("commit", "-qm", "init");
  return d;
};

test("sans fichier .luau modifié : silence, code 0, aucun outil lancé", () => {
  const d = depot();
  writeFileSync(join(d, "notes.md"), "x");
  const r = controler(fichiersLuauModifies(d), () => assert.fail("outil lancé"));
  assert.equal(r.code, 0);
});

test("fichier modifié et suivi + non suivi : vus ; outils OK : code 0", () => {
  const d = depot();
  writeFileSync(join(d, "src/a.luau"), "local a = 2\n");
  writeFileSync(join(d, "src/b.luau"), "local b = 1\n");
  const vus = fichiersLuauModifies(d);
  assert.deepEqual(vus.fichiers.sort(), ["src/a.luau", "src/b.luau"]);
  const appels = [];
  const r = controler(vus, (cmd, args) => (appels.push([cmd, ...args]), { code: 0, sortie: "" }));
  assert.equal(r.code, 0);
  assert.deepEqual(appels, [["stylua", "--check", "src/a.luau", "src/b.luau"], ["selene", "src/a.luau", "src/b.luau"]]);
});

test("un outil échoue : code 2 avec son message", () => {
  const r = controler({ racine: ".", fichiers: ["src/a.luau"] }, (cmd) =>
    cmd === "selene" ? { code: 1, sortie: "warning: bug" } : { code: 0, sortie: "" });
  assert.equal(r.code, 2);
  assert.match(r.message, /selene[\s\S]*warning: bug/);
});

test("outil introuvable : ne bloque pas", () => {
  const r = controler({ racine: ".", fichiers: ["src/a.luau"] }, () => ({ introuvable: true }));
  assert.equal(r.code, 0);
});

test("stop_hook_active : sort 0 sans rien lancer", () => {
  const d = depot();
  writeFileSync(join(d, "src/a.luau"), "local   a=2\n");
  const r = spawnSync("node", [hook], { input: JSON.stringify({ cwd: d, stop_hook_active: true }), encoding: "utf8" });
  assert.equal(r.status, 0);
  assert.equal(r.stderr, "");
});

test("bout en bout : fichier mal formaté, code 2 (ou 0 si stylua absent)", () => {
  const d = depot();
  writeFileSync(join(d, "src/a.luau"), "local   a=2\n");
  const r = spawnSync("node", [hook], { input: JSON.stringify({ cwd: d }), encoding: "utf8" });
  const styluaPresent = spawnSync("stylua", ["--version"]).error === undefined;
  assert.equal(r.status, styluaPresent ? 2 : 0);
});
