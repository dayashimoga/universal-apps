export interface WebviewInboundMessage {
  type: "rpc" | "openFile";
  requestId?: string;
  method?: string;
  params?: Record<string, unknown>;
  relPath?: string;
  line?: number;
}

export interface WebviewOutboundMessage {
  type: "rpcResult";
  requestId: string;
  ok: boolean;
  data?: unknown;
  error?: string;
}

export type RpcExecutor = (method: string, params?: Record<string, unknown>) => Promise<unknown>;
export type FileOpener = (relPath: string, line?: number) => Promise<void>;

const ALLOWED_WEBVIEW_RPC_METHODS = new Set([
  "health.ping",
  "index.run",
  "index.status",
  "symbols.search",
  "graph.export",
  "graph.neighbors",
  "graph.trace",
  "context.pack",
  "memory.list",
  "memory.put",
  "memory.get",
  "memory.delete",
  "prompt.extract",
  "prompt.optimize",
  "prompt.audit.list",
  "prompt.audit.approve",
]);

/**
 * Routes messages from the Svelte Webview to the Rust Core RPC client or VS Code editor opener.
 */
export class WebviewMessageRouter {
  constructor(
    private readonly rpcCall: RpcExecutor,
    private readonly openFile: FileOpener,
  ) {}

  async handle(msg: WebviewInboundMessage): Promise<WebviewOutboundMessage | null> {
    if (msg.type === "openFile") {
      if (msg.relPath) {
        await this.openFile(msg.relPath, msg.line);
      }
      return null;
    }

    const requestId = msg.requestId ?? "0";
    const method = msg.method ?? "";
    if (!ALLOWED_WEBVIEW_RPC_METHODS.has(method)) {
      return {
        type: "rpcResult",
        requestId,
        ok: false,
        error: `Unsupported webview RPC method: ${method}`,
      };
    }

    try {
      const data = await this.rpcCall(method, msg.params ?? {});
      return { type: "rpcResult", requestId, ok: true, data };
    } catch (err) {
      return {
        type: "rpcResult",
        requestId,
        ok: false,
        error: err instanceof Error ? err.message : String(err),
      };
    }
  }
}
