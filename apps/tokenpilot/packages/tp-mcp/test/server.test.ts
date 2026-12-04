import { describe, expect, it } from "vitest";
import { handleMcpRequest } from "../src/server.js";

describe("tokenpilot-mcp server", () => {
  const mockHealth = async () => ({ status: "ok", core_version: "0.1.0", local_only: true });

  it("handles initialize and tools/list", async () => {
    const initRes = await handleMcpRequest({ jsonrpc: "2.0", id: 1, method: "initialize" }, mockHealth);
    expect((initRes.result as { serverInfo: { name: string } }).serverInfo.name).toBe("tokenpilot-mcp");

    const listRes = await handleMcpRequest({ jsonrpc: "2.0", id: 2, method: "tools/list" }, mockHealth);
    const tools = (listRes.result as { tools: Array<{ name: string }> }).tools;
    expect(tools.map((t) => t.name)).toContain("tp_health");
  });

  it("calls tp_health and rejects unknown tools/methods", async () => {
    const callRes = await handleMcpRequest(
      { jsonrpc: "2.0", id: 3, method: "tools/call", params: { name: "tp_health" } },
      mockHealth,
    );
    const content = (callRes.result as { content: Array<{ text: string }> }).content;
    expect(JSON.parse(content[0].text)).toMatchObject({ status: "ok", local_only: true });

    const badTool = await handleMcpRequest(
      { jsonrpc: "2.0", id: 4, method: "tools/call", params: { name: "missing" } },
      mockHealth,
    );
    expect(badTool.error?.code).toBe(-32601);

    const badVer = await handleMcpRequest(
      { jsonrpc: "1.0" as "2.0", id: 5, method: "initialize" },
      mockHealth,
    );
    expect(badVer.error?.code).toBe(-32600);
  });
});
