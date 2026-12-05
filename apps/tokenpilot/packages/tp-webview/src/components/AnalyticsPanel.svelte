<script lang="ts">
  import { onMount } from "svelte";
  import {
    buildUsageChartBars,
    computeSavingsDonut,
    type AnalyticsSummaryShape,
  } from "../lib/analyticsCharts";
  import type { WebviewBridge } from "../lib/bridge";

  interface Props {
    bridge: WebviewBridge;
    onError: (msg: string | null) => void;
    onPrivacyChanged?: (localOnly: boolean) => void;
  }

  interface OllamaProbeResult {
    available: boolean;
    endpoint: string;
    models: string[];
    error?: string | null;
  }

  interface ProviderExecResult {
    provider: string;
    model: string;
    endpoint: string;
    is_local_loopback: boolean;
    measurement_type: string;
    response_text: string;
    provider_input_tokens: number;
    provider_output_tokens: number;
    measured_total_tokens: number;
    cost_usd: number;
    redactions_applied: number;
    usage_event_id: number;
  }

  let { bridge, onError, onPrivacyChanged }: Props = $props();

  let summary = $state<AnalyticsSummaryShape | null>(null);
  let localOnly = $state(true);
  let allowUpload = $state(false);
  let budgetLimit = $state(100000);
  let redactSample = $state("");
  let redactResult = $state<{ redacted_text: string; redactions_count: number; rule_hits: string[] } | null>(null);

  let providerKind = $state<"ollama" | "openai_compatible" | "anthropic">("ollama");
  let providerEndpoint = $state("http://127.0.0.1:11434/api/generate");
  let providerModel = $state("qwen2.5-coder:7b");
  let providerApiKey = $state("");
  let providerPrompt = $state("Summarize optimization priorities in 3 bullet points.");
  let providerRedact = $state(true);
  let ollamaProbe = $state<OllamaProbeResult | null>(null);
  let providerResult = $state<ProviderExecResult | null>(null);
  let providerBusy = $state(false);

  const chartData = $derived(buildUsageChartBars(summary?.recent_events, 580, 165));
  const donutSlices = $derived(summary ? computeSavingsDonut(summary, 42) : []);
  const budgetPct = $derived(
    summary && summary.privacy.daily_token_budget > 0
      ? Math.min(100, Math.round((summary.budget_used_tokens / summary.privacy.daily_token_budget) * 100))
      : 0,
  );

  export async function loadSummary(): Promise<void> {
    if (!bridge.isConnectedToHost) return;
    try {
      const s = await bridge.call<AnalyticsSummaryShape>("analytics.summary", { limit: 20 });
      summary = s;
      localOnly = s.privacy.local_only;
      allowUpload = s.privacy.allow_external_upload;
      budgetLimit = s.privacy.daily_token_budget;
      onPrivacyChanged?.(s.privacy.local_only);
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    }
  }

  function handleProviderChange(): void {
    if (providerKind === "ollama") {
      providerEndpoint = "http://127.0.0.1:11434/api/generate";
      providerModel = ollamaProbe?.models[0] ?? "qwen2.5-coder:7b";
    } else if (providerKind === "anthropic") {
      providerEndpoint = "https://api.anthropic.com/v1/messages";
      providerModel = "claude-3-7-sonnet-latest";
    } else {
      providerEndpoint = "https://api.openai.com/v1/chat/completions";
      providerModel = "gpt-4o-mini";
    }
  }

  async function probeLocalOllama(): Promise<void> {
    onError(null);
    try {
      const res = await bridge.call<OllamaProbeResult>("provider.models", {
        endpoint: providerEndpoint,
      });
      ollamaProbe = res;
      if (res.models.length > 0) {
        providerModel = res.models[0];
      }
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    }
  }

  async function executeMeasuredProvider(): Promise<void> {
    if (!providerPrompt.trim() || !providerModel.trim()) return;
    providerBusy = true;
    onError(null);
    try {
      const res = await bridge.call<ProviderExecResult>("provider.execute", {
        provider: providerKind,
        endpoint: providerEndpoint.trim(),
        model: providerModel.trim(),
        prompt: providerPrompt,
        api_key: providerApiKey.trim() || undefined,
        redact_secrets: providerRedact,
        task_id: `ui-${providerKind}`,
      });
      providerResult = res;
      await loadSummary();
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      providerBusy = false;
    }
  }

  async function savePrivacy(): Promise<void> {
    onError(null);
    try {
      const updated = await bridge.call<{ local_only: boolean; allow_external_upload: boolean; daily_token_budget: number }>(
        "privacy.set",
        {
          local_only: localOnly,
          allow_external_upload: !localOnly && allowUpload,
          daily_token_budget: Number(budgetLimit),
        },
      );
      localOnly = updated.local_only;
      allowUpload = updated.allow_external_upload;
      onPrivacyChanged?.(updated.local_only);
      await loadSummary();
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    }
  }

  async function previewRedaction(): Promise<void> {
    if (!redactSample.trim()) return;
    try {
      redactResult = await bridge.call("privacy.redact", { text: redactSample });
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    }
  }

  onMount(() => {
    void loadSummary();
  });
</script>

<section class="ap-root">
  <header class="ap-hdr">
    <div>
      <h2>Token Analytics, Budget &amp; Privacy Controls</h2>
      <span class="ap-sub">Strict separation between Estimated Local BPE vs. Measured Provider API telemetry</span>
    </div>
    <button type="button" onclick={loadSummary}>Refresh Metrics</button>
  </header>

  {#if summary}
    <div class="ap-kpis">
      <article class="ap-card">
        <span class="ap-lbl">Estimated Prompt Savings</span>
        <strong>{summary.estimated_saved_tokens} tok</strong>
        <span class="ap-sub">Calculated via local BPE tokenizer</span>
      </article>
      <article class="ap-card">
        <span class="ap-lbl">Repeated Context Avoided</span>
        <strong>{summary.repeated_context_avoided} tok</strong>
        <span class="ap-sub">Unchanged verified files skipped</span>
      </article>
      <article class="ap-card">
        <span class="ap-lbl">Measured Provider Tokens</span>
        <strong class="ap-purple">{summary.measured_provider_input_tokens + summary.measured_provider_output_tokens} tok</strong>
        <span class="ap-sub">API-reported only · ${summary.total_cost_usd.toFixed(4)}</span>
      </article>
      <article class="ap-card">
        <span class="ap-lbl">Daily Budget Remaining</span>
        <strong class:err={summary.budget_exceeded}>{summary.budget_remaining_tokens} tok</strong>
        <div class="ap-budget-bar" title={`${budgetPct}% used`}>
          <div class="ap-budget-fill" class:err={summary.budget_exceeded} style={`width: ${budgetPct}%`}></div>
        </div>
        <span class="ap-sub">Used {summary.budget_used_tokens} / {summary.privacy.daily_token_budget} ({budgetPct}%)</span>
      </article>
    </div>

    <div class="ap-charts">
      <article class="ap-card ap-chart-wide">
        <div class="ap-hdr">
          <h3>Recent Events: Original vs. Sent vs. Saved (SVG)</h3>
          <span class="ap-sub">Last {chartData.columns.length} events · Max {chartData.maxTokens} tok</span>
        </div>
        {#if chartData.columns.length === 0}
          <p class="ap-sub">Optimize prompts or run a local Ollama / provider call to populate event history.</p>
        {:else}
          <svg viewBox="0 0 580 182" class="ap-svg" role="img" aria-label="Token usage bar chart">
            <line x1="0" y1="150" x2="580" y2="150" stroke="#232d42" stroke-width="1" />
            {#each chartData.columns as col}
              {@const third = Math.max(4, (col.width - 4) / 3)}
              <rect
                x={col.x}
                y={150 - col.origHeight}
                width={third}
                height={col.origHeight}
                rx="2"
                fill="#475569"
              >
                <title>{col.label} Baseline: {col.origTokens} tok</title>
              </rect>
              <rect
                x={col.x + third + 2}
                y={150 - col.sentHeight}
                width={third}
                height={col.sentHeight}
                rx="2"
                fill={col.isMeasured ? "#A855F7" : "#22D3EE"}
              >
                <title>{col.label} ({col.isMeasured ? "Measured" : "Optimized"}): {col.sentTokens} tok</title>
              </rect>
              {#if col.savedHeight > 0}
                <rect
                  x={col.x + (third + 2) * 2}
                  y={150 - col.savedHeight}
                  width={third}
                  height={col.savedHeight}
                  rx="2"
                  fill="#10B981"
                >
                  <title>{col.label} Saved/Avoided: {col.savedTokens} tok</title>
                </rect>
              {/if}
              <text
                x={col.x + col.width / 2}
                y="168"
                text-anchor="middle"
                fill="#94a3b8"
                font-size="10"
                font-family="monospace"
              >
                {col.label}
              </text>
            {/each}
          </svg>
          <div class="ap-legend">
            <span><i class="lg-orig"></i> Original</span>
            <span><i class="lg-sent"></i> Optimized Sent</span>
            <span><i class="lg-saved"></i> Saved / Avoided</span>
            <span><i class="lg-meas"></i> Measured API</span>
          </div>
        {/if}
      </article>

      <article class="ap-card">
        <h3>Telemetry Distribution</h3>
        <div class="ap-donut-wrap">
          <svg viewBox="0 0 110 110" class="ap-donut-svg" role="img" aria-label="Telemetry distribution donut">
            <g transform="rotate(-90 55 55)">
              {#each donutSlices as sl}
                <circle
                  cx="55"
                  cy="55"
                  r="42"
                  fill="transparent"
                  stroke={sl.color}
                  stroke-width="14"
                  stroke-dasharray={sl.dashArray}
                  stroke-dashoffset={sl.dashOffset}
                />
              {/each}
            </g>
            <text x="55" y="53" text-anchor="middle" fill="#f8fafc" font-size="13" font-weight="700">
              {summary.total_events}
            </text>
            <text x="55" y="66" text-anchor="middle" fill="#94a3b8" font-size="9">
              events
            </text>
          </svg>
          <ul class="ap-slice-list">
            {#each donutSlices as sl}
              <li>
                <span class="ap-dot-sm" style={`background:${sl.color}`}></span>
                <span>{sl.label}</span>
                <strong>{sl.value} ({sl.pct}%)</strong>
              </li>
            {/each}
          </ul>
        </div>
      </article>
    </div>
  {:else}
    <p class="ap-sub">Connect to the local TokenPilot daemon or IDE host to inspect persisted SQLite usage telemetry.</p>
  {/if}

  <div class="ap-grid">
    <div class="ap-card">
      <div class="ap-hdr">
        <h3>Opt-In Provider Bridge (Measured Tokens)</h3>
        <button type="button" onclick={probeLocalOllama} disabled={!bridge.isConnectedToHost}>
          Probe Local Ollama
        </button>
      </div>
      {#if ollamaProbe}
        <p class="ap-sub">
          {ollamaProbe.available
            ? `Ollama online (${ollamaProbe.models.length} models: ${ollamaProbe.models.join(", ") || "none"})`
            : `Ollama offline at ${ollamaProbe.endpoint}`}
        </p>
      {/if}
      <label>
        Provider
        <select bind:value={providerKind} onchange={handleProviderChange}>
          <option value="ollama">Ollama Local (Loopback allowed under Local-Only)</option>
          <option value="openai_compatible">OpenAI / OpenAI-Compatible</option>
          <option value="anthropic">Anthropic Messages API</option>
        </select>
      </label>
      <label>
        Endpoint URL
        <input type="text" bind:value={providerEndpoint} />
      </label>
      <label>
        Model ID
        <input type="text" bind:value={providerModel} />
      </label>
      {#if providerKind !== "ollama"}
        <label>
          API Key (transient, never stored)
          <input type="password" bind:value={providerApiKey} placeholder="sk-..." />
        </label>
      {/if}
      <label>
        Prompt
        <textarea bind:value={providerPrompt} rows="3"></textarea>
      </label>
      <label class="ap-inline">
        <input type="checkbox" bind:checked={providerRedact} />
        Redact API tokens &amp; PEM keys before dispatch
      </label>
      <button
        type="button"
        class="ap-primary"
        onclick={executeMeasuredProvider}
        disabled={providerBusy || !bridge.isConnectedToHost}
      >
        {providerBusy ? "Executing..." : "Run & Record Measured Tokens"}
      </button>
      {#if providerResult}
        <p class="ap-ok">
          Recorded #{providerResult.usage_event_id} [{providerResult.measurement_type}]: {providerResult.provider_input_tokens} in + {providerResult.provider_output_tokens} out = {providerResult.measured_total_tokens} tok (${providerResult.cost_usd.toFixed(6)}) · Redactions: {providerResult.redactions_applied}
        </p>
        <pre>{providerResult.response_text}</pre>
      {/if}
    </div>

    <div class="ap-card">
      <h3>Privacy &amp; Budget Policy</h3>
      <label class="ap-inline"><input type="checkbox" bind:checked={localOnly} /> Enforce Local-Only Mode (Blocks non-loopback uploads)</label>
      <label class="ap-inline">
        <input type="checkbox" bind:checked={allowUpload} disabled={localOnly} />
        Allow Explicit Authorized Remote API Calls
      </label>
      <label>
        Daily Token Budget Ceiling:
        <input type="number" min="100" step="1000" bind:value={budgetLimit} />
      </label>
      <button type="button" class="ap-primary" onclick={savePrivacy}>Save Policy</button>

      <h3 class="ap-subhdr">Pre-Upload Secret Redaction Check</h3>
      <textarea bind:value={redactSample} rows="3" placeholder="Paste snippet to verify secret redaction..."></textarea>
      <button type="button" onclick={previewRedaction}>Run Redactor</button>
      {#if redactResult}
        <p class="ap-sub">Redactions: {redactResult.redactions_count} ({redactResult.rule_hits.join(", ") || "none"})</p>
        <pre>{redactResult.redacted_text}</pre>
      {/if}
    </div>
  </div>
</section>

<style>
  .ap-root { padding: 16px; display: flex; flex-direction: column; gap: 14px; }
  .ap-hdr { display: flex; justify-content: space-between; align-items: center; gap: 10px; flex-wrap: wrap; }
  .ap-kpis, .ap-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 12px; }
  .ap-charts { display: grid; grid-template-columns: 2fr 1fr; gap: 12px; }
  .ap-card { background: #0e131f; border: 1px solid #232d42; border-radius: 8px; padding: 14px; display: flex; flex-direction: column; gap: 8px; }
  .ap-card h3 { margin: 0; font-size: 14px; color: #f8fafc; }
  .ap-subhdr { margin-top: 10px; padding-top: 10px; border-top: 1px solid #1e293b; }
  .ap-lbl, .ap-sub { font-size: 12px; color: #94a3b8; }
  label { display: flex; flex-direction: column; gap: 4px; font-size: 12px; color: #cbd5e1; }
  label.ap-inline { flex-direction: row; align-items: center; gap: 8px; }
  strong { font-size: 20px; font-variant-numeric: tabular-nums; color: #22d3ee; }
  strong.ap-purple { color: #a855f7; }
  strong.err { color: #f43f5e; }
  .ap-ok { font-size: 12px; color: #10b981; margin: 0; }
  .ap-budget-bar { width: 100%; height: 6px; border-radius: 999px; background: #1e293b; overflow: hidden; }
  .ap-budget-fill { height: 100%; background: #10b981; border-radius: 999px; }
  .ap-budget-fill.err { background: #f43f5e; }
  .ap-svg { width: 100%; height: auto; background: #070b14; border-radius: 6px; padding: 6px; }
  .ap-legend { display: flex; gap: 12px; flex-wrap: wrap; font-size: 11px; color: #94a3b8; }
  .ap-legend i, .ap-dot-sm { display: inline-block; width: 9px; height: 9px; border-radius: 2px; margin-right: 4px; }
  .lg-orig { background: #475569; }
  .lg-sent { background: #22d3ee; }
  .lg-saved { background: #10b981; }
  .lg-meas { background: #a855f7; }
  .ap-donut-wrap { display: flex; align-items: center; gap: 14px; flex-wrap: wrap; }
  .ap-donut-svg { width: 110px; height: 110px; flex-shrink: 0; }
  .ap-slice-list { list-style: none; padding: 0; margin: 0; flex: 1; display: grid; gap: 6px; font-size: 11px; }
  .ap-slice-list li { display: flex; align-items: center; justify-content: space-between; gap: 6px; }
  .ap-slice-list strong { font-size: 12px; color: #e2e8f0; }
  input[type="number"], input[type="text"], input[type="password"], select, textarea {
    background: #151c2c; color: #e2e8f0; border: 1px solid #232d42; border-radius: 6px; padding: 6px 8px;
  }
  button { background: #151c2c; color: #cbd5e1; border: 1px solid #232d42; border-radius: 6px; padding: 6px 10px; cursor: pointer; align-self: flex-start; }
  .ap-primary { border-color: #22d3ee; color: #22d3ee; }
  pre { background: #07090f; padding: 8px; border-radius: 6px; font-size: 11px; overflow: auto; max-height: 150px; margin: 0; }
  @media (max-width: 820px) { .ap-charts { grid-template-columns: 1fr; } }
</style>
