import { describe, expect, it } from "vitest";
import { matchOverlayNodes } from "../src/lib/graphOverlay";
import type { RawGraphNode } from "../src/lib/graphLayout";
import {
  applyLockClause,
  buildPromptContextBundle,
  computeRequirementLocks,
  computeWordDiff,
  estimateModelComparisons,
} from "../src/lib/promptDiff";

describe("prompt workbench helpers", () => {
  it("estimates token counts and 1K-run USD savings across GPT-4o, Claude, Gemini, and Ollama", () => {
    const models = estimateModelComparisons(1000, 400, 1.0);
    expect(models.map((m) => m.id)).toEqual(["gpt-4o", "claude-sonnet", "gemini-pro", "ollama"]);
    const gpt = models.find((m) => m.id === "gpt-4o")!;
    expect(gpt.savedTokens).toBe(600);
    expect(gpt.savingsPct).toBe(60);
    expect(gpt.savedUsdPer1kRuns).toBeGreaterThan(1.4);

    const ollama = models.find((m) => m.id === "ollama")!;
    expect(ollama.isLocal).toBe(true);
    expect(ollama.savedUsdPer1kRuns).toBe(0);
    expect(ollama.savedTokens).toBeGreaterThan(600);
  });

  it("computes word-level inline diff segments and handles large inputs safely", () => {
    const diff = computeWordDiff(
      "Please carefully refactor auth module and never break SQLite schema",
      "Refactor auth module and never break SQLite schema",
    );
    expect(diff.removedWords).toBeGreaterThan(0);
    expect(diff.keptWords).toBeGreaterThanOrEqual(7);
    expect(diff.segments.some((s) => s.kind === "removed" && s.text.includes("carefully"))).toBe(true);
    expect(diff.segments.some((s) => s.kind === "same" && s.text.includes("SQLite"))).toBe(true);

    const largeOrig = Array.from({ length: 320 }, (_, i) => `word${i}`).join(" ");
    const largeOpt = Array.from({ length: 320 }, (_, i) => (i % 5 === 0 ? `alt${i}` : `word${i}`)).join(" ");
    const largeDiff = computeWordDiff(largeOrig, largeOpt);
    expect(largeDiff.removedWords).toBe(64);
    expect(largeDiff.addedWords).toBe(64);
  });

  it("tracks mandatory requirement locks and re-injects missing clauses cleanly", () => {
    const extracted = {
      objectives: ["Add OAuth2 PKCE"],
      requirements: ["Support offline cache"],
      constraints: ["Zero telemetry"],
      exclusions: ["Do not touch billing"],
      decisions: [],
      acceptance_criteria: ["All tests pass"],
      preserved_literals: ["TP-06"],
    };
    const edited = "Implement Add OAuth2 PKCE with Support offline cache and TP-06. All tests pass.";
    const chips = computeRequirementLocks(extracted, edited, ["90% coverage"]);
    const zeroTel = chips.find((c) => c.text === "Zero telemetry")!;
    const cov = chips.find((c) => c.text === "90% coverage")!;
    expect(zeroTel.present).toBe(false);
    expect(cov.present).toBe(false);

    const updated = applyLockClause(edited, "Zero telemetry");
    expect(updated).toContain("MUST preserve: Zero telemetry");
    expect(applyLockClause(updated, "zero telemetry")).toBe(updated);
  });

  it("builds a combined compressed prompt and minimal repo context bundle", () => {
    const chips = computeRequirementLocks(
      {
        objectives: ["Optimize prompt compression"],
        requirements: [],
        constraints: ["Local-only mode"],
        exclusions: [],
        decisions: [],
        acceptance_criteria: [],
        preserved_literals: [],
      },
      "Optimize prompt compression under Local-only mode.",
    );
    const md = buildPromptContextBundle(
      "Optimize prompt compression under Local-only mode.",
      {
        query: "prompt optimization",
        token_budget: 1500,
        total_estimated_tokens: 420,
        raw_workspace_tokens_estimate: 1400,
        reduction_vs_raw_pct: 70,
        deduplicated_count: 2,
        stale_files_reloaded: [],
        chunks: [
          {
            rel_path: "crates/tp-core/src/prompt.rs",
            symbol_name: "optimize_prompt",
            start_line: 12,
            end_line: 48,
            snippet: "pub fn optimize_prompt() {}",
            score: 0.95,
            source_kind: "ast+semantic",
            freshness: "fresh",
            estimated_tokens: 42,
          },
        ],
      },
      chips,
    );
    expect(md).toContain("## Compressed Task Prompt");
    expect(md).toContain("## Mandatory Constraints");
    expect(md).toContain("980 raw tok avoided / -70%");
    expect(md).toContain("crates/tp-core/src/prompt.rs:12-48");
  });

  it("matches impacted files, candidate symbols, and requirements on the graph overlay", () => {
    const nodes: RawGraphNode[] = [
      { id: "file:a", label: "intel.rs", kind: "file", rel_path: "crates/tp-core/src/intel.rs", is_test: false },
      { id: "sym:1", label: "impact_analysis", kind: "symbol:fn", rel_path: "crates/tp-core/src/intel.rs", is_test: false },
      { id: "sym:2", label: "other_fn", kind: "symbol:fn", rel_path: "crates/tp-core/src/intel.rs", is_test: false },
      { id: "req:tp07", label: "TP-07", kind: "requirement", rel_path: "REQUIREMENT_TRACEABILITY.md", is_test: false },
      { id: "file:b", label: "unrelated.ts", kind: "file", rel_path: "src/unrelated.ts", is_test: false },
    ];
    const ids = matchOverlayNodes(nodes, {
      relPaths: ["crates\\tp-core\\src\\intel.rs"],
      symbolNames: ["impact_analysis"],
      requirementIds: ["TP-07"],
    });
    expect(ids.has("file:a")).toBe(true);
    expect(ids.has("sym:1")).toBe(true);
    expect(ids.has("sym:2")).toBe(false);
    expect(ids.has("req:tp07")).toBe(true);
    expect(ids.has("file:b")).toBe(false);
  });
});
