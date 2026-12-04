export interface McpRequest {
  jsonrpc: "2.0";
  id?: number | string | null;
  method: string;
  params?: Record<string, unknown>;
}

export interface McpResponse {
  jsonrpc: "2.0";
  id: number | string | null;
  result?: unknown;
  error?: { code: number; message: string };
}

export type CoreRpcCaller = (
  method: string,
  params?: Record<string, unknown>,
) => Promise<Record<string, unknown>>;

export const MCP_TOOLS = [
  {
    name: "tp_health",
    description: "Check local TokenPilot Rust core health, protocol version, and privacy mode.",
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
  },
  {
    name: "tp_search",
    description: "Search indexed AST symbols via SQLite FTS5 BM25 ranking.",
    inputSchema: {
      type: "object",
      required: ["query"],
      properties: {
        query: { type: "string" },
        limit: { type: "number" },
      },
    },
  },
  {
    name: "tp_graph",
    description: "Export Project Knowledge Graph nodes, dependency edges, and summary stats.",
    inputSchema: {
      type: "object",
      properties: {
        filter_prefix: { type: "string" },
        include_calls: { type: "boolean" },
      },
    },
  },
  {
    name: "tp_trace",
    description: "Trace a requirement ID across docs, implementation files, symbols, and tests.",
    inputSchema: {
      type: "object",
      required: ["requirement_id"],
      properties: { requirement_id: { type: "string" } },
    },
  },
  {
    name: "tp_context_pack",
    description: "Build a deduplicated, freshness-verified context pack within a token budget.",
    inputSchema: {
      type: "object",
      required: ["query"],
      properties: {
        query: { type: "string" },
        token_budget: { type: "number" },
        max_items: { type: "number" },
      },
    },
  },
  {
    name: "tp_memory_put",
    description: "Store or update a version- and hash-traceable project memory entry.",
    inputSchema: {
      type: "object",
      required: ["category", "key", "content"],
      properties: {
        category: { type: "string" },
        key: { type: "string" },
        content: { type: "string" },
        source_refs: { type: "array", items: { type: "string" } },
      },
    },
  },
  {
    name: "tp_memory_list",
    description: "List persistent project memory entries with live source freshness verification.",
    inputSchema: {
      type: "object",
      properties: {
        category: { type: "string" },
        include_stale: { type: "boolean" },
      },
    },
  },
  {
    name: "tp_optimize_prompt",
    description: "Extract requirements/constraints/exclusions and optimize prompt tokens with retention checks.",
    inputSchema: {
      type: "object",
      required: ["prompt"],
      properties: {
        prompt: { type: "string" },
        mode: { type: "string", enum: ["conservative", "balanced", "aggressive"] },
        model: { type: "string" },
      },
    },
  },
];

const TOOL_TO_RPC: Record<string, string> = {
  tp_health: "health.ping",
  tp_search: "symbols.search",
  tp_graph: "graph.export",
  tp_trace: "graph.trace",
  tp_context_pack: "context.pack",
  tp_memory_put: "memory.put",
  tp_memory_list: "memory.list",
  tp_optimize_prompt: "prompt.optimize",
};

export async function handleMcpRequest(req: McpRequest, callCore: CoreRpcCaller): Promise<McpResponse> {
  const id = req.id ?? null;
  if (req.jsonrpc !== "2.0") {
    return { jsonrpc: "2.0", id, error: { code: -32600, message: "Invalid JSON-RPC version" } };
  }

  switch (req.method) {
    case "initialize":
      return {
        jsonrpc: "2.0",
        id,
        result: {
          protocolVersion: "2024-11-05",
          serverInfo: { name: "tokenpilot-mcp", version: "0.1.0" },
          capabilities: { tools: {} },
        },
      };
    case "tools/list":
      return { jsonrpc: "2.0", id, result: { tools: MCP_TOOLS } };
    case "tools/call": {
      const name = String(req.params?.name ?? "");
      const rpcMethod = TOOL_TO_RPC[name];
      if (!rpcMethod) {
        return { jsonrpc: "2.0", id, error: { code: -32601, message: `Unknown tool: ${name}` } };
      }
      const args = (req.params?.arguments as Record<string, unknown> | undefined) ?? {};
      const payload = await callCore(rpcMethod, args);
      return {
        jsonrpc: "2.0",
        id,
        result: {
          content: [{ type: "text", text: JSON.stringify(payload) }],
        },
      };
    }
    default:
      return { jsonrpc: "2.0", id, error: { code: -32601, message: `Method not found: ${req.method}` } };
  }
}
