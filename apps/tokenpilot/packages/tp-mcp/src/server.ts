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
  {
    name: "tp_explain",
    description: "Explain a symbol or file using AST definitions, callers, callees, linked tests, and requirements.",
    inputSchema: {
      type: "object",
      required: ["target"],
      properties: { target: { type: "string" } },
    },
  },
  {
    name: "tp_impact",
    description: "Analyze transitive blast radius, affected tests, requirement links, and doc updates for changed files.",
    inputSchema: {
      type: "object",
      required: ["files"],
      properties: { files: { type: "array", items: { type: "string" } } },
    },
  },
  {
    name: "tp_rca",
    description: "Run root-cause investigation and match verified issue memory for a bug symptom.",
    inputSchema: {
      type: "object",
      required: ["symptom"],
      properties: { symptom: { type: "string" } },
    },
  },
  {
    name: "tp_review",
    description: "Scan indexed files for security leaks, architecture drift, and >80-line refactoring candidates.",
    inputSchema: {
      type: "object",
      properties: { files: { type: "array", items: { type: "string" } } },
    },
  },
  {
    name: "tp_select_tests",
    description: "Select focused tests covering changed files via graph edges with fallback rationale.",
    inputSchema: {
      type: "object",
      required: ["files"],
      properties: { files: { type: "array", items: { type: "string" } } },
    },
  },
  {
    name: "tp_decompose",
    description: "Decompose a development goal into structured exploration, implementation, verification, and doc steps.",
    inputSchema: {
      type: "object",
      required: ["goal"],
      properties: { goal: { type: "string" } },
    },
  },
  {
    name: "tp_templates",
    description: "List reusable structured prompt templates for RCA, blast-radius review, implementation, and security.",
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
  },
  {
    name: "tp_route_model",
    description: "Recommend local Ollama vs. cloud model routing based on task kind, complexity, and privacy settings.",
    inputSchema: {
      type: "object",
      properties: {
        task_kind: { type: "string" },
        complexity: { type: "string", enum: ["S", "M", "L", "XL"] },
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
  tp_explain: "intel.explain",
  tp_impact: "intel.impact",
  tp_rca: "intel.rca",
  tp_review: "intel.review",
  tp_select_tests: "intel.select_tests",
  tp_decompose: "intel.decompose",
  tp_templates: "intel.templates",
  tp_route_model: "intel.route",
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
