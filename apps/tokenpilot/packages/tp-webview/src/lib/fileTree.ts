import type { RawGraphEdge, RawGraphNode } from "./graphLayout.js";

export interface FolderGroup {
  folder: string;
  files: Array<{
    node: RawGraphNode;
    name: string;
    badge: string;
    symbolCount: number;
  }>;
}

export function languageBadge(language?: string | null, relPath?: string | null): string {
  const lang = (language ?? "").toLowerCase();
  if (lang === "rust") return "RS";
  if (lang === "typescript") return "TS";
  if (lang === "javascript") return "JS";
  if (lang === "python") return "PY";
  if (lang === "svelte") return "SV";
  if (lang === "markdown") return "MD";
  const ext = (relPath ?? "").split(".").pop()?.toLowerCase() ?? "";
  return ext ? ext.slice(0, 3).toUpperCase() : "FILE";
}

export function buildFileTree(
  fileNodes: RawGraphNode[],
  edges: RawGraphEdge[],
): FolderGroup[] {
  const symbolCounts = new Map<string, number>();
  for (const e of edges) {
    if (e.kind === "defines") {
      symbolCounts.set(e.source, (symbolCounts.get(e.source) ?? 0) + 1);
    }
  }

  const byFolder = new Map<string, FolderGroup["files"]>();
  for (const node of fileNodes) {
    const rel = (node.rel_path ?? node.label).replace(/\\/g, "/");
    const lastSlash = rel.lastIndexOf("/");
    const folder = lastSlash >= 0 ? rel.slice(0, lastSlash) : "(root)";
    const name = lastSlash >= 0 ? rel.slice(lastSlash + 1) : rel;
    const list = byFolder.get(folder) ?? [];
    list.push({
      node,
      name,
      badge: languageBadge(node.language, rel),
      symbolCount: symbolCounts.get(node.id) ?? 0,
    });
    byFolder.set(folder, list);
  }

  return Array.from(byFolder.entries())
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([folder, files]) => ({
      folder,
      files: files.sort((a, b) => a.name.localeCompare(b.name)),
    }));
}
