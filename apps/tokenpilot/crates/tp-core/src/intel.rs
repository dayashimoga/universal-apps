//! Development intelligence: explanation, blast-radius impact, RCA memory, drift/security review, test selection, decomposition & routing.

use crate::analytics::{redact_secrets, PrivacySettings};
use crate::memory::MemoryEntry;
use crate::prompt::extract_prompt_spec;
use crate::store::{IndexStore, StoreError, SymbolMatch};
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet, VecDeque};
use std::fs;
use std::path::Path;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct SymbolExplanation {
    pub rel_path: String,
    pub name: String,
    pub kind: String,
    pub start_line: u32,
    pub end_line: u32,
    pub signature: String,
    pub live_source: String,
    pub imports: Vec<String>,
    pub callers: Vec<String>,
    pub callees: Vec<String>,
    pub linked_requirements: Vec<String>,
    pub linked_tests: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ChangeImpactReport {
    pub changed_files: Vec<String>,
    pub impacted_files: Vec<String>,
    pub affected_tests: Vec<String>,
    pub affected_requirements: Vec<String>,
    pub doc_update_proposals: Vec<String>,
    pub risk_level: String, // "low" | "medium" | "high"
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct RcaReport {
    pub symptom: String,
    pub candidate_symbols: Vec<SymbolMatch>,
    pub matching_verified_fixes: Vec<MemoryEntry>,
    pub recommended_checks: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ReviewFinding {
    pub rel_path: String,
    pub line: u32,
    pub category: String, // "security" | "refactoring" | "architecture_drift"
    pub severity: String, // "high" | "medium" | "info"
    pub message: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ReviewReport {
    pub files_scanned: usize,
    pub findings: Vec<ReviewFinding>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct FocusedTestPlan {
    pub changed_files: Vec<String>,
    pub selected_tests: Vec<String>,
    pub run_all_recommended: bool,
    pub rationale: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct TaskStep {
    pub order: usize,
    pub phase: String,
    pub title: String,
    pub details: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PromptTemplate {
    pub id: String,
    pub title: String,
    pub category: String,
    pub body: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ModelRouteRecommendation {
    pub task_kind: String,
    pub complexity: String,
    pub recommended_target: String,
    pub transport: String,
    pub cli_command: String,
    pub rationale: String,
}

fn slice_file_lines(workspace_root: &Path, rel_path: &str, start_line: u32, end_line: u32) -> String {
    let Ok(text) = fs::read_to_string(workspace_root.join(rel_path)) else {
        return String::new();
    };
    let lines: Vec<&str> = text.lines().collect();
    if lines.is_empty() {
        return String::new();
    }
    let s = start_line.saturating_sub(1) as usize;
    let e = (end_line as usize).min(lines.len());
    if s >= lines.len() || s >= e {
        return String::new();
    }
    lines[s..e].join("\n")
}

pub fn list_prompt_templates() -> Vec<PromptTemplate> {
    vec![
        PromptTemplate {
            id: "rca_investigation".into(),
            title: "Root-Cause Bug Investigation".into(),
            category: "debugging".into(),
            body: "Symptom: {{symptom}}\nChanged files: {{files}}\nVerify root cause from live code, check verified issue memory, and add a regression test.".into(),
        },
        PromptTemplate {
            id: "change_impact_review".into(),
            title: "Blast-Radius & Regression Review".into(),
            category: "review".into(),
            body: "Review diff in {{files}}.\nVerify zero security leaks, architecture drift, or broken callers across {{impacted}}.\nRun focused tests: {{tests}}.".into(),
        },
        PromptTemplate {
            id: "feature_vertical_slice".into(),
            title: "Traceable Feature Slice".into(),
            category: "implementation".into(),
            body: "Requirement: {{req_id}}\nDesign -> UI -> Implementation -> Tests (>90% cov) -> Traceability.\nNever use stubs or placeholder data.".into(),
        },
        PromptTemplate {
            id: "security_audit".into(),
            title: "Local-First Security & Privacy Audit".into(),
            category: "security".into(),
            body: "Audit {{scope}} for exposed credentials, unsafe sinks, permission scope, and offline privacy guarantees.".into(),
        },
    ]
}

pub fn decompose_task(goal: &str) -> Vec<TaskStep> {
    let spec = extract_prompt_spec(goal);
    let mut steps = vec![
        TaskStep {
            order: 1,
            phase: "context".into(),
            title: "Retrieve targeted symbols & trace requirements".into(),
            details: format!(
                "Inspect {} constraints and {} exclusions before editing.",
                spec.constraints.len(),
                spec.exclusions.len()
            ),
        },
        TaskStep {
            order: 2,
            phase: "implement".into(),
            title: "Implement core logic & wire UI/API".into(),
            details: if spec.decisions.is_empty() {
                "Follow existing repository architecture and keep functions single-purpose.".into()
            } else {
                format!("Apply decisions: {}", spec.decisions.join("; "))
            },
        },
        TaskStep {
            order: 3,
            phase: "verify".into(),
            title: "Run focused tests, coverage (>90%) & security scan".into(),
            details: if spec.acceptance_criteria.is_empty() {
                "Verify 100% pass rate on unit and integration suites.".into()
            } else {
                format!("Validate criteria: {}", spec.acceptance_criteria.join("; "))
            },
        },
        TaskStep {
            order: 4,
            phase: "sync".into(),
            title: "Sync docs, traceability & append-only ledgers".into(),
            details: "Update CHANGELOG.md, TODO.md, PROJECT_STATUS.md, and REQUIREMENT_TRACEABILITY.md.".into(),
        },
    ];
    if !spec.exclusions.is_empty() {
        steps[1].details.push_str(&format!(" Exclusions: {}", spec.exclusions.join("; ")));
    }
    steps
}

pub fn recommend_model_route(
    task_kind: &str,
    complexity: &str,
    privacy: &PrivacySettings,
) -> ModelRouteRecommendation {
    let comp = complexity.trim().to_ascii_uppercase();
    if privacy.local_only || !privacy.allow_external_upload {
        return ModelRouteRecommendation {
            task_kind: task_kind.to_string(),
            complexity: comp,
            recommended_target: "local-llm (Ollama / llama.cpp) + tp-core".to_string(),
            transport: "local_mcp_stdio".to_string(),
            cli_command: format!("tokenpilot context \"{task_kind}\" --budget 1500"),
            rationale: "Local-only privacy mode is active; route via local MCP/CLI and local models with zero external source upload.".to_string(),
        };
    }

    let (target, rationale) = match comp.as_str() {
        "XS" | "S" => (
            "fast-tier (local-llm or flash model)",
            "Low-complexity task fits compact context pack without frontier model cost.",
        ),
        "M" | "L" => (
            "balanced-tier (claude-sonnet / gpt-4o)",
            "Standard multi-file engineering benefits from balanced reasoning with compressed prompt.",
        ),
        _ => (
            "high-reasoning-tier (pro / o3)",
            "High-complexity architecture or RCA task justifies top-tier reasoning with deduplicated context.",
        ),
    };

    ModelRouteRecommendation {
        task_kind: task_kind.to_string(),
        complexity: comp,
        recommended_target: target.to_string(),
        transport: "authorized_provider_api_or_mcp".to_string(),
        cli_command: format!("tokenpilot optimize \"<prompt>\" --mode balanced --model {target}"),
        rationale: rationale.to_string(),
    }
}

impl IndexStore {
    /// Explain a symbol by name or `rel_path` using AST index, graph edges, and live source.
    pub fn explain_symbol(
        &self,
        workspace_root: &Path,
        target: &str,
    ) -> Result<Option<SymbolExplanation>, StoreError> {
        let mut hits = self.search_fts(target, 5)?;
        if hits.is_empty() {
            // Fallback exact LIKE on rel_path
            let mut stmt = self.conn().prepare(
                "SELECT s.name, s.kind, s.signature, f.rel_path, s.start_line, s.end_line
                 FROM symbols s JOIN files f ON f.id = s.file_id
                 WHERE f.rel_path = ?1 OR s.name = ?1
                 ORDER BY s.start_line LIMIT 1",
            )?;
            let mut rows = stmt.query_map([target], |r| {
                Ok(SymbolMatch {
                    name: r.get(0)?,
                    kind: r.get(1)?,
                    signature: r.get(2)?,
                    rel_path: r.get(3)?,
                    start_line: r.get(4)?,
                    end_line: r.get(5)?,
                })
            })?;
            if let Some(Ok(m)) = rows.next() {
                hits.push(m);
            }
        }
        let Some(sym) = hits.into_iter().next() else {
            return Ok(None);
        };

        let graph = self.build_knowledge_graph(None, true)?;
        let file_node = format!("file:{}", sym.rel_path);
        let sym_node = format!("sym:{}:{}:{}", sym.rel_path, sym.name, sym.start_line);

        let mut imports = Vec::new();
        let mut callers = Vec::new();
        let mut callees = Vec::new();
        let mut linked_requirements = Vec::new();
        let mut linked_tests = Vec::new();

        for e in &graph.edges {
            if e.source == file_node && e.kind == "imports" {
                imports.push(e.target.clone());
            } else if e.source == file_node && e.kind == "calls" {
                callees.push(e.target.clone());
            } else if e.source == file_node && e.kind == "implements_req" {
                linked_requirements.push(e.target.trim_start_matches("req:").to_string());
            } else if (e.target == file_node || e.target == sym_node) && (e.kind == "imports" || e.kind == "calls") {
                if e.source.contains("test") {
                    linked_tests.push(e.source.trim_start_matches("file:").to_string());
                } else {
                    callers.push(e.source.trim_start_matches("file:").to_string());
                }
            }
        }

        let live_source = slice_file_lines(workspace_root, &sym.rel_path, sym.start_line, sym.end_line);
        Ok(Some(SymbolExplanation {
            rel_path: sym.rel_path,
            name: sym.name,
            kind: sym.kind,
            start_line: sym.start_line,
            end_line: sym.end_line,
            signature: sym.signature,
            live_source,
            imports,
            callers,
            callees,
            linked_requirements,
            linked_tests,
        }))
    }

    /// Compute transitive blast radius, affected tests, requirements, and doc-update proposals.
    pub fn analyze_change_impact(&self, changed_files: &[String]) -> Result<ChangeImpactReport, StoreError> {
        let graph = self.build_knowledge_graph(None, true)?;
        let mut rev_adj: HashMap<String, Vec<String>> = HashMap::new();
        let mut req_by_file: HashMap<String, Vec<String>> = HashMap::new();

        for e in &graph.edges {
            if matches!(e.kind.as_str(), "imports" | "calls") {
                rev_adj.entry(e.target.clone()).or_default().push(e.source.clone());
            } else if e.kind == "implements_req" {
                req_by_file
                    .entry(e.source.clone())
                    .or_default()
                    .push(e.target.trim_start_matches("req:").to_string());
            }
        }

        let mut visited: HashSet<String> = HashSet::new();
        let mut queue: VecDeque<String> = VecDeque::new();
        for f in changed_files {
            let norm = f.replace('\\', "/");
            let nid = format!("file:{norm}");
            visited.insert(nid.clone());
            queue.push_back(nid);
        }

        while let Some(curr) = queue.pop_front() {
            if let Some(dependents) = rev_adj.get(&curr) {
                for dep in dependents {
                    if visited.insert(dep.clone()) {
                        queue.push_back(dep.clone());
                    }
                }
            }
        }

        let test_nodes: HashSet<String> = graph
            .nodes
            .iter()
            .filter(|n| n.is_test)
            .map(|n| n.id.clone())
            .collect();

        let mut impacted_files = Vec::new();
        let mut affected_tests = Vec::new();
        let mut req_set = HashSet::new();

        for nid in &visited {
            if let Some(reqs) = req_by_file.get(nid) {
                for r in reqs {
                    req_set.insert(r.clone());
                }
            }
            if let Some(rel) = nid.strip_prefix("file:") {
                if test_nodes.contains(nid) {
                    affected_tests.push(rel.to_string());
                } else if !changed_files.iter().any(|c| c.replace('\\', "/") == rel) {
                    impacted_files.push(rel.to_string());
                }
            }
        }
        impacted_files.sort();
        affected_tests.sort();
        let mut affected_requirements: Vec<String> = req_set.into_iter().collect();
        affected_requirements.sort();

        let mut doc_proposals = Vec::new();
        let touched_code = changed_files.iter().any(|f| !f.ends_with(".md"));
        let touched_docs = changed_files
            .iter()
            .any(|f| f.ends_with("CHANGELOG.md") || f.contains("docs/"));
        if touched_code && !touched_docs {
            doc_proposals.push("Propose updating CHANGELOG.md and docs/REQUIREMENT_TRACEABILITY.md for modified source files.".to_string());
        }
        if !affected_requirements.is_empty() {
            doc_proposals.push(format!(
                "Verify traceability evidence for: {}.",
                affected_requirements.join(", ")
            ));
        }

        let risk_level = if impacted_files.len() >= 4 || !affected_requirements.is_empty() && affected_tests.is_empty() {
            "high"
        } else if !impacted_files.is_empty() || !affected_tests.is_empty() {
            "medium"
        } else {
            "low"
        };

        Ok(ChangeImpactReport {
            changed_files: changed_files.to_vec(),
            impacted_files,
            affected_tests,
            affected_requirements,
            doc_update_proposals: doc_proposals,
            risk_level: risk_level.to_string(),
        })
    }

    /// Investigate a bug symptom against FTS5 symbols and verified bug/fix memory.
    pub fn investigate_bug(
        &self,
        workspace_root: &Path,
        symptom: &str,
    ) -> Result<RcaReport, StoreError> {
        let mut candidate_symbols = self.search_fts(symptom, 8)?;
        if candidate_symbols.is_empty() {
            let mut seen = HashSet::new();
            for term in symptom.split_whitespace().filter(|w| w.len() >= 3) {
                for m in self.search_fts(term, 4)? {
                    let key = format!("{}:{}:{}", m.rel_path, m.name, m.start_line);
                    if seen.insert(key) {
                        candidate_symbols.push(m);
                    }
                }
            }
        }
        let all_memories = self.list_memories(workspace_root, None, true)?;
        let sym_lower = symptom.to_ascii_lowercase();
        let words: Vec<&str> = sym_lower
            .split_whitespace()
            .filter(|w| w.len() >= 3)
            .collect();

        let matching_verified_fixes: Vec<MemoryEntry> = all_memories
            .into_iter()
            .filter(|m| {
                matches!(m.category.as_str(), "bug" | "fix" | "limitation")
                    || words.iter().any(|w| {
                        m.key.to_ascii_lowercase().contains(w)
                            || m.content.to_ascii_lowercase().contains(w)
                    })
            })
            .collect();

        let mut recommended_checks = Vec::new();
        if !candidate_symbols.is_empty() {
            recommended_checks.push(format!(
                "Inspect candidate symbol `{}` in `{}`.",
                candidate_symbols[0].name, candidate_symbols[0].rel_path
            ));
        }
        if !matching_verified_fixes.is_empty() {
            recommended_checks.push(format!(
                "Review {} related issue memory entry/entries before patching.",
                matching_verified_fixes.len()
            ));
        }
        if recommended_checks.is_empty() {
            recommended_checks.push("Re-index workspace and add a minimal reproduction test.".to_string());
        }

        Ok(RcaReport {
            symptom: symptom.to_string(),
            candidate_symbols,
            matching_verified_fixes,
            recommended_checks,
        })
    }

    /// Perform static security, refactoring, and cross-app architecture-drift review on indexed/target files.
    pub fn review_and_drift_check(
        &self,
        workspace_root: &Path,
        target_files: Option<&[String]>,
    ) -> Result<ReviewReport, StoreError> {
        let mut stmt = self
            .conn()
            .prepare("SELECT id, rel_path, language FROM files ORDER BY rel_path")?;
        let rows = stmt.query_map([], |r| {
            Ok((r.get::<_, i64>(0)?, r.get::<_, String>(1)?, r.get::<_, String>(2)?))
        })?;

        let filter_set: Option<HashSet<String>> = target_files.map(|list| {
            list.iter().map(|s| s.replace('\\', "/")).collect()
        });

        let mut findings = Vec::new();
        let mut scanned = 0usize;

        for row in rows {
            let (fid, rel, lang) = row?;
            if let Some(ref set) = filter_set {
                if !set.contains(&rel) {
                    continue;
                }
            }
            scanned += 1;

            let Ok(text) = fs::read_to_string(workspace_root.join(&rel)) else {
                continue;
            };

            // 1. Secret / credential leak scan
            let red = redact_secrets(&text);
            if red.redactions_count > 0 && !rel.contains("test") {
                findings.push(ReviewFinding {
                    rel_path: rel.clone(),
                    line: 1,
                    category: "security".into(),
                    severity: "high".into(),
                    message: format!("Potential credential pattern detected: {}", red.rule_hits.join(", ")),
                });
            }

            // 2. Dangerous sink heuristics
            for (idx, line) in text.lines().enumerate() {
                let lno = idx as u32 + 1;
                if lang == "rust" && line.contains("unsafe {") {
                    findings.push(ReviewFinding {
                        rel_path: rel.clone(),
                        line: lno,
                        category: "security".into(),
                        severity: "medium".into(),
                        message: "Unsafe Rust block requires explicit safety invariant comment.".into(),
                    });
                } else if matches!(lang.as_str(), "typescript" | "javascript" | "tsx")
                    && (line.contains("eval(") || line.contains("innerHTML"))
                {
                    findings.push(ReviewFinding {
                        rel_path: rel.clone(),
                        line: lno,
                        category: "security".into(),
                        severity: "high".into(),
                        message: "Avoid eval/innerHTML dynamic code or DOM injection sinks.".into(),
                    });
                }

                // 3. Monorepo cross-app isolation drift check
                for (app_prefix, forbidden) in [
                    ("apps/road-rush/", &["apps/chrono", "apps/tokenpilot", "../chrono/", "../tokenpilot/"][..]),
                    ("apps/chrono/", &["apps/road-rush", "apps/tokenpilot", "../road-rush/", "../tokenpilot/"][..]),
                    ("apps/tokenpilot/", &["apps/road-rush", "apps/chrono", "../road-rush/", "../chrono/"][..]),
                ] {
                    if rel.starts_with(app_prefix) && forbidden.iter().any(|o| line.contains(o)) {
                        findings.push(ReviewFinding {
                            rel_path: rel.clone(),
                            line: lno,
                            category: "architecture_drift".into(),
                            severity: "high".into(),
                            message: "Cross-app reference violates vertical monorepo isolation contract.".into(),
                        });
                    }
                }
            }

            // 4. Refactoring: oversized functions (> 80 lines)
            let mut sym_stmt = self.conn().prepare(
                "SELECT name, start_line, end_line FROM symbols WHERE file_id = ?1 AND (end_line - start_line) > 80",
            )?;
            let sym_rows = sym_stmt.query_map([fid], |sr| {
                Ok((sr.get::<_, String>(0)?, sr.get::<_, u32>(1)?, sr.get::<_, u32>(2)?))
            })?;
            for sr in sym_rows {
                let (name, sl, el) = sr?;
                findings.push(ReviewFinding {
                    rel_path: rel.clone(),
                    line: sl,
                    category: "refactoring".into(),
                    severity: "info".into(),
                    message: format!("Symbol `{name}` spans {} lines (>80); consider splitting.", el - sl),
                });
            }
        }

        Ok(ReviewReport {
            files_scanned: scanned,
            findings,
        })
    }

    /// Select focused test files matching modified source files via transitive dependency graph.
    pub fn select_focused_tests(&self, changed_files: &[String]) -> Result<FocusedTestPlan, StoreError> {
        let impact = self.analyze_change_impact(changed_files)?;
        let run_all = changed_files
            .iter()
            .any(|f| f.ends_with("Cargo.toml") || f.ends_with("package.json") || f.contains("schema"));
        let rationale = if run_all {
            "Manifest or schema modified; full test suite recommended alongside focused tests.".to_string()
        } else if impact.affected_tests.is_empty() {
            "No direct test edges found for changed files; run module smoke tests.".to_string()
        } else {
            format!(
                "Selected {} test file(s) covering {} modified and {} impacted file(s).",
                impact.affected_tests.len(),
                changed_files.len(),
                impact.impacted_files.len()
            )
        };
        Ok(FocusedTestPlan {
            changed_files: changed_files.to_vec(),
            selected_tests: impact.affected_tests,
            run_all_recommended: run_all,
            rationale,
        })
    }
}
