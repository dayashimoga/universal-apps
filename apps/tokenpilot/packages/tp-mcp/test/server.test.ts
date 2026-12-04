import { describe, expect, it } from "vitest";
import { handleMcpRequest } from "../src/server.js";

describe("tokenpilot-mcp server", () => {
  const mockCore = async (method: string, params?: Record<string, unknown>) => ({
    method,
    params: params ?? {},
    status: "ok",
    local_only: true,
  });

  it("handles initialize and lists all 16 tools", async () => {
    const initRes = await handleMcpRequest({ jsonrpc: "2.0", id: 1, method: "initialize" }, mockCore);
    expect((initRes.result as { serverInfo: { name: string } }).serverInfo.name).toBe("tokenpilot-mcp");

    const listRes = await handleMcpRequest({ jsonrpc: "2.0", id: 2, method: "tools/list" }, mockCore);
    const tools = (listRes.result as { tools: Array<{ name: string }> }).tools;
    expect(tools.map((t) => t.name)).toEqual([
      "tp_health",
      "tp_search",
      "tp_graph",
      "tp_trace",
      "tp_context_pack",
      "tp_memory_put",
      "tp_memory_list",
      "tp_optimize_prompt",
      "tp_explain",
      "tp_impact",
      "tp_rca",
      "tp_review",
      "tp_select_tests",
      "tp_decompose",
      "tp_templates",
      "tp_route_model",
    ]);
  });

  it("routes tp_health, tp_context_pack, intel tools, and rejects unknown tools/methods", async () => {
    const callRes = await handleMcpRequest(
      { jsonrpc: "2.0", id: 3, method: "tools/call", params: { name: "tp_health" } },
      mockCore,
    );
    const content = (callRes.result as { content: Array<{ text: string }> }).content;
    expect(JSON.parse(content[0].text)).toMatchObject({ method: "health.ping", local_only: true });

    const ctxRes = await handleMcpRequest(
      {
        jsonrpc: "2.0",
        id: 6,
        method: "tools/call",
        params: { name: "tp_context_pack", arguments: { query: "retrieveContext", token_budget: 800 } },
      },
      mockCore,
    );
    const ctxContent = (ctxRes.result as { content: Array<{ text: string }> }).content;
    expect(JSON.parse(ctxContent[0].text)).toMatchObject({
      method: "context.pack",
      params: { query: "retrieveContext", token_budget: 800 },
    });

    const impactRes = await handleMcpRequest(
      {
        jsonrpc: "2.0",
        id: 7,
        method: "tools/call",
        params: { name: "tp_impact", arguments: { files: ["crates/tp-core/src/intel.rs"] } },
      },
      mockCore,
    );
    const impactContent = (impactRes.result as { content: Array<{ text: string }> }).content;
    expect(JSON.parse(impactContent[0].text)).toMatchObject({
      method: "intel.impact",
      params: { files: ["crates/tp-core/src/intel.rs"] },
    });

    const routeRes = await handleMcpRequest(
      {
        jsonrpc: "2.0",
        id: 8,
        method: "tools/call",
        params: { name: "tp_route_model", arguments: { task_kind: "debugging", complexity: "L" } },
      },
      mockCore,
    );
    const routeContent = (routeRes.result as { content: Array<{ text: string }> }).content;
    expect(JSON.parse(routeContent[0].text)).toMatchObject({
      method: "intel.route",
      params: { task_kind: "debugging", complexity: "L" },
    });

    const badTool = await handleMcpRequest(
      { jsonrpc: "2.0", id: 4, method: "tools/call", params: { name: "missing" } },
      mockCore,
    );
    expect(badTool.error?.code).toBe(-32601);

    const badVer = await handleMcpRequest(
      { jsonrpc: "1.0" as "2.0", id: 5, method: "initialize" },
      mockCore,
    );
    expect(badVer.error?.code).toBe(-32600);
  });
});
