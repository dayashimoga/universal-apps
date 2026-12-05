export interface ExtractedPromptSpec {
  objectives: string[];
  requirements: string[];
  constraints: string[];
  exclusions: string[];
  decisions: string[];
  acceptance_criteria: string[];
  preserved_literals: string[];
}

export interface ContextChunkSummary {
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

export interface ContextPackSummary {
  query: string;
  token_budget: number;
  total_estimated_tokens: number;
  raw_workspace_tokens_estimate: number;
  reduction_vs_raw_pct: number;
  semantic_matches_count?: number;
  deduplicated_count: number;
  stale_files_reloaded: string[];
  chunks: ContextChunkSummary[];
}

export interface ModelProfile {
  id: "gpt-4o" | "claude-sonnet" | "gemini-pro" | "ollama";
  label: string;
  tokenizerLabel: string;
  factor: number;
  usdPerMillionInput: number;
  isLocal: boolean;
}

export interface ModelSavingsEstimate {
  id: ModelProfile["id"];
  label: string;
  tokenizerLabel: string;
  isLocal: boolean;
  origTokens: number;
  optTokens: number;
  savedTokens: number;
  savingsPct: number;
  savedUsdPer1kRuns: number;
}

export interface DiffSegment {
  text: string;
  kind: "same" | "removed" | "added";
}

export interface WordDiffResult {
  segments: DiffSegment[];
  removedWords: number;
  addedWords: number;
  keptWords: number;
}

export interface LockChipItem {
  id: string;
  category: string;
  text: string;
  present: boolean;
}

export const MODEL_PROFILES: ModelProfile[] = [
  {
    id: "gpt-4o",
    label: "GPT-4o",
    tokenizerLabel: "o200k_base (exact BPE)",
    factor: 1.0,
    usdPerMillionInput: 2.5,
    isLocal: false,
  },
  {
    id: "claude-sonnet",
    label: "Claude Sonnet",
    tokenizerLabel: "calibrated_bpe (+5%)",
    factor: 1.05,
    usdPerMillionInput: 3.0,
    isLocal: false,
  },
  {
    id: "gemini-pro",
    label: "Gemini Pro",
    tokenizerLabel: "calibrated_bpe (+2%)",
    factor: 1.02,
    usdPerMillionInput: 1.25,
    isLocal: false,
  },
  {
    id: "ollama",
    label: "Ollama (Local)",
    tokenizerLabel: "local proxy (zero cost)",
    factor: 1.06,
    usdPerMillionInput: 0,
    isLocal: true,
  },
];

/**
 * Estimate multi-model token counts and 1K-run cost savings from baseline token counts.
 */
export function estimateModelComparisons(
  origTokens: number,
  optTokens: number,
  baseFactor = 1.0,
): ModelSavingsEstimate[] {
  const safeFactor = baseFactor > 0 ? baseFactor : 1.0;
  return MODEL_PROFILES.map((profile) => {
    const ratio = profile.factor / safeFactor;
    const estOrig = Math.max(0, Math.round(origTokens * ratio));
    const estOpt = Math.max(0, Math.round(optTokens * ratio));
    const saved = Math.max(0, estOrig - estOpt);
    const pct = estOrig > 0 ? Math.round((saved / estOrig) * 1000) / 10 : 0;
    const savedUsdPer1k =
      Math.round(((saved * profile.usdPerMillionInput) / 1_000_000) * 1000 * 10000) / 10000;
    return {
      id: profile.id,
      label: profile.label,
      tokenizerLabel: profile.tokenizerLabel,
      isLocal: profile.isLocal,
      origTokens: estOrig,
      optTokens: estOpt,
      savedTokens: saved,
      savingsPct: pct,
      savedUsdPer1kRuns: savedUsdPer1k,
    };
  });
}

export function profileFactorForModel(modelId: string): number {
  const found = MODEL_PROFILES.find((m) => m.id === modelId);
  return found?.factor ?? 1.0;
}

/**
 * Compute word-level inline diff highlights between original and optimized prompts.
 */
export function computeWordDiff(original: string, optimized: string): WordDiffResult {
  const a = original.trim() ? original.trim().split(/\s+/) : [];
  const b = optimized.trim() ? optimized.trim().split(/\s+/) : [];

  if (a.length === 0 && b.length === 0) {
    return { segments: [], removedWords: 0, addedWords: 0, keptWords: 0 };
  }

  // Guard LCS matrix size for very large prompts while keeping word-level alignment fast.
  if (a.length * b.length > 90_000) {
    const bSet = new Set(b);
    const aSet = new Set(a);
    const segments: DiffSegment[] = [];
    let removedWords = 0;
    let addedWords = 0;
    let keptWords = 0;
    for (const tok of a) {
      const kind = bSet.has(tok) ? "same" : "removed";
      if (kind === "removed") removedWords++;
      else keptWords++;
      pushDiffToken(segments, tok, kind);
    }
    for (const tok of b) {
      if (!aSet.has(tok)) {
        addedWords++;
        pushDiffToken(segments, tok, "added");
      }
    }
    return { segments, removedWords, addedWords, keptWords };
  }

  const m = a.length;
  const n = b.length;
  const dp: Uint16Array[] = Array.from({ length: m + 1 }, () => new Uint16Array(n + 1));
  for (let i = m - 1; i >= 0; i--) {
    for (let j = n - 1; j >= 0; j--) {
      dp[i][j] = a[i] === b[j] ? dp[i + 1][j + 1] + 1 : Math.max(dp[i + 1][j], dp[i][j + 1]);
    }
  }

  const segments: DiffSegment[] = [];
  let i = 0;
  let j = 0;
  let removedWords = 0;
  let addedWords = 0;
  let keptWords = 0;

  while (i < m && j < n) {
    if (a[i] === b[j]) {
      pushDiffToken(segments, a[i], "same");
      keptWords++;
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      pushDiffToken(segments, a[i], "removed");
      removedWords++;
      i++;
    } else {
      pushDiffToken(segments, b[j], "added");
      addedWords++;
      j++;
    }
  }
  while (i < m) {
    pushDiffToken(segments, a[i++], "removed");
    removedWords++;
  }
  while (j < n) {
    pushDiffToken(segments, b[j++], "added");
    addedWords++;
  }

  return { segments, removedWords, addedWords, keptWords };
}

function pushDiffToken(segments: DiffSegment[], word: string, kind: DiffSegment["kind"]): void {
  const prev = segments[segments.length - 1];
  if (prev && prev.kind === kind) {
    prev.text += ` ${word}`;
  } else {
    segments.push({ text: word, kind });
  }
}

function normalizePhrase(input: string): string {
  return input.toLowerCase().replace(/\s+/g, " ").trim();
}

/**
 * Evaluate mandatory extracted constraints and user-pinned locks against the editable prompt.
 */
export function computeRequirementLocks(
  extracted: ExtractedPromptSpec | null,
  editedOptimized: string,
  customLocks: string[] = [],
): LockChipItem[] {
  const normPrompt = normalizePhrase(editedOptimized);
  const items: LockChipItem[] = [];
  const seen = new Set<string>();

  const appendGroup = (category: string, list: string[] | undefined): void => {
    if (!list) return;
    for (const raw of list) {
      const clean = raw.trim();
      const norm = normalizePhrase(clean);
      if (!norm || seen.has(norm)) continue;
      seen.add(norm);
      items.push({
        id: `${category}:${items.length}`,
        category,
        text: clean,
        present: normPrompt.includes(norm),
      });
    }
  };

  if (extracted) {
    appendGroup("objective", extracted.objectives);
    appendGroup("requirement", extracted.requirements);
    appendGroup("constraint", extracted.constraints);
    appendGroup("exclusion", extracted.exclusions);
    appendGroup("acceptance", extracted.acceptance_criteria);
    appendGroup("decision", extracted.decisions);
    appendGroup("literal", extracted.preserved_literals);
  }
  appendGroup("pinned", customLocks);
  return items;
}

/**
 * Ensure a locked clause exists inside the editable optimized prompt without duplication.
 */
export function applyLockClause(promptText: string, clause: string): string {
  const clean = clause.trim();
  if (!clean) return promptText;
  if (normalizePhrase(promptText).includes(normalizePhrase(clean))) {
    return promptText;
  }
  const base = promptText.trimEnd();
  return base ? `${base}\n- MUST preserve: ${clean}` : `- MUST preserve: ${clean}`;
}

/**
 * Build a combined Markdown bundle pairing the compressed prompt with minimal repo context.
 */
export function buildPromptContextBundle(
  compressedPrompt: string,
  pack: ContextPackSummary | null,
  locks: LockChipItem[],
): string {
  const parts: string[] = [
    "## Compressed Task Prompt",
    compressedPrompt.trim() || "(empty prompt)",
  ];

  if (locks.length > 0) {
    parts.push("", "## Mandatory Constraints");
    for (const lk of locks) {
      parts.push(`- [${lk.category}] ${lk.text}`);
    }
  }

  if (pack && pack.chunks.length > 0) {
    const avoided = Math.max(0, pack.raw_workspace_tokens_estimate - pack.total_estimated_tokens);
    parts.push(
      "",
      `## Minimal Repository Context (${pack.chunks.length} snippets · ${pack.total_estimated_tokens} tok · ${avoided} raw tok avoided / -${pack.reduction_vs_raw_pct}%)`,
    );
    for (const ch of pack.chunks) {
      parts.push(
        `\n### ${ch.rel_path}:${ch.start_line}-${ch.end_line} (${ch.symbol_name} · ${ch.source_kind} · ~${ch.estimated_tokens} tok)\n\`\`\`\n${ch.snippet.trimEnd()}\n\`\`\``,
      );
    }
  }

  return parts.join("\n");
}
