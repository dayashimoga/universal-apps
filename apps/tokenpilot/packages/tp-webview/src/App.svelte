<script lang="ts">
  import { onMount } from "svelte";
  import AnalyticsPanel from "./components/AnalyticsPanel.svelte";
  import IntelligencePanel from "./components/IntelligencePanel.svelte";
  import KnowledgeGraphCanvas from "./components/KnowledgeGraphCanvas.svelte";
  import PromptWorkbench from "./components/PromptWorkbench.svelte";
  import { WebviewBridge } from "./lib/bridge";
  import { buildFileTree } from "./lib/fileTree";
  import { type RawGraphEdge, type RawGraphNode } from "./lib/graphLayout";
  import { matchOverlayNodes } from "./lib/graphOverlay";
  import { tokenizeCodeLine } from "./lib/syntaxHighlight";

  interface CodePreview {
    rel_path: string;
    extension: string;
    start_line: number;
    end_line: number;
    total_lines: number;
    lines: Array<{ line: number; text: string }>;
  }

  interface MemoryItem {
    id: number;
    category: string;
    key: string;
    content: string;
    source_refs: string[];
    freshness: string;
    stale_refs: string[];
    updated_at: string;
  }

  interface ContextChunk {
    rel_path: string;
    symbol_name: string;
    start_line: number;
    end_line: number;
    snippet: string;
    score: number;
    source_kind: string;
    freshness: string;
    estimated_tokens: number;
  }

  const bridge = new WebviewBridge();

  let activeTab = $state<"graph" | "prompt" | "intelligence" | "memory" | "context" | "analytics">("graph");
  let drawerOpen = $state(typeof window !== "undefined" ? window.innerWidth >= 900 : true);
  let showGuide = $state(true);
  let loading = $state(false);
  let errorMsg = $state<string | null>(null);
  let coreStatus = $state("Connecting...");
  let hostModeLabel = $state("Probing");
  let localOnly = $state(true);
  let capturedPromptText = $state("");
  let capturedSourceLabel = $state("Manual");

  let rawNodes = $state<RawGraphNode[]>([]);
  let rawEdges = $state<RawGraphEdge[]>([]);
  let searchQuery = $state("");
  let scopePrefix = $state("all");
  let showFiles = $state(true);
  let showSymbols = $state(false);
  let showRequirements = $state(true);
  let selectedNodeId = $state<string | null>(null);
  let collapsedFolders = $state<Record<string, boolean>>({});
  let codePreview = $state<CodePreview | null>(null);
  let previewLoading = $state(false);
  let highlightNodeIds = $state<Set<string>>(new Set());
  let overlayTitle = $state<string | null>(null);

  let memories = $state<MemoryItem[]>([]);
  let memCategory = $state("all");
  let newMemCategory = $state("architecture");
  let newMemKey = $state("");
  let newMemContent = $state("");
  let newMemRefs = $state("");

  let ctxQuery = $state("");
  let ctxBudget = $state(1500);
  let ctxChunks = $state<ContextChunk[]>([]);
  let ctxTokens = $state(0);
  let ctxRawTokens = $state(0);
  let ctxReductionPct = $state(0);
  let ctxSemanticHits = $state(0);
  let ctxDedup = $state(0);
  let ctxStale = $state<string[]>([]);

  let searchInputEl = $state<HTMLInputElement | null>(null);

  const scopeOptions = $derived.by(() => {
    const counts = new Map<string, number>();
    for (const n of rawNodes) {
      if (n.kind !== "file" || !n.rel_path) continue;
      const parts = n.rel_path.replace(/\\/g, "/").split("/");
      const prefix = parts.length >= 2 && (parts[0] === "apps" || parts[0] === "packages")
        ? `${parts[0]}/${parts[1]}`
        : parts[0];
      counts.set(prefix, (counts.get(prefix) ?? 0) + 1);
    }
    return Array.from(counts.entries())
      .sort((a, b) => b[1] - a[1])
      .slice(0, 12);
  });

  const filteredNodes = $derived(
    rawNodes.filter((n) => {
      if (n.kind === "file" && !showFiles) return false;
      if (n.kind.startsWith("symbol:") && !showSymbols) return false;
      if (n.kind === "requirement" && !showRequirements) return false;
      if (scopePrefix !== "all") {
        const rp = (n.rel_path ?? "").replace(/\\/g, "/");
        if (!rp.startsWith(`${scopePrefix}/`) && rp !== scopePrefix) return false;
      }
      if (searchQuery.trim()) {
        const q = searchQuery.toLowerCase();
        return (
          n.label.toLowerCase().includes(q) ||
          (n.rel_path?.toLowerCase().includes(q) ?? false)
        );
      }
      return true;
    }),
  );

  const visibleIdSet = $derived(new Set(filteredNodes.map((n) => n.id)));
  const filteredEdges = $derived(
    rawEdges.filter((e) => visibleIdSet.has(e.source) && visibleIdSet.has(e.target)),
  );
  const rawNodeLookup = $derived(new Map(rawNodes.map((n) => [n.id, n])));
  const selectedNode = $derived(
    selectedNodeId ? filteredNodes.find((n) => n.id === selectedNodeId) ?? rawNodeLookup.get(selectedNodeId) ?? null : null,
  );
  const selectedNeighbors = $derived.by(() => {
    if (!selectedNodeId) return [] as Array<{ node: RawGraphNode; edgeKind: string; dir: "out" | "in" }>;
    const list: Array<{ node: RawGraphNode; edgeKind: string; dir: "out" | "in" }> = [];
    for (const e of rawEdges) {
      if (e.source === selectedNodeId) {
        const tgt = rawNodeLookup.get(e.target);
        if (tgt) list.push({ node: tgt, edgeKind: e.kind, dir: "out" });
      } else if (e.target === selectedNodeId) {
        const src = rawNodeLookup.get(e.source);
        if (src) list.push({ node: src, edgeKind: e.kind, dir: "in" });
      }
    }
    return list.slice(0, 18);
  });
  const fileList = $derived(
    rawNodes.filter((n) => {
      if (n.kind !== "file") return false;
      if (scopePrefix !== "all") {
        const rp = (n.rel_path ?? "").replace(/\\/g, "/");
        if (!rp.startsWith(`${scopePrefix}/`) && rp !== scopePrefix) return false;
      }
      if (searchQuery.trim()) {
        const q = searchQuery.toLowerCase();
        return (n.rel_path ?? n.label).toLowerCase().includes(q);
      }
      return true;
    }),
  );
  const folderGroups = $derived(buildFileTree(fileList, rawEdges));
  const visibleMemories = $derived(
    memCategory === "all" ? memories : memories.filter((m) => m.category === memCategory),
  );

  $effect(() => {
    const node = selectedNode;
    if (!node?.rel_path || !bridge.isConnectedToHost) {
      codePreview = null;
      return;
    }
    const rel = node.rel_path;
    const targetLine = Math.max(1, (node.line ?? 1) - 10);
    let cancelled = false;
    previewLoading = true;
    void bridge
      .call<CodePreview>("workspace.read_file", {
        rel_path: rel,
        start_line: targetLine,
        max_lines: 60,
      })
      .then((res) => {
        if (!cancelled) codePreview = res;
      })
      .catch(() => {
        if (!cancelled) codePreview = null;
      })
      .finally(() => {
        if (!cancelled) previewLoading = false;
      });
    return () => {
      cancelled = true;
    };
  });

  async function refreshAll(): Promise<void> {
    const mode = await bridge.connect();
    hostModeLabel =
      mode === "vscode"
        ? "IDE Host"
        : mode === "websocket"
          ? "WS Live"
          : mode === "http"
            ? "HTTP Live"
            : "Standalone";
    if (!bridge.isConnectedToHost) {
      coreStatus = "Standalone";
      return;
    }
    loading = true;
    errorMsg = null;
    try {
      const health = await bridge.call<{ local_only: boolean }>("health.ping");
      localOnly = health.local_only;
      let graph = await bridge.call<{ nodes: RawGraphNode[]; edges: RawGraphEdge[] }>(
        "graph.export",
        { include_calls: true },
      );
      if ((graph.nodes?.length ?? 0) === 0 && (mode === "websocket" || mode === "http")) {
        await bridge.call("index.run");
        graph = await bridge.call<{ nodes: RawGraphNode[]; edges: RawGraphEdge[] }>(
          "graph.export",
          { include_calls: true },
        );
      }
      rawNodes = graph.nodes ?? [];
      rawEdges = graph.edges ?? [];
      const memRes = await bridge.call<{ entries: MemoryItem[] }>("memory.list", {
        include_stale: true,
      });
      memories = memRes.entries ?? [];
      coreStatus = rawNodes.length > 0 ? "Semantic Ready" : "Not Indexed";
    } catch (err) {
      errorMsg = err instanceof Error ? err.message : String(err);
      coreStatus = "Error";
    } finally {
      loading = false;
    }
  }

  async function runIndex(): Promise<void> {
    loading = true;
    errorMsg = null;
    coreStatus = "Indexing...";
    try {
      await bridge.call("index.run");
      await refreshAll();
    } catch (err) {
      errorMsg = err instanceof Error ? err.message : String(err);
      coreStatus = "Error";
      loading = false;
    }
  }

  async function saveMemory(): Promise<void> {
    if (!newMemKey.trim() || !newMemContent.trim()) return;
    loading = true;
    errorMsg = null;
    try {
      const refs = newMemRefs
        .split(",")
        .map((s) => s.trim())
        .filter(Boolean);
      await bridge.call("memory.put", {
        category: newMemCategory,
        key: newMemKey.trim(),
        content: newMemContent.trim(),
        source_refs: refs,
      });
      newMemKey = "";
      newMemContent = "";
      newMemRefs = "";
      await refreshAll();
    } catch (err) {
      errorMsg = err instanceof Error ? err.message : String(err);
      loading = false;
    }
  }

  async function removeMemory(key: string): Promise<void> {
    loading = true;
    try {
      await bridge.call("memory.delete", { key });
      await refreshAll();
    } catch (err) {
      errorMsg = err instanceof Error ? err.message : String(err);
      loading = false;
    }
  }

  async function runContextPack(): Promise<void> {
    if (!ctxQuery.trim()) return;
    loading = true;
    errorMsg = null;
    try {
      const pack = await bridge.call<{
        chunks: ContextChunk[];
        total_estimated_tokens: number;
        raw_workspace_tokens_estimate?: number;
        reduction_vs_raw_pct?: number;
        semantic_matches_count?: number;
        deduplicated_count: number;
        stale_files_reloaded: string[];
      }>("context.pack", { query: ctxQuery.trim(), token_budget: ctxBudget });
      ctxChunks = pack.chunks ?? [];
      ctxTokens = pack.total_estimated_tokens ?? 0;
      ctxRawTokens = pack.raw_workspace_tokens_estimate ?? 0;
      ctxReductionPct = pack.reduction_vs_raw_pct ?? 0;
      ctxSemanticHits = pack.semantic_matches_count ?? 0;
      ctxDedup = pack.deduplicated_count ?? 0;
      ctxStale = pack.stale_files_reloaded ?? [];
    } catch (err) {
      errorMsg = err instanceof Error ? err.message : String(err);
    } finally {
      loading = false;
    }
  }

  function handleKeydown(ev: KeyboardEvent): void {
    if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === "k") {
      ev.preventDefault();
      searchInputEl?.focus();
    } else if (ev.key === "Escape") {
      selectedNodeId = null;
    }
  }

  onMount(() => {
    void refreshAll();
    const onMsg = (ev: MessageEvent<{ type?: string; source?: string; text?: string }>) => {
      if (ev.data?.type === "capturedPrompt" && typeof ev.data.text === "string") {
        capturedPromptText = ev.data.text;
        capturedSourceLabel = ev.data.source ?? "IDE";
        activeTab = "prompt";
      } else if (ev.data?.type === "indexUpdated") {
        void refreshAll();
      }
    };
    window.addEventListener("message", onMsg);
    return () => window.removeEventListener("message", onMsg);
  });
</script>

<svelte:window onkeydown={handleKeydown} />

<main class="tp-shell">
  <header class="tp-topbar">
    <div class="tp-brand">
      <span class="tp-dot" aria-hidden="true"></span>
      <strong>TokenPilot</strong>
      <span class="tp-pill">{hostModeLabel}</span>
      <span class="tp-pill">{localOnly ? "Local-Only" : "Remote Opt-In"}</span>
      <span class="tp-pill tp-status" class:err={coreStatus === "Error"}>{coreStatus}</span>
      <span class="tp-metrics">{filteredNodes.length} nodes · {filteredEdges.length} edges</span>
    </div>

    <div class="tp-controls">
      <select bind:value={scopePrefix} aria-label="Scope folder filter" title="Focus graph & explorer on a specific app or folder">
        <option value="all">Scope: Whole Repo ({rawNodes.filter((n) => n.kind === "file").length} files)</option>
        {#each scopeOptions as [prefix, cnt]}
          <option value={prefix}>{prefix} ({cnt})</option>
        {/each}
      </select>
      <input
        bind:this={searchInputEl}
        bind:value={searchQuery}
        type="search"
        class="tp-search"
        placeholder="Search nodes or files (Ctrl+K)..."
        aria-label="Search nodes or files"
      />
      <button type="button" class="tp-btn-primary" onclick={runIndex} disabled={loading}>
        {loading ? "Working..." : "Index Workspace"}
      </button>
    </div>

    <nav class="tp-tabs" aria-label="Workbench Views">
      {#each [
        { id: "graph", label: "1. Repo Map" },
        { id: "prompt", label: "2. Prompt Optimizer" },
        { id: "context", label: "3. Context Packer" },
        { id: "intelligence", label: "4. Impact & Review" },
        { id: "memory", label: "5. Memory" },
        { id: "analytics", label: "6. Analytics & Privacy" },
      ] as tab}
        <button
          type="button"
          class:active={activeTab === tab.id}
          onclick={() => (activeTab = tab.id as typeof activeTab)}
        >
          {tab.label}
        </button>
      {/each}
      <button type="button" class="tp-guide-btn" onclick={() => (showGuide = !showGuide)} title="Toggle Quick Start Guide">
        {showGuide ? "Hide Guide" : "How It Saves"}
      </button>
    </nav>
  </header>

  {#if showGuide}
    <div class="tp-guide-bar" role="region" aria-label="TokenPilot Quick Start">
      <div class="tp-guide-steps">
        <button type="button" class="tp-guide-step" onclick={() => (activeTab = "prompt")}>
          <strong>Save Prompt Tokens:</strong> Paste rough notes → clean grammar/filler + copy compact prompt (or click <em>AI Rewrite</em> with Ollama).
        </button>
        <button type="button" class="tp-guide-step" onclick={() => (activeTab = "context")}>
          <strong>Save 45–80% Context Tokens:</strong> Query a task/symbol → sends exact AST slices instead of full files (or wire Antigravity MCP in sidebar).
        </button>
        <button type="button" class="tp-guide-step" onclick={() => (activeTab = "graph")}>
          <strong>Focused Repo Map:</strong> Filter by Scope above (`apps/tokenpilot`, `apps/chrono`, etc.) &amp; click any file to pack its minimal context.
        </button>
      </div>
      <button type="button" class="tp-close-btn" onclick={() => (showGuide = false)} aria-label="Dismiss guide">✕</button>
    </div>
  {/if}

  {#if errorMsg}
    <div class="tp-banner-error" role="alert">
      <span>{errorMsg}</span>
      <button type="button" onclick={refreshAll}>Retry</button>
    </div>
  {/if}

  {#if activeTab === "graph"}
    <div class="tp-workspace">
      <aside class="tp-drawer" class:collapsed={!drawerOpen}>
        <div class="tp-drawer-hdr">
          {#if drawerOpen}
            <span class="tp-drawer-title">Explorer ({fileList.length})</span>
          {/if}
          <button
            type="button"
            class="tp-drawer-toggle"
            onclick={() => (drawerOpen = !drawerOpen)}
            aria-label="Toggle Explorer"
          >
            {drawerOpen ? "«" : "»"}
          </button>
        </div>
        {#if drawerOpen}
          <div class="tp-filters">
            <label><input type="checkbox" bind:checked={showFiles} /> Files</label>
            <label><input type="checkbox" bind:checked={showSymbols} /> Symbols</label>
            <label><input type="checkbox" bind:checked={showRequirements} /> Reqs</label>
          </div>
          <div class="tp-tree">
            {#each folderGroups as grp}
              {@const isCollapsed = Boolean(collapsedFolders[grp.folder])}
              <div class="tp-folder">
                <button
                  type="button"
                  class="tp-folder-btn"
                  onclick={() => (collapsedFolders[grp.folder] = !isCollapsed)}
                >
                  <span>{isCollapsed ? "▸" : "▾"} {grp.folder}</span>
                  <span class="tp-count">{grp.files.length}</span>
                </button>
                {#if !isCollapsed}
                  <ul class="tp-file-list">
                    {#each grp.files as item}
                      <li>
                        <button
                          type="button"
                          class:selected={selectedNodeId === item.node.id}
                          onclick={() => (selectedNodeId = item.node.id)}
                          title={item.node.rel_path ?? item.name}
                        >
                          <span class="tp-lang-badge">{item.badge}</span>
                          <span class="tp-file-name">{item.name}</span>
                          {#if item.symbolCount > 0}
                            <span class="tp-sym-cnt">{item.symbolCount}</span>
                          {/if}
                        </button>
                      </li>
                    {/each}
                  </ul>
                {/if}
              </div>
            {/each}
          </div>
        {/if}
      </aside>

      <section class="tp-canvas-area">
        {#if highlightNodeIds.size > 0 && overlayTitle}
          <div class="tp-overlay-pill" role="status">
            <span>{overlayTitle} · {highlightNodeIds.size} nodes</span>
            <button
              type="button"
              onclick={() => {
                highlightNodeIds = new Set();
                overlayTitle = null;
              }}
            >
              Clear
            </button>
          </div>
        {/if}
        {#if filteredNodes.length === 0}
          <div class="tp-empty">
            <h2>{bridge.isConnectedToHost ? "Workspace Not Indexed Yet" : "Daemon Not Detected"}</h2>
            <p>
              {bridge.isConnectedToHost
                ? "Click Index Workspace to extract Tree-sitter symbols, dependency edges, and traceability links."
                : "Start local daemon via `tokenpilot serve --workspace <path> --port 4173` or launch TokenPilot inside Antigravity / VS Code."}
            </p>
            {#if bridge.isConnectedToHost}
              <button type="button" class="tp-btn-primary" onclick={runIndex}>Index Workspace</button>
            {:else}
              <button type="button" class="tp-btn-primary" onclick={refreshAll}>Retry Connection</button>
            {/if}
          </div>
        {:else}
          <KnowledgeGraphCanvas
            nodes={filteredNodes}
            edges={filteredEdges}
            {selectedNodeId}
            highlightedIds={highlightNodeIds}
            onSelect={(id) => (selectedNodeId = id)}
          />
        {/if}

        {#if selectedNode}
          <aside class="tp-inspector" aria-label="Node Code Inspector">
            <div class="tp-insp-hdr">
              <div>
                <h3>{selectedNode.label}</h3>
                <p class="tp-meta">{selectedNode.kind}{selectedNode.language ? ` · ${selectedNode.language}` : ""}</p>
              </div>
              <button type="button" class="tp-close-btn" onclick={() => (selectedNodeId = null)} aria-label="Close Inspector">✕</button>
            </div>
            {#if selectedNode.rel_path}
              <p class="tp-path">{selectedNode.rel_path}{selectedNode.line ? `:${selectedNode.line}` : ""}</p>
              <div class="tp-insp-actions">
                <button
                  type="button"
                  class="tp-btn-primary"
                  onclick={() => bridge.openFile(selectedNode.rel_path!, selectedNode.line ?? undefined)}
                >
                  Open Source
                </button>
                <button
                  type="button"
                  onclick={() => {
                    ctxQuery = selectedNode!.rel_path ?? selectedNode!.label;
                    activeTab = "context";
                    void runContextPack();
                  }}
                >
                  Pack Context
                </button>
                <button
                  type="button"
                  onclick={() => {
                    bridge.copyToClipboard(selectedNode!.rel_path!);
                  }}
                >
                  Copy Path
                </button>
              </div>
            {/if}

            {#if selectedNeighbors.length > 0}
              <div class="tp-neighbors">
                <div class="tp-insp-sub">Connected Nodes ({selectedNeighbors.length})</div>
                <div class="tp-chip-wrap">
                  {#each selectedNeighbors as nb}
                    <button type="button" class="tp-nb-chip" onclick={() => (selectedNodeId = nb.node.id)}>
                      <span class="tp-nb-dir">{nb.dir === "out" ? "→" : "←"} {nb.edgeKind}</span>
                      <span>{nb.node.label}</span>
                    </button>
                  {/each}
                </div>
              </div>
            {/if}

            {#if previewLoading}
              <p class="tp-muted">Loading source snippet...</p>
            {:else if codePreview}
              <div class="tp-code-box">
                <div class="tp-code-meta">Lines {codePreview.start_line}–{codePreview.end_line} / {codePreview.total_lines}</div>
                <div class="tp-code-scroll">
                  {#each codePreview.lines as row}
                    <div class="tp-code-line" class:target={selectedNode.line === row.line}>
                      <span class="tp-ln">{row.line}</span>
                      <span class="tp-src">
                        {#each tokenizeCodeLine(row.text, codePreview.extension) as tok}<span class="tok-{tok.kind}">{tok.text}</span>{/each}
                      </span>
                    </div>
                  {/each}
                </div>
              </div>
            {/if}
          </aside>
        {/if}
      </section>
    </div>
  {:else if activeTab === "prompt"}
    <PromptWorkbench
      {bridge}
      capturedPrompt={capturedPromptText}
      captureSource={capturedSourceLabel}
      onError={(m) => (errorMsg = m)}
    />
  {:else if activeTab === "intelligence"}
    <IntelligencePanel
      {bridge}
      onError={(m) => (errorMsg = m)}
      onUseTemplate={(body, label) => {
        capturedPromptText = body;
        capturedSourceLabel = label;
        activeTab = "prompt";
      }}
      onHighlightGraph={(payload) => {
        const matched = matchOverlayNodes(rawNodes, payload);
        highlightNodeIds = matched;
        overlayTitle = matched.size > 0 ? payload.title : null;
        if (payload.switchToGraph) {
          activeTab = "graph";
          const firstId = matched.values().next().value as string | undefined;
          if (firstId) selectedNodeId = firstId;
        }
      }}
    />
  {:else if activeTab === "analytics"}
    <AnalyticsPanel
      {bridge}
      onError={(m) => (errorMsg = m)}
      onPrivacyChanged={(v) => (localOnly = v)}
    />
  {:else if activeTab === "memory"}
    <section class="tp-panel">
      <div class="tp-panel-hdr">
        <h2>Persistent Project Memory ({visibleMemories.length})</h2>
        <select bind:value={memCategory} aria-label="Filter memory category">
          <option value="all">All Categories</option>
          <option value="architecture">Architecture</option>
          <option value="decision">Decision</option>
          <option value="contract">Contract</option>
          <option value="bug">Bug / Fix</option>
          <option value="summary">Summary</option>
        </select>
      </div>

      <div class="tp-form">
        <select bind:value={newMemCategory} aria-label="New memory category">
          <option value="architecture">architecture</option>
          <option value="decision">decision</option>
          <option value="contract">contract</option>
          <option value="bug">bug</option>
          <option value="summary">summary</option>
        </select>
        <input bind:value={newMemKey} placeholder="Unique key (e.g. adr_sqlite)" />
        <input bind:value={newMemRefs} placeholder="Source files (comma-separated)" />
        <textarea bind:value={newMemContent} placeholder="Decision, contract, or verified fix summary..."></textarea>
        <button type="button" class="tp-btn-primary" onclick={saveMemory}>Save Memory</button>
      </div>

      {#if visibleMemories.length === 0}
        <p class="tp-muted">No project memories recorded for this filter yet.</p>
      {:else}
        <div class="tp-grid">
          {#each visibleMemories as m}
            <article class="tp-card">
              <div class="tp-card-hdr">
                <strong>{m.key}</strong>
                <span class="tp-pill" class:err={m.freshness !== "fresh"}>{m.freshness}</span>
              </div>
              <p class="tp-meta">{m.category} · {m.updated_at}</p>
              <p>{m.content}</p>
              {#if m.stale_refs.length > 0}
                <p class="tp-warn">Modified on disk: {m.stale_refs.join(", ")}</p>
              {/if}
              <button type="button" class="tp-btn-danger" onclick={() => removeMemory(m.key)}>Delete</button>
            </article>
          {/each}
        </div>
      {/if}
    </section>
  {:else}
    <section class="tp-panel">
      <h2>Task-Aware Context Pack Preview</h2>
      <div class="tp-ctx-bar">
        <input bind:value={ctxQuery} placeholder="Enter symbol, feature, or bug query..." />
        <label>Budget: {ctxBudget} tok <input type="range" min="300" max="6000" step="100" bind:value={ctxBudget} /></label>
        <button type="button" class="tp-btn-primary" onclick={runContextPack}>Build Context Pack</button>
      </div>
      {#if ctxChunks.length > 0}
        <p class="tp-meta">
          Packed <strong>{ctxTokens}</strong> / {ctxBudget} est. tokens ({ctxReductionPct.toFixed(1)}% saved vs {ctxRawTokens}t raw repo) · Semantic hits: {ctxSemanticHits} · Deduplicated: {ctxDedup}
          {ctxStale.length > 0 ? ` · Live-reloaded stale files: ${ctxStale.join(", ")}` : ""}
        </p>
        <div class="tp-grid">
          {#each ctxChunks as c}
            <article class="tp-card">
              <div class="tp-card-hdr">
                <strong>{c.rel_path}:{c.start_line}-{c.end_line}</strong>
                <span class="tp-pill">{c.source_kind} · {c.freshness} · {c.estimated_tokens}t</span>
              </div>
              <pre>{c.snippet}</pre>
              <button type="button" onclick={() => bridge.openFile(c.rel_path, c.start_line)}>Open File</button>
            </article>
          {/each}
        </div>
      {:else}
        <p class="tp-muted">Run a query to inspect deduplicated, freshness-verified source chunks.</p>
      {/if}
    </section>
  {/if}
</main>

<style>
  :global(*, *::before, *::after) { box-sizing: border-box; }
  :global(body) {
    margin: 0;
    background: #07090f;
    color: #e2e8f0;
    font-family: Inter, system-ui, sans-serif;
  }
  .tp-shell { min-height: 100vh; display: flex; flex-direction: column; }
  .tp-topbar {
    display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between;
    gap: 10px; padding: 10px 16px; background: #0e131f; border-bottom: 1px solid #232d42;
  }
  .tp-brand, .tp-controls, .tp-tabs { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
  .tp-dot { width: 10px; height: 10px; border-radius: 50%; background: #22d3ee; box-shadow: 0 0 8px #22d3ee; }
  .tp-pill { font-size: 12px; padding: 2px 8px; border-radius: 999px; background: #151c2c; border: 1px solid #232d42; }
  .tp-status { color: #10b981; border-color: #10b981; }
  .tp-pill.err { color: #f43f5e; border-color: #f43f5e; }
  .tp-metrics, .tp-meta, .tp-muted { font-size: 12px; color: #94a3b8; font-variant-numeric: tabular-nums; }
  :global(input), :global(select), :global(textarea) {
    background: #151c2c; color: #e2e8f0; border: 1px solid #2b3852; border-radius: 6px; padding: 6px 10px;
    font-family: inherit; font-size: 13px;
  }
  :global(input:focus), :global(select:focus), :global(textarea:focus) {
    outline: none; border-color: #22d3ee; box-shadow: 0 0 0 1px rgba(34, 211, 238, 0.25);
  }
  :global(button) {
    background: #151c2c; color: #e2e8f0; border: 1px solid #2b3852; border-radius: 6px; padding: 6px 10px;
    cursor: pointer; font-family: inherit; font-size: 12px; transition: border-color 120ms ease, color 120ms ease;
  }
  :global(button:hover:not(:disabled)) { border-color: #38bdf8; color: #f8fafc; }
  :global(button:disabled) { opacity: 0.55; cursor: not-allowed; }
  .tp-guide-bar {
    display: flex; align-items: center; justify-content: space-between; gap: 10px;
    padding: 8px 16px; background: #0b1220; border-bottom: 1px solid #1e293b;
  }
  .tp-guide-steps { display: flex; flex-wrap: wrap; gap: 8px; flex: 1; }
  .tp-guide-step {
    flex: 1 1 220px; text-align: left; font-size: 11px; line-height: 1.4;
    background: #10192b; border: 1px solid #1e293b; color: #cbd5e1; padding: 6px 10px; border-radius: 6px;
  }
  .tp-guide-step strong { color: #22d3ee; }
  .tp-guide-btn { font-size: 11px; color: #94a3b8; }
  .tp-btn-primary { border-color: #22d3ee; color: #22d3ee; }
  .tp-btn-danger { border-color: #f43f5e; color: #f43f5e; }
  .tp-tabs button { text-transform: capitalize; }
  .tp-tabs button.active { border-color: #22d3ee; color: #22d3ee; }
  .tp-banner-error {
    display: flex; justify-content: space-between; align-items: center;
    padding: 8px 16px; background: #2a1219; color: #fda4af; border-bottom: 1px solid #f43f5e;
  }
  .tp-workspace {
    flex: 1; display: grid; grid-template-columns: auto 1fr; grid-template-rows: minmax(0, 1fr);
    height: calc(100vh - 92px); max-height: calc(100vh - 92px); min-height: 540px; overflow: hidden;
  }
  .tp-drawer { width: 268px; min-width: 268px; min-height: 0; height: 100%; background: #0b101b; border-right: 1px solid #232d42; padding: 12px; overflow: auto; }
  .tp-drawer.collapsed { width: 46px; min-width: 46px; padding: 12px 8px; }
  .tp-drawer-hdr { display: flex; justify-content: space-between; align-items: center; gap: 6px; margin-bottom: 10px; }
  .tp-drawer-title { font-weight: 600; font-size: 13px; color: #f8fafc; white-space: nowrap; }
  .tp-drawer-toggle { flex-shrink: 0; padding: 2px 8px; }
  .tp-filters { display: flex; gap: 10px; font-size: 12px; margin-bottom: 10px; flex-wrap: wrap; }
  .tp-tree { display: flex; flex-direction: column; gap: 6px; }
  .tp-folder-btn {
    width: 100%; display: flex; justify-content: space-between; align-items: center;
    background: transparent; border: none; color: #94a3b8; padding: 4px 2px; font-size: 11px; text-align: left;
  }
  .tp-folder-btn:hover { color: #e2e8f0; }
  .tp-count { background: #151c2c; border-radius: 999px; padding: 1px 6px; font-size: 10px; }
  .tp-file-list { list-style: none; padding: 0 0 0 6px; margin: 0; display: flex; flex-direction: column; gap: 3px; }
  .tp-file-list button {
    width: 100%; display: flex; align-items: center; gap: 6px; text-align: left; font-size: 12px; padding: 5px 7px;
  }
  .tp-file-list button.selected { border-color: #22d3ee; color: #22d3ee; background: #111b2e; }
  .tp-lang-badge {
    font-family: monospace; font-size: 9px; font-weight: 700; padding: 1px 4px; border-radius: 4px;
    background: #151c2c; color: #22d3ee; border: 1px solid #232d42; flex-shrink: 0;
  }
  .tp-file-name { flex: 1; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .tp-sym-cnt { font-size: 10px; color: #64748b; font-variant-numeric: tabular-nums; }
  .tp-canvas-area { position: relative; display: flex; align-items: center; justify-content: center; overflow: hidden; min-height: 540px; }
  .tp-overlay-pill {
    position: absolute; top: 14px; left: 50%; transform: translateX(-50%); z-index: 6;
    display: inline-flex; align-items: center; gap: 10px;
    padding: 5px 10px 5px 12px; border-radius: 999px;
    background: rgba(127, 29, 29, 0.85); border: 1px solid #f43f5e; color: #ffe4e6;
    font-size: 12px; font-weight: 500; box-shadow: 0 8px 24px rgba(0, 0, 0, 0.5);
  }
  .tp-overlay-pill button { padding: 2px 8px; font-size: 11px; border-color: #fda4af; color: #ffe4e6; background: rgba(15, 23, 42, 0.65); }
  .tp-inspector {
    position: absolute; right: 14px; top: 14px; width: 370px; max-width: calc(100% - 28px);
    max-height: calc(100% - 140px); display: flex; flex-direction: column; gap: 10px;
    background: rgba(14, 19, 31, 0.95); border: 1px solid #334155; border-radius: 10px; padding: 14px;
    box-shadow: 0 18px 40px rgba(0, 0, 0, 0.65); backdrop-filter: blur(10px); z-index: 6; overflow: auto;
  }
  .tp-insp-hdr { display: flex; justify-content: space-between; align-items: flex-start; gap: 8px; }
  .tp-insp-hdr h3 { margin: 0; font-size: 15px; color: #f8fafc; word-break: break-all; }
  .tp-close-btn { padding: 2px 7px; font-size: 12px; }
  .tp-path { margin: 0; font-family: monospace; font-size: 11px; color: #22d3ee; word-break: break-all; }
  .tp-insp-actions { display: flex; gap: 8px; flex-wrap: wrap; }
  .tp-insp-sub { font-size: 11px; font-weight: 600; color: #94a3b8; margin-bottom: 6px; text-transform: uppercase; letter-spacing: 0.04em; }
  .tp-chip-wrap { display: flex; flex-wrap: wrap; gap: 4px; }
  .tp-nb-chip { font-size: 11px; padding: 3px 7px; display: inline-flex; gap: 5px; align-items: center; }
  .tp-nb-dir { color: #a855f7; font-size: 10px; }
  .tp-code-box { border: 1px solid #232d42; border-radius: 8px; background: #060911; overflow: hidden; }
  .tp-code-meta { font-size: 10px; color: #94a3b8; padding: 5px 8px; border-bottom: 1px solid #1e293b; background: #0b101b; }
  .tp-code-scroll { max-height: 230px; overflow: auto; padding: 6px 0; font-family: "JetBrains Mono", Consolas, monospace; font-size: 11px; line-height: 1.45; }
  .tp-code-line { display: flex; padding: 0 8px; white-space: pre; }
  .tp-code-line.target { background: rgba(34, 211, 238, 0.14); border-left: 2px solid #22d3ee; }
  .tp-ln { width: 34px; color: #475569; user-select: none; flex-shrink: 0; text-align: right; padding-right: 10px; }
  .tok-keyword { color: #c084fc; }
  .tok-string { color: #fde68a; }
  .tok-comment { color: #64748b; font-style: italic; }
  .tok-number { color: #34d399; }
  .tok-type { color: #38bdf8; }
  .tp-empty { text-align: center; max-width: 440px; padding: 32px; background: #0e131f; border: 1px solid #232d42; border-radius: 10px; }
  .tp-panel { padding: 16px; display: flex; flex-direction: column; gap: 14px; }
  .tp-panel-hdr, .tp-ctx-bar, .tp-card-hdr { display: flex; justify-content: space-between; align-items: center; gap: 10px; flex-wrap: wrap; }
  .tp-form { display: grid; gap: 8px; max-width: 720px; background: #0e131f; padding: 12px; border: 1px solid #232d42; border-radius: 8px; }
  .tp-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(300px, 1fr)); gap: 12px; }
  .tp-card { background: #0e131f; border: 1px solid #232d42; border-radius: 8px; padding: 12px; display: flex; flex-direction: column; gap: 8px; }
  .tp-card pre { background: #07090f; padding: 8px; border-radius: 6px; overflow: auto; max-height: 180px; font-size: 11px; }
  .tp-warn { color: #f59e0b; font-size: 12px; }
  @media (max-width: 780px) {
    .tp-workspace { position: relative; grid-template-columns: auto 1fr; }
    .tp-drawer { position: absolute; left: 0; top: 0; bottom: 0; z-index: 8; box-shadow: 12px 0 32px rgba(0, 0, 0, 0.65); }
    .tp-drawer.collapsed { width: 42px; min-width: 42px; position: static; box-shadow: none; }
  }
</style>
