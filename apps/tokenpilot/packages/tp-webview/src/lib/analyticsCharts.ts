export interface UsageEventItem {
  id: number;
  task_id: string;
  model: string;
  measurement_type: string;
  orig_tokens: number;
  opt_tokens: number;
  saved_tokens: number;
  avoided_context_tokens: number;
  provider_input_tokens: number;
  provider_output_tokens: number;
  cost_usd: number;
  created_at: string;
}

export interface AnalyticsSummaryShape {
  total_events: number;
  total_original_tokens: number;
  total_optimized_tokens: number;
  estimated_saved_tokens: number;
  repeated_context_avoided: number;
  measured_provider_input_tokens: number;
  measured_provider_output_tokens: number;
  total_cost_usd: number;
  privacy: {
    local_only: boolean;
    daily_token_budget: number;
    allow_external_upload: boolean;
  };
  budget_used_tokens: number;
  budget_remaining_tokens: number;
  budget_exceeded: boolean;
  by_model: Array<{
    model: string;
    events: number;
    estimated_saved_tokens: number;
    measured_provider_tokens: number;
    cost_usd: number;
  }>;
  recent_events?: UsageEventItem[];
}

export interface ChartBarColumn {
  x: number;
  width: number;
  label: string;
  model: string;
  isMeasured: boolean;
  origHeight: number;
  sentHeight: number;
  savedHeight: number;
  origTokens: number;
  sentTokens: number;
  savedTokens: number;
}

export interface DonutSlice {
  label: string;
  value: number;
  pct: number;
  color: string;
  dashArray: string;
  dashOffset: number;
}

/**
 * Compute grouped SVG column geometry comparing Original vs Sent vs Saved/Avoided tokens.
 */
export function buildUsageChartBars(
  events: UsageEventItem[] | undefined,
  chartWidth = 580,
  chartHeight = 160,
): { columns: ChartBarColumn[]; maxTokens: number } {
  const slice = [...(events ?? [])].slice(0, 10).reverse();
  if (slice.length === 0) {
    return { columns: [], maxTokens: 0 };
  }
  const maxTokens = Math.max(
    1,
    ...slice.map((ev) =>
      Math.max(
        ev.orig_tokens + ev.avoided_context_tokens,
        ev.opt_tokens,
        ev.provider_input_tokens + ev.provider_output_tokens,
      ),
    ),
  );
  const slotW = chartWidth / slice.length;
  const colW = Math.max(18, Math.min(44, slotW * 0.68));
  const usableH = Math.max(40, chartHeight - 28);

  const columns: ChartBarColumn[] = slice.map((ev, idx) => {
    const isMeasured = ev.measurement_type === "measured_provider";
    const totalBase = Math.max(ev.orig_tokens, ev.opt_tokens);
    const totalSaved = ev.saved_tokens + ev.avoided_context_tokens;
    const sent = isMeasured ? ev.provider_input_tokens + ev.provider_output_tokens : ev.opt_tokens;
    const x = idx * slotW + (slotW - colW) / 2;
    return {
      x,
      width: colW,
      label: `#${ev.id}`,
      model: ev.model,
      isMeasured,
      origHeight: Math.max(3, Math.round((totalBase / maxTokens) * usableH)),
      sentHeight: Math.max(2, Math.round((sent / maxTokens) * usableH)),
      savedHeight: totalSaved > 0 ? Math.max(3, Math.round((totalSaved / maxTokens) * usableH)) : 0,
      origTokens: totalBase,
      sentTokens: sent,
      savedTokens: totalSaved,
    };
  });

  return { columns, maxTokens };
}

/**
 * Compute SVG donut stroke-dasharray arcs across Estimated Saved, Avoided Context, Sent, and Measured.
 */
export function computeSavingsDonut(summary: AnalyticsSummaryShape, radius = 44): DonutSlice[] {
  const circumference = 2 * Math.PI * radius;
  const measured = summary.measured_provider_input_tokens + summary.measured_provider_output_tokens;
  const raw = [
    { label: "Prompt Saved (Est.)", value: summary.estimated_saved_tokens, color: "#10B981" },
    { label: "Context Avoided", value: summary.repeated_context_avoided, color: "#22D3EE" },
    { label: "Optimized Sent", value: summary.total_optimized_tokens, color: "#38BDF8" },
    { label: "Measured API", value: measured, color: "#A855F7" },
  ];
  const total = raw.reduce((acc, s) => acc + s.value, 0);
  if (total <= 0) {
    return [
      {
        label: "No usage yet",
        value: 0,
        pct: 0,
        color: "#1E293B",
        dashArray: `${circumference} ${circumference}`,
        dashOffset: 0,
      },
    ];
  }

  let cumulative = 0;
  return raw
    .filter((item) => item.value > 0)
    .map((item) => {
      const frac = item.value / total;
      const len = frac * circumference;
      const offset = -cumulative;
      cumulative += len;
      return {
        label: item.label,
        value: item.value,
        pct: Math.round(frac * 1000) / 10,
        color: item.color,
        dashArray: `${len.toFixed(2)} ${circumference.toFixed(2)}`,
        dashOffset: Number(offset.toFixed(2)),
      };
    });
}
