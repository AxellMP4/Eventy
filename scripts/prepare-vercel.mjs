// Préparer uniquement le portail Next.js, sans les fichiers de configuration locaux.
import { cp, mkdir, mkdtemp, readFile, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
const out = await mkdtemp(join(tmpdir(), "eventy-aura-"));
const source = (path) => new URL("../apps/web/" + path, import.meta.url);
for (const name of [
  "app",
  "landscapes.mjs",
  "tsconfig.json",
  "next.config.ts",
  "vercel.json",
]) {
  await cp(source(name), join(out, name), {
    recursive: true,
    filter: async (path) => {
      if (path.split("/").pop().startsWith(".")) return false;
      const { lstat } = await import("node:fs/promises");
      if ((await lstat(path)).isSymbolicLink())
        throw Error("Lien symbolique refusé");
      return true;
    },
  });
}
await mkdir(join(out, "public"));
for (const file of ["nuit.svg", "sw.js", "offline.html", "eagle.svg"])
  await cp(source("public/" + file), join(out, "public", file));
await cp(
  source(
    "../ios/Sources/Assets.xcassets/LiveAudience.imageset/LiveAudience.svg",
  ),
  join(out, "LiveAudience.svg"),
);
const pkg = JSON.parse(await readFile(source("package.json"), "utf8"));
pkg.engines = { node: "24.x" };
const lock = JSON.parse(
  await readFile(source("../../package-lock.json"), "utf8"),
);
lock.name = pkg.name;
lock.packages[""] = { ...lock.packages["apps/web"], engines: pkg.engines };
delete lock.packages["apps/web"];
delete lock.packages["node_modules/@eventy/web"];
await writeFile(join(out, "package.json"), JSON.stringify(pkg, null, 2));
await writeFile(join(out, "package-lock.json"), JSON.stringify(lock, null, 2));
await writeFile(join(out, ".vercelignore"), ".env*\n.next\nnode_modules\n");
console.log(out);
