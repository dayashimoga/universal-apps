export interface VsCodeApi {
  postMessage(message: unknown): void;
}

declare global {
  interface Window {
    acquireVsCodeApi?: () => VsCodeApi;
  }
}

export interface RpcReply<T = unknown> {
  type: "rpcResult";
  requestId: string;
  ok: boolean;
  data?: T;
  error?: string;
}

/**
 * Typed postMessage RPC bridge between the Svelte Webview and VS Code / Antigravity extension host.
 */
export class WebviewBridge {
  private readonly api: VsCodeApi | null;
  private nextId = 1;
  private pending = new Map<string, { resolve: (v: unknown) => void; reject: (e: Error) => void }>();

  constructor(customApi?: VsCodeApi | null) {
    this.api =
      customApi !== undefined
        ? customApi
        : typeof window !== "undefined" && typeof window.acquireVsCodeApi === "function"
          ? window.acquireVsCodeApi()
          : null;

    if (typeof window !== "undefined") {
      window.addEventListener("message", (ev: MessageEvent<RpcReply>) => {
        const msg = ev.data;
        if (!msg || msg.type !== "rpcResult") return;
        const waiter = this.pending.get(msg.requestId);
        if (!waiter) return;
        this.pending.delete(msg.requestId);
        if (msg.ok) {
          waiter.resolve(msg.data);
        } else {
          waiter.reject(new Error(msg.error ?? "Unknown RPC error"));
        }
      });
    }
  }

  get isConnectedToHost(): boolean {
    return this.api !== null;
  }

  call<T = unknown>(method: string, params: Record<string, unknown> = {}): Promise<T> {
    if (!this.api) {
      return Promise.reject(
        new Error("Standalone preview: open inside Antigravity/VS Code host to query local Rust core."),
      );
    }
    const requestId = String(this.nextId++);
    return new Promise<T>((resolve, reject) => {
      this.pending.set(requestId, {
        resolve: resolve as (v: unknown) => void,
        reject,
      });
      this.api!.postMessage({ type: "rpc", requestId, method, params });
    });
  }

  openFile(relPath: string, line?: number): void {
    this.api?.postMessage({ type: "openFile", relPath, line });
  }

  copyToClipboard(text: string): void {
    this.api?.postMessage({ type: "copyToClipboard", text });
  }
}
