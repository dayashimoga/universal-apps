import { colorForNode, type RawGraphEdge, type RawGraphNode } from "./graphLayout.js";

export interface ForceNode extends RawGraphNode {
  x: number;
  y: number;
  vx: number;
  vy: number;
  radius: number;
  color: string;
  degree: number;
  clusterKey: string;
  pinned?: boolean;
}

export interface ForceGraphState {
  nodes: ForceNode[];
  edges: RawGraphEdge[];
  nodeMap: Map<string, ForceNode>;
  alpha: number;
}

export interface CameraViewport {
  tx: number;
  ty: number;
  scale: number;
}

function hashClusterAngle(key: string): number {
  let h = 2166136261;
  for (let i = 0; i < key.length; i++) {
    h ^= key.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return ((h >>> 0) % 6283) / 1000;
}

function clusterForNode(node: RawGraphNode): string {
  if (node.kind === "requirement") return "__requirements__";
  const p = node.rel_path ?? "";
  const slash = p.indexOf("/");
  if (slash > 0) return p.slice(0, slash);
  const bslash = p.indexOf("\\");
  if (bslash > 0) return p.slice(0, bslash);
  return "__root__";
}

/**
 * Initialize force-directed physics nodes with semantic directory-clustered seed positions.
 */
export function initForceGraph(
  rawNodes: RawGraphNode[],
  rawEdges: RawGraphEdge[],
): ForceGraphState {
  const degreeMap = new Map<string, number>();
  for (const e of rawEdges) {
    degreeMap.set(e.source, (degreeMap.get(e.source) ?? 0) + 1);
    degreeMap.set(e.target, (degreeMap.get(e.target) ?? 0) + 1);
  }

  const nodes: ForceNode[] = rawNodes.map((n, idx) => {
    const deg = degreeMap.get(n.id) ?? 0;
    const clusterKey = clusterForNode(n);
    const clusterAngle = hashClusterAngle(clusterKey);
    const clusterRadius = clusterKey === "__requirements__" ? 280 : 185;
    const jitterAngle = (idx * 2.399963) % (Math.PI * 2);
    const jitterR = n.kind === "file" ? 45 + (idx % 4) * 18 : 70 + (idx % 6) * 14;
    const x = Math.cos(clusterAngle) * clusterRadius + Math.cos(jitterAngle) * jitterR;
    const y = Math.sin(clusterAngle) * clusterRadius + Math.sin(jitterAngle) * jitterR;
    const baseRadius = n.kind === "file" ? 9.5 : n.kind === "requirement" ? 8.5 : 5;
    const radius = Math.min(18, baseRadius + Math.sqrt(deg) * 1.15);

    return {
      ...n,
      x,
      y,
      vx: 0,
      vy: 0,
      radius,
      color: colorForNode(n),
      degree: deg,
      clusterKey,
    };
  });

  const nodeMap = new Map(nodes.map((n) => [n.id, n]));
  const edges = rawEdges.filter((e) => nodeMap.has(e.source) && nodeMap.has(e.target));
  return { nodes, edges, nodeMap, alpha: 1.0 };
}

/**
 * Advance one damped velocity-Verlet step with spatial-grid repulsion, edge springs, and cluster gravity.
 */
export function stepForceSimulation(state: ForceGraphState, decay = 0.982): number {
  const { nodes, edges, nodeMap } = state;
  if (nodes.length === 0 || state.alpha < 0.01) {
    return state.alpha;
  }

  const alpha = state.alpha;
  const n = nodes.length;

  // 1. Center & cluster gravity
  for (let i = 0; i < n; i++) {
    const nd = nodes[i];
    if (nd.pinned) continue;
    nd.vx += -nd.x * 0.012 * alpha;
    nd.vy += -nd.y * 0.012 * alpha;
  }

  // 2. Spatial-hash bounded repulsion (scales smoothly to thousands of nodes)
  const cellSize = 110;
  const grid = new Map<string, number[]>();
  for (let i = 0; i < n; i++) {
    const gx = Math.floor(nodes[i].x / cellSize);
    const gy = Math.floor(nodes[i].y / cellSize);
    const key = `${gx},${gy}`;
    let bucket = grid.get(key);
    if (!bucket) {
      bucket = [];
      grid.set(key, bucket);
    }
    bucket.push(i);
  }

  const repulseStrength = n > 250 ? 520 : 780;
  for (let i = 0; i < n; i++) {
    const a = nodes[i];
    if (a.pinned) continue;
    const gx = Math.floor(a.x / cellSize);
    const gy = Math.floor(a.y / cellSize);
    for (let dxCell = -2; dxCell <= 2; dxCell++) {
      for (let dyCell = -2; dyCell <= 2; dyCell++) {
        const bucket = grid.get(`${gx + dxCell},${gy + dyCell}`);
        if (!bucket) continue;
        for (let k = 0; k < bucket.length; k++) {
          const j = bucket[k];
          if (j <= i) continue;
          const b = nodes[j];
          const dx = b.x - a.x || 0.01;
          const dy = b.y - a.y || 0.01;
          const distSq = Math.max(36, dx * dx + dy * dy);
          if (distSq > 260 * 260) continue;
          const f = (repulseStrength * alpha) / distSq;
          const fx = dx * f;
          const fy = dy * f;
          if (!a.pinned) {
            a.vx -= fx;
            a.vy -= fy;
          }
          if (!b.pinned) {
            b.vx += fx;
            b.vy += fy;
          }
        }
      }
    }
  }

  // 3. Directional edge spring forces
  for (let i = 0; i < edges.length; i++) {
    const e = edges[i];
    const src = nodeMap.get(e.source);
    const dst = nodeMap.get(e.target);
    if (!src || !dst) continue;
    const dx = dst.x - src.x;
    const dy = dst.y - src.y;
    const dist = Math.hypot(dx, dy) || 0.01;
    const targetLen = e.kind === "defines" ? 38 : e.kind === "imports" ? 115 : 85;
    const stiffness = e.kind === "defines" ? 0.095 : 0.04;
    const force = ((dist - targetLen) / dist) * stiffness * alpha;
    const fx = dx * force;
    const fy = dy * force;
    if (!src.pinned) {
      src.vx += fx;
      src.vy += fy;
    }
    if (!dst.pinned) {
      dst.vx -= fx;
      dst.vy -= fy;
    }
  }

  // 4. Integrate & damp velocities
  const damping = 0.82;
  for (let i = 0; i < n; i++) {
    const nd = nodes[i];
    if (nd.pinned) {
      nd.vx = 0;
      nd.vy = 0;
      continue;
    }
    nd.vx = Math.max(-18, Math.min(18, nd.vx * damping));
    nd.vy = Math.max(-18, Math.min(18, nd.vy * damping));
    nd.x += nd.vx;
    nd.y += nd.vy;
  }

  state.alpha = alpha * decay;
  return state.alpha;
}

export function screenToWorld(
  sx: number,
  sy: number,
  width: number,
  height: number,
  cam: CameraViewport,
): { x: number; y: number } {
  return {
    x: (sx - width / 2 - cam.tx) / cam.scale,
    y: (sy - height / 2 - cam.ty) / cam.scale,
  };
}

export function worldToScreen(
  wx: number,
  wy: number,
  width: number,
  height: number,
  cam: CameraViewport,
): { x: number; y: number } {
  return {
    x: wx * cam.scale + width / 2 + cam.tx,
    y: wy * cam.scale + height / 2 + cam.ty,
  };
}

export function hitTestNode(
  nodes: ForceNode[],
  wx: number,
  wy: number,
  scale: number,
): ForceNode | null {
  const pad = 6 / Math.max(0.4, scale);
  for (let i = nodes.length - 1; i >= 0; i--) {
    const nd = nodes[i];
    const r = nd.radius + pad;
    const dx = wx - nd.x;
    const dy = wy - nd.y;
    if (dx * dx + dy * dy <= r * r) {
      return nd;
    }
  }
  return null;
}

export function connectedNeighborhood(
  focusId: string | null,
  edges: RawGraphEdge[],
): Set<string> {
  const out = new Set<string>();
  if (!focusId) return out;
  out.add(focusId);
  for (const e of edges) {
    if (e.source === focusId) out.add(e.target);
    if (e.target === focusId) out.add(e.source);
  }
  return out;
}
