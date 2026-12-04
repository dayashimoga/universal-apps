import { describe, expect, it } from "vitest";
import { WebviewMessageRouter } from "../src/webviewHost.js";

describe("WebviewMessageRouter", () => {
  it("forwards allowed RPC calls and openFile requests", async () => {
    const opened: Array<{ relPath: string; line?: number }> = [];
    const router = new WebviewMessageRouter(
      async (method, params) => ({ method, params, ok: true }),
      async (relPath, line) => {
        opened.push({ relPath, line });
      },
    );

    const res = await router.handle({
      type: "rpc",
      requestId: "42",
      method: "graph.export",
      params: { include_calls: true },
    });
    expect(res).toEqual({
      type: "rpcResult",
      requestId: "42",
      ok: true,
      data: { method: "graph.export", params: { include_calls: true }, ok: true },
    });

    const openRes = await router.handle({
      type: "openFile",
      relPath: "src/lib.rs",
      line: 12,
    });
    expect(openRes).toBeNull();
    expect(opened).toEqual([{ relPath: "src/lib.rs", line: 12 }]);
  });

  it("rejects unsupported methods and surfaces RPC failures", async () => {
    const router = new WebviewMessageRouter(
      async () => {
        throw new Error("core offline");
      },
      async () => {},
    );

    const blocked = await router.handle({
      type: "rpc",
      requestId: "1",
      method: "arbitrary.exec",
    });
    expect(blocked?.ok).toBe(false);
    expect(blocked?.error).toContain("Unsupported");

    const failed = await router.handle({
      type: "rpc",
      requestId: "2",
      method: "index.run",
    });
    expect(failed?.ok).toBe(false);
    expect(failed?.error).toContain("core offline");
  });
});
