import { describe, expect, it } from "vitest";
import { colorForEdge, colorForNode, computeGraphLayout } from "../src/lib/graphLayout.js";
import { WebviewBridge } from "../src/lib/bridge.js";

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

  it("reports standalone error when outside VS Code host", async () => {
    const bridge = new WebviewBridge(null);
    expect(bridge.isConnectedToHost).toBe(false);
    await expect(bridge.call("health.ping")).rejects.toThrow("Standalone preview");

    const posted: unknown[] = [];
    const connected = new WebviewBridge({ postMessage: (m) => posted.push(m) });
    expect(connected.isConnectedToHost).toBe(true);
    connected.openFile("src/main.rs", 5);
    connected.copyToClipboard("hello");
    expect(posted[0]).toEqual({ type: "openFile", relPath: "src/main.rs", line: 5 });
    expect(posted[1]).toEqual({ type: "copyToClipboard", text: "hello" });
  });
});
