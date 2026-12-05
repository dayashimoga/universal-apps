import { describe, expect, it } from "vitest";
import { buildUsageChartBars, computeSavingsDonut, type AnalyticsSummaryShape } from "../src/lib/analyticsCharts";

describe("analytics charts helpers", () => {
  it("computes chronological bar heights and flags measured vs estimated events", () => {
    const { columns, maxTokens } = buildUsageChartBars([
      {
        id: 2,
        task_id: "ollama-1",
        model: "qwen2.5-coder:7b",
        measurement_type: "measured_provider",
        orig_tokens: 400,
        opt_tokens: 180,
        saved_tokens: 220,
        avoided_context_tokens: 300,
        provider_input_tokens: 180,
        provider_output_tokens: 70,
        cost_usd: 0,
        created_at: "2026-12-05T10:00:00Z",
      },
      {
        id: 1,
        task_id: "prompt-1",
        model: "gpt-4o",
        measurement_type: "estimated_local",
        orig_tokens: 500,
        opt_tokens: 250,
        saved_tokens: 250,
        avoided_context_tokens: 0,
        provider_input_tokens: 0,
        provider_output_tokens: 0,
        cost_usd: 0,
        created_at: "2026-12-05T09:59:00Z",
      },
    ]);

    expect(maxTokens).toBe(700);
    expect(columns.map((c) => c.label)).toEqual(["#1", "#2"]);
    expect(columns[0].isMeasured).toBe(false);
    expect(columns[1].isMeasured).toBe(true);
    expect(columns[1].sentTokens).toBe(250);
    expect(columns[1].savedTokens).toBe(520);
  });

  it("computes proportional SVG donut slices and empty fallback", () => {
    const emptySummary: AnalyticsSummaryShape = {
      total_events: 0,
      total_original_tokens: 0,
      total_optimized_tokens: 0,
      estimated_saved_tokens: 0,
      repeated_context_avoided: 0,
      measured_provider_input_tokens: 0,
      measured_provider_output_tokens: 0,
      total_cost_usd: 0,
      privacy: { local_only: true, daily_token_budget: 100000, allow_external_upload: false },
      budget_used_tokens: 0,
      budget_remaining_tokens: 100000,
      budget_exceeded: false,
      by_model: [],
    };
    const emptySlices = computeSavingsDonut(emptySummary);
    expect(emptySlices).toHaveLength(1);
    expect(emptySlices[0].label).toBe("No usage yet");

    const populated = computeSavingsDonut({
      ...emptySummary,
      total_events: 2,
      estimated_saved_tokens: 300,
      repeated_context_avoided: 400,
      total_optimized_tokens: 200,
      measured_provider_input_tokens: 60,
      measured_provider_output_tokens: 40,
    });
    expect(populated).toHaveLength(4);
    expect(populated.reduce((a, b) => a + b.pct, 0)).toBeCloseTo(100, 0);
  });
});
