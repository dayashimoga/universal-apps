import { ChildProcessWithoutNullStreams, spawn } from "node:child_process";
import * as readline from "node:readline";

export interface RpcErrorPayload {
  code: number;
  message: string;
}

export interface RpcResponse<T = unknown> {
  jsonrpc: "2.0";
  id: number | string | null;
  result?: T;
  error?: RpcErrorPayload;
}

export interface HealthStatus {
  status: string;
  core_version: string;
  protocol_version: string;
  local_only: boolean;
  workspace_root: string;
}

/**
 * Manages a newline-delimited JSON-RPC 2.0 connection to the `tokenpilot` Rust binary.
 */
export class StdioRpcClient {
  private proc: ChildProcessWithoutNullStreams | null = null;
  private rl: readline.Interface | null = null;
  private nextId = 1;
  private pending = new Map<
    number,
    { resolve: (val: unknown) => void; reject: (err: Error) => void; timer: NodeJS.Timeout }
  >();

  constructor(
    private readonly binaryPath: string,
    private readonly workspaceRoot: string,
    private readonly localOnly = true,
  ) {}

  start(): void {
    if (this.proc) {
      return;
    }
    const args = ["--stdio-rpc", "--workspace", this.workspaceRoot];
    if (!this.localOnly) {
      args.push("--allow-remote");
    }
    this.proc = spawn(this.binaryPath, args, { stdio: ["pipe", "pipe", "pipe"] });
    this.rl = readline.createInterface({ input: this.proc.stdout });
    this.rl.on("line", (line) => this.handleLine(line));
    this.proc.on("exit", (code) => {
      for (const [, waiter] of this.pending) {
        clearTimeout(waiter.timer);
        waiter.reject(new Error(`tokenpilot core exited with code ${code ?? -1}`));
      }
      this.pending.clear();
      this.proc = null;
    });
  }

  private handleLine(line: string): void {
    const trimmed = line.trim();
    if (!trimmed) {
      return;
    }
    let parsed: RpcResponse;
    try {
      parsed = JSON.parse(trimmed) as RpcResponse;
    } catch {
      return;
    }
    if (typeof parsed.id !== "number") {
      return;
    }
    const waiter = this.pending.get(parsed.id);
    if (!waiter) {
      return;
    }
    this.pending.delete(parsed.id);
    clearTimeout(waiter.timer);
    if (parsed.error) {
      waiter.reject(new Error(`RPC ${parsed.error.code}: ${parsed.error.message}`));
    } else {
      waiter.resolve(parsed.result);
    }
  }

  call<T = unknown>(method: string, params: Record<string, unknown> = {}, timeoutMs = 5000): Promise<T> {
    if (!this.proc) {
      this.start();
    }
    const id = this.nextId++;
    const payload = JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n";

    return new Promise<T>((resolve, reject) => {
      const timer = setTimeout(() => {
        this.pending.delete(id);
        reject(new Error(`RPC timeout calling ${method}`));
      }, timeoutMs);

      this.pending.set(id, {
        resolve: resolve as (val: unknown) => void,
        reject,
        timer,
      });

      this.proc?.stdin.write(payload, (err) => {
        if (err) {
          clearTimeout(timer);
          this.pending.delete(id);
          reject(err);
        }
      });
    });
  }

  ping(): Promise<HealthStatus> {
    return this.call<HealthStatus>("health.ping");
  }

  stop(): void {
    this.rl?.close();
    this.rl = null;
    if (this.proc) {
      this.proc.stdin.end();
      this.proc.kill();
      this.proc = null;
    }
  }
}
