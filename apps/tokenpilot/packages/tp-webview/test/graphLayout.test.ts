import { describe, expect, it } from "vitest";
import { colorForEdge, colorForNode, computeGraphLayout } from "../src/lib/graphLayout.js";
import { WebviewBridge } from "../src/lib/bridge.js";
import { buildFileTree, languageBadge } from "../src/lib/fileTree.js";
import {
  connectedNeighborhood,
  hitTestNode,
  initForceGraph,
  screenToWorld,
  stepForceSimulation,
  worldToScreen,
} from "../src/lib/forceGraph.js";
import { tokenizeCodeLine } from "../src/lib/syntaxHighlight.js";

describe("graphLayout & WebviewBridge", () => {
  it("computes deterministic coordinates and semantic colors", () => {
    const nodes = [
      { id: "file:a.ts", label: "a.ts", kind: "file", rel_path: "a.ts", language: "typescript", line: null, is_test: false },
      { id: "sym:a.ts:fn:1", label: "fn", kind: "symbol:function", rel_path: "a.ts", language: "typescript", line: 1, is_test: false },
      { id: "req:TP-04", label: "TP-04", kind: "requirement", rel_path: null, language: null, line: null, is_test: false },
      { id: "sym:t.ts:it:1", label: "it", kind: "symbol:test", rel_path: "t.ts", language: "typescript", line: 1, is_test: true },
    ];
    const edges = [{ source: "file:a.ts", target: "sym:a.ts:fn:1", kind: "defines", line: 1 }];
    const laidOut = computeGraphLayout(nodes, edges);
    expect(laidOut).toHaveLength(4);
    expect(colorForNode(nodes[0])).toBe("#22D3EE");
    expect(colorForNode(nodes[1])).toBe("#A855F7");
    expect(colorForNode(nodes[2])).toBe("#F59E0B");
    expect(colorForNode(nodes[3])).toBe("#10B981");
    expect(colorForEdge("imports")).toBe("#22D3EE");
    expect(computeGraphLayout([], [])).toEqual([]);
  });

  it("reports standalone error when outside host and supports HTTP RPC fallback", async () => {
    const bridge = new WebviewBridge(null);
    expect(bridge.isConnectedToHost).toBe(false);
    expect(bridge.connectionMode).toBe("standalone");
    await expect(bridge.call("health.ping")).rejects.toThrow("Standalone preview");

    const origFetch = globalThis.fetch;
    const origWebSocket = globalThis.WebSocket;
    try {
      // Force deterministic HTTP fallback in unit test regardless of live daemon on :4173
      globalThis.WebSocket = undefined as unknown as typeof WebSocket;
      globalThis.fetch = (async (url: string | URL, init?: RequestInit) => {
        if (String(url).endsWith("/api/health")) {
          return new Response(JSON.stringify({ status: "ok", mode: "daemon" }), { status: 200 });
        }
        const body = JSON.parse(String(init?.body ?? "{}"));
        return new Response(
          JSON.stringify({ jsonrpc: "2.0", id: body.id, result: { pong: body.method } }),
          { status: 200 },
        );
      }) as typeof fetch;

      let opened = "";
      const httpBridge = new WebviewBridge(null, {
        rpcUrl: "http://127.0.0.1:4173/rpc",
        onOpenFile: (p, l) => {
          opened = `${p}:${l ?? 0}`;
        },
      });
      expect(await httpBridge.connect()).toBe("http");
      expect(httpBridge.isConnectedToHost).toBe(true);
      const reply = await httpBridge.call<{ pong: string }>("health.ping");
      expect(reply.pong).toBe("health.ping");
      httpBridge.openFile("crates/tp-core/src/lib.rs", 12);
      expect(opened).toBe("crates/tp-core/src/lib.rs:12");
    } finally {
      globalThis.fetch = origFetch;
      globalThis.WebSocket = origWebSocket;
    }

    const posted: unknown[] = [];
    const connected = new WebviewBridge({ postMessage: (m) => posted.push(m) });
    expect(connected.isConnectedToHost).toBe(true);
    expect(connected.connectionMode).toBe("vscode");
    connected.openFile("src/main.rs", 5);
    connected.copyToClipboard("hello");
    expect(posted[0]).toEqual({ type: "openFile", relPath: "src/main.rs", line: 5 });
    expect(posted[1]).toEqual({ type: "copyToClipboard", text: "hello" });
  });

  it("simulates forceGraph physics, spatial hit-testing, fileTree, and syntaxHighlight", () => {
    const nodes = [
      { id: "file:src/a.rs", label: "a.rs", kind: "file", rel_path: "src/a.rs", language: "rust", line: 1, is_test: false },
      { id: "sym:src/a.rs:fn1:1", label: "fn1", kind: "symbol:function", rel_path: "src/a.rs", language: "rust", line: 1, is_test: false },
      { id: "req:TP-04", label: "TP-04", kind: "requirement", rel_path: null, language: null, line: null, is_test: false },
    ];
    const edges = [
      { source: "file:src/a.rs", target: "sym:src/a.rs:fn1:1", kind: "defines", line: 1 },
      { source: "sym:src/a.rs:fn1:1", target: "req:TP-04", kind: "implements_req", line: 1 },
    ];

    const state = initForceGraph(nodes, edges);
    expect(state.nodes).toHaveLength(3);
    const alphaBefore = state.alpha;
    const alphaAfter = stepForceSimulation(state);
    expect(alphaAfter).toBeLessThan(alphaBefore);

    const cam = { tx: 0, ty: 0, scale: 1 };
    const scr = worldToScreen(state.nodes[0].x, state.nodes[0].y, 800, 600, cam);
    const back = screenToWorld(scr.x, scr.y, 800, 600, cam);
    expect(Math.abs(back.x - state.nodes[0].x)).toBeLessThan(0.01);

    const hit = hitTestNode(state.nodes, state.nodes[0].x, state.nodes[0].y, 1);
    expect(hit?.id).toBe("file:src/a.rs");

    const nb = connectedNeighborhood("file:src/a.rs", edges);
    expect(nb.has("sym:src/a.rs:fn1:1")).toBe(true);

    const tree = buildFileTree([nodes[0]], edges);
    expect(tree).toHaveLength(1);
    expect(tree[0].folder).toBe("src");
    expect(tree[0].files[0].badge).toBe("RS");
    expect(tree[0].files[0].symbolCount).toBe(1);
    expect(languageBadge("svelte", "App.svelte")).toBe("SV");

    const toks = tokenizeCodeLine('pub fn demo() { let x = "hi"; // cmt }', "rs");
    expect(toks.some((t) => t.kind === "keyword" && t.text === "pub")).toBe(true);
    expect(toks.some((t) => t.kind === "string" && t.text === '"hi"')).toBe(true);
    expect(toks.some((t) => t.kind === "comment")).toBe(true);
  });
});
