import type { RawGraphNode } from "./graphLayout";

function normalizeRelPath(p: string): string {
  return p.replace(/\\/g, "/").replace(/^\.\//, "").toLowerCase();
}

export interface OverlayCriteria {
  relPaths?: string[];
  symbolNames?: string[];
  requirementIds?: string[];
}

/**
 * Resolve graph node IDs matching impacted file paths, candidate symbol names, or requirements.
 */
export function matchOverlayNodes(nodes: RawGraphNode[], criteria: OverlayCriteria): Set<string> {
  const matched = new Set<string>();
  const targetPaths = (criteria.relPaths ?? []).map(normalizeRelPath).filter(Boolean);
  const targetSymbols = new Set(
    (criteria.symbolNames ?? []).map((s) => s.trim().toLowerCase()).filter(Boolean),
  );
  const targetReqs = new Set(
    (criteria.requirementIds ?? []).map((r) => r.trim().toLowerCase()).filter(Boolean),
  );

  for (const nd of nodes) {
    const nodePath = nd.rel_path ? normalizeRelPath(nd.rel_path) : "";
    const labelLow = nd.label.trim().toLowerCase();

    if (nd.kind === "requirement" && (targetReqs.has(labelLow) || targetReqs.has(nd.id.toLowerCase()))) {
      matched.add(nd.id);
      continue;
    }

    if (nodePath) {
      const pathMatch = targetPaths.some(
        (tp) => nodePath === tp || nodePath.endsWith(`/${tp}`) || tp.endsWith(`/${nodePath}`),
      );
      if (pathMatch) {
        if (nd.kind === "file" || targetSymbols.size === 0 || targetSymbols.has(labelLow)) {
          matched.add(nd.id);
        }
        continue;
      }
    }

    if (targetSymbols.size > 0 && targetSymbols.has(labelLow)) {
      matched.add(nd.id);
    }
  }

  return matched;
}
