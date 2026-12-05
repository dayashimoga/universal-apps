#!/usr/bin/env node
import { spawn, type ChildProcessWithoutNullStreams } from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";
import * as readline from "node:readline";
import { handleMcpRequest, type McpRequest } from "./server.js";

function parseWorkspaceArg(argv: string[]): string {
  const idx = argv.indexOf("--workspace");
  if (idx >= 0 && argv[idx + 1]) {
    return argv[idx + 1];
  }
  return process.env.TOKENPILOT_WORKSPACE || process.cwd();
}

function resolveTokenPilotBinary(workspaceRoot: string): string {
  if (process.env.TOKENPILOT_BIN) {
    return process.env.TOKENPILOT_BIN;
  }
  const exe = process.platform === "win32" ? "tokenpilot.exe" : "tokenpilot";
  const candidates = [
    path.join(workspaceRoot, "crates", "target", "release", exe),
    path.join(workspaceRoot, "apps", "tokenpilot", "crates", "target", "release", exe),
    path.join(workspaceRoot, "crates", "target", "debug", exe),
    path.join(workspaceRoot, "apps", "tokenpilot", "crates", "target", "debug", exe),
  ];
  for (const cand of candidates) {
    if (fs.existsSync(cand)) {
      return cand;
    }
  }
  return exe;
}

class CoreBridge {
  private proc: ChildProcessWithoutNullStreams | null = null;
  private nextId = 1;
  private pending = new Map<
    number,
    { resolve: (val: Record<string, unknown>) => void; reject: (err: Error) => void }
  >();

  constructor(
    private readonly binary: string,
    private readonly workspace: string,
  ) {}

  private ensureStarted(): void {
    if (this.proc) return;
    const args = ["--stdio-rpc", "--workspace", this.workspace];
    this.proc = spawn(this.binary, args, { stdio: ["pipe", "pipe", "pipe"] });
    const rl = readline.createInterface({ input: this.proc.stdout });
    rl.on("line", (line) => {
      const trimmed = line.trim();
      if (!trimmed) return;
      try {
        const parsed = JSON.parse(trimmed) as {
          id?: number;
          result?: Record<string, unknown>;
          error?: { code: number; message: string };
        };
        if (typeof parsed.id !== "number") return;
        const waiter = this.pending.get(parsed.id);
        if (!waiter) return;
        this.pending.delete(parsed.id);
        if (parsed.error) {
          waiter.reject(new Error(`RPC ${parsed.error.code}: ${parsed.error.message}`));
        } else {
          waiter.resolve(parsed.result ?? {});
        }
      } catch {
        // ignore malformed output line
      }
    });
    this.proc.on("exit", (code) => {
      for (const [, waiter] of this.pending) {
        waiter.reject(new Error(`tokenpilot exited (${code ?? -1})`));
      }
      this.pending.clear();
      this.proc = null;
    });
  }

  call(method: string, params: Record<string, unknown> = {}): Promise<Record<string, unknown>> {
    this.ensureStarted();
    const id = this.nextId++;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.proc?.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n", (err) => {
        if (err) {
          this.pending.delete(id);
          reject(err);
        }
      });
    });
  }

  stop(): void {
    this.proc?.kill();
    this.proc = null;
  }
}

const workspaceRoot = parseWorkspaceArg(process.argv.slice(2));
const bridge = new CoreBridge(resolveTokenPilotBinary(workspaceRoot), workspaceRoot);

const rl = readline.createInterface({ input: process.stdin, terminal: false });
let queue: Promise<void> = Promise.resolve();

async function handleLine(line: string): Promise<void> {
  const trimmed = line.trim();
  if (!trimmed) return;
  try {
    const req = JSON.parse(trimmed) as McpRequest;
    if (req.id === undefined && req.method?.startsWith("notifications/")) {
      return;
    }
    const resp = await handleMcpRequest(req, (method, params) => bridge.call(method, params));
    process.stdout.write(JSON.stringify(resp) + "\n");
  } catch (err) {
    process.stdout.write(
      JSON.stringify({
        jsonrpc: "2.0",
        id: null,
        error: { code: -32700, message: err instanceof Error ? err.message : String(err) },
      }) + "\n",
    );
  }
}

rl.on("line", (line) => {
  queue = queue.then(() => handleLine(line));
});

rl.on("close", () => {
  void queue.finally(() => {
    bridge.stop();
    process.exit(0);
  });
});
