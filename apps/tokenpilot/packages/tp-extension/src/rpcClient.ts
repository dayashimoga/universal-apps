import { ChildProcessWithoutNullStreams, spawn } from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";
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

export interface IndexStatusSummary {
  files_total: number;
  symbols_total: number;
  edges_total: number;
}

export interface BinaryResolveOptions {
  configuredPath?: string;
  extensionPath?: string;
  workspaceRoot: string;
  platform?: NodeJS.Platform;
  existsSync?: (p: string) => boolean;
}

export interface ConnectionInfo {
  mode: "stdio-binary" | "http-daemon" | "offline";
  binaryPath: string | null;
  daemonUrl: string;
  lastError: string | null;
}

/**
 * Resolve a local TokenPilot CLI binary from explicit settings, bundled extension assets,
 * workspace build directories, or null to trigger PATH / HTTP daemon fallback.
 */
export function resolveCoreBinaryPath(opts: BinaryResolveOptions): string | null {
  const configured = opts.configuredPath?.trim();
  if (configured) {
    return configured;
  }
  const exists = opts.existsSync ?? fs.existsSync;
  const plat = opts.platform ?? process.platform;
  const exe = plat === "win32" ? "tokenpilot.exe" : "tokenpilot";

  const candidates: string[] = [];
  if (opts.extensionPath) {
    candidates.push(path.join(opts.extensionPath, "bin", exe));
  }
  candidates.push(
    path.join(opts.workspaceRoot, "crates", "target", "release", exe),
    path.join(opts.workspaceRoot, "apps", "tokenpilot", "crates", "target", "release", exe),
    path.join(opts.workspaceRoot, "crates", "target", "debug", exe),
    path.join(opts.workspaceRoot, "apps", "tokenpilot", "crates", "target", "debug", exe),
  );

  for (const cand of candidates) {
    if (exists(cand)) {
      return cand;
    }
  }
  return null;
}

export interface FsPermOps {
  statSync: (p: string) => { mode: number };
  chmodSync: (p: string, mode: number) => void;
  existsSync: (p: string) => boolean;
}

/**
 * Ensures bundled POSIX `bin/tokenpilot` binaries have executable permissions (`0o755`)
 * prior to spawning. Safe no-op on Windows or missing files.
 */
export function ensureBinaryExecutable(
  binaryPath: string,
  platform: NodeJS.Platform = process.platform,
  ops: FsPermOps = fs,
): boolean {
  if (platform === "win32" || !ops.existsSync(binaryPath)) {
    return false;
  }
  const mode = ops.statSync(binaryPath).mode;
  if ((mode & 0o111) !== 0) {
    return false;
  }
  ops.chmodSync(binaryPath, 0o755);
  return true;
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
    ensureBinaryExecutable(this.binaryPath);
    const args = ["--stdio-rpc", "--workspace", this.workspaceRoot];
    if (!this.localOnly) {
      args.push("--allow-remote");
    }
    const proc = spawn(this.binaryPath, args, { stdio: ["pipe", "pipe", "pipe"] });
    this.proc = proc;
    this.rl = readline.createInterface({ input: proc.stdout });
    this.rl.on("line", (line) => this.handleLine(line));

    const failPending = (err: Error): void => {
      if (this.proc !== proc) {
        return;
      }
      this.proc = null;
      this.rl?.close();
      this.rl = null;
      for (const [, waiter] of this.pending) {
        clearTimeout(waiter.timer);
        waiter.reject(err);
      }
      this.pending.clear();
    };

    proc.stdin.on("error", (err) => failPending(err));
    proc.on("error", (err) => failPending(err));
    proc.on("exit", (code) => failPending(new Error(`tokenpilot core exited with code ${code ?? -1}`)));
  }

  private isStreamReady(): boolean {
    return Boolean(
      this.proc &&
        !this.proc.killed &&
        this.proc.exitCode === null &&
        this.proc.stdin &&
        this.proc.stdin.writable &&
        !this.proc.stdin.destroyed &&
        !this.proc.stdin.writableEnded,
    );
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
    if (!this.isStreamReady()) {
      this.stop();
      this.start();
    }
    const id = this.nextId++;
    const payload = JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n";

    return new Promise<T>((resolve, reject) => {
      if (!this.isStreamReady() || !this.proc) {
        reject(new Error(`Cannot write to closed tokenpilot stream calling ${method}`));
        return;
      }

      const timer = setTimeout(() => {
        this.pending.delete(id);
        reject(new Error(`RPC timeout calling ${method}`));
      }, timeoutMs);

      this.pending.set(id, {
        resolve: resolve as (val: unknown) => void,
        reject,
        timer,
      });

      try {
        this.proc.stdin.write(payload, (err) => {
          if (err) {
            clearTimeout(timer);
            this.pending.delete(id);
            reject(err);
          }
        });
      } catch (syncErr) {
        clearTimeout(timer);
        this.pending.delete(id);
        this.stop();
        reject(syncErr instanceof Error ? syncErr : new Error(String(syncErr)));
      }
    });
  }

  ping(): Promise<HealthStatus> {
    return this.call<HealthStatus>("health.ping");
  }

  stop(): void {
    this.rl?.close();
    this.rl = null;
    const proc = this.proc;
    this.proc = null;
    for (const [, waiter] of this.pending) {
      clearTimeout(waiter.timer);
      waiter.reject(new Error("tokenpilot client stopped"));
    }
    this.pending.clear();
    if (proc) {
      proc.removeAllListeners();
      proc.on("error", () => {});
      proc.stdin.removeAllListeners();
      proc.stdin.on("error", () => {});
      try {
        if (!proc.stdin.destroyed) {
          proc.stdin.end();
        }
      } catch {
        // ignore destroyed stdin during teardown
      }
      try {
        if (proc.pid && !proc.killed && proc.exitCode === null) {
          proc.kill();
        }
      } catch {
        // ignore kill EINVAL when spawn failed before OS pid assignment
      }
    }
  }
}

/**
 * Dual-transport RPC manager: prefers local `tokenpilot` stdio binary (auto-discovered
 * from config, bundled extension bin, workspace target, or PATH) and falls back cleanly
 * to the local `tokenpilot serve` HTTP RPC endpoint (`http://127.0.0.1:4173/rpc`).
 */
export class CoreClientManager {
  private stdioClient: StdioRpcClient | null = null;
  private stdioDisabled = false;
  private mode: ConnectionInfo["mode"] = "offline";
  private resolvedBin: string | null;
  private nextHttpId = 1;
  private lastError: string | null = null;

  constructor(
    private readonly binaryCandidate: string | null,
    private readonly workspaceRoot: string,
    private readonly localOnly: boolean,
    private readonly daemonUrl = "http://127.0.0.1:4173/rpc",
  ) {
    this.resolvedBin = binaryCandidate;
  }

  getConnectionInfo(): ConnectionInfo {
    return {
      mode: this.mode,
      binaryPath: this.resolvedBin,
      daemonUrl: this.daemonUrl,
      lastError: this.lastError,
    };
  }

  private async callHttp<T>(method: string, params: Record<string, unknown>, timeoutMs: number): Promise<T> {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    try {
      const resp = await fetch(this.daemonUrl, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ jsonrpc: "2.0", id: this.nextHttpId++, method, params }),
        signal: controller.signal,
      });
      if (!resp.ok) {
        throw new Error(`HTTP ${resp.status} from ${this.daemonUrl}`);
      }
      const parsed = (await resp.json()) as RpcResponse<T>;
      if (parsed.error) {
        throw new Error(`RPC ${parsed.error.code}: ${parsed.error.message}`);
      }
      this.mode = "http-daemon";
      this.lastError = null;
      return parsed.result as T;
    } finally {
      clearTimeout(timer);
    }
  }

  async call<T = unknown>(method: string, params: Record<string, unknown> = {}, timeoutMs = 8000): Promise<T> {
    const bin = this.resolvedBin ?? "tokenpilot";
    let stdioErr: unknown = null;
    if (!this.stdioDisabled) {
      if (!this.stdioClient) {
        this.stdioClient = new StdioRpcClient(bin, this.workspaceRoot, this.localOnly);
      }
      try {
        const res = await this.stdioClient.call<T>(method, params, timeoutMs);
        this.mode = "stdio-binary";
        this.resolvedBin = bin;
        this.lastError = null;
        return res;
      } catch (err) {
        stdioErr = err;
        const errMsg = err instanceof Error ? err.message : String(err);
        if (errMsg.includes("ENOENT") || errMsg.includes("Cannot write to closed")) {
          this.stdioDisabled = true;
        }
        this.stdioClient?.stop();
        this.stdioClient = null;
      }
    }

    try {
      return await this.callHttp<T>(method, params, timeoutMs);
    } catch (httpErr) {
      this.mode = "offline";
      const sMsg = stdioErr instanceof Error ? stdioErr.message : String(stdioErr ?? "stdio binary disabled");
      const hMsg = httpErr instanceof Error ? httpErr.message : String(httpErr);
      this.lastError = `Binary ('${bin}') unavailable (${sMsg}); Daemon (${this.daemonUrl}) unreachable (${hMsg}).`;
      throw new Error(this.lastError);
    }
  }

  ping(): Promise<HealthStatus> {
    return this.call<HealthStatus>("health.ping");
  }

  stop(): void {
    this.stdioClient?.stop();
    this.stdioClient = null;
  }
}
