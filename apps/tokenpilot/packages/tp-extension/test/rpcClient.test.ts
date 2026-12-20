import { describe, expect, it } from "vitest";
import * as fs from "node:fs";
import * as http from "node:http";
import * as path from "node:path";
import {
  CoreClientManager,
  ensureBinaryExecutable,
  resolveCoreBinaryPath,
  StdioRpcClient,
} from "../src/rpcClient.js";

function findCompiledTokenPilotBinary(): string {
  const cratesDir = path.resolve(__dirname, "../../../crates");
  const exe = process.platform === "win32" ? "tokenpilot.exe" : "tokenpilot";
  const debugBin = path.join(cratesDir, "target", "debug", exe);
  const releaseBin = path.join(cratesDir, "target", "release", exe);
  if (fs.existsSync(debugBin)) return debugBin;
  if (fs.existsSync(releaseBin)) return releaseBin;
  throw new Error(`Compiled tokenpilot binary not found at ${debugBin} or ${releaseBin}`);
}

describe("StdioRpcClient & CoreClientManager auto-discovery + HTTP fallback", () => {
  it("completes health.ping, workspace.info, and surfaces JSON-RPC errors", async () => {
    const bin = findCompiledTokenPilotBinary();
    const workspaceRoot = path.resolve(__dirname, "../../..");
    const client = new StdioRpcClient(bin, workspaceRoot, true);

    try {
      const health = await client.ping();
      expect(health.status).toBe("ok");
      expect(health.core_version).toBe("0.2.0");
      expect(health.protocol_version).toBe("1.0.0");
      expect(health.local_only).toBe(true);
      expect(health.workspace_root).toBe(workspaceRoot);

      const info = await client.call<{ capabilities: string[] }>("workspace.info");
      expect(info.capabilities).toContain("health.ping");

      await expect(client.call("unknown.method")).rejects.toThrow("RPC -32601");
    } finally {
      client.stop();
    }
  });

  it("resolves binaries from config, bundled extension bin, and workspace paths", () => {
    expect(
      resolveCoreBinaryPath({
        configuredPath: "C:\\custom\\tokenpilot.exe",
        workspaceRoot: "H:\\appsuite",
        existsSync: () => false,
      }),
    ).toBe("C:\\custom\\tokenpilot.exe");

    const bundledExe = path.join("H:\\ext", "bin", "tokenpilot.exe");
    expect(
      resolveCoreBinaryPath({
        extensionPath: "H:\\ext",
        workspaceRoot: "H:\\appsuite",
        platform: "win32",
        existsSync: (p) => p === bundledExe,
      }),
    ).toBe(bundledExe);

    const monorepoExe = path.join("H:\\appsuite", "apps", "tokenpilot", "crates", "target", "release", "tokenpilot");
    expect(
      resolveCoreBinaryPath({
        workspaceRoot: "H:\\appsuite",
        platform: "linux",
        existsSync: (p) => p === monorepoExe,
      }),
    ).toBe(monorepoExe);

    expect(
      resolveCoreBinaryPath({
        workspaceRoot: "H:\\empty",
        platform: "linux",
        existsSync: () => false,
      }),
    ).toBeNull();
  });

  it("falls back automatically to HTTP daemon when CLI binary is unavailable", async () => {
    const server = http.createServer((req, res) => {
      let body = "";
      req.on("data", (c) => (body += c));
      req.on("end", () => {
        const parsed = JSON.parse(body) as { id: number; method: string };
        res.writeHead(200, { "Content-Type": "application/json" });
        res.end(
          JSON.stringify({
            jsonrpc: "2.0",
            id: parsed.id,
            result: {
              status: "ok",
              core_version: "0.2.0",
              protocol_version: "1.0.0",
              local_only: true,
              workspace_root: "H:\\appsuite",
            },
          }),
        );
      });
    });

    await new Promise<void>((resolve) => server.listen(0, "127.0.0.1", () => resolve()));
    const addr = server.address() as { port: number };
    const mgr = new CoreClientManager(
      "nonexistent_tokenpilot_binary_for_test",
      process.cwd(),
      true,
      `http://127.0.0.1:${addr.port}/rpc`,
    );

    try {
      const [h1, h2, h3] = await Promise.all([
        mgr.ping(),
        mgr.call("health.ping"),
        mgr.call("index.status"),
      ]);
      expect(h1.status).toBe("ok");
      expect(h2.status).toBe("ok");
      expect((h3 as { status?: string }).status).toBe("ok");
      expect(mgr.getConnectionInfo().mode).toBe("http-daemon");
    } finally {
      mgr.stop();
      await new Promise<void>((resolve) => server.close(() => resolve()));
    }
  });

  it("restarts StdioRpcClient cleanly after stop() without stream-write errors", async () => {
    const bin = findCompiledTokenPilotBinary();
    const workspaceRoot = path.resolve(__dirname, "../../..");
    const client = new StdioRpcClient(bin, workspaceRoot, true);
    try {
      const first = await client.ping();
      expect(first.status).toBe("ok");
      client.stop();
      const second = await client.ping();
      expect(second.status).toBe("ok");
    } finally {
      client.stop();
    }
  });

  it("applies chmod 0o755 to non-executable POSIX bundled binaries before spawn", () => {
    let chmodApplied: number | null = null;
    const changed = ensureBinaryExecutable("/ext/bin/tokenpilot", "linux", {
      existsSync: () => true,
      statSync: () => ({ mode: 0o644 }),
      chmodSync: (_p, mode) => {
        chmodApplied = mode;
      },
    });
    expect(changed).toBe(true);
    expect(chmodApplied).toBe(0o755);

    let winCalled = false;
    expect(
      ensureBinaryExecutable("C:\\ext\\bin\\tokenpilot.exe", "win32", {
        existsSync: () => true,
        statSync: () => ({ mode: 0o644 }),
        chmodSync: () => {
          winCalled = true;
        },
      }),
    ).toBe(false);
    expect(winCalled).toBe(false);

    expect(
      ensureBinaryExecutable("/ext/bin/tokenpilot", "darwin", {
        existsSync: () => true,
        statSync: () => ({ mode: 0o755 }),
        chmodSync: () => {
          throw new Error("should not chmod already executable binary");
        },
      }),
    ).toBe(false);
  });
});
