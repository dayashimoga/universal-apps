import { execFileSync } from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";

const TARGET_BIN = {
  "win32-x64": "tokenpilot.exe",
  "linux-x64": "tokenpilot",
  "darwin-arm64": "tokenpilot",
  "darwin-x64": "tokenpilot",
};

function parseArgs(argv) {
  let target = "";
  let binary = "";
  for (let i = 0; i < argv.length; i += 1) {
    if (argv[i] === "--target" && argv[i + 1]) {
      target = argv[i + 1];
      i += 1;
    } else if (argv[i] === "--binary" && argv[i + 1]) {
      binary = argv[i + 1];
      i += 1;
    }
  }
  return { target, binary };
}

function main() {
  const { target, binary } = parseArgs(process.argv.slice(2));
  if (!target || !(target in TARGET_BIN)) {
    const allowed = Object.keys(TARGET_BIN).join(", ");
    console.error(`Usage: node scripts/package-target.mjs --target <${allowed}> [--binary <path>]`);
    process.exit(2);
  }

  const extRoot = path.resolve(import.meta.dirname, "..");
  const exeName = TARGET_BIN[target];
  const candidates = binary
    ? [path.resolve(binary)]
    : [
        path.resolve(extRoot, "../../crates/target/release", exeName),
        path.resolve(extRoot, "../../crates/target/debug", exeName),
      ];
  const sourceBin = candidates.find((cand) => fs.existsSync(cand));
  if (!sourceBin) {
    console.error(`Compiled tokenpilot binary not found. Checked:\n- ${candidates.join("\n- ")}`);
    process.exit(1);
  }

  const binDir = path.join(extRoot, "bin");
  fs.mkdirSync(binDir, { recursive: true });
  const destBin = path.join(binDir, exeName);
  fs.copyFileSync(sourceBin, destBin);
  if (!target.startsWith("win32-")) {
    fs.chmodSync(destBin, 0o755);
  }

  const outFile = `tokenpilot-${target}.vsix`;
  const localVsce = path.join(
    extRoot,
    "node_modules",
    ".bin",
    process.platform === "win32" ? "vsce.cmd" : "vsce",
  );
  const vsceArgs = ["package", "--no-dependencies", "--target", target, "-o", outFile];
  if (fs.existsSync(localVsce)) {
    execFileSync(localVsce, vsceArgs, {
      cwd: extRoot,
      stdio: "inherit",
      shell: process.platform === "win32",
    });
  } else {
    const pnpmCmd = process.platform === "win32" ? "pnpm.cmd" : "pnpm";
    execFileSync(pnpmCmd, ["exec", "vsce", ...vsceArgs], {
      cwd: extRoot,
      stdio: "inherit",
      shell: process.platform === "win32",
    });
  }
  console.log(`Packaged ${path.join(extRoot, outFile)} with bundled ${destBin}`);
}

main();
