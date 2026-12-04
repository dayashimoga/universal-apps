<script lang="ts">
  import { onMount } from "svelte";
  import type { WebviewBridge } from "../lib/bridge";

  interface Props {
    bridge: WebviewBridge;
    onError: (msg: string | null) => void;
    onPrivacyChanged?: (localOnly: boolean) => void;
  }

  interface AnalyticsSummary {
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
  }

  let { bridge, onError, onPrivacyChanged }: Props = $props();

  let summary = $state<AnalyticsSummary | null>(null);
  let localOnly = $state(true);
  let allowUpload = $state(false);
  let budgetLimit = $state(100000);
  let redactSample = $state("");
  let redactResult = $state<{ redacted_text: string; redactions_count: number; rule_hits: string[] } | null>(null);

  export async function loadSummary(): Promise<void> {
    if (!bridge.isConnectedToHost) return;
    try {
      const s = await bridge.call<AnalyticsSummary>("analytics.summary", { limit: 20 });
      summary = s;
      localOnly = s.privacy.local_only;
      allowUpload = s.privacy.allow_external_upload;
      budgetLimit = s.privacy.daily_token_budget;
      onPrivacyChanged?.(s.privacy.local_only);
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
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
    <h2>Token Analytics, Budget &amp; Privacy Controls</h2>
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
        <strong>{summary.measured_provider_input_tokens + summary.measured_provider_output_tokens} tok</strong>
        <span class="ap-sub">API-reported only · ${summary.total_cost_usd}</span>
      </article>
      <article class="ap-card">
        <span class="ap-lbl">Daily Budget Remaining</span>
        <strong class:err={summary.budget_exceeded}>{summary.budget_remaining_tokens} tok</strong>
        <span class="ap-sub">Used {summary.budget_used_tokens} / {summary.privacy.daily_token_budget}</span>
      </article>
    </div>
  {:else}
    <p class="ap-sub">Connect inside Antigravity / VS Code to inspect persisted SQLite usage telemetry.</p>
  {/if}

  <div class="ap-grid">
    <div class="ap-card">
      <h3>Privacy &amp; Budget Policy</h3>
      <label><input type="checkbox" bind:checked={localOnly} /> Enforce Local-Only Mode (Zero External Uploads)</label>
      <label>
        <input type="checkbox" bind:checked={allowUpload} disabled={localOnly} />
        Allow Explicit Authorized Remote API Calls
      </label>
      <label>
        Daily Token Budget Ceiling:
        <input type="number" min="100" step="1000" bind:value={budgetLimit} />
      </label>
      <button type="button" class="ap-primary" onclick={savePrivacy}>Save Policy</button>
    </div>

    <div class="ap-card">
      <h3>Pre-Upload Secret Redaction Check</h3>
      <textarea bind:value={redactSample} rows="4" placeholder="Paste snippet to verify secret redaction..."></textarea>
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
  .ap-hdr { display: flex; justify-content: space-between; align-items: center; }
  .ap-kpis, .ap-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 12px; }
  .ap-card { background: #0e131f; border: 1px solid #232d42; border-radius: 8px; padding: 14px; display: flex; flex-direction: column; gap: 8px; }
  .ap-lbl, .ap-sub { font-size: 12px; color: #94a3b8; }
  strong { font-size: 20px; font-variant-numeric: tabular-nums; color: #22d3ee; }
  strong.err { color: #f43f5e; }
  input[type="number"], textarea { background: #151c2c; color: #e2e8f0; border: 1px solid #232d42; border-radius: 6px; padding: 6px 8px; }
  button { background: #151c2c; color: #cbd5e1; border: 1px solid #232d42; border-radius: 6px; padding: 6px 10px; cursor: pointer; align-self: flex-start; }
  .ap-primary { border-color: #22d3ee; color: #22d3ee; }
  pre { background: #07090f; padding: 8px; border-radius: 6px; font-size: 11px; overflow: auto; }
</style>
