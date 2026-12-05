<script lang="ts">
  import type { WebviewBridge } from "../lib/bridge";
  import {
    applyLockClause,
    buildPromptContextBundle,
    computeRequirementLocks,
    computeWordDiff,
    estimateModelComparisons,
    profileFactorForModel,
    type ContextPackSummary,
    type ExtractedPromptSpec,
  } from "../lib/promptDiff";

  interface Props {
    bridge: WebviewBridge;
    capturedPrompt?: string;
    captureSource?: string;
    onError: (msg: string | null) => void;
    onAnalyticsChanged?: () => void;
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
    extracted: ExtractedPromptSpec;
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
  let model = $state<"gpt-4o" | "gpt-4" | "claude-sonnet" | "gemini-pro" | "ollama">("gpt-4o");
  let diffView = $state<"split" | "inline">("split");
  let repoQuery = $state("");
  let contextBudget = $state(1500);
  let pinInput = $state("");
  let customLocks = $state<string[]>([]);
  let showBundlePreview = $state(false);

  let busy = $state(false);
  let result = $state<OptimizeResult | null>(null);
  let contextPack = $state<ContextPackSummary | null>(null);
  let audits = $state<AuditRow[]>([]);
  let approvedMsg = $state<string | null>(null);

  $effect(() => {
    if (capturedPrompt) {
      originalPrompt = capturedPrompt;
    }
  });

  const liveOrigTokens = $derived(
    result ? result.original_tokens : Math.max(0, Math.round((originalPrompt.trim().split(/\s+/).filter(Boolean).length) * 1.3)),
  );
  const liveOptTokens = $derived(
    result
      ? editedOptimized === result.optimized_prompt
        ? result.optimized_tokens
        : Math.max(1, Math.round(editedOptimized.trim().split(/\s+/).filter(Boolean).length * 1.3))
      : 0,
  );
  const modelComparisons = $derived(
    estimateModelComparisons(
      liveOrigTokens,
      liveOptTokens || liveOrigTokens,
      profileFactorForModel(model),
    ),
  );
  const wordDiff = $derived(
    result ? computeWordDiff(originalPrompt, editedOptimized) : { segments: [], removedWords: 0, addedWords: 0, keptWords: 0 },
  );
  const lockChips = $derived(
    computeRequirementLocks(result?.extracted ?? null, editedOptimized, customLocks),
  );
  const missingLockCount = $derived(lockChips.filter((c) => !c.present).length);
  const avoidedContextTokens = $derived(
    contextPack
      ? Math.max(0, contextPack.raw_workspace_tokens_estimate - contextPack.total_estimated_tokens)
      : 0,
  );
  const combinedBundleText = $derived(
    buildPromptContextBundle(editedOptimized || originalPrompt, contextPack, lockChips),
  );

  async function loadAudits(): Promise<void> {
    if (!bridge.isConnectedToHost) return;
    try {
      const res = await bridge.call<{ entries: AuditRow[] }>("prompt.audit.list", { limit: 15 });
      audits = res.entries ?? [];
    } catch {
      // Surface only explicit action errors
    }
  }

  async function runOptimize(includeContextBundle = false): Promise<void> {
    if (!originalPrompt.trim()) return;
    busy = true;
    approvedMsg = null;
    onError(null);
    try {
      const optPromise = bridge.call<OptimizeResult>("prompt.optimize", {
        prompt: originalPrompt,
        mode,
        model,
        record_audit: true,
      });
      const res = await optPromise;
      result = res;
      editedOptimized = res.optimized_prompt;

      if (includeContextBundle) {
        const effectiveQuery =
          repoQuery.trim() ||
          res.extracted.objectives[0] ||
          originalPrompt.trim().slice(0, 140);
        repoQuery = effectiveQuery;
        contextPack = await bridge.call<ContextPackSummary>("context.pack", {
          query: effectiveQuery,
          token_budget: Math.max(300, Number(contextBudget) || 1500),
          include_neighbors: true,
        });
      }
      await loadAudits();
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
    }
  }

  async function runOllamaRewrite(): Promise<void> {
    if (!originalPrompt.trim() || !bridge.isConnectedToHost) return;
    busy = true;
    onError(null);
    approvedMsg = null;
    try {
      const modelsRes = await bridge.call<{ models?: Array<{ name?: string }> }>("provider.models");
      const firstModel = modelsRes.models?.[0]?.name ?? "qwen2.5-coder:7b";
      const rewriteInstruction = [
        "Rewrite the following rough engineering prompt to be clear, grammatical, concise, and structured as short actionable bullet points.",
        "Preserve every file path, identifier, number, and constraint verbatim. Output ONLY the rewritten prompt.",
        "",
        originalPrompt.trim(),
      ].join("\n");
      const res = await bridge.call<{ response_text?: string; total_tokens?: number }>("provider.execute", {
        provider: "ollama",
        model: firstModel,
        prompt: rewriteInstruction,
        redact_secrets: true,
      });
      if (res.response_text?.trim()) {
        editedOptimized = res.response_text.trim();
        approvedMsg = `Rewritten locally via Ollama (${firstModel}). Review and copy or bundle context below.`;
      }
      onAnalyticsChanged?.();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      onError(`Local Ollama rewrite unavailable (${msg}). Instant deterministic Optimize still works offline!`);
    } finally {
      busy = false;
    }
  }

  function addCustomLock(): void {
    const clean = pinInput.trim();
    if (!clean) return;
    if (!customLocks.includes(clean)) {
      customLocks = [...customLocks, clean];
    }
    if (editedOptimized && !editedOptimized.toLowerCase().includes(clean.toLowerCase())) {
      editedOptimized = applyLockClause(editedOptimized, clean);
    }
    pinInput = "";
  }

  function restoreMissingLock(clause: string): void {
    editedOptimized = applyLockClause(editedOptimized, clause);
  }

  async function approveAndCopy(copyBundle: boolean): Promise<void> {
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
        task_id: copyBundle ? `bundle-${result.audit_id}` : `prompt-${result.audit_id}`,
        model,
        measurement_type: "estimated_local",
        orig_tokens: result.original_tokens,
        opt_tokens: result.optimized_tokens,
        avoided_context_tokens: copyBundle ? avoidedContextTokens : 0,
      });
      const payload = copyBundle ? combinedBundleText : editedOptimized;
      bridge.copyToClipboard(payload);
      approvedMsg = copyBundle
        ? `Approved audit #${result.audit_id} and copied Prompt + Minimal Repo Context bundle (${avoidedContextTokens} raw context tokens avoided).`
        : `Approved audit #${result.audit_id} and copied optimized prompt to clipboard.`;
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
    <div class="pw-title-grp">
      <h2>Prompt Optimization &amp; Pre-Submit Workbench</h2>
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
        <option value="ollama">ollama (local proxy)</option>
      </select>
      <div class="pw-seg" role="group" aria-label="Diff view mode">
        <button type="button" class:active={diffView === "split"} onclick={() => (diffView = "split")}>
          Side-by-Side
        </button>
        <button type="button" class:active={diffView === "inline"} onclick={() => (diffView = "inline")}>
          Inline Diff
        </button>
      </div>
      <button type="button" onclick={() => runOptimize(false)} disabled={busy || !originalPrompt.trim()}>
        {busy ? "Working..." : "Optimize Prompt"}
      </button>
      <button
        type="button"
        onclick={runOllamaRewrite}
        disabled={busy || !originalPrompt.trim() || !bridge.isConnectedToHost}
        title="Optional: use local Ollama (127.0.0.1:11434) for full neural prose rephrasing"
      >
        AI Rewrite (Ollama)
      </button>
      <button
        type="button"
        class="pw-primary"
        onclick={() => runOptimize(true)}
        disabled={busy || !originalPrompt.trim()}
      >
        {busy ? "Bundling..." : "Optimize + Minimal Repo Context Pack"}
      </button>
    </div>
  </header>

  <div class="pw-ctx-options">
    <label class="pw-opt-field">
      <span>Repo Context Query</span>
      <input
        bind:value={repoQuery}
        placeholder="Auto-derived from objective, or enter file/symbol query..."
      />
    </label>
    <label class="pw-opt-budget">
      <span>Context Budget (tok)</span>
      <input type="number" min="300" max="8000" step="100" bind:value={contextBudget} />
    </label>
  </div>

  {#if diffView === "split" || !result}
    <div class="pw-diff">
      <div class="pw-pane">
        <div class="pw-pane-hdr">
          <strong>Original Prompt</strong>
          <span>{result ? `${result.original_tokens} tok` : `${liveOrigTokens} est. tok`}</span>
        </div>
        <textarea
          bind:value={originalPrompt}
          rows="9"
          placeholder="Paste verbose prompt or send a template from Development Intelligence..."
        ></textarea>
      </div>

      <div class="pw-pane">
        <div class="pw-pane-hdr">
          <strong>Optimized Prompt (Editable)</strong>
          <span>
            {#if result}
              {liveOptTokens} tok · -{Math.max(0, result.original_tokens - liveOptTokens)} ({result.savings_pct}%) · {result.encoding} [{result.measurement_kind}]
            {:else}
              —
            {/if}
          </span>
        </div>
        <textarea
          bind:value={editedOptimized}
          rows="9"
          placeholder="Compressed prompt appears side-by-side after optimization..."
        ></textarea>
      </div>
    </div>
  {:else}
    <div class="pw-pane">
      <div class="pw-pane-hdr">
        <strong>Word-Level Inline Diff</strong>
        <span class="pw-diff-stats">
          <span class="pw-stat-kept">{wordDiff.keptWords} kept</span>
          <span class="pw-stat-rem">-{wordDiff.removedWords} trimmed</span>
          <span class="pw-stat-add">+{wordDiff.addedWords} added</span>
        </span>
      </div>
      <div class="pw-inline-diff" aria-label="Word-level prompt diff">
        {#each wordDiff.segments as seg}
          {#if seg.kind === "same"}
            <span class="diff-same">{seg.text} </span>
          {:else if seg.kind === "removed"}
            <del class="diff-rem">{seg.text}</del>{' '}
          {:else}
            <ins class="diff-add">{seg.text}</ins>{' '}
          {/if}
        {/each}
      </div>
    </div>
  {/if}

  {#if liveOrigTokens > 0}
    <section class="pw-models" aria-label="Multi-Model Token and Cost Gauges">
      <div class="pw-pane-hdr">
        <strong>Multi-Model Token &amp; Cost Savings (Estimated)</strong>
        <span class="pw-muted">
          Based on {model} baseline · USD/1K runs saved vs unoptimized prompt
        </span>
      </div>
      <div class="pw-model-grid">
        {#each modelComparisons as m}
          {@const optRatio = m.origTokens > 0 ? Math.min(100, Math.round((m.optTokens / m.origTokens) * 100)) : 100}
          <div class="pw-model-card" class:selected={model === m.id}>
            <div class="pw-model-top">
              <strong>{m.label}</strong>
              <span class="pw-pill">{m.savingsPct}% saved</span>
            </div>
            <div class="pw-meter" title={`${m.optTokens} / ${m.origTokens} tokens`}>
              <div class="pw-meter-fill" style={`width: ${optRatio}%`}></div>
            </div>
            <div class="pw-model-meta">
              <span>{m.origTokens} → {m.optTokens} tok (-{m.savedTokens})</span>
              <strong class:pw-free={m.isLocal}>
                {m.isLocal ? "$0.00 (Local)" : `-$${m.savedUsdPer1kRuns.toFixed(4)} / 1K`}
              </strong>
            </div>
            <span class="pw-tok-sub">{m.tokenizerLabel}</span>
          </div>
        {/each}
      </div>
    </section>
  {/if}

  {#if result || customLocks.length > 0}
    <section class="pw-locks" aria-label="Mandatory Requirement Lock Chips">
      <div class="pw-pane-hdr">
        <strong>
          Mandatory Requirement Locks ({lockChips.length - missingLockCount}/{lockChips.length} preserved)
          {#if result}
            · Retention {result.retention.passed ? "PASSED" : "FALLBACK"} ({Math.round(result.retention.retention_score * 100)}%)
            {result.fallback_applied ? " · Safe Fallback" : ""}
          {/if}
        </strong>
        <div class="pw-pin-row">
          <input
            bind:value={pinInput}
            placeholder="Pin mandatory clause or ID..."
            onkeydown={(e) => e.key === "Enter" && addCustomLock()}
          />
          <button type="button" onclick={addCustomLock}>+ Pin Lock</button>
        </div>
      </div>

      {#if result && result.retention.warnings.length > 0}
        <p class="pw-warn">{result.retention.warnings.join(" ")}</p>
      {/if}

      <div class="pw-chip-list">
        {#each lockChips as chip}
          <button
            type="button"
            class="pw-lock-chip"
            class:present={chip.present}
            class:missing={!chip.present}
            onclick={() => !chip.present && restoreMissingLock(chip.text)}
            title={chip.present ? "Clause preserved in optimized prompt" : "Missing after edit — click to re-inject"}
          >
            <span class="pw-lock-cat">{chip.category}</span>
            <span>{chip.present ? "✓" : "⚠"} {chip.text}</span>
          </button>
        {/each}
      </div>
    </section>
  {/if}

  {#if result}
    <section class="pw-bundle" aria-label="Prompt and Minimal Context Bundle Export">
      <div class="pw-pane-hdr">
        <div>
          <strong>Pre-Submit Bundle Export</strong>
          <span class="pw-muted">
            Prompt saved: {result.saved_tokens} tok
            {#if contextPack}
              · Context pack: {contextPack.total_estimated_tokens} tok ({avoidedContextTokens} raw tok avoided, -{contextPack.reduction_vs_raw_pct}%)
            {/if}
          </span>
        </div>
        <div class="pw-controls">
          {#if contextPack}
            <button type="button" onclick={() => (showBundlePreview = !showBundlePreview)}>
              {showBundlePreview ? "Hide Bundle Markdown" : "Preview Bundle"}
            </button>
          {/if}
          <button type="button" onclick={() => approveAndCopy(false)} disabled={busy || result.audit_id === null}>
            Approve &amp; Copy Prompt
          </button>
          <button
            type="button"
            class="pw-primary"
            onclick={() => approveAndCopy(Boolean(contextPack))}
            disabled={busy || result.audit_id === null}
          >
            {contextPack ? "Approve, Record & Copy Full Bundle" : "Build & Copy Bundle"}
          </button>
        </div>
      </div>

      {#if approvedMsg}
        <p class="pw-ok">{approvedMsg}</p>
      {/if}

      {#if contextPack}
        <div class="pw-pack-chunks">
          {#each contextPack.chunks as ch}
            <div class="pw-chunk-pill">
              <span class="pw-lock-cat">{ch.source_kind}</span>
              <span>{ch.rel_path}:{ch.start_line}-{ch.end_line}</span>
              <span class="pw-muted">({ch.symbol_name} · ~{ch.estimated_tokens}t)</span>
            </div>
          {/each}
        </div>
        {#if showBundlePreview}
          <pre class="pw-bundle-pre">{combinedBundleText}</pre>
        {/if}
      {/if}
    </section>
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
            <span>#{a.id} [{a.mode}/{a.model}] {a.orig_tokens}→{a.opt_tokens}t (-{a.savings_pct}%)</span>
            <div class="pw-controls">
              <span class="pw-pill">{a.approved ? "Approved" : "Pending"}</span>
              <button
                type="button"
                onclick={() => {
                  editedOptimized = a.opt_prompt;
                  approvedMsg = `Loaded audit #${a.id} into editable pane.`;
                }}
              >
                Load
              </button>
            </div>
          </li>
        {/each}
      </ul>
    {/if}
  </div>
</section>

<style>
  .pw-root { padding: 16px; display: flex; flex-direction: column; gap: 14px; }
  .pw-bar, .pw-title-grp, .pw-controls, .pw-pane-hdr, .pw-pin-row { display: flex; justify-content: space-between; align-items: center; gap: 10px; flex-wrap: wrap; }
  .pw-ctx-options { display: grid; grid-template-columns: 1fr 170px; gap: 10px; }
  .pw-opt-field, .pw-opt-budget { display: flex; flex-direction: column; gap: 4px; font-size: 11px; color: #94a3b8; }
  .pw-diff { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 12px; }
  .pw-pane, .pw-models, .pw-locks, .pw-bundle, .pw-audit {
    background: #0e131f; border: 1px solid #232d42; border-radius: 8px; padding: 12px; display: flex; flex-direction: column; gap: 10px;
  }
  textarea, select, input { background: #151c2c; color: #e2e8f0; border: 1px solid #232d42; border-radius: 6px; padding: 7px 9px; font-family: monospace; font-size: 12px; }
  button { background: #151c2c; color: #cbd5e1; border: 1px solid #232d42; border-radius: 6px; padding: 6px 10px; cursor: pointer; font-size: 12px; }
  button:disabled { opacity: 0.5; cursor: not-allowed; }
  .pw-primary { border-color: #22d3ee; color: #22d3ee; }
  .pw-seg { display: inline-flex; border: 1px solid #232d42; border-radius: 6px; overflow: hidden; }
  .pw-seg button { border: none; border-radius: 0; padding: 6px 10px; }
  .pw-seg button.active { background: #16243a; color: #22d3ee; }
  .pw-pill { font-size: 11px; padding: 2px 8px; border-radius: 999px; background: #151c2c; border: 1px solid #232d42; }
  .pw-muted { font-size: 11px; color: #94a3b8; }
  .pw-warn { color: #f59e0b; font-size: 12px; margin: 0; }
  .pw-ok { color: #10b981; font-size: 12px; margin: 0; }
  .pw-diff-stats { display: flex; gap: 10px; font-size: 11px; font-family: monospace; }
  .pw-stat-kept { color: #94a3b8; }
  .pw-stat-rem { color: #fda4af; }
  .pw-stat-add { color: #6ee7b7; }
  .pw-inline-diff {
    background: #070b14; border: 1px solid #1e293b; border-radius: 6px; padding: 12px;
    font-family: "JetBrains Mono", Consolas, monospace; font-size: 12px; line-height: 1.65; white-space: pre-wrap; max-height: 260px; overflow: auto;
  }
  .diff-same { color: #cbd5e1; }
  .diff-rem { background: rgba(244, 63, 94, 0.18); color: #fda4af; text-decoration: line-through; padding: 1px 3px; border-radius: 3px; }
  .diff-add { background: rgba(16, 185, 129, 0.2); color: #6ee7b7; text-decoration: none; padding: 1px 3px; border-radius: 3px; }
  .pw-model-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(195px, 1fr)); gap: 10px; }
  .pw-model-card { background: #090e19; border: 1px solid #1e293b; border-radius: 8px; padding: 10px; display: flex; flex-direction: column; gap: 6px; }
  .pw-model-card.selected { border-color: #22d3ee; box-shadow: 0 0 0 1px rgba(34, 211, 238, 0.25); }
  .pw-model-top, .pw-model-meta { display: flex; justify-content: space-between; align-items: center; font-size: 12px; gap: 6px; }
  .pw-meter { width: 100%; height: 6px; border-radius: 999px; background: #1e293b; overflow: hidden; }
  .pw-meter-fill { height: 100%; background: linear-gradient(90deg, #22d3ee, #10b981); border-radius: 999px; transition: width 0.25s ease; }
  .pw-free { color: #10b981; }
  .pw-tok-sub { font-size: 10px; color: #64748b; }
  .pw-chip-list, .pw-pack-chunks { display: flex; flex-wrap: wrap; gap: 6px; }
  .pw-lock-chip { display: inline-flex; align-items: center; gap: 6px; font-size: 11px; padding: 4px 8px; border-radius: 6px; }
  .pw-lock-chip.present { border-color: rgba(16, 185, 129, 0.45); color: #a7f3d0; background: rgba(16, 185, 129, 0.08); }
  .pw-lock-chip.missing { border-color: rgba(245, 158, 11, 0.65); color: #fde68a; background: rgba(245, 158, 11, 0.14); }
  .pw-lock-cat { font-size: 9px; text-transform: uppercase; letter-spacing: 0.04em; color: #22d3ee; background: #151c2c; padding: 1px 5px; border-radius: 4px; }
  .pw-chunk-pill { display: inline-flex; align-items: center; gap: 6px; font-size: 11px; padding: 4px 8px; background: #151c2c; border: 1px solid #232d42; border-radius: 6px; }
  .pw-bundle-pre { background: #07090f; border: 1px solid #1e293b; border-radius: 6px; padding: 10px; max-height: 240px; overflow: auto; font-size: 11px; margin: 0; white-space: pre-wrap; }
  .pw-audit-list { list-style: none; padding: 0; margin: 0; display: grid; gap: 6px; font-size: 12px; }
  .pw-audit-list li { display: flex; justify-content: space-between; align-items: center; border-bottom: 1px solid #1b2437; padding-bottom: 6px; }
  @media (max-width: 720px) { .pw-ctx-options { grid-template-columns: 1fr; } }
</style>
