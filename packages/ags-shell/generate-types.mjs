import {
  chmodSync,
  cpSync,
  mkdirSync,
  readFileSync,
  readdirSync,
  symlinkSync,
  writeFileSync,
} from "node:fs";
import { spawnSync } from "node:child_process";
import { join } from "node:path";

const [agsSource, girDirectory] = process.argv.slice(2);
if (!agsSource || !girDirectory) {
  throw new Error("Expected AGS JavaScript package and the GIR directory");
}

function run(command, args) {
  const result = spawnSync(command, args, { stdio: "inherit" });
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(result.status ?? 1);
}

run("node_modules/.bin/ts-for-gir", [
  "generate",
  "Astal-4.0",
  "AstalIO-0.1",
  "Gtk-4.0",
  "GioUnix-2.0",
  "--girDirectories",
  girDirectory,
  "--outdir",
  "node_modules/@girs",
  "--package",
  "--ignoreVersionConflicts",
  "--noPrettyPrint",
]);

// AGS exports TypeScript implementations. Use precisely the package and Gnim
// version bundled by the upstream CLI, with dependency-only annotations so our
// stricter compiler settings do not apply to third-party implementation code.
// The shell itself is always checked without compiler suppressions.
cpSync(agsSource, "node_modules/ags", { recursive: true, dereference: true });
symlinkSync("ags/node_modules/gnim", "node_modules/gnim", "dir");
// Gnim also exposes .ts implementations through its package exports. A
// top-level node_modules exclusion or skipLibCheck cannot exclude imported
// .ts files; annotate both copied packages, not the actual runtime sources.
for (const directory of [
  "node_modules/ags/lib",
  "node_modules/ags/node_modules/gnim/dist",
]) {
  for (const file of readdirSync(directory, { recursive: true })) {
    if (!/\.tsx?$/.test(file) || file.endsWith(".d.ts")) continue;
    const path = join(directory, file);
    const source = readFileSync(path, "utf8");
    chmodSync(path, 0o644);
    writeFileSync(path, `// @ts-nocheck\n${source}`);
  }
}

// Keep the GI declarations ambient, generated from the exact runtime.
mkdirSync("node_modules/ags-shell-types", { recursive: true });
writeFileSync(
  "node_modules/ags-shell-types/index.d.ts",
  [
    "@girs/gjs",
    "@girs/gjs/dom",
    "@girs/astal-4.0",
    "@girs/astalio-0.1",
    "@girs/gtk-4.0",
    "@girs/giounix-2.0",
  ]
    .map((module) => `import "${module}";\n`)
    .join(""),
);
