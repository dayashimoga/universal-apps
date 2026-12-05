<script lang="ts">
  import { onMount } from "svelte";
  import type { WebviewBridge } from "../lib/bridge";

  interface GraphHighlightPayload {
    title: string;
    relPaths?: string[];
    symbolNames?: string[];
    requirementIds?: string[];
    switchToGraph?: boolean;
  }

  interface Props {
    bridge: WebviewBridge;
    onError: (msg: string | null) => void;
    onUseTemplate?: (templateBody: string, label: string) => void;
    onHighlightGraph?: (payload: GraphHighlightPayload) => void;
  }

  interface SymbolExplanation {
    rel_path: string;
    name: string;
    kind: string;
    start_line: number;
    end_line: number;
    signature: string;
    live_source: string;
    imports: string[];
    callers: string[];
    callees: string[];
    linked_requirements: string[];
    linked_tests: string[];
  }

  interface ChangeImpactReport {
    changed_files: string[];
    impacted_files: string[];
    affected_tests: string[];
    affected_requirements: string[];
    doc_update_proposals: string[];
    risk_level: string;
  }

  interface FocusedTestPlan {
    changed_files: string[];
    selected_tests: string[];
    run_all_recommended: boolean;
    rationale: string;
  }

  interface RcaReport {
    symptom: string;
    candidate_symbols: Array<{ rel_path: string; name: string; kind: string; start_line: number }>;
    matching_verified_fixes: Array<{ key: string; content: string; freshness: string }>;
    recommended_checks: string[];
  }

  interface ReviewReport {
    files_scanned: number;
    findings: Array<{ rel_path: string; line: number; category: string; severity: string; message: string }>;
  }

  interface TaskStep {
    order: number;
    phase: string;
    title: string;
    details: string;
  }

  interface PromptTemplate {
    id: string;
    title: string;
    category: string;
    body: string;
  }

  interface ModelRouteRecommendation {
    task_kind: string;
    complexity: string;
    recommended_target: string;
    transport: string;
    cli_command: string;
    rationale: string;
  }

  let { bridge, onError, onUseTemplate, onHighlightGraph }: Props = $props();

  let busy = $state(false);
  let targetQuery = $state("explain_symbol");
  let explanation = $state<SymbolExplanation | null>(null);

  let changedFilesInput = $state("crates/tp-core/src/intel.rs");
  let impactReport = $state<ChangeImpactReport | null>(null);
  let testPlan = $state<FocusedTestPlan | null>(null);

  let rcaSymptom = $state("stale context or missing requirement traceability");
  let rcaReport = $state<RcaReport | null>(null);

  let reviewReport = $state<ReviewReport | null>(null);

  let decomposeGoal = $state("Add safe feature slice with >90% test coverage");
  let steps = $state<TaskStep[]>([]);
  let templates = $state<PromptTemplate[]>([]);

  let routeTaskKind = $state("refactoring");
  let routeComplexity = $state("M");
  let routeRec = $state<ModelRouteRecommendation | null>(null);

  function parseFiles(): string[] {
    return changedFilesInput
      .split(",")
      .map((s) => s.trim())
      .filter((s) => s.length > 0);
  }

  async function runExplain(): Promise<void> {
    if (!targetQuery.trim()) return;
    busy = true;
    onError(null);
    try {
      explanation = await bridge.call<SymbolExplanation>("intel.explain", { target: targetQuery.trim() });
      onHighlightGraph?.({
        title: `Symbol: ${explanation.name}`,
        relPaths: [explanation.rel_path],
        symbolNames: [explanation.name, ...explanation.callers, ...explanation.callees],
        requirementIds: explanation.linked_requirements,
        switchToGraph: false,
      });
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
    }
  }

  async function runImpactAndTests(): Promise<void> {
    const files = parseFiles();
    if (files.length === 0) return;
    busy = true;
    onError(null);
    try {
      impactReport = await bridge.call<ChangeImpactReport>("intel.impact", { files });
      testPlan = await bridge.call<FocusedTestPlan>("intel.select_tests", { files });
      onHighlightGraph?.({
        title: `Blast Radius (${impactReport.risk_level})`,
        relPaths: [
          ...impactReport.changed_files,
          ...impactReport.impacted_files,
          ...impactReport.affected_tests,
        ],
        requirementIds: impactReport.affected_requirements,
        switchToGraph: false,
      });
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
    }
  }

  async function runRca(): Promise<void> {
    if (!rcaSymptom.trim()) return;
    busy = true;
    onError(null);
    try {
      rcaReport = await bridge.call<RcaReport>("intel.rca", { symptom: rcaSymptom.trim() });
      onHighlightGraph?.({
        title: `RCA Candidates (${rcaReport.candidate_symbols.length})`,
        relPaths: rcaReport.candidate_symbols.map((c) => c.rel_path),
        symbolNames: rcaReport.candidate_symbols.map((c) => c.name),
        switchToGraph: false,
      });
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
    }
  }

  async function runReview(): Promise<void> {
    busy = true;
    onError(null);
    try {
      reviewReport = await bridge.call<ReviewReport>("intel.review", {});
      onHighlightGraph?.({
        title: `Drift & Review (${reviewReport.findings.length})`,
        relPaths: reviewReport.findings.map((f) => f.rel_path),
        switchToGraph: false,
      });
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
    }
  }

  async function runDecompose(): Promise<void> {
    if (!decomposeGoal.trim()) return;
    busy = true;
    onError(null);
    try {
      const res = await bridge.call<{ steps: TaskStep[] }>("intel.decompose", { goal: decomposeGoal.trim() });
      steps = res.steps ?? [];
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
    }
  }

  async function runRoute(): Promise<void> {
    busy = true;
    onError(null);
    try {
      routeRec = await bridge.call<ModelRouteRecommendation>("intel.route", {
        task_kind: routeTaskKind,
        complexity: routeComplexity,
      });
    } catch (err) {
      onError(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
    }
  }

  onMount(() => {
    if (!bridge.isConnectedToHost) return;
    void bridge
      .call<{ templates: PromptTemplate[] }>("intel.templates")
      .then((res) => {
        templates = res.templates ?? [];
      })
      .catch(() => {});
  });
</script>

<section class="tp-panel" aria-label="Development Intelligence">
  <div class="tp-panel-hdr">
    <h2>Development Intelligence & Routing</h2>
    <button type="button" class="tp-btn-primary" onclick={runReview} disabled={busy || !bridge.isConnectedToHost}>
      Run Security & Drift Review
    </button>
  </div>

  <div class="tp-grid">
    <article class="tp-card">
      <h3>Symbol Explanation</h3>
      <div class="tp-row">
        <input bind:value={targetQuery} placeholder="Symbol or file path..." />
        <button type="button" onclick={runExplain} disabled={busy || !bridge.isConnectedToHost}>Explain</button>
      </div>
      {#if explanation}
        <p class="tp-meta">{explanation.rel_path}:{explanation.start_line}-{explanation.end_line} ({explanation.kind})</p>
        <p class="tp-meta">Callers: {explanation.callers.length} · Callees: {explanation.callees.length} · Tests: {explanation.linked_tests.length}</p>
        <pre>{explanation.live_source || explanation.signature}</pre>
        <div class="tp-row">
          <button type="button" onclick={() => bridge.openFile(explanation!.rel_path, explanation!.start_line)}>Open Source</button>
          {#if onHighlightGraph}
            <button
              type="button"
              class="tp-btn-primary"
              onclick={() =>
                onHighlightGraph({
                  title: `Symbol: ${explanation!.name}`,
                  relPaths: [explanation!.rel_path],
                  symbolNames: [explanation!.name, ...explanation!.callers, ...explanation!.callees],
                  requirementIds: explanation!.linked_requirements,
                  switchToGraph: true,
                })}
            >
              Show on Graph
            </button>
          {/if}
        </div>
      {/if}
    </article>

    <article class="tp-card">
      <h3>Blast-Radius & Focused Tests</h3>
      <div class="tp-row">
        <input bind:value={changedFilesInput} placeholder="Comma-separated changed paths..." />
        <button type="button" onclick={runImpactAndTests} disabled={busy || !bridge.isConnectedToHost}>Analyze</button>
      </div>
      {#if impactReport}
        <p class="tp-meta">Risk: <strong>{impactReport.risk_level}</strong> · Impacted files: {impactReport.impacted_files.length} · Reqs: {impactReport.affected_requirements.join(", ") || "none"}</p>
        {#if testPlan}
          <p class="tp-meta">{testPlan.rationale} ({testPlan.selected_tests.length} test files)</p>
        {/if}
        <div class="tp-row">
          {#if onHighlightGraph}
            <button
              type="button"
              class="tp-btn-primary"
              onclick={() =>
                onHighlightGraph({
                  title: `Blast Radius (${impactReport!.risk_level})`,
                  relPaths: [
                    ...impactReport!.changed_files,
                    ...impactReport!.impacted_files,
                    ...impactReport!.affected_tests,
                  ],
                  requirementIds: impactReport!.affected_requirements,
                  switchToGraph: true,
                })}
            >
              Illuminate on Graph
            </button>
          {/if}
          {#if onUseTemplate}
            <button
              type="button"
              onclick={() =>
                onUseTemplate(
                  `Goal: Safely refactor ${impactReport!.changed_files.join(", ")} (Risk: ${impactReport!.risk_level}).\nRequirements: ${impactReport!.affected_requirements.join(", ") || "none"}.\nImpacted files: ${impactReport!.impacted_files.join(", ")}.\nRequired tests: ${testPlan?.selected_tests.join(", ") ?? "all affected tests"}.`,
                  `Blast Radius (${impactReport!.risk_level})`,
                )}
            >
              Send to Prompt Workbench
            </button>
          {/if}
        </div>
      {/if}
    </article>

    <article class="tp-card">
      <h3>Root-Cause Analysis & Issue Memory</h3>
      <div class="tp-row">
        <input bind:value={rcaSymptom} placeholder="Bug symptom or error text..." />
        <button type="button" onclick={runRca} disabled={busy || !bridge.isConnectedToHost}>Investigate</button>
      </div>
      {#if rcaReport}
        <p class="tp-meta">Candidates: {rcaReport.candidate_symbols.length} · Verified fixes: {rcaReport.matching_verified_fixes.length}</p>
        <ul class="tp-list">
          {#each rcaReport.recommended_checks as chk}
            <li>{chk}</li>
          {/each}
        </ul>
        <div class="tp-row">
          {#if onHighlightGraph}
            <button
              type="button"
              class="tp-btn-primary"
              onclick={() =>
                onHighlightGraph({
                  title: `RCA Candidates (${rcaReport!.candidate_symbols.length})`,
                  relPaths: rcaReport!.candidate_symbols.map((c) => c.rel_path),
                  symbolNames: rcaReport!.candidate_symbols.map((c) => c.name),
                  switchToGraph: true,
                })}
            >
              Highlight Candidates
            </button>
          {/if}
          {#if onUseTemplate}
            <button
              type="button"
              onclick={() =>
                onUseTemplate(
                  `Fix symptom: ${rcaReport!.symptom}.\nInspect candidate symbols: ${rcaReport!.candidate_symbols.map((c) => `${c.rel_path}:${c.start_line} (${c.name})`).join(", ")}.\nVerification: ${rcaReport!.recommended_checks.join("; ")}.`,
                  "RCA Brief",
                )}
            >
              Send Brief to Prompt
            </button>
          {/if}
        </div>
      {/if}
    </article>

    <article class="tp-card">
      <h3>Model & Local-LLM Router</h3>
      <div class="tp-row">
        <select bind:value={routeTaskKind} aria-label="Task kind">
          <option value="refactoring">refactoring</option>
          <option value="debugging">debugging</option>
          <option value="security">security</option>
          <option value="documentation">documentation</option>
        </select>
        <select bind:value={routeComplexity} aria-label="Complexity">
          <option value="S">S</option>
          <option value="M">M</option>
          <option value="L">L</option>
          <option value="XL">XL</option>
        </select>
        <button type="button" onclick={runRoute} disabled={busy || !bridge.isConnectedToHost}>Recommend</button>
      </div>
      {#if routeRec}
        <p class="tp-meta">Target: <strong>{routeRec.recommended_target}</strong> ({routeRec.transport})</p>
        <pre>{routeRec.cli_command}</pre>
        <p class="tp-meta">{routeRec.rationale}</p>
      {/if}
    </article>

    <article class="tp-card">
      <h3>Task Decomposer & Templates</h3>
      <div class="tp-row">
        <input bind:value={decomposeGoal} placeholder="Task goal..." />
        <button type="button" onclick={runDecompose} disabled={busy || !bridge.isConnectedToHost}>Decompose</button>
      </div>
      {#each steps as s}
        <p class="tp-meta"><strong>{s.order}. [{s.phase}] {s.title}:</strong> {s.details}</p>
      {/each}
      {#each templates as t}
        <div class="tp-tpl-row">
          <span class="tp-meta">{t.title} ({t.category})</span>
          {#if onUseTemplate}
            <button type="button" onclick={() => onUseTemplate(t.body, `Template: ${t.title}`)}>Use in Prompt</button>
          {/if}
        </div>
      {/each}
    </article>

    {#if reviewReport}
      <article class="tp-card">
        <div class="tp-panel-hdr">
          <h3>Review &amp; Drift Findings ({reviewReport.findings.length} across {reviewReport.files_scanned} files)</h3>
          {#if onHighlightGraph && reviewReport.findings.length > 0}
            <button
              type="button"
              class="tp-btn-primary"
              onclick={() =>
                onHighlightGraph({
                  title: `Drift & Review (${reviewReport!.findings.length})`,
                  relPaths: reviewReport!.findings.map((f) => f.rel_path),
                  switchToGraph: true,
                })}
            >
              Highlight Drift on Graph
            </button>
          {/if}
        </div>
        <div class="tp-findings">
          {#each reviewReport.findings.slice(0, 25) as f}
            <div class="tp-finding">
              <span class="tp-meta">[{f.severity}/{f.category}] {f.rel_path}:{f.line} — {f.message}</span>
              <button type="button" onclick={() => bridge.openFile(f.rel_path, f.line)}>Open</button>
            </div>
          {/each}
        </div>
      </article>
    {/if}
  </div>
</section>

<style>
  .tp-panel { padding: 16px; display: flex; flex-direction: column; gap: 14px; }
  .tp-panel-hdr, .tp-row, .tp-tpl-row, .tp-finding { display: flex; justify-content: space-between; align-items: center; gap: 8px; flex-wrap: wrap; }
  .tp-row input { flex: 1; min-width: 180px; }
  .tp-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(340px, 1fr)); gap: 12px; }
  .tp-card { background: #0e131f; border: 1px solid #232d42; border-radius: 8px; padding: 12px; display: flex; flex-direction: column; gap: 8px; }
  .tp-card h3 { margin: 0; font-size: 14px; color: #22d3ee; }
  .tp-card pre { background: #07090f; padding: 8px; border-radius: 6px; overflow: auto; max-height: 160px; font-size: 11px; margin: 0; }
  .tp-meta { font-size: 12px; color: #94a3b8; margin: 0; }
  .tp-list { margin: 0; padding-left: 18px; font-size: 12px; color: #cbd5e1; }
  .tp-findings { display: flex; flex-direction: column; gap: 6px; max-height: 220px; overflow: auto; }
  .tp-btn-primary { border-color: #22d3ee; color: #22d3ee; }
</style>
