<script lang="ts">
  import type { WebviewBridge } from "../lib/bridge";

  interface Props {
    bridge: WebviewBridge;
    capturedPrompt?: string;
    captureSource?: string;
    onError: (msg: string | null) => void;
    onAnalyticsChanged?: () => void;
  }

  interface ExtractedSpec {
    objectives: string[];
    requirements: string[];
    constraints: string[];
    exclusions: string[];
    decisions: string[];
    acceptance_criteria: string[];
    preserved_literals: string[];
  }

  interface OptimizeResult {
    audit_id: number | null;
    mode: string;
    model: string;
    encoding: string;
    measurement_kind: string;
    original_prompt: string;
    optimized_prompt: string;
    original_tokens: number;
    optimized_tokens: number;
    saved_tokens: number;
    savings_pct: number;
    fallback_applied: boolean;
    extracted: ExtractedSpec;
    retention: {
      passed: boolean;
      retention_score: number;
      missing_items: string[];
      warnings: string[];
    };
  }

  interface AuditRow {
    id: number;
    mode: string;
    model: string;
    orig_tokens: number;
    opt_tokens: number;
    saved_tokens: number;
    savings_pct: number;
    approved: boolean;
    opt_prompt: string;
    created_at: string;
  }

  let {
    bridge,
    capturedPrompt = "",
    captureSource = "Manual",
    onError,
    onAnalyticsChanged,
  }: Props = $props();

  let originalPrompt = $state("");
  let editedOptimized = $state("");
  let mode = $state<"conservative" | "balanced" | "aggressive">("balanced");
  let model = $state("gpt-4o");
  let busy = $state(false);
  let result = $state<OptimizeResult | null>(null);
  let audits = $state<AuditRow[]>([]);
  let approvedMsg = $state<string | null>(null);

  $effect(() => {
    if (capturedPrompt) {
      originalPrompt = capturedPrompt;
    }
  });

  async function loadAudits(): Promise<void> {
    if (!bridge.isConnectedToHost) return;
    try {
      const res = await bridge.call<{ entries: AuditRow[] }>("prompt.audit.list", { limit: 15 });
      audits = res.entries ?? [];
    } catch {
      // Surface only explicit action errors
    }
  }

  async function runOptimize(): Promise<void> {
    if (!originalPrompt.trim()) return;
    busy = true;
    approvedMsg = null;
    onError(null);
    try {
      const res = await bridge.call<OptimizeResult>("prompt.optimize", {
        prompt: originalPrompt,
        mode,
        model,
        record_audit: true,
      });
      result = res;
      editedOptimized = res.optimized_prompt;
      await loadAudits();
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
    }
  }

  async function approveAndCopy(): Promise<void> {
    if (!result || result.audit_id === null) return;
    busy = true;
    onError(null);
    try {
      await bridge.call("prompt.audit.approve", {
        id: result.audit_id,
        edited_prompt: editedOptimized,
        model,
      });
      await bridge.call("analytics.record", {
        task_id: `prompt-${result.audit_id}`,
        model,
        measurement_type: "estimated_local",
        orig_tokens: result.original_tokens,
        opt_tokens: result.optimized_tokens,
        avoided_context_tokens: 0,
      });
      bridge.copyToClipboard(editedOptimized);
      approvedMsg = `Approved audit #${result.audit_id} and copied optimized prompt to clipboard.`;
      await loadAudits();
      onAnalyticsChanged?.();
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
    }
  }
</script>

<section class="pw-root">
  <header class="pw-bar">
    <div>
      <h2>Prompt Optimization Workbench</h2>
      <span class="pw-pill">Source: {captureSource}</span>
    </div>
    <div class="pw-controls">
      <select bind:value={mode} aria-label="Compression mode">
        <option value="conservative">Conservative</option>
        <option value="balanced">Balanced</option>
        <option value="aggressive">Aggressive</option>
      </select>
      <select bind:value={model} aria-label="Target model tokenizer">
        <option value="gpt-4o">gpt-4o (o200k_base)</option>
        <option value="gpt-4">gpt-4 (cl100k_base)</option>
        <option value="claude-sonnet">claude-sonnet (calibrated)</option>
        <option value="gemini-pro">gemini-pro (calibrated)</option>
      </select>
      <button type="button" class="pw-primary" onclick={runOptimize} disabled={busy || !originalPrompt.trim()}>
        {busy ? "Optimizing..." : "Optimize Prompt"}
      </button>
    </div>
  </header>

  <div class="pw-diff">
    <div class="pw-pane">
      <div class="pw-pane-hdr">
        <strong>Original Prompt</strong>
        <span>{result ? `${result.original_tokens} tok` : "—"}</span>
      </div>
      <textarea
        bind:value={originalPrompt}
        rows="9"
        placeholder="Paste prompt or run 'TokenPilot: Capture Editor Selection / Clipboard'..."
      ></textarea>
    </div>

    <div class="pw-pane">
      <div class="pw-pane-hdr">
        <strong>Optimized (Editable)</strong>
        <span>
          {#if result}
            {result.optimized_tokens} tok · -{result.saved_tokens} ({result.savings_pct}%) · {result.encoding} [{result.measurement_kind}]
          {:else}
            —
          {/if}
        </span>
      </div>
      <textarea
        bind:value={editedOptimized}
        rows="9"
        placeholder="Optimized prompt appears side-by-side after analysis..."
      ></textarea>
    </div>
  </div>

  {#if result}
    <div class="pw-retention">
      <div class="pw-pane-hdr">
        <strong>
          Retention Check: {result.retention.passed ? "PASSED" : "FALLBACK"} ({Math.round(result.retention.retention_score * 100)}%)
          {result.fallback_applied ? " · Safe Fallback Applied" : ""}
        </strong>
        <button type="button" class="pw-primary" onclick={approveAndCopy} disabled={busy || result.audit_id === null}>
          Approve &amp; Copy
        </button>
      </div>
      {#if result.retention.warnings.length > 0}
        <p class="pw-warn">{result.retention.warnings.join(" ")}</p>
      {/if}
      {#if approvedMsg}
        <p class="pw-ok">{approvedMsg}</p>
      {/if}
      <div class="pw-chips">
        <span>Exclusions: {result.extracted.exclusions.length}</span>
        <span>Constraints: {result.extracted.constraints.length}</span>
        <span>Acceptance: {result.extracted.acceptance_criteria.length}</span>
        <span>Decisions: {result.extracted.decisions.length}</span>
        <span>Preserved Literals: {result.extracted.preserved_literals.length}</span>
      </div>
    </div>
  {/if}

  <div class="pw-audit">
    <div class="pw-pane-hdr">
      <strong>Audit History ({audits.length})</strong>
      <button type="button" onclick={loadAudits}>Refresh History</button>
    </div>
    {#if audits.length > 0}
      <ul class="pw-audit-list">
        {#each audits as a}
          <li>
            <span>#{a.id} [{a.mode}] {a.orig_tokens}→{a.opt_tokens}t (-{a.savings_pct}%)</span>
            <span class="pw-pill">{a.approved ? "Approved" : "Pending"}</span>
          </li>
        {/each}
      </ul>
    {/if}
  </div>
</section>

<style>
  .pw-root { padding: 16px; display: flex; flex-direction: column; gap: 14px; }
  .pw-bar, .pw-controls, .pw-pane-hdr, .pw-chips { display: flex; justify-content: space-between; align-items: center; gap: 10px; flex-wrap: wrap; }
  .pw-diff { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 12px; }
  .pw-pane, .pw-retention, .pw-audit { background: #0e131f; border: 1px solid #232d42; border-radius: 8px; padding: 12px; display: flex; flex-direction: column; gap: 8px; }
  textarea, select { background: #151c2c; color: #e2e8f0; border: 1px solid #232d42; border-radius: 6px; padding: 8px; font-family: monospace; }
  button { background: #151c2c; color: #cbd5e1; border: 1px solid #232d42; border-radius: 6px; padding: 6px 10px; cursor: pointer; }
  .pw-primary { border-color: #22d3ee; color: #22d3ee; }
  .pw-pill { font-size: 12px; padding: 2px 8px; border-radius: 999px; background: #151c2c; border: 1px solid #232d42; }
  .pw-warn { color: #f59e0b; font-size: 12px; margin: 0; }
  .pw-ok { color: #10b981; font-size: 12px; margin: 0; }
  .pw-chips span { font-size: 12px; color: #94a3b8; background: #151c2c; padding: 3px 8px; border-radius: 6px; }
  .pw-audit-list { list-style: none; padding: 0; margin: 0; display: grid; gap: 6px; font-size: 12px; }
  .pw-audit-list li { display: flex; justify-content: space-between; border-bottom: 1px solid #1b2437; padding-bottom: 4px; }
</style>
