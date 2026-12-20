import { ChildProcessWithoutNullStreams, spawn } from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";
import * as readline from "node:readline";
import { ensureBinaryExecutable } from "./rpcClient.js";

export const RULE_START_MARKER = "<!-- tokenpilot:rules:start -->";
export const RULE_END_MARKER = "<!-- tokenpilot:rules:end -->";

export const TOKENPILOT_RULE_BLOCK = [
  RULE_START_MARKER,
  "## TokenPilot Context-First Rule",
  "- Before reading `>2` source files in any task, call TokenPilot MCP `tp_context_pack` (`token_budget <= 2500`).",
  "- Before refactoring shared modules or APIs, call `tp_impact` and `tp_select_tests` to scope blast radius.",
  "- Prefer AST symbol spans and bounded line ranges (`<150` lines) over full-file dumps.",
  RULE_END_MARKER,
].join("\n");

export type McpConfigResult =
  | { ok: true; command: string; args: string[] }
  | { ok: false; error: string };

export interface McpProbeResult {
  ok: boolean;
  latencyMs: number;
  message: string;
}

export interface RuleInjectResult {
  action: "created" | "updated" | "unchanged";
  path: string;
}

/**
 * Reads `~/.gemini/antigravity/mcp_config.json` (or an explicit path) and extracts
 * the `mcpServers.tokenpilot` stdio entrypoint.
 */
export function readMcpTokenPilotEntry(configPath: string): McpConfigResult {
  if (!fs.existsSync(configPath)) {
    return { ok: false, error: `MCP config not found at ${configPath}` };
  }
  let parsed: Record<string, unknown>;
  try {
    parsed = JSON.parse(fs.readFileSync(configPath, "utf8")) as Record<string, unknown>;
  } catch (err) {
    return {
      ok: false,
      error: `Invalid JSON in ${configPath}: ${err instanceof Error ? err.message : String(err)}`,
    };
  }
  const servers = parsed.mcpServers as Record<string, unknown> | undefined;
  const entry = servers?.tokenpilot as Record<string, unknown> | undefined;
  const command = typeof entry?.command === "string" ? entry.command.trim() : "";
  if (!command) {
    return { ok: false, error: `No "tokenpilot" entry found under mcpServers in ${configPath}` };
  }
  const args = Array.isArray(entry?.args)
    ? entry.args.filter((a): a is string => typeof a === "string")
    : [];
  return { ok: true, command, args };
}

/**
 * Verifies a stdio MCP entrypoint responds to `tp_health` within `timeoutMs` (default 2000ms).
 */
export async function probeMcpHealth(
  command: string,
  args: string[],
  timeoutMs = 2000,
): Promise<McpProbeResult> {
  const startedAt = Date.now();
  ensureBinaryExecutable(command);

  return new Promise<McpProbeResult>((resolve) => {
    let settled = false;
    let proc: ChildProcessWithoutNullStreams | undefined;
    let rl: readline.Interface | undefined;
    const finish = (ok: boolean, message: string): void => {
      if (settled) {
        return;
      }
      settled = true;
      clearTimeout(timer);
      try {
        rl?.close();
      } catch {
        // Ignore teardown race on closed readline.
      }
      try {
        proc?.kill();
      } catch {
        // Process already exited.
      }
      resolve({ ok, latencyMs: Date.now() - startedAt, message });
    };

    const timer = setTimeout(() => {
      finish(false, `MCP tp_health probe timed out after ${timeoutMs}ms`);
    }, timeoutMs);

    try {
      proc = spawn(command, args, { stdio: ["pipe", "pipe", "pipe"] });
    } catch (err) {
      finish(false, `Failed to spawn "${command}": ${err instanceof Error ? err.message : String(err)}`);
      return;
    }

    rl = readline.createInterface({ input: proc.stdout });
    proc.on("error", (err) => finish(false, `MCP process error: ${err.message}`));
    proc.stdin.on("error", (err) => finish(false, `MCP stdin error: ${err.message}`));
    proc.on("exit", (code) => {
      if (!settled) {
        finish(false, `MCP server exited with code ${code ?? -1} before responding to tp_health`);
      }
    });

    rl.on("line", (line) => {
      const trimmed = line.trim();
      if (!trimmed) {
        return;
      }
      try {
        const msg = JSON.parse(trimmed) as {
          id?: number | string;
          result?: { isError?: boolean; content?: Array<{ text?: string }> };
          error?: { message?: string };
        };
        if (msg.id !== 2) {
          return;
        }
        if (msg.error) {
          finish(false, msg.error.message ?? "MCP returned error");
          return;
        }
        if (msg.result?.isError) {
          const text = msg.result.content?.[0]?.text ?? "tp_health returned error";
          finish(false, text);
          return;
        }
        finish(true, "tp_health OK");
      } catch {
        // Ignore non-JSON log lines.
      }
    });

    const initReq = JSON.stringify({
      jsonrpc: "2.0",
      id: 1,
      method: "initialize",
      params: { protocolVersion: "2024-11-05", capabilities: {}, clientInfo: { name: "tokenpilot-probe", version: "0.2.0" } },
    });
    const healthReq = JSON.stringify({
      jsonrpc: "2.0",
      id: 2,
      method: "tools/call",
      params: { name: "tp_health", arguments: {} },
    });
    proc.stdin.write(`${initReq}\n${healthReq}\n`);
  });
}

/**
 * Idempotently injects or updates the delimited `tp_context_pack`-first rule block
 * in `.cursorrules` or `AGENTS.md`.
 */
export function injectWorkspaceRuleBlock(filePath: string): RuleInjectResult {
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  if (!fs.existsSync(filePath)) {
    fs.writeFileSync(filePath, `${TOKENPILOT_RULE_BLOCK}\n`, "utf8");
    return { action: "created", path: filePath };
  }

  const existing = fs.readFileSync(filePath, "utf8");
  const startIdx = existing.indexOf(RULE_START_MARKER);
  const endIdx = existing.indexOf(RULE_END_MARKER);

  if (startIdx >= 0 && endIdx > startIdx) {
    const afterEnd = endIdx + RULE_END_MARKER.length;
    const currentBlock = existing.slice(startIdx, afterEnd);
    if (currentBlock === TOKENPILOT_RULE_BLOCK) {
      return { action: "unchanged", path: filePath };
    }
    const updated = `${existing.slice(0, startIdx)}${TOKENPILOT_RULE_BLOCK}${existing.slice(afterEnd)}`;
    fs.writeFileSync(filePath, updated, "utf8");
    return { action: "updated", path: filePath };
  }

  const sep = existing.endsWith("\n") || existing.length === 0 ? "\n" : "\n\n";
  fs.writeFileSync(filePath, `${existing}${sep}${TOKENPILOT_RULE_BLOCK}\n`, "utf8");
  return { action: "updated", path: filePath };
}
