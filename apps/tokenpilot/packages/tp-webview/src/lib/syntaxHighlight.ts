export type SyntaxKind = "keyword" | "string" | "comment" | "number" | "type" | "plain";

export interface SyntaxToken {
  text: string;
  kind: SyntaxKind;
}

const KEYWORDS = new Set([
  "fn", "pub", "let", "mut", "const", "struct", "enum", "impl", "trait", "for", "while",
  "loop", "match", "if", "else", "return", "use", "mod", "crate", "async", "await", "where",
  "function", "export", "import", "from", "class", "interface", "type", "extends", "new",
  "try", "catch", "finally", "throw", "true", "false", "null", "undefined", "def", "None",
  "True", "False", "self", "super", "in", "as",
]);

const TOKEN_RE = /(\/\/.*$|#.*$|"(?:\\.|[^"])*"|'(?:\\.|[^'])*'|`(?:\\.|[^`])*`|\b\d+(?:\.\d+)?\b|\b[A-Za-z_][A-Za-z0-9_]*\b)/;

/**
 * Lightweight, zero-dependency syntax tokenizer for slide-over code inspection.
 */
export function tokenizeCodeLine(line: string, ext = ""): SyntaxToken[] {
  if (!line) return [{ text: " ", kind: "plain" }];
  const tokens: SyntaxToken[] = [];
  let rest = line;
  const allowHashComment = ext === "py" || ext === "toml" || ext === "yml" || ext === "yaml" || ext === "sh";

  while (rest.length > 0) {
    const m = TOKEN_RE.exec(rest);
    if (!m || m.index === undefined) {
      tokens.push({ text: rest, kind: "plain" });
      break;
    }
    if (m.index > 0) {
      tokens.push({ text: rest.slice(0, m.index), kind: "plain" });
    }
    const word = m[0];
    let kind: SyntaxKind = "plain";
    if (word.startsWith("//") || (allowHashComment && word.startsWith("#"))) {
      kind = "comment";
    } else if (word.startsWith('"') || word.startsWith("'") || word.startsWith("`")) {
      kind = "string";
    } else if (/^\d/.test(word)) {
      kind = "number";
    } else if (KEYWORDS.has(word)) {
      kind = "keyword";
    } else if (/^[A-Z][A-Za-z0-9_]*$/.test(word)) {
      kind = "type";
    }
    tokens.push({ text: word, kind });
    rest = rest.slice(m.index + word.length);
  }
  return tokens;
}
