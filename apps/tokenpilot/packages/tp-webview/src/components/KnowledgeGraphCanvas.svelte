<script lang="ts">
  import { onMount, untrack } from "svelte";
  import {
    connectedNeighborhood,
    hitTestNode,
    initForceGraph,
    screenToWorld,
    stepForceSimulation,
    type CameraViewport,
    type ForceGraphState,
    type ForceNode,
  } from "../lib/forceGraph";
  import { colorForEdge, type RawGraphEdge, type RawGraphNode } from "../lib/graphLayout";

  interface Props {
    nodes: RawGraphNode[];
    edges: RawGraphEdge[];
    selectedNodeId: string | null;
    highlightedIds?: Set<string>;
    onSelect: (id: string | null) => void;
  }

  let { nodes, edges, selectedNodeId, highlightedIds = new Set(), onSelect }: Props = $props();

  let containerEl = $state<HTMLDivElement | null>(null);
  let mainCanvas = $state<HTMLCanvasElement | null>(null);
  let miniCanvas = $state<HTMLCanvasElement | null>(null);
  let width = $state(920);
  let height = $state(580);
  let camera = $state<CameraViewport>({ tx: 0, ty: 0, scale: 0.95 });
  let hoveredNode = $state<ForceNode | null>(null);
  let hoverPos = $state({ x: 0, y: 0 });
  let draggingNode = $state<ForceNode | null>(null);
  let panning = $state(false);
  let panOrigin = { x: 0, y: 0, tx: 0, ty: 0 };
  let didDragMove = false;
  let pulsePhase = 0;

  let graphState: ForceGraphState = { nodes: [], edges: [], nodeMap: new Map(), alpha: 0 };

  function rebuildGraph(): void {
    graphState = initForceGraph(nodes, edges);
    for (let i = 0; i < 95; i++) {
      stepForceSimulation(graphState, 0.975);
    }
    graphState.alpha = 0.45;
  }

  export function fitViewport(): void {
    if (graphState.nodes.length === 0) {
      camera = { tx: 0, ty: 0, scale: 1 };
      return;
    }
    let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
    for (const nd of graphState.nodes) {
      if (nd.x < minX) minX = nd.x;
      if (nd.x > maxX) maxX = nd.x;
      if (nd.y < minY) minY = nd.y;
      if (nd.y > maxY) maxY = nd.y;
    }
    const spanX = Math.max(120, maxX - minX + 90);
    const spanY = Math.max(120, maxY - minY + 90);
    const nextScale = Math.max(0.28, Math.min(2.2, Math.min(width / spanX, height / spanY) * 0.9));
    const cx = (minX + maxX) / 2;
    const cy = (minY + maxY) / 2;
    camera = { tx: -cx * nextScale, ty: -cy * nextScale, scale: nextScale };
  }

  $effect(() => {
    void nodes;
    void edges;
    rebuildGraph();
    fitViewport();
    requestDraw();
  });

  $effect(() => {
    void camera;
    void highlightedIds;
    requestDraw();
  });

  $effect(() => {
    if (!selectedNodeId) return;
    const target = graphState.nodeMap.get(selectedNodeId);
    if (target) {
      untrack(() => {
        camera = {
          ...camera,
          tx: -target.x * camera.scale,
          ty: -target.y * camera.scale,
        };
      });
    }
  });

  function drawScene(): void {
    if (!mainCanvas) return;
    const ctx = mainCanvas.getContext("2d");
    if (!ctx) return;

    const dpr = typeof window !== "undefined" ? Math.min(2, window.devicePixelRatio || 1) : 1;
    const targetW = Math.max(1, Math.floor(width * dpr));
    const targetH = Math.max(1, Math.floor(height * dpr));
    if (mainCanvas.width !== targetW || mainCanvas.height !== targetH) {
      mainCanvas.width = targetW;
      mainCanvas.height = targetH;
    }

    ctx.save();
    ctx.scale(dpr, dpr);

    // 1. Obsidian radial gradient backdrop + subtle grid dots
    const bg = ctx.createRadialGradient(width * 0.5, height * 0.45, 30, width * 0.5, height * 0.5, Math.max(width, height) * 0.72);
    bg.addColorStop(0, "#0D1528");
    bg.addColorStop(0.55, "#070B14");
    bg.addColorStop(1, "#04060B");
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, width, height);

    const gridStep = Math.max(24, 42 * camera.scale);
    const offX = ((width / 2 + camera.tx) % gridStep + gridStep) % gridStep;
    const offY = ((height / 2 + camera.ty) % gridStep + gridStep) % gridStep;
    ctx.fillStyle = "rgba(148, 163, 184, 0.12)";
    for (let gx = offX; gx < width; gx += gridStep) {
      for (let gy = offY; gy < height; gy += gridStep) {
        ctx.fillRect(gx, gy, 1.2, 1.2);
      }
    }

    ctx.translate(width / 2 + camera.tx, height / 2 + camera.ty);
    ctx.scale(camera.scale, camera.scale);

    const focusId = selectedNodeId;
    const activeSet = connectedNeighborhood(focusId, graphState.edges);
    const hasSpotlight = activeSet.size > 0 || highlightedIds.size > 0;

    // 2. Ambient luminous cluster glows behind high-degree file hubs or overlay targets
    for (const nd of graphState.nodes) {
      const isHighlighted = highlightedIds.has(nd.id);
      if (!isHighlighted && nd.kind !== "file" && nd.kind !== "requirement") continue;
      if (hasSpotlight && !activeSet.has(nd.id) && !isHighlighted) continue;
      const glowR = isHighlighted ? nd.radius * 4.4 : nd.radius * 3.8;
      const halo = ctx.createRadialGradient(nd.x, nd.y, 1, nd.x, nd.y, glowR);
      halo.addColorStop(0, isHighlighted ? "rgba(244, 63, 94, 0.42)" : `${nd.color}36`);
      halo.addColorStop(1, isHighlighted ? "rgba(244, 63, 94, 0)" : `${nd.color}00`);
      ctx.fillStyle = halo;
      ctx.beginPath();
      ctx.arc(nd.x, nd.y, glowR, 0, Math.PI * 2);
      ctx.fill();
    }

    // 3. Curved quadratic Bezier directional edges
    for (let i = 0; i < graphState.edges.length; i++) {
      const e = graphState.edges[i];
      const src = graphState.nodeMap.get(e.source);
      const dst = graphState.nodeMap.get(e.target);
      if (!src || !dst) continue;
      const focusLit =
        activeSet.has(src.id) &&
        activeSet.has(dst.id) &&
        (src.id === focusId || dst.id === focusId);
      const overlayLit = highlightedIds.has(src.id) || highlightedIds.has(dst.id);
      const isLit = !hasSpotlight || focusLit || overlayLit;
      const color = colorForEdge(e.kind);

      const dx = dst.x - src.x;
      const dy = dst.y - src.y;
      const mx = (src.x + dst.x) * 0.5 - dy * 0.12;
      const my = (src.y + dst.y) * 0.5 + dx * 0.12;

      ctx.strokeStyle = color;
      ctx.globalAlpha = isLit ? (focusId ? 0.88 : e.kind === "defines" ? 0.28 : 0.52) : 0.08;
      ctx.lineWidth = isLit && focusId ? 1.8 / Math.max(0.6, camera.scale * 0.6) : 1.05;
      ctx.beginPath();
      ctx.moveTo(src.x, src.y);
      ctx.quadraticCurveTo(mx, my, dst.x, dst.y);
      ctx.stroke();

      // Traveling signal pulse along highlighted or focused edges
      if ((focusId || highlightedIds.size > 0) && isLit) {
        const t = (pulsePhase + i * 0.17) % 1;
        const px = (1 - t) * (1 - t) * src.x + 2 * (1 - t) * t * mx + t * t * dst.x;
        const py = (1 - t) * (1 - t) * src.y + 2 * (1 - t) * t * my + t * t * dst.y;
        ctx.fillStyle = "#F8FAFC";
        ctx.globalAlpha = 0.95;
        ctx.beginPath();
        ctx.arc(px, py, 2.2, 0, Math.PI * 2);
        ctx.fill();
      }
    }

    // 4. Crisp semantic nodes & labels
    ctx.textBaseline = "middle";
    for (const nd of graphState.nodes) {
      const isSelected = nd.id === selectedNodeId;
      const isHovered = nd.id === hoveredNode?.id;
      const isHighlighted = highlightedIds.has(nd.id);
      const isLit = !hasSpotlight || activeSet.has(nd.id) || isHighlighted;

      ctx.globalAlpha = isLit ? 1 : 0.14;

      if (isHighlighted || isSelected || isHovered) {
        ctx.strokeStyle = isHighlighted ? "#F43F5E" : "#FFFFFF";
        ctx.lineWidth = 2.2;
        ctx.beginPath();
        ctx.arc(nd.x, nd.y, nd.radius + 4, 0, Math.PI * 2);
        ctx.stroke();
      }

      ctx.fillStyle = nd.color;
      ctx.beginPath();
      ctx.arc(nd.x, nd.y, isSelected || isHovered ? nd.radius * 1.18 : nd.radius, 0, Math.PI * 2);
      ctx.fill();

      ctx.strokeStyle = "#060911";
      ctx.lineWidth = 1.4;
      ctx.stroke();

      const showLabel =
        isSelected ||
        isHovered ||
        isHighlighted ||
        nd.kind === "file" ||
        nd.kind === "requirement" ||
        (camera.scale > 1.25 && isLit);

      if (showLabel) {
        ctx.font = nd.kind === "file" || isSelected ? "600 10.5px ui-monospace, Consolas, monospace" : "500 9.5px ui-monospace, Consolas, monospace";
        ctx.fillStyle = isSelected || isHovered ? "#F8FAFC" : "#CBD5E1";
        ctx.fillText(nd.label, nd.x + nd.radius + 5, nd.y);
      }
    }

    ctx.restore();
    drawMinimap();
  }

  function drawMinimap(): void {
    if (!miniCanvas) return;
    const ctx = miniCanvas.getContext("2d");
    if (!ctx) return;
    const mw = 156;
    const mh = 104;
    ctx.clearRect(0, 0, mw, mh);
    ctx.fillStyle = "rgba(10, 15, 28, 0.92)";
    ctx.fillRect(0, 0, mw, mh);

    if (graphState.nodes.length === 0) return;
    let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
    for (const nd of graphState.nodes) {
      if (nd.x < minX) minX = nd.x;
      if (nd.x > maxX) maxX = nd.x;
      if (nd.y < minY) minY = nd.y;
      if (nd.y > maxY) maxY = nd.y;
    }
    const spanX = Math.max(100, maxX - minX + 40);
    const spanY = Math.max(100, maxY - minY + 40);
    const mScale = Math.min((mw - 12) / spanX, (mh - 12) / spanY);
    const cx = (minX + maxX) / 2;
    const cy = (minY + maxY) / 2;

    for (const nd of graphState.nodes) {
      const mx = mw / 2 + (nd.x - cx) * mScale;
      const my = mh / 2 + (nd.y - cy) * mScale;
      ctx.fillStyle = nd.id === selectedNodeId ? "#FFFFFF" : nd.color;
      ctx.fillRect(mx - 1, my - 1, nd.kind === "file" ? 3 : 2, nd.kind === "file" ? 3 : 2);
    }

    // Current viewport rectangle in minimap coordinates
    const topLeft = screenToWorld(0, 0, width, height, camera);
    const botRight = screenToWorld(width, height, width, height, camera);
    const rx = mw / 2 + (topLeft.x - cx) * mScale;
    const ry = mh / 2 + (topLeft.y - cy) * mScale;
    const rw = (botRight.x - topLeft.x) * mScale;
    const rh = (botRight.y - topLeft.y) * mScale;
    ctx.strokeStyle = "#22D3EE";
    ctx.lineWidth = 1;
    ctx.strokeRect(rx, ry, rw, rh);
  }

  function pointerCoords(ev: PointerEvent | WheelEvent): { sx: number; sy: number } {
    const rect = mainCanvas!.getBoundingClientRect();
    return { sx: ev.clientX - rect.left, sy: ev.clientY - rect.top };
  }

  function onPointerDown(ev: PointerEvent): void {
    if (!mainCanvas) return;
    const { sx, sy } = pointerCoords(ev);
    const world = screenToWorld(sx, sy, width, height, camera);
    const hit = hitTestNode(graphState.nodes, world.x, world.y, camera.scale);
    didDragMove = false;
    if (hit) {
      draggingNode = hit;
      hit.pinned = true;
      graphState.alpha = Math.max(graphState.alpha, 0.35);
      mainCanvas.setPointerCapture(ev.pointerId);
    } else {
      panning = true;
      panOrigin = { x: ev.clientX, y: ev.clientY, tx: camera.tx, ty: camera.ty };
      mainCanvas.setPointerCapture(ev.pointerId);
    }
  }

  function onPointerMove(ev: PointerEvent): void {
    if (!mainCanvas) return;
    const { sx, sy } = pointerCoords(ev);
    if (draggingNode) {
      didDragMove = true;
      const world = screenToWorld(sx, sy, width, height, camera);
      draggingNode.x = world.x;
      draggingNode.y = world.y;
      graphState.alpha = Math.max(graphState.alpha, 0.25);
      return;
    }
    if (panning) {
      const dx = ev.clientX - panOrigin.x;
      const dy = ev.clientY - panOrigin.y;
      if (Math.hypot(dx, dy) > 3) didDragMove = true;
      camera = { ...camera, tx: panOrigin.tx + dx, ty: panOrigin.ty + dy };
      return;
    }
    const world = screenToWorld(sx, sy, width, height, camera);
    const nextHover = hitTestNode(graphState.nodes, world.x, world.y, camera.scale);
    if (nextHover?.id !== hoveredNode?.id) {
      hoveredNode = nextHover;
      requestDraw();
    }
    if (nextHover) {
      hoverPos = { x: sx, y: sy };
    }
  }

  function onPointerLeave(): void {
    if (hoveredNode !== null) {
      hoveredNode = null;
      requestDraw();
    }
  }

  function onPointerUp(ev: PointerEvent): void {
    if (mainCanvas?.hasPointerCapture(ev.pointerId)) {
      mainCanvas.releasePointerCapture(ev.pointerId);
    }
    if (draggingNode) {
      const clicked = !didDragMove ? draggingNode : null;
      draggingNode.pinned = false;
      draggingNode = null;
      if (clicked) {
        onSelect(clicked.id);
      }
      return;
    }
    if (panning) {
      panning = false;
      if (!didDragMove) {
        onSelect(null);
      }
    }
  }

  function onWheel(ev: WheelEvent): void {
    ev.preventDefault();
    if (!mainCanvas) return;
    const { sx, sy } = pointerCoords(ev);
    const before = screenToWorld(sx, sy, width, height, camera);
    const factor = ev.deltaY < 0 ? 1.12 : 0.89;
    const nextScale = Math.max(0.2, Math.min(3.5, camera.scale * factor));
    camera = {
      scale: nextScale,
      tx: sx - width / 2 - before.x * nextScale,
      ty: sy - height / 2 - before.y * nextScale,
    };
  }

  function zoomBy(factor: number): void {
    const nextScale = Math.max(0.2, Math.min(3.5, camera.scale * factor));
    camera = {
      scale: nextScale,
      tx: (camera.tx / camera.scale) * nextScale,
      ty: (camera.ty / camera.scale) * nextScale,
    };
  }

  let rafId = 0;
  let drawRequested = false;

  function shouldAnimate(): boolean {
    return (
      graphState.alpha > 0.015 ||
      panning ||
      Boolean(draggingNode) ||
      Boolean(selectedNodeId) ||
      highlightedIds.size > 0
    );
  }

  function requestDraw(): void {
    if (drawRequested || typeof requestAnimationFrame === "undefined") return;
    drawRequested = true;
    rafId = requestAnimationFrame(tick);
  }

  function tick(): void {
    drawRequested = false;
    pulsePhase = (pulsePhase + 0.015) % 1;
    if (graphState.alpha > 0.015) {
      stepForceSimulation(graphState, 0.978);
    }
    drawScene();
    if (shouldAnimate()) {
      requestDraw();
    }
  }

  onMount(() => {
    const ro = new ResizeObserver((entries) => {
      for (const entry of entries) {
        const nextW = Math.max(320, entry.contentRect.width);
        const nextH = Math.max(360, entry.contentRect.height);
        if (nextW !== width || nextH !== height) {
          width = nextW;
          height = nextH;
          requestDraw();
        }
      }
    });
    if (containerEl) ro.observe(containerEl);
    requestDraw();

    return () => {
      cancelAnimationFrame(rafId);
      ro.disconnect();
    };
  });
</script>

<div class="tp-graph-stage" bind:this={containerEl}>
  <canvas
    bind:this={mainCanvas}
    class="tp-graph-canvas"
    class:grabbing={panning || Boolean(draggingNode)}
    aria-label="Interactive Force-Directed Project Knowledge Graph"
    onpointerdown={onPointerDown}
    onpointermove={onPointerMove}
    onpointerup={onPointerUp}
    onpointerleave={onPointerLeave}
    onwheel={onWheel}
  ></canvas>

  {#if hoveredNode}
    <div
      class="tp-tooltip"
      style="left: {Math.min(width - 210, hoverPos.x + 14)}px; top: {Math.max(10, hoverPos.y - 12)}px;"
    >
      <div class="tp-tt-title">
        <span class="tp-tt-dot" style="background: {hoveredNode.color};"></span>
        <strong>{hoveredNode.label}</strong>
      </div>
      <div class="tp-tt-meta">{hoveredNode.kind} · {hoveredNode.degree} connections</div>
      {#if hoveredNode.rel_path}
        <div class="tp-tt-path">{hoveredNode.rel_path}{hoveredNode.line ? `:${hoveredNode.line}` : ""}</div>
      {/if}
    </div>
  {/if}

  <div class="tp-legend">
    <span><i style="background:#22D3EE"></i> Files</span>
    <span><i style="background:#A855F7"></i> Symbols</span>
    <span><i style="background:#10B981"></i> Tests</span>
    <span><i style="background:#F59E0B"></i> Reqs</span>
  </div>

  <div class="tp-hud-controls">
    <div class="tp-zoom-group">
      <button type="button" title="Zoom In" onclick={() => zoomBy(1.22)}>+</button>
      <button type="button" title="Zoom Out" onclick={() => zoomBy(0.82)}>−</button>
      <button type="button" title="Fit Graph" onclick={fitViewport}>Fit</button>
      <button type="button" title="Re-cluster Physics" onclick={() => { graphState.alpha = 0.85; requestDraw(); }}>Re-Layout</button>
    </div>
    <canvas bind:this={miniCanvas} width="156" height="104" class="tp-minimap" aria-hidden="true"></canvas>
  </div>
</div>

<style>
  .tp-graph-stage { position: relative; width: 100%; height: 100%; min-height: 540px; overflow: hidden; }
  .tp-graph-canvas { width: 100%; height: 100%; display: block; cursor: grab; }
  .tp-graph-canvas.grabbing { cursor: grabbing; }
  .tp-tooltip {
    position: absolute; pointer-events: none; z-index: 5;
    background: rgba(14, 19, 31, 0.94); border: 1px solid #334155;
    border-radius: 8px; padding: 8px 10px; min-width: 170px; max-width: 260px;
    box-shadow: 0 10px 30px rgba(0, 0, 0, 0.55); backdrop-filter: blur(8px);
  }
  .tp-tt-title { display: flex; align-items: center; gap: 6px; font-size: 12px; color: #f8fafc; }
  .tp-tt-dot { width: 8px; height: 8px; border-radius: 50%; flex-shrink: 0; }
  .tp-tt-meta, .tp-tt-path { font-size: 11px; color: #94a3b8; margin-top: 2px; word-break: break-all; }
  .tp-legend {
    position: absolute; left: 14px; bottom: 14px; display: flex; gap: 10px;
    background: rgba(14, 19, 31, 0.88); border: 1px solid #232d42;
    border-radius: 999px; padding: 5px 12px; font-size: 11px; color: #cbd5e1;
    backdrop-filter: blur(6px);
  }
  .tp-legend span { display: inline-flex; align-items: center; gap: 5px; }
  .tp-legend i { width: 8px; height: 8px; border-radius: 50%; display: inline-block; }
  .tp-hud-controls { position: absolute; right: 14px; bottom: 14px; display: flex; flex-direction: column; align-items: flex-end; gap: 8px; }
  .tp-zoom-group { display: flex; gap: 4px; background: rgba(14, 19, 31, 0.88); border: 1px solid #232d42; border-radius: 8px; padding: 4px; }
  .tp-zoom-group button { background: #151c2c; color: #e2e8f0; border: 1px solid #232d42; border-radius: 5px; padding: 4px 8px; font-size: 12px; cursor: pointer; }
  .tp-zoom-group button:hover { border-color: #22d3ee; color: #22d3ee; }
  .tp-minimap { border: 1px solid #232d42; border-radius: 8px; box-shadow: 0 6px 20px rgba(0, 0, 0, 0.45); pointer-events: none; }
</style>
