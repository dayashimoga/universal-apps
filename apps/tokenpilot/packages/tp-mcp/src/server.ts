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

export type CoreHealthFn = () => Promise<Record<string, unknown>>;

export const MCP_TOOLS = [
  {
    name: "tp_health",
    description: "Check local TokenPilot Rust core health, protocol version, and privacy mode.",
    inputSchema: { type: "object", properties: {}, additionalProperties: false },
  },
];

export async function handleMcpRequest(req: McpRequest, getHealth: CoreHealthFn): Promise<McpResponse> {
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
      if (name !== "tp_health") {
        return { jsonrpc: "2.0", id, error: { code: -32601, message: `Unknown tool: ${name}` } };
      }
      const health = await getHealth();
      return {
        jsonrpc: "2.0",
        id,
        result: {
          content: [{ type: "text", text: JSON.stringify(health) }],
        },
      };
    }
    default:
      return { jsonrpc: "2.0", id, error: { code: -32601, message: `Method not found: ${req.method}` } };
  }
}
