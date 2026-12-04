import { describe, expect, it } from "vitest";
import * as fs from "node:fs";
import * as path from "node:path";
import { StdioRpcClient } from "../src/rpcClient.js";

function findCompiledTokenPilotBinary(): string {
  const cratesDir = path.resolve(__dirname, "../../../crates");
  const exe = process.platform === "win32" ? "tokenpilot.exe" : "tokenpilot";
  const debugBin = path.join(cratesDir, "target", "debug", exe);
  const releaseBin = path.join(cratesDir, "target", "release", exe);
  if (fs.existsSync(debugBin)) return debugBin;
  if (fs.existsSync(releaseBin)) return releaseBin;
  throw new Error(`Compiled tokenpilot binary not found at ${debugBin} or ${releaseBin}`);
}

describe("StdioRpcClient <-> Rust tp-cli live bridge", () => {
  it("completes health.ping, workspace.info, and surfaces JSON-RPC errors", async () => {
    const bin = findCompiledTokenPilotBinary();
    const workspaceRoot = path.resolve(__dirname, "../../..");
    const client = new StdioRpcClient(bin, workspaceRoot, true);

    try {
      const health = await client.ping();
      expect(health.status).toBe("ok");
      expect(health.core_version).toBe("0.1.0");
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
});
