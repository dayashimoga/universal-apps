export interface VsCodeApi {
  postMessage(message: unknown): void;
}

declare global {
  interface Window {
    acquireVsCodeApi?: () => VsCodeApi;
  }
}

export type BridgeMode = "vscode" | "websocket" | "http" | "standalone";

export interface BridgeOptions {
  /** Override HTTP/WS RPC endpoint (e.g. `http://127.0.0.1:4173/rpc`). */
  rpcUrl?: string;
  /** File-open callback when running inside a browser outside VS Code. */
  onOpenFile?: (relPath: string, line?: number) => void;
}

export interface RpcReply<T = unknown> {
  type: "rpcResult";
  requestId: string;
  ok: boolean;
  data?: T;
  error?: string;
}

interface JsonRpcWireResponse<T = unknown> {
  jsonrpc: string;
  id: number | string | null;
  result?: T;
  error?: { code: number; message: string };
}

/**
 * Typed dual-transport RPC bridge between the Svelte Webview and either:
 * 1. VS Code / Antigravity `acquireVsCodeApi()` host (`vscode`), or
 * 2. Local `tokenpilot serve` HTTP + WebSocket daemon (`websocket` / `http`).
 */
export class WebviewBridge {
  private readonly api: VsCodeApi | null;
  private mode: BridgeMode = "standalone";
  private httpRpcUrl: string | null = null;
  private wsRpcUrl: string | null = null;
  private ws: WebSocket | null = null;
  private wsConnectPromise: Promise<boolean> | null = null;
  private readonly onOpenFile?: (relPath: string, line?: number) => void;
  private nextId = 1;
  private pending = new Map<
    string,
    { resolve: (v: unknown) => void; reject: (e: Error) => void }
  >();

  constructor(customApi?: VsCodeApi | null, options: BridgeOptions = {}) {
    this.onOpenFile = options.onOpenFile;

    if (customApi !== undefined) {
      this.api = customApi;
      if (customApi !== null) {
        this.mode = "vscode";
      } else if (options.rpcUrl) {
        this.configureRemoteUrls(options.rpcUrl);
        this.mode = "http";
      } else {
        this.mode = "standalone";
      }
    } else if (typeof window !== "undefined" && typeof window.acquireVsCodeApi === "function") {
      this.api = window.acquireVsCodeApi();
      this.mode = "vscode";
    } else if (typeof window !== "undefined") {
      this.api = null;
      const fromQuery = new URLSearchParams(window.location.search).get("rpc");
      if (options.rpcUrl || fromQuery) {
        this.configureRemoteUrls(options.rpcUrl ?? fromQuery!);
        this.mode = "http";
      } else if (window.location?.protocol?.startsWith("http")) {
        this.configureRemoteUrls(`${window.location.origin}/rpc`);
        this.mode = "http";
      }
    } else {
      this.api = null;
      if (options.rpcUrl) {
        this.configureRemoteUrls(options.rpcUrl);
        this.mode = "http";
      }
    }

    if (typeof window !== "undefined" && this.api) {
      window.addEventListener("message", (ev: MessageEvent<RpcReply>) => {
        const msg = ev.data;
        if (!msg || msg.type !== "rpcResult") return;
        this.resolvePending(msg.requestId, msg.ok, msg.data, msg.error);
      });
    }
  }

  private configureRemoteUrls(rawUrl: string): void {
    const clean = rawUrl.replace(/\/+$/, "");
    if (clean.startsWith("ws://") || clean.startsWith("wss://")) {
      this.wsRpcUrl = clean;
      this.httpRpcUrl = clean.replace(/^ws/, "http");
    } else {
      this.httpRpcUrl = clean;
      this.wsRpcUrl = clean.replace(/^http/, "ws");
    }
  }

  private resolvePending(requestId: string, ok: boolean, data?: unknown, error?: string): void {
    const waiter = this.pending.get(requestId);
    if (!waiter) return;
    this.pending.delete(requestId);
    if (ok) {
      waiter.resolve(data);
    } else {
      waiter.reject(new Error(error ?? "Unknown RPC error"));
    }
  }

  get connectionMode(): BridgeMode {
    return this.mode;
  }

  get isConnectedToHost(): boolean {
    return this.mode !== "standalone";
  }

  /**
   * Verify daemon reachability in browser mode (`/api/health`) and open a live WebSocket if available.
   */
  async connect(): Promise<BridgeMode> {
    if (this.mode === "vscode" || this.mode === "standalone" || !this.httpRpcUrl) {
      return this.mode;
    }

    const healthUrl = this.httpRpcUrl.replace(/\/rpc$/, "/api/health");
    try {
      const res = await fetch(healthUrl, { method: "GET" });
      if (!res.ok) {
        this.mode = "standalone";
        return this.mode;
      }
      const info = (await res.json()) as { mode?: string };
      if (info.mode !== "daemon") {
        this.mode = "standalone";
        return this.mode;
      }
      this.mode = "http";
    } catch {
      this.mode = "standalone";
      return this.mode;
    }

    await this.ensureWebSocket();
    return this.mode;
  }

  private ensureWebSocket(): Promise<boolean> {
    if (typeof WebSocket !== "function" || !this.wsRpcUrl) {
      return Promise.resolve(false);
    }
    if (this.ws && this.ws.readyState === WebSocket.OPEN) {
      this.mode = "websocket";
      return Promise.resolve(true);
    }
    if (this.wsConnectPromise) {
      return this.wsConnectPromise;
    }

    this.wsConnectPromise = new Promise<boolean>((resolve) => {
      try {
        const socket = new WebSocket(this.wsRpcUrl!);
        const timer = setTimeout(() => {
          resolve(false);
        }, 1200);
        socket.onopen = () => {
          clearTimeout(timer);
          this.ws = socket;
          this.mode = "websocket";
          this.wsConnectPromise = null;
          resolve(true);
        };
        socket.onerror = () => {
          clearTimeout(timer);
          this.wsConnectPromise = null;
          resolve(false);
        };
        socket.onclose = () => {
          this.ws = null;
          this.wsConnectPromise = null;
          if (this.mode === "websocket") {
            this.mode = "http";
          }
          for (const [, waiter] of this.pending.entries()) {
            waiter.reject(new Error("WebSocket connection closed"));
          }
          this.pending.clear();
        };
        socket.onmessage = (ev: MessageEvent<string>) => {
          try {
            const payload = JSON.parse(String(ev.data)) as JsonRpcWireResponse;
            if (payload.id === null || payload.id === undefined) return;
            this.resolvePending(
              String(payload.id),
              !payload.error,
              payload.result,
              payload.error?.message,
            );
          } catch {
            // ignore malformed frame
          }
        };
      } catch {
        this.wsConnectPromise = null;
        resolve(false);
      }
    });

    return this.wsConnectPromise;
  }

  async call<T = unknown>(method: string, params: Record<string, unknown> = {}): Promise<T> {
    if (this.mode === "standalone") {
      throw new Error(
        "Standalone preview: run `tokenpilot serve --workspace <path> --port 4173` or open inside Antigravity/VS Code host.",
      );
    }

    const numId = this.nextId++;
    const requestId = String(numId);

    if (this.api) {
      return new Promise<T>((resolve, reject) => {
        this.pending.set(requestId, {
          resolve: resolve as (v: unknown) => void,
          reject,
        });
        this.api!.postMessage({ type: "rpc", requestId, method, params });
      });
    }

    if (this.ws && this.ws.readyState === WebSocket.OPEN) {
      return new Promise<T>((resolve, reject) => {
        this.pending.set(requestId, {
          resolve: resolve as (v: unknown) => void,
          reject,
        });
        this.ws!.send(
          JSON.stringify({ jsonrpc: "2.0", id: numId, method, params }),
        );
      });
    }

    if (!this.httpRpcUrl) {
      throw new Error("RPC endpoint unavailable");
    }

    const res = await fetch(this.httpRpcUrl, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ jsonrpc: "2.0", id: numId, method, params }),
    });
    if (!res.ok) {
      throw new Error(`HTTP RPC ${res.status}: ${res.statusText}`);
    }
    const wire = (await res.json()) as JsonRpcWireResponse<T>;
    if (wire.error) {
      throw new Error(wire.error.message);
    }
    return wire.result as T;
  }

  openFile(relPath: string, line?: number): void {
    if (this.api) {
      this.api.postMessage({ type: "openFile", relPath, line });
    } else {
      this.onOpenFile?.(relPath, line);
    }
  }

  copyToClipboard(text: string): void {
    if (this.api) {
      this.api.postMessage({ type: "copyToClipboard", text });
    } else if (typeof navigator !== "undefined" && navigator.clipboard?.writeText) {
      void navigator.clipboard.writeText(text);
    }
  }
}
