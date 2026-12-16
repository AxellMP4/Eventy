// Préparer un dossier de publication indépendant, sans compte local ni secrets.
import { cp, lstat, mkdir, mkdtemp, readFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";

const root = new URL("../", import.meta.url);
const out = await mkdtemp(join(tmpdir(), "eventy-workers-"));
async function copy(source, target) {
  await cp(new URL(source, root), join(out, target), {
    recursive: true,
    filter: async (path) => {
      if (path.split("/").pop().startsWith(".")) return false;
      if ((await lstat(path)).isSymbolicLink()) throw Error("Lien symbolique refusé");
      return true;
    },
  });
}

for (const name of ["app", "landscapes.mjs", "tsconfig.json", "next.config.ts"])
  await copy("apps/web/" + name, name);
for (const name of ["wrangler.jsonc", "vite.config.ts", "package.json", "package-lock.json"])
  await copy("cloudflare/" + name, name);
// Hyperdrive fournit la connexion à la requête en cours, sans URL dans le bundle.
await copy("cloudflare/database.ts", "app/database.ts");
await mkdir(join(out, "public"));
for (const name of ["nuit.svg", "sw.js", "offline.html", "eagle.svg"])
  await copy("apps/web/public/" + name, "public/" + name);
await copy("cloudflare/_headers", "public/_headers");
await copy("apps/ios/Sources/Assets.xcassets/LiveAudience.imageset/LiveAudience.svg", "LiveAudience.svg");

const pkg = JSON.parse(await readFile(join(out, "package.json"), "utf8"));
const web = JSON.parse(await readFile(new URL("apps/web/package.json", root), "utf8"));
for (const dep of Object.keys(web.dependencies)) {
  if (!pkg.dependencies[dep]) throw Error("Dépendance manquante pour Workers : " + dep);
}
console.log(out);
