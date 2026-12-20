//! Tree-sitter AST symbol, import, call, test, and requirement-ID extraction.

use crate::walker::Language;
use tree_sitter::{Node, Parser};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ExtractedSymbol {
    pub name: String,
    pub kind: String,
    pub signature: String,
    pub start_line: u32,
    pub end_line: u32,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ExtractedEdge {
    pub edge_kind: String, // "imports" | "calls" | "tests" | "implements_req"
    pub target: String,
    pub line: u32,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct ParseOutput {
    pub symbols: Vec<ExtractedSymbol>,
    pub edges: Vec<ExtractedEdge>,
}

fn line_snippet(src: &str, start_line: u32) -> String {
    src.lines()
        .nth(start_line.saturating_sub(1) as usize)
        .unwrap_or("")
        .trim()
        .chars()
        .take(160)
        .collect()
}

fn node_text<'a>(node: Node<'_>, bytes: &'a [u8]) -> &'a str {
    node.utf8_text(bytes).unwrap_or("").trim()
}

fn child_ident(node: Node<'_>, bytes: &[u8]) -> Option<String> {
    if let Some(name_node) = node.child_by_field_name("name") {
        let txt = node_text(name_node, bytes);
        if !txt.is_empty() {
            return Some(txt.to_string());
        }
    }
    let mut cursor = node.walk();
    for child in node.children(&mut cursor) {
        if matches!(
            child.kind(),
            "identifier" | "type_identifier" | "property_identifier"
        ) {
            let txt = node_text(child, bytes);
            if !txt.is_empty() {
                return Some(txt.to_string());
            }
        }
    }
    None
}

fn push_symbol(out: &mut ParseOutput, name: String, kind: &str, node: Node<'_>, src: &str) {
    let start = node.start_position().row as u32 + 1;
    let end = node.end_position().row as u32 + 1;
    out.symbols.push(ExtractedSymbol {
        name,
        kind: kind.to_string(),
        signature: line_snippet(src, start),
        start_line: start,
        end_line: end,
    });
}

fn visit_rust(node: Node<'_>, src: &str, bytes: &[u8], out: &mut ParseOutput) {
    let line = node.start_position().row as u32 + 1;
    match node.kind() {
        "function_item" => {
            if let Some(name) = child_ident(node, bytes) {
                let prev = node.prev_sibling().map(|n| node_text(n, bytes)).unwrap_or("");
                let kind = if prev.contains("#[test]") || name.starts_with("test_") {
                    out.edges.push(ExtractedEdge {
                        edge_kind: "tests".to_string(),
                        target: name.clone(),
                        line,
                    });
                    "test"
                } else {
                    "function"
                };
                push_symbol(out, name, kind, node, src);
            }
        }
        "struct_item" => {
            if let Some(name) = child_ident(node, bytes) {
                push_symbol(out, name, "struct", node, src);
            }
        }
        "enum_item" => {
            if let Some(name) = child_ident(node, bytes) {
                push_symbol(out, name, "enum", node, src);
            }
        }
        "trait_item" => {
            if let Some(name) = child_ident(node, bytes) {
                push_symbol(out, name, "trait", node, src);
            }
        }
        "impl_item" => {
            if let Some(ty) = node.child_by_field_name("type") {
                let name = node_text(ty, bytes);
                if !name.is_empty() {
                    push_symbol(out, format!("impl {name}"), "impl", node, src);
                }
            }
        }
        "mod_item" => {
            if let Some(name) = child_ident(node, bytes) {
                push_symbol(out, name, "module", node, src);
            }
        }
        "use_declaration" => {
            let txt = node_text(node, bytes).trim_start_matches("use ").trim_end_matches(';');
            if !txt.is_empty() {
                out.edges.push(ExtractedEdge {
                    edge_kind: "imports".to_string(),
                    target: txt.to_string(),
                    line,
                });
            }
        }
        "call_expression" => {
            if let Some(func) = node.child_by_field_name("function") {
                let callee = node_text(func, bytes);
                if !callee.is_empty() && callee.len() <= 80 {
                    out.edges.push(ExtractedEdge {
                        edge_kind: "calls".to_string(),
                        target: callee.to_string(),
                        line,
                    });
                }
            }
        }
        _ => {}
    }

    let mut cursor = node.walk();
    for child in node.children(&mut cursor) {
        visit_rust(child, src, bytes, out);
    }
}

fn visit_ts_js(node: Node<'_>, src: &str, bytes: &[u8], out: &mut ParseOutput) {
    let line = node.start_position().row as u32 + 1;
    match node.kind() {
        "function_declaration" | "generator_function_declaration" => {
            if let Some(name) = child_ident(node, bytes) {
                push_symbol(out, name, "function", node, src);
            }
        }
        "class_declaration" => {
            if let Some(name) = child_ident(node, bytes) {
                push_symbol(out, name, "class", node, src);
            }
        }
        "interface_declaration" => {
            if let Some(name) = child_ident(node, bytes) {
                push_symbol(out, name, "interface", node, src);
            }
        }
        "type_alias_declaration" => {
            if let Some(name) = child_ident(node, bytes) {
                push_symbol(out, name, "type", node, src);
            }
        }
        "method_definition" => {
            if let Some(name) = child_ident(node, bytes) {
                if name != "constructor" {
                    push_symbol(out, name, "method", node, src);
                }
            }
        }
        "import_statement" => {
            if let Some(src_node) = node.child_by_field_name("source") {
                let target = node_text(src_node, bytes).trim_matches(|c| c == '\'' || c == '"');
                if !target.is_empty() {
                    out.edges.push(ExtractedEdge {
                        edge_kind: "imports".to_string(),
                        target: target.to_string(),
                        line,
                    });
                }
            }
        }
        "call_expression" => {
            if let Some(func) = node.child_by_field_name("function") {
                let callee = node_text(func, bytes);
                if matches!(callee, "it" | "test" | "describe") {
                    out.edges.push(ExtractedEdge {
                        edge_kind: "tests".to_string(),
                        target: line_snippet(src, line),
                        line,
                    });
                } else if !callee.is_empty() && callee.len() <= 80 {
                    out.edges.push(ExtractedEdge {
                        edge_kind: "calls".to_string(),
                        target: callee.to_string(),
                        line,
                    });
                }
            }
        }
        _ => {}
    }

    let mut cursor = node.walk();
    for child in node.children(&mut cursor) {
        visit_ts_js(child, src, bytes, out);
    }
}

fn visit_python(node: Node<'_>, src: &str, bytes: &[u8], out: &mut ParseOutput) {
    let line = node.start_position().row as u32 + 1;
    match node.kind() {
        "function_definition" => {
            if let Some(name) = child_ident(node, bytes) {
                let kind = if name.starts_with("test_") {
                    out.edges.push(ExtractedEdge {
                        edge_kind: "tests".to_string(),
                        target: name.clone(),
                        line,
                    });
                    "test"
                } else {
                    "function"
                };
                push_symbol(out, name, kind, node, src);
            }
        }
        "class_definition" => {
            if let Some(name) = child_ident(node, bytes) {
                push_symbol(out, name, "class", node, src);
            }
        }
        "import_statement" | "import_from_statement" => {
            let txt = node_text(node, bytes);
            if !txt.is_empty() {
                out.edges.push(ExtractedEdge {
                    edge_kind: "imports".to_string(),
                    target: txt.to_string(),
                    line,
                });
            }
        }
        "call" => {
            if let Some(func) = node.child_by_field_name("function") {
                let callee = node_text(func, bytes);
                if !callee.is_empty() && callee.len() <= 80 {
                    out.edges.push(ExtractedEdge {
                        edge_kind: "calls".to_string(),
                        target: callee.to_string(),
                        line,
                    });
                }
            }
        }
        _ => {}
    }

    let mut cursor = node.walk();
    for child in node.children(&mut cursor) {
        visit_python(child, src, bytes, out);
    }
}

fn parse_with_treesitter(lang: &Language, src: &str) -> ParseOutput {
    let mut parser = Parser::new();
    let ts_lang = match lang {
        Language::Rust => tree_sitter_rust::LANGUAGE.into(),
        Language::TypeScript => tree_sitter_typescript::LANGUAGE_TYPESCRIPT.into(),
        Language::Tsx => tree_sitter_typescript::LANGUAGE_TSX.into(),
        Language::JavaScript => tree_sitter_javascript::LANGUAGE.into(),
        Language::Python => tree_sitter_python::LANGUAGE.into(),
        Language::Dart => tree_sitter_dart::LANGUAGE.into(),
        Language::GdScript => tree_sitter_gdscript::LANGUAGE.into(),
        _ => return ParseOutput::default(),
    };
    if parser.set_language(&ts_lang).is_err() {
        return ParseOutput::default();
    }
    let Some(tree) = parser.parse(src, None) else {
        return ParseOutput::default();
    };
    let mut out = ParseOutput::default();
    let root = tree.root_node();
    let bytes = src.as_bytes();
    match lang {
        Language::Rust => visit_rust(root, src, bytes, &mut out),
        Language::TypeScript | Language::Tsx | Language::JavaScript => {
            visit_ts_js(root, src, bytes, &mut out)
        }
        Language::Python => visit_python(root, src, bytes, &mut out),
        Language::Dart => visit_dart(root, src, bytes, &mut out),
        Language::GdScript => visit_gdscript(root, src, bytes, &mut out),
        _ => {}
    }
    out
}

fn unquote_uri(raw: &str) -> String {
    let trimmed = raw.trim();
    if let Some(q1) = trimmed.find(['\'', '"']) {
        let quote = trimmed.as_bytes()[q1] as char;
        let rest = &trimmed[q1 + 1..];
        if let Some(q2) = rest.find(quote) {
            return rest[..q2].to_string();
        }
    }
    trimmed.trim_end_matches(';').trim().to_string()
}

fn find_first_ident(node: Node<'_>, bytes: &[u8]) -> Option<String> {
    if let Some(name_node) = node.child_by_field_name("name") {
        let txt = node_text(name_node, bytes);
        if !txt.is_empty() {
            return Some(txt.to_string());
        }
    }
    let mut cursor = node.walk();
    for child in node.children(&mut cursor) {
        if matches!(child.kind(), "identifier" | "type_identifier" | "name") {
            let txt = node_text(child, bytes);
            if !txt.is_empty() {
                return Some(txt.to_string());
            }
        }
    }
    None
}

fn visit_dart(node: Node<'_>, src: &str, bytes: &[u8], out: &mut ParseOutput) {
    let line = node.start_position().row as u32 + 1;
    match node.kind() {
        "class_definition" | "class_declaration" => {
            if let Some(name) = find_first_ident(node, bytes) {
                push_symbol(out, name, "class", node, src);
            }
        }
        "mixin_declaration" => {
            if let Some(name) = find_first_ident(node, bytes) {
                push_symbol(out, name, "mixin", node, src);
            }
        }
        "enum_declaration" => {
            if let Some(name) = find_first_ident(node, bytes) {
                push_symbol(out, name, "enum", node, src);
            }
        }
        "extension_declaration" => {
            if let Some(name) = find_first_ident(node, bytes) {
                push_symbol(out, name, "extension", node, src);
            }
        }
        "function_signature" | "method_signature" => {
            if let Some(name) = find_first_ident(node, bytes) {
                let kind = if name.starts_with("test_") { "test" } else { "function" };
                push_symbol(out, name, kind, node, src);
            }
        }
        "type_alias" => {
            if let Some(name) = find_first_ident(node, bytes) {
                push_symbol(out, name, "type", node, src);
            }
        }
        "import_or_export" | "library_import" | "library_export" => {
            let target = unquote_uri(node_text(node, bytes));
            if !target.is_empty() {
                out.edges.push(ExtractedEdge {
                    edge_kind: "imports".to_string(),
                    target,
                    line,
                });
            }
            return;
        }
        _ => {}
    }

    let mut cursor = node.walk();
    for child in node.children(&mut cursor) {
        visit_dart(child, src, bytes, out);
    }
}

fn visit_gdscript(node: Node<'_>, src: &str, bytes: &[u8], out: &mut ParseOutput) {
    let line = node.start_position().row as u32 + 1;
    match node.kind() {
        "class_name_statement" => {
            if let Some(name) = find_first_ident(node, bytes) {
                push_symbol(out, name, "class", node, src);
            }
        }
        "class_definition" | "class_declaration" => {
            if let Some(name) = find_first_ident(node, bytes) {
                push_symbol(out, name, "class", node, src);
            }
        }
        "function_definition" => {
            if let Some(name) = find_first_ident(node, bytes) {
                let kind = if name.starts_with("test_") { "test" } else { "function" };
                push_symbol(out, name, kind, node, src);
            }
        }
        "signal_statement" => {
            if let Some(name) = find_first_ident(node, bytes) {
                push_symbol(out, name, "signal", node, src);
            }
        }
        "extends_statement" => {
            let txt = node_text(node, bytes);
            let target = txt.strip_prefix("extends").unwrap_or(txt).trim();
            if !target.is_empty() {
                out.edges.push(ExtractedEdge {
                    edge_kind: "imports".to_string(),
                    target: unquote_uri(target),
                    line,
                });
            }
        }
        "call" => {
            if let Some(func) = node.child_by_field_name("function").or_else(|| node.child(0)) {
                let callee = node_text(func, bytes);
                if callee == "preload" || callee == "load" {
                    let arg_txt = node_text(node, bytes);
                    let target = unquote_uri(arg_txt);
                    if !target.is_empty() {
                        out.edges.push(ExtractedEdge {
                            edge_kind: "imports".to_string(),
                            target,
                            line,
                        });
                    }
                } else if !callee.is_empty() && callee.len() <= 80 {
                    out.edges.push(ExtractedEdge {
                        edge_kind: "calls".to_string(),
                        target: callee.to_string(),
                        line,
                    });
                }
            }
        }
        _ => {}
    }

    let mut cursor = node.walk();
    for child in node.children(&mut cursor) {
        visit_gdscript(child, src, bytes, out);
    }
}

fn extract_requirement_refs(src: &str, out: &mut ParseOutput) {
    let prefixes = ["RR-", "CH-", "TP-", "UX-", "PLT-"];
    for (idx, line) in src.lines().enumerate() {
        let line_no = idx as u32 + 1;
        let mut found: Vec<(usize, String)> = Vec::new();
        for pref in prefixes {
            let mut search_from = 0;
            while let Some(pos) = line[search_from..].find(pref) {
                let start = search_from + pos;
                let after = &line[start + pref.len()..];
                let digits: String = after.chars().take_while(|c| c.is_ascii_digit()).collect();
                if !digits.is_empty() {
                    found.push((start, format!("{pref}{digits}")));
                }
                search_from = start + pref.len();
            }
        }
        found.sort_by_key(|(pos, _)| *pos);
        for (_, target) in found {
            out.edges.push(ExtractedEdge {
                edge_kind: "implements_req".to_string(),
                target,
                line: line_no,
            });
        }
    }
}

fn extract_svelte_script(src: &str) -> (Language, String) {
    let Some(open_idx) = src.find("<script") else {
        return (Language::TypeScript, String::new());
    };
    let Some(tag_end_rel) = src[open_idx..].find('>') else {
        return (Language::TypeScript, String::new());
    };
    let tag_header = &src[open_idx..open_idx + tag_end_rel];
    let body_start = open_idx + tag_end_rel + 1;
    let Some(close_rel) = src[body_start..].find("</script>") else {
        return (Language::TypeScript, String::new());
    };
    let lang = if tag_header.contains("ts") {
        Language::TypeScript
    } else {
        Language::JavaScript
    };
    (lang, src[body_start..body_start + close_rel].to_string())
}

/// Extract symbols and dependency/traceability edges for any supported workspace file.
pub fn parse_source(lang: &Language, src: &str) -> ParseOutput {
    let mut out = match lang {
        Language::Rust
        | Language::TypeScript
        | Language::Tsx
        | Language::JavaScript
        | Language::Python
        | Language::Dart
        | Language::GdScript => parse_with_treesitter(lang, src),
        Language::Svelte => {
            let (script_lang, script_body) = extract_svelte_script(src);
            if script_body.is_empty() {
                ParseOutput::default()
            } else {
                parse_with_treesitter(&script_lang, &script_body)
            }
        }
        Language::Markdown => {
            let mut md_out = ParseOutput::default();
            for (idx, line) in src.lines().enumerate() {
                let t = line.trim();
                if t.starts_with('#') {
                    let heading = t.trim_start_matches('#').trim();
                    if !heading.is_empty() {
                        md_out.symbols.push(ExtractedSymbol {
                            name: heading.chars().take(80).collect(),
                            kind: "heading".to_string(),
                            signature: t.chars().take(120).collect(),
                            start_line: idx as u32 + 1,
                            end_line: idx as u32 + 1,
                        });
                    }
                }
            }
            md_out
        }
        Language::Json | Language::Toml => ParseOutput::default(),
    };
    extract_requirement_refs(src, &mut out);
    out
}
