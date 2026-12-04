import { describe, expect, it } from "vitest";
import { WebviewMessageRouter } from "../src/webviewHost.js";

describe("WebviewMessageRouter", () => {
  it("forwards allowed RPC calls, openFile, and copyToClipboard requests", async () => {
    const opened: Array<{ relPath: string; line?: number }> = [];
    const copied: string[] = [];
    const router = new WebviewMessageRouter(
      async (method, params) => ({ method, params, ok: true }),
      async (relPath, line) => {
        opened.push({ relPath, line });
      },
      async (text) => {
        copied.push(text);
      },
    );

    const res = await router.handle({
      type: "rpc",
      requestId: "42",
      method: "analytics.summary",
      params: { limit: 10 },
    });
    expect(res).toEqual({
      type: "rpcResult",
      requestId: "42",
      ok: true,
      data: { method: "analytics.summary", params: { limit: 10 }, ok: true },
    });

    const openRes = await router.handle({
      type: "openFile",
      relPath: "src/lib.rs",
      line: 12,
    });
    expect(openRes).toBeNull();
    expect(opened).toEqual([{ relPath: "src/lib.rs", line: 12 }]);

    const copyRes = await router.handle({
      type: "copyToClipboard",
      text: "Optimized prompt",
    });
    expect(copyRes).toBeNull();
    expect(copied).toEqual(["Optimized prompt"]);

    const explainRes = await router.handle({
      type: "rpc",
      requestId: "43",
      method: "intel.explain",
      params: { target: "explain_symbol" },
    });
    expect(explainRes).toEqual({
      type: "rpcResult",
      requestId: "43",
      ok: true,
      data: { method: "intel.explain", params: { target: "explain_symbol" }, ok: true },
    });

    const reviewRes = await router.handle({
      type: "rpc",
      requestId: "44",
      method: "intel.review",
      params: {},
    });
    expect(reviewRes).toEqual({
      type: "rpcResult",
      requestId: "44",
      ok: true,
      data: { method: "intel.review", params: {}, ok: true },
    });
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
