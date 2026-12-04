//! Project Knowledge Graph builder, k-hop neighborhood traversal, and requirement traceability.

use crate::store::{IndexStore, StoreError};
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet, VecDeque};

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct GraphNode {
    pub id: String,
    pub label: String,
    pub kind: String, // "file" | "symbol" | "requirement"
    pub rel_path: Option<String>,
    pub language: Option<String>,
    pub line: Option<u32>,
    pub is_test: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct GraphEdge {
    pub source: String,
    pub target: String,
    pub kind: String, // "defines" | "imports" | "calls" | "tests" | "implements_req"
    pub line: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct GraphStats {
    pub node_count: usize,
    pub edge_count: usize,
    pub file_count: usize,
    pub symbol_count: usize,
    pub requirement_count: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct KnowledgeGraph {
    pub nodes: Vec<GraphNode>,
    pub edges: Vec<GraphEdge>,
    pub stats: GraphStats,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct TraceabilityReport {
    pub requirement_id: String,
    pub docs: Vec<String>,
    pub implementations: Vec<String>,
    pub tests: Vec<String>,
    pub related_symbols: Vec<String>,
}

fn normalize_import_target(from_file: &str, raw_target: &str, known_files: &HashSet<String>) -> Option<String> {
    let cleaned = raw_target.trim().trim_end_matches(".js");
    if cleaned.starts_with("./") || cleaned.starts_with("../") {
        let base_dir = std::path::Path::new(from_file).parent()?;
        let mut parts: Vec<String> = base_dir
            .components()
            .filter_map(|c| match c {
                std::path::Component::Normal(s) => Some(s.to_string_lossy().into_owned()),
                _ => None,
            })
            .collect();
        for seg in cleaned.split('/') {
            match seg {
                "." | "" => {}
                ".." => {
                    parts.pop();
                }
                other => parts.push(other.to_string()),
            }
        }
        let stem = parts.join("/");
        for ext in ["", ".ts", ".tsx", ".js", ".py", ".rs", ".dart", ".gd", ".svelte"] {
            let candidate = format!("{stem}{ext}");
            if known_files.contains(&candidate) {
                return Some(candidate);
            }
        }
    }
    None
}

impl IndexStore {
    /// Export a Knowledge Graph optionally filtered by file path prefix.
    pub fn build_knowledge_graph(
        &self,
        filter_prefix: Option<&str>,
        include_calls: bool,
    ) -> Result<KnowledgeGraph, StoreError> {
        let mut nodes_map: HashMap<String, GraphNode> = HashMap::new();
        let mut file_id_to_rel: HashMap<i64, String> = HashMap::new();
        let mut known_files: HashSet<String> = HashSet::new();

        {
            let mut stmt = self
                .conn()
                .prepare("SELECT id, rel_path, language, is_test FROM files ORDER BY rel_path")?;
            let rows = stmt.query_map([], |r| {
                Ok((
                    r.get::<_, i64>(0)?,
                    r.get::<_, String>(1)?,
                    r.get::<_, String>(2)?,
                    r.get::<_, i64>(3)? != 0,
                ))
            })?;
            for row in rows {
                let (fid, rel, lang, is_test) = row?;
                known_files.insert(rel.clone());
                if let Some(pref) = filter_prefix {
                    if !rel.starts_with(pref) {
                        continue;
                    }
                }
                let node_id = format!("file:{rel}");
                file_id_to_rel.insert(fid, rel.clone());
                nodes_map.insert(
                    node_id.clone(),
                    GraphNode {
                        id: node_id,
                        label: rel.rsplit('/').next().unwrap_or(&rel).to_string(),
                        kind: "file".to_string(),
                        rel_path: Some(rel),
                        language: Some(lang),
                        line: None,
                        is_test,
                    },
                );
            }
        }

        let mut edges: Vec<GraphEdge> = Vec::new();
        let mut sym_name_to_node: HashMap<String, String> = HashMap::new();

        {
            let mut stmt = self.conn().prepare(
                "SELECT s.file_id, s.name, s.kind, s.start_line, f.is_test, f.language
                 FROM symbols s
                 JOIN files f ON f.id = s.file_id
                 ORDER BY s.file_id, s.start_line",
            )?;
            let rows = stmt.query_map([], |r| {
                Ok((
                    r.get::<_, i64>(0)?,
                    r.get::<_, String>(1)?,
                    r.get::<_, String>(2)?,
                    r.get::<_, u32>(3)?,
                    r.get::<_, i64>(4)? != 0,
                    r.get::<_, String>(5)?,
                ))
            })?;
            for row in rows {
                let (fid, name, kind, start_line, is_test, lang) = row?;
                let Some(rel) = file_id_to_rel.get(&fid) else {
                    continue;
                };
                let sym_id = format!("sym:{rel}:{name}:{start_line}");
                sym_name_to_node.entry(name.clone()).or_insert_with(|| sym_id.clone());
                nodes_map.insert(
                    sym_id.clone(),
                    GraphNode {
                        id: sym_id.clone(),
                        label: name,
                        kind: format!("symbol:{kind}"),
                        rel_path: Some(rel.clone()),
                        language: Some(lang),
                        line: Some(start_line),
                        is_test: is_test || kind == "test",
                    },
                );
                edges.push(GraphEdge {
                    source: format!("file:{rel}"),
                    target: sym_id,
                    kind: "defines".to_string(),
                    line: start_line,
                });
            }
        }

        {
            let mut stmt = self
                .conn()
                .prepare("SELECT file_id, edge_kind, target, line FROM edges ORDER BY id")?;
            let rows = stmt.query_map([], |r| {
                Ok((
                    r.get::<_, i64>(0)?,
                    r.get::<_, String>(1)?,
                    r.get::<_, String>(2)?,
                    r.get::<_, u32>(3)?,
                ))
            })?;
            for row in rows {
                let (fid, edge_kind, target, line) = row?;
                let Some(rel) = file_id_to_rel.get(&fid) else {
                    continue;
                };
                if edge_kind == "calls" && !include_calls {
                    continue;
                }
                let src_id = format!("file:{rel}");
                let dst_id = match edge_kind.as_str() {
                    "implements_req" => {
                        let req_node = format!("req:{target}");
                        nodes_map.entry(req_node.clone()).or_insert_with(|| GraphNode {
                            id: req_node.clone(),
                            label: target.clone(),
                            kind: "requirement".to_string(),
                            rel_path: None,
                            language: None,
                            line: None,
                            is_test: false,
                        });
                        req_node
                    }
                    "imports" => {
                        if let Some(resolved) = normalize_import_target(rel, &target, &known_files) {
                            let target_file_id = format!("file:{resolved}");
                            nodes_map.entry(target_file_id.clone()).or_insert_with(|| GraphNode {
                                id: target_file_id.clone(),
                                label: resolved.rsplit('/').next().unwrap_or(&resolved).to_string(),
                                kind: "file".to_string(),
                                rel_path: Some(resolved),
                                language: None,
                                line: None,
                                is_test: false,
                            });
                            target_file_id
                        } else {
                            format!("ext:{target}")
                        }
                    }
                    "calls" => sym_name_to_node
                        .get(&target)
                        .cloned()
                        .unwrap_or_else(|| format!("ext:{target}")),
                    _ => format!("sym_ref:{target}"),
                };
                edges.push(GraphEdge {
                    source: src_id,
                    target: dst_id,
                    kind: edge_kind,
                    line,
                });
            }
        }

        let mut nodes: Vec<GraphNode> = nodes_map.into_values().collect();
        nodes.sort_by(|a, b| a.id.cmp(&b.id));

        let file_count = nodes.iter().filter(|n| n.kind == "file").count();
        let symbol_count = nodes.iter().filter(|n| n.kind.starts_with("symbol:")).count();
        let requirement_count = nodes.iter().filter(|n| n.kind == "requirement").count();
        let stats = GraphStats {
            node_count: nodes.len(),
            edge_count: edges.len(),
            file_count,
            symbol_count,
            requirement_count,
        };

        Ok(KnowledgeGraph { nodes, edges, stats })
    }

    /// Return a bounded k-hop ego-subgraph around a node ID or relative file path.
    pub fn subgraph_neighbors(&self, target: &str, depth: usize) -> Result<KnowledgeGraph, StoreError> {
        let full = self.build_knowledge_graph(None, true)?;
        let seed = if full.nodes.iter().any(|n| n.id == target) {
            target.to_string()
        } else if full.nodes.iter().any(|n| n.id == format!("file:{target}")) {
            format!("file:{target}")
        } else {
            full.nodes
                .iter()
                .find(|n| n.label == target)
                .map(|n| n.id.clone())
                .unwrap_or_else(|| target.to_string())
        };

        let mut visited: HashSet<String> = HashSet::new();
        let mut queue: VecDeque<(String, usize)> = VecDeque::new();
        if full.nodes.iter().any(|n| n.id == seed) {
            visited.insert(seed.clone());
            queue.push_back((seed, 0));
        }

        while let Some((curr, d)) = queue.pop_front() {
            if d >= depth {
                continue;
            }
            for e in &full.edges {
                if e.source == curr && !visited.contains(&e.target) {
                    visited.insert(e.target.clone());
                    queue.push_back((e.target.clone(), d + 1));
                } else if e.target == curr && !visited.contains(&e.source) {
                    visited.insert(e.source.clone());
                    queue.push_back((e.source.clone(), d + 1));
                }
            }
        }

        let nodes: Vec<GraphNode> = full
            .nodes
            .into_iter()
            .filter(|n| visited.contains(&n.id))
            .collect();
        let edges: Vec<GraphEdge> = full
            .edges
            .into_iter()
            .filter(|e| visited.contains(&e.source) && visited.contains(&e.target))
            .collect();

        let stats = GraphStats {
            node_count: nodes.len(),
            edge_count: edges.len(),
            file_count: nodes.iter().filter(|n| n.kind == "file").count(),
            symbol_count: nodes.iter().filter(|n| n.kind.starts_with("symbol:")).count(),
            requirement_count: nodes.iter().filter(|n| n.kind == "requirement").count(),
        };
        Ok(KnowledgeGraph { nodes, edges, stats })
    }

    /// Trace requirement ID (`RR-*`, `CH-*`, `TP-*`, etc.) across docs, implementations, and tests.
    pub fn trace_requirement(&self, req_id: &str) -> Result<TraceabilityReport, StoreError> {
        let mut stmt = self.conn().prepare(
            "SELECT DISTINCT f.rel_path, f.language, f.is_test
             FROM edges e
             JOIN files f ON f.id = e.file_id
             WHERE e.edge_kind = 'implements_req' AND UPPER(e.target) = UPPER(?1)
             ORDER BY f.rel_path",
        )?;
        let rows = stmt.query_map([req_id], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, i64>(2)? != 0,
            ))
        })?;

        let mut docs = Vec::new();
        let mut implementations = Vec::new();
        let mut tests = Vec::new();
        let mut related_symbols = Vec::new();

        for row in rows {
            let (rel, lang, is_test) = row?;
            if lang == "markdown" {
                docs.push(rel.clone());
            } else if is_test {
                tests.push(rel.clone());
            } else {
                implementations.push(rel.clone());
            }

            let mut sym_stmt = self.conn().prepare(
                "SELECT s.name FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.rel_path = ?1 ORDER BY s.start_line",
            )?;
            let sym_rows = sym_stmt.query_map([&rel], |sr| sr.get::<_, String>(0))?;
            for sr in sym_rows {
                related_symbols.push(format!("{rel}::{}", sr?));
            }
        }

        Ok(TraceabilityReport {
            requirement_id: req_id.to_ascii_uppercase(),
            docs,
            implementations,
            tests,
            related_symbols,
        })
    }
}
