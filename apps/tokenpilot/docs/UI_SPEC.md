# TokenPilot — UI/UX & Design System Specification

Visual direction inspired by the supplied GitNexus knowledge graph reference: high-contrast dark obsidian workbench with luminous semantic node accents, crisp monospace metrics, and zero clutter.

## 1. Design Tokens
- **Surfaces:** Canvas `#07090F`, Panel `#0E131F`, Elevated `#151C2C`, Hairline Border `#232D42`.
- **Semantic Accents:** Graph/Primary Cyan `#22D3EE`, Edge/Semantic Violet `#A855F7`, Verified/Fresh Emerald `#10B981`, Warning Amber `#F59E0B`, Stale/Error Rose `#F43F5E`.
- **Typography:** UI `Inter / system-ui`, Code & Token Counters `JetBrains Mono / Consolas` with `tabular-nums`. Contrast >= `4.5:1` (WCAG AA).

## 2. Screen Inventory & Navigation Map
1. **Activity Sidebar (VS Code / Antigravity Native Tree Views):**
   - `Index Status & Freshness` (indexed files, stale count, one-click Re-index)
   - `Project Memory` (Architecture, Decisions, Verified Fixes, Limitations)
   - `Quick Actions` (Open Graph, Open Prompt Workbench, Open Analytics)
2. **Knowledge Graph Explorer (Webview Tab):**
   - **Left Collapsible Explorer:** Nested folder tree with language badges (`RS`, `TS`, `SV`, `PY`, `MD`), symbol counts per file, and Node/Edge type filters (`File`, `Symbol`, `Requirement`).
   - **Top Command Bar:** Node/symbol search (`Ctrl+K`), Host Transport indicator (`IDE Host` / `WS Live` / `HTTP Live`), `Semantic Ready / Indexing / Stale` status pill, live `Nodes / Edges` counter, Zoom/Fit/Re-Layout controls.
   - **Center Interactive Canvas (`KnowledgeGraphCanvas`):** 60 FPS Force-Directed HTML5 Canvas with ambient radial cluster glows, curved directional Bezier edges, animated pulse dots on active connections, hover spotlight dimming, node drag-to-pin, wheel/drag zoom+pan, live bottom-right Minimap, and Slide-Over Code Inspector backed by `workspace.read_file` syntax highlighting.
3. **Prompt Optimization Workbench (Webview Tab):**
   - Input box + capture source selector (`Manual`, `Editor Selection`, `Clipboard`, `Template`).
   - Mode selector (`Conservative`, `Balanced`, `Aggressive`) + model tokenizer picker (`gpt-4o`, `gpt-4`, `claude-sonnet`, `gemini-pro`, `ollama`) + Side-by-Side / Word-Level Inline Visual Diff toggle.
   - Multi-model token & USD/1K cost-savings meters (`GPT-4o`, `Claude Sonnet`, `Gemini Pro`, `Ollama`), clickable Mandatory-Requirement Lock Chips (with missing-clause re-injection + custom pin), and one-click **Optimize + Minimal Repo Context Pack** bundle export & `Approve, Record & Copy` workflow + audit history drawer.
4. **Development Intelligence Panel (`Intelligence` Webview Tab):**
   - Symbol Explanation (`intel.explain`), Change-Impact Blast Radius + Focused Test selector (`intel.impact`, `intel.select_tests`), Root-Cause Analysis & verified issue memory (`intel.rca`), Security & Architecture Drift scan (`intel.review`), Task Decomposer & prompt template loader (`intel.decompose`, `intel.templates`), and privacy-aware Model / Local-LLM Router (`intel.route`), directly linked to `KnowledgeGraphCanvas` crimson/rose node spotlight overlays.
5. **Memory, Context & Analytics Tabs (`Memory`, `Context`, `Analytics`):**
   - Persistent Project Memory CRUD with live freshness checks, hybrid Context Pack token-budget preview, and Analytics charts (Original vs. Optimized tokens, Repeated Context Avoided, Measured vs. Estimated badge, Budget Cap input, Privacy Local-Only toggle, Secret Redactor preview).

## 3. Responsive Breakpoints, Accessibility & States
- **Breakpoints:** Compact sidebar (`< 480px` single-column accordion), Split workbench (`480px–1024px`), Full multi-pane workbench (`> 1024px`).
- **Accessibility:** Full keyboard navigation (`Tab`, `Arrow` keys, `Enter` inspect, `Escape` close drawer), `aria-label` on graph controls and status pills, reduced-motion respect (`prefers-reduced-motion`).
- **Mandatory Explicit States:** Every view implements distinct **Loading** (progress/skeleton), **Empty** (first-run "Index Workspace" CTA), **Offline/Local-Only** (explicit privacy badge), **Error** (actionable retry + log link), and **Success** states.
