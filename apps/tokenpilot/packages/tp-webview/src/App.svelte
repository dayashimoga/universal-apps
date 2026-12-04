<script lang="ts">
  interface Props {
    coreStatus?: string;
    localOnly?: boolean;
  }
  let { coreStatus = "Ready", localOnly = true }: Props = $props();
  let activeTab = $state<"graph" | "prompt" | "memory" | "analytics">("graph");
</script>

<main class="tp-shell">
  <header class="tp-topbar">
    <div class="tp-brand">
      <span class="tp-dot"></span>
      <strong>TokenPilot</strong>
      <span class="tp-badge">{localOnly ? "Local-Only" : "Remote Opt-In"}</span>
      <span class="tp-badge tp-ready">{coreStatus}</span>
    </div>
    <nav class="tp-tabs" aria-label="Workbench Views">
      {#each ["graph", "prompt", "memory", "analytics"] as tab}
        <button
          type="button"
          class:active={activeTab === tab}
          onclick={() => (activeTab = tab as typeof activeTab)}
        >
          {tab}
        </button>
      {/each}
    </nav>
  </header>

  <section class="tp-stage" aria-live="polite">
    {#if activeTab === "graph"}
      <div class="tp-card">
        <h2>Project Knowledge Graph</h2>
        <p>Rust + Tree-sitter + SQLite/FTS5 core bridge active. Indexing module lands in Phase 1.3.</p>
      </div>
    {:else if activeTab === "prompt"}
      <div class="tp-card">
        <h2>Prompt Optimization Workbench</h2>
        <p>Side-by-side retention-verified prompt compression lands in Stage 2.</p>
      </div>
    {:else if activeTab === "memory"}
      <div class="tp-card">
        <h2>Persistent Project Memory</h2>
        <p>Freshness-checked architectural memory store lands in Phase 1.5.</p>
      </div>
    {:else}
      <div class="tp-card">
        <h2>Token &amp; Privacy Analytics</h2>
        <p>Measured vs. estimated token tracking lands in Stage 2.</p>
      </div>
    {/if}
  </section>
</main>

<style>
  :global(body) {
    margin: 0;
    background: #07090f;
    color: #e2e8f0;
    font-family: Inter, system-ui, sans-serif;
  }
  .tp-shell {
    min-height: 100vh;
    display: flex;
    flex-direction: column;
  }
  .tp-topbar {
    display: flex;
    flex-wrap: wrap;
    justify-content: space-between;
    align-items: center;
    padding: 12px 16px;
    background: #0e131f;
    border-bottom: 1px solid #232d42;
    gap: 12px;
  }
  .tp-brand {
    display: flex;
    align-items: center;
    gap: 8px;
  }
  .tp-dot {
    width: 10px;
    height: 10px;
    border-radius: 50%;
    background: #22d3ee;
    box-shadow: 0 0 8px #22d3ee;
  }
  .tp-badge {
    font-size: 12px;
    padding: 2px 8px;
    border-radius: 999px;
    background: #151c2c;
    border: 1px solid #232d42;
  }
  .tp-ready {
    color: #10b981;
    border-color: #10b981;
  }
  .tp-tabs {
    display: flex;
    gap: 6px;
  }
  .tp-tabs button {
    background: #151c2c;
    color: #cbd5e1;
    border: 1px solid #232d42;
    border-radius: 6px;
    padding: 6px 12px;
    text-transform: capitalize;
    cursor: pointer;
  }
  .tp-tabs button.active {
    border-color: #22d3ee;
    color: #22d3ee;
  }
  .tp-stage {
    padding: 20px;
  }
  .tp-card {
    background: #0e131f;
    border: 1px solid #232d42;
    border-radius: 10px;
    padding: 20px;
    max-width: 720px;
  }
</style>
