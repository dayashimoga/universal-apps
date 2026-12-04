export interface RawGraphNode {
  id: string;
  label: string;
  kind: string;
  rel_path?: string | null;
  language?: string | null;
  line?: number | null;
  is_test: boolean;
}

export interface RawGraphEdge {
  source: string;
  target: string;
  kind: string;
  line: number;
}

export interface PositionedNode extends RawGraphNode {
  x: number;
  y: number;
  radius: number;
  color: string;
}

export function colorForNode(node: RawGraphNode): string {
  if (node.kind === "requirement") return "#F59E0B";
  if (node.is_test || node.kind === "symbol:test") return "#10B981";
  if (node.kind === "file") return "#22D3EE";
  if (node.kind.startsWith("symbol:")) return "#A855F7";
  return "#64748B";
}

export function colorForEdge(kind: string): string {
  switch (kind) {
    case "imports":
      return "#22D3EE";
    case "calls":
      return "#A855F7";
    case "tests":
      return "#10B981";
    case "implements_req":
      return "#F59E0B";
    default:
      return "#334155";
  }
}

/**
 * Deterministic radial/force-clustered layout so graph rendering is stable and testable.
 */
export function computeGraphLayout(
  nodes: RawGraphNode[],
  edges: RawGraphEdge[],
  width = 920,
  height = 580,
): PositionedNode[] {
  if (nodes.length === 0) return [];
  const cx = width / 2;
  const cy = height / 2;

  const files = nodes.filter((n) => n.kind === "file");
  const reqs = nodes.filter((n) => n.kind === "requirement");
  const others = nodes.filter((n) => n.kind !== "file" && n.kind !== "requirement");

  const posMap = new Map<string, { x: number; y: number }>();

  files.forEach((n, idx) => {
    const angle = (2 * Math.PI * idx) / Math.max(1, files.length);
    const r = Math.min(width, height) * 0.3;
    posMap.set(n.id, { x: cx + r * Math.cos(angle), y: cy + r * Math.sin(angle) });
  });

  reqs.forEach((n, idx) => {
    const angle = (2 * Math.PI * idx) / Math.max(1, reqs.length) + 0.3;
    const r = Math.min(width, height) * 0.43;
    posMap.set(n.id, { x: cx + r * Math.cos(angle), y: cy + r * Math.sin(angle) });
  });

  const parentBySym = new Map<string, string>();
  for (const e of edges) {
    if (e.kind === "defines") parentBySym.set(e.target, e.source);
  }

  const siblingCount = new Map<string, number>();
  others.forEach((n, idx) => {
    const parent = parentBySym.get(n.id);
    const anchor = parent ? posMap.get(parent) : undefined;
    if (anchor) {
      const k = siblingCount.get(parent!) ?? 0;
      siblingCount.set(parent!, k + 1);
      const localAngle = k * 1.15;
      const offset = 36 + (k % 3) * 14;
      posMap.set(n.id, {
        x: anchor.x + offset * Math.cos(localAngle),
        y: anchor.y + offset * Math.sin(localAngle),
      });
    } else {
      const angle = (2 * Math.PI * idx) / Math.max(1, others.length);
      posMap.set(n.id, { x: cx + 110 * Math.cos(angle), y: cy + 110 * Math.sin(angle) });
    }
  });

  return nodes.map((n) => {
    const pt = posMap.get(n.id) ?? { x: cx, y: cy };
    return {
      ...n,
      x: Math.round(pt.x * 10) / 10,
      y: Math.round(pt.y * 10) / 10,
      radius: n.kind === "file" ? 9 : n.kind === "requirement" ? 8 : 5.5,
      color: colorForNode(n),
    };
  });
}
