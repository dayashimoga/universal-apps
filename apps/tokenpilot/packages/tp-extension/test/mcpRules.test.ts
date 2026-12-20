import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import { describe, expect, it } from "vitest";
import {
  injectWorkspaceRuleBlock,
  probeMcpHealth,
  readMcpTokenPilotEntry,
  RULE_END_MARKER,
  RULE_START_MARKER,
} from "../src/mcpRules.js";

function findCompiledTokenPilotBinary(): string {
  const cratesDir = path.resolve(__dirname, "../../../crates");
  const exe = process.platform === "win32" ? "tokenpilot.exe" : "tokenpilot";
  const debugBin = path.join(cratesDir, "target", "debug", exe);
  const releaseBin = path.join(cratesDir, "target", "release", exe);
  if (fs.existsSync(debugBin)) return debugBin;
  if (fs.existsSync(releaseBin)) return releaseBin;
  throw new Error(`Compiled tokenpilot binary not found at ${debugBin} or ${releaseBin}`);
}

describe("mcpRules config parsing, tp_health probe, and idempotent rule injection", () => {
  it("reads tokenpilot entry from mcp_config.json and reports missing config cleanly", () => {
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "tp-mcp-cfg-"));
    try {
      const missing = readMcpTokenPilotEntry(path.join(tmp, "missing.json"));
      expect(missing.ok).toBe(false);

      const cfgPath = path.join(tmp, "mcp_config.json");
      fs.writeFileSync(
        cfgPath,
        JSON.stringify({ mcpServers: { tokenpilot: { command: "tokenpilot", args: ["mcp"] } } }),
      );
      const parsed = readMcpTokenPilotEntry(cfgPath);
      expect(parsed).toEqual({ ok: true, command: "tokenpilot", args: ["mcp"] });
    } finally {
      fs.rmSync(tmp, { recursive: true, force: true });
    }
  });

  it("verifies live tokenpilot stdio MCP tp_health responds within 2000ms", async () => {
    const bin = findCompiledTokenPilotBinary();
    const workspaceRoot = path.resolve(__dirname, "../../..");
    const probe = await probeMcpHealth(bin, ["mcp", "--workspace", workspaceRoot], 2000);
    expect(probe.ok).toBe(true);
    expect(probe.latencyMs).toBeLessThanOrEqual(2000);

    const bad = await probeMcpHealth("nonexistent_tp_binary_for_probe", ["mcp"], 500);
    expect(bad.ok).toBe(false);
  });

  it("injects and updates delimited rule blocks idempotently without duplication", () => {
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "tp-rules-"));
    try {
      const target = path.join(tmp, ".cursorrules");
      expect(injectWorkspaceRuleBlock(target).action).toBe("created");
      expect(injectWorkspaceRuleBlock(target).action).toBe("unchanged");

      // Simulate stale rule block and verify in-place replacement.
      const stale = `# Header\n${RULE_START_MARKER}\nold text\n${RULE_END_MARKER}\n# Footer\n`;
      fs.writeFileSync(target, stale, "utf8");
      expect(injectWorkspaceRuleBlock(target).action).toBe("updated");
      const content = fs.readFileSync(target, "utf8");
      expect(content).toContain("# Header");
      expect(content).toContain("# Footer");
      expect(content).toContain("tp_context_pack");
      expect(content.split(RULE_START_MARKER).length - 1).toBe(1);
    } finally {
      fs.rmSync(tmp, { recursive: true, force: true });
    }
  });
});
