//! TokenPilot CLI, HTTP/WebSocket daemon, and stdio JSON-RPC server binary.

mod hooks;
mod mcp;
mod server;

use hooks::{git_hooks_status, install_git_hooks, uninstall_git_hooks};
use mcp::run_mcp_stdio;
use server::{run_serve, ServeOptions};
use std::env;
use std::io::{self, BufRead, Write};
use std::path::PathBuf;
use tp_core::analytics::redact_secrets;
use tp_core::prompt::{optimize_prompt, CompressionMode};
use tp_core::retrieval::ContextRequest;
use tp_core::store::IndexStore;
use tp_core::{handle_rpc_line, CoreConfig, CORE_VERSION};

enum Command {
    Version,
    Health,
    Index,
    Status,
    Search(String),
    Graph(Option<String>),
    Trace(String),
    Context { query: String, budget: usize },
    Optimize { prompt: String, mode: String, model: String },
    PromptAudit(usize),
    Analytics(usize),
    Redact(String),
    Explain(String),
    Impact(Vec<String>),
    Review,
    SelectTests(Vec<String>),
    Hooks { action: String },
    Serve(ServeOptions),
    Mcp,
    StdioRpc,
    Help,
}

fn parse_args(args: &[String]) -> Result<(Command, CoreConfig), String> {
    let mut workspace = env::current_dir().unwrap_or_else(|_| PathBuf::from("."));
    let mut local_only = true;
    let mut cmd = Command::Help;
    let mut filter: Option<String> = None;
    let mut budget: usize = 2000;
    let mut mode = "balanced".to_string();
    let mut model = "gpt-4o".to_string();
    let mut host = "127.0.0.1".to_string();
    let mut port: u16 = 4173;
    let mut static_dir: Option<PathBuf> = None;
    let mut auto_index = true;

    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "--version" | "-V" => cmd = Command::Version,
            "--help" | "-h" => cmd = Command::Help,
            "--stdio-rpc" => cmd = Command::StdioRpc,
            "mcp" => cmd = Command::Mcp,
            "health" => cmd = Command::Health,
            "serve" => {
                cmd = Command::Serve(ServeOptions {
                    host: host.clone(),
                    port,
                    static_dir: static_dir.clone(),
                    auto_index,
                });
            }
            "hooks" => {
                i += 1;
                if i >= args.len() {
                    return Err("hooks requires install|status|uninstall".to_string());
                }
                let act = args[i].as_str();
                if !matches!(act, "install" | "status" | "uninstall") {
                    return Err("hooks action must be install, status, or uninstall".to_string());
                }
                cmd = Command::Hooks { action: act.to_string() };
            }
            "--host" => {
                i += 1;
                if i >= args.len() {
                    return Err("--host requires an address".to_string());
                }
                host = args[i].clone();
            }
            "--port" => {
                i += 1;
                if i >= args.len() {
                    return Err("--port requires a TCP port".to_string());
                }
                port = args[i]
                    .parse::<u16>()
                    .map_err(|_| "--port must be between 0 and 65535".to_string())?;
            }
            "--static-dir" => {
                i += 1;
                if i >= args.len() {
                    return Err("--static-dir requires a directory path".to_string());
                }
                static_dir = Some(PathBuf::from(&args[i]));
            }
            "--no-auto-index" => auto_index = false,
            "index" => cmd = Command::Index,
            "status" => cmd = Command::Status,
            "graph" => cmd = Command::Graph(None),
            "prompt-audit" => cmd = Command::PromptAudit(20),
            "analytics" => cmd = Command::Analytics(20),
            "explain" => {
                i += 1;
                if i >= args.len() {
                    return Err("explain requires a symbol or file path".to_string());
                }
                cmd = Command::Explain(args[i].clone());
            }
            "impact" => {
                i += 1;
                if i >= args.len() {
                    return Err("impact requires comma-separated file paths".to_string());
                }
                let list = args[i].split(',').map(|s| s.trim().to_string()).filter(|s| !s.is_empty()).collect();
                cmd = Command::Impact(list);
            }
            "review" => cmd = Command::Review,
            "select-tests" => {
                i += 1;
                if i >= args.len() {
                    return Err("select-tests requires comma-separated file paths".to_string());
                }
                let list = args[i].split(',').map(|s| s.trim().to_string()).filter(|s| !s.is_empty()).collect();
                cmd = Command::SelectTests(list);
            }
            "redact" => {
                i += 1;
                if i >= args.len() {
                    return Err("redact requires a text argument".to_string());
                }
                cmd = Command::Redact(args[i].clone());
            }
            "optimize" => {
                i += 1;
                if i >= args.len() {
                    return Err("optimize requires a prompt string".to_string());
                }
                cmd = Command::Optimize {
                    prompt: args[i].clone(),
                    mode: mode.clone(),
                    model: model.clone(),
                };
            }
            "--mode" => {
                i += 1;
                if i >= args.len() {
                    return Err("--mode requires conservative|balanced|aggressive".to_string());
                }
                mode = args[i].clone();
            }
            "--model" => {
                i += 1;
                if i >= args.len() {
                    return Err("--model requires a model name".to_string());
                }
                model = args[i].clone();
            }
            "search" => {
                i += 1;
                if i >= args.len() {
                    return Err("search requires a query argument".to_string());
                }
                cmd = Command::Search(args[i].clone());
            }
            "trace" => {
                i += 1;
                if i >= args.len() {
                    return Err("trace requires a requirement ID".to_string());
                }
                cmd = Command::Trace(args[i].clone());
            }
            "context" => {
                i += 1;
                if i >= args.len() {
                    return Err("context requires a query argument".to_string());
                }
                cmd = Command::Context {
                    query: args[i].clone(),
                    budget,
                };
            }
            "--filter" => {
                i += 1;
                if i >= args.len() {
                    return Err("--filter requires a prefix".to_string());
                }
                filter = Some(args[i].clone());
            }
            "--budget" => {
                i += 1;
                if i >= args.len() {
                    return Err("--budget requires a token count".to_string());
                }
                budget = args[i]
                    .parse::<usize>()
                    .map_err(|_| "--budget must be a positive integer".to_string())?;
            }
            "--allow-remote" => local_only = false,
            "--workspace" => {
                i += 1;
                if i >= args.len() {
                    return Err("--workspace requires a path argument".to_string());
                }
                workspace = PathBuf::from(&args[i]);
            }
            other => return Err(format!("unknown argument: {other}")),
        }
        i += 1;
    }

    if let Command::Graph(_) = cmd {
        cmd = Command::Graph(filter);
    } else if let Command::Context { query, .. } = cmd {
        cmd = Command::Context { query, budget };
    } else if let Command::Optimize { prompt, .. } = cmd {
        cmd = Command::Optimize { prompt, mode, model };
    } else if let Command::Serve(_) = cmd {
        cmd = Command::Serve(ServeOptions {
            host,
            port,
            static_dir,
            auto_index,
        });
    }

    let cfg = CoreConfig::new(workspace, local_only).map_err(|e| e.to_string())?;
    Ok((cmd, cfg))
}

fn run_stdio_rpc<R: BufRead, W: Write>(reader: R, mut writer: W, cfg: &CoreConfig) -> io::Result<()> {
    for line_res in reader.lines() {
        let line = line_res?;
        let trimmed = line.trim();
        if trimmed.is_empty() {
            continue;
        }
        let resp = handle_rpc_line(trimmed, cfg);
        let serialized = serde_json::to_string(&resp).unwrap_or_else(|e| {
            format!(r#"{{"jsonrpc":"2.0","id":null,"error":{{"code":-32603,"message":"{e}"}}}}"#)
        });
        writeln!(writer, "{serialized}")?;
        writer.flush()?;
    }
    Ok(())
}

fn print_json_or_exit<T: serde::Serialize, E: std::fmt::Display>(res: Result<T, E>, label: &str) {
    match res {
        Ok(val) => println!("{}", serde_json::to_string_pretty(&val).unwrap_or_default()),
        Err(e) => {
            eprintln!("{label} failed: {e}");
            std::process::exit(1);
        }
    }
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    let (cmd, cfg) = match parse_args(&args) {
        Ok(parsed) => parsed,
        Err(msg) => {
            eprintln!("error: {msg}");
            std::process::exit(2);
        }
    };

    match cmd {
        Command::Version => println!("tokenpilot {CORE_VERSION}"),
        Command::Help => {
            println!("Usage: tokenpilot [health | index | status | search <q> | graph | trace <REQ> | context <q> | hooks <install|status|uninstall> | serve --port 4173 | mcp | --stdio-rpc | --version] [--workspace <path>]");
        }
        Command::Health => {
            let resp = handle_rpc_line(r#"{"jsonrpc":"2.0","id":1,"method":"health.ping"}"#, &cfg);
            println!("{}", serde_json::to_string_pretty(&resp.result).unwrap_or_default());
        }
        Command::Index => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|mut s| s.index_workspace(&cfg.workspace_root)),
                "index",
            );
        }
        Command::Status => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.index_status(&cfg.workspace_root)),
                "status",
            );
        }
        Command::Search(q) => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.search_fts(&q, 20)),
                "search",
            );
        }
        Command::Graph(prefix) => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.build_knowledge_graph(prefix.as_deref(), true)),
                "graph",
            );
        }
        Command::Trace(req_id) => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.trace_requirement(&req_id)),
                "trace",
            );
        }
        Command::Context { query, budget } => {
            let req = ContextRequest {
                query,
                token_budget: budget,
                max_items: 12,
                include_neighbors: true,
            };
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.build_context_pack(&cfg.workspace_root, &req)),
                "context",
            );
        }
        Command::Optimize { prompt, mode, model } => {
            let parsed_mode = CompressionMode::parse(&mode).unwrap_or_else(|e| {
                eprintln!("error: {e}");
                std::process::exit(2);
            });
            let mut res = optimize_prompt(&prompt, parsed_mode, &model);
            if let Ok(store) = IndexStore::open(cfg.db_path()) {
                if let Ok(id) = store.record_prompt_audit(&res, false) {
                    res.audit_id = Some(id);
                }
            }
            println!("{}", serde_json::to_string_pretty(&res).unwrap_or_default());
        }
        Command::PromptAudit(limit) => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.list_prompt_audits(limit)),
                "prompt-audit",
            );
        }
        Command::Analytics(limit) => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.analytics_summary(limit)),
                "analytics",
            );
        }
        Command::Redact(text) => {
            println!("{}", serde_json::to_string_pretty(&redact_secrets(&text)).unwrap_or_default());
        }
        Command::Explain(target) => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.explain_symbol(&cfg.workspace_root, &target)),
                "explain",
            );
        }
        Command::Impact(files) => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.analyze_change_impact(&files)),
                "impact",
            );
        }
        Command::Review => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.review_and_drift_check(&cfg.workspace_root, None)),
                "review",
            );
        }
        Command::SelectTests(files) => {
            print_json_or_exit(
                IndexStore::open(cfg.db_path()).and_then(|s| s.select_focused_tests(&files)),
                "select-tests",
            );
        }
        Command::Hooks { action } => match action.as_str() {
            "install" => print_json_or_exit(
                install_git_hooks(&cfg.workspace_root, "tokenpilot"),
                "hooks install",
            ),
            "uninstall" => print_json_or_exit(
                uninstall_git_hooks(&cfg.workspace_root),
                "hooks uninstall",
            ),
            _ => print_json_or_exit(git_hooks_status(&cfg.workspace_root), "hooks status"),
        },
        Command::Serve(opts) => {
            if let Err(err) = run_serve(cfg, opts) {
                eprintln!("serve error: {err}");
                std::process::exit(1);
            }
        }
        Command::Mcp => {
            let stdin = io::stdin();
            let stdout = io::stdout();
            if let Err(err) = run_mcp_stdio(stdin.lock(), stdout.lock(), &cfg) {
                eprintln!("mcp io error: {err}");
                std::process::exit(1);
            }
        }
        Command::StdioRpc => {
            let stdin = io::stdin();
            let stdout = io::stdout();
            if let Err(err) = run_stdio_rpc(stdin.lock(), stdout.lock(), &cfg) {
                eprintln!("rpc io error: {err}");
                std::process::exit(1);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Cursor;

    #[test]
    fn parses_cli_flags() {
        let (cmd, cfg) = parse_args(&[
            "--stdio-rpc".into(),
            "--workspace".into(),
            "/tmp/proj".into(),
        ])
        .expect("parse ok");
        assert!(matches!(cmd, Command::StdioRpc));
        assert_eq!(cfg.workspace_root, PathBuf::from("/tmp/proj"));

        let (gcmd, _) = parse_args(&["graph".into(), "--filter".into(), "src/".into()]).expect("graph ok");
        assert!(matches!(gcmd, Command::Graph(Some(p)) if p == "src/"));

        let (ccmd, _) = parse_args(&["context".into(), "auth".into(), "--budget".into(), "1500".into()]).expect("ctx ok");
        assert!(matches!(ccmd, Command::Context { query, budget } if query == "auth" && budget == 1500));
        assert!(parse_args(&["trace".into()]).is_err());

        let (scmd, scfg) = parse_args(&[
            "serve".into(),
            "--host".into(),
            "127.0.0.1".into(),
            "--port".into(),
            "4173".into(),
            "--static-dir".into(),
            "dist".into(),
            "--allow-remote".into(),
            "--no-auto-index".into(),
        ])
        .expect("serve ok");
        assert!(matches!(scmd, Command::Serve(o) if o.port == 4173 && !o.auto_index && o.static_dir == Some(PathBuf::from("dist"))));
        assert!(!scfg.local_only);

        let (hcmd, _) = parse_args(&["hooks".into(), "install".into()]).expect("hooks ok");
        assert!(matches!(hcmd, Command::Hooks { action } if action == "install"));
        let (mcmd, _) = parse_args(&["mcp".into(), "--workspace".into(), "/tmp/proj".into()]).expect("mcp ok");
        assert!(matches!(mcmd, Command::Mcp));
        assert!(parse_args(&["hooks".into()]).is_err());
        assert!(parse_args(&["hooks".into(), "bad".into()]).is_err());

        for bad in [
            vec!["explain"],
            vec!["impact"],
            vec!["select-tests"],
            vec!["redact"],
            vec!["optimize"],
            vec!["--mode"],
            vec!["--model"],
            vec!["search"],
            vec!["context"],
            vec!["--filter"],
            vec!["--budget"],
            vec!["--budget", "abc"],
            vec!["--workspace"],
            vec!["--host"],
            vec!["--port"],
            vec!["--port", "bad"],
            vec!["--static-dir"],
            vec!["--unknown-flag"],
        ] {
            let v: Vec<String> = bad.into_iter().map(String::from).collect();
            assert!(parse_args(&v).is_err(), "expected err for {:?}", v);
        }
    }

    #[test]
    fn stdio_rpc_processes_multiple_lines() {
        let cfg = CoreConfig::new(PathBuf::from("/tmp/proj"), true).expect("cfg");
        let input = Cursor::new(
            "\n{\"jsonrpc\":\"2.0\",\"id\":10,\"method\":\"health.ping\"}\n{\"jsonrpc\":\"2.0\",\"id\":11,\"method\":\"workspace.info\"}\n",
        );
        let mut out = Vec::new();
        run_stdio_rpc(input, &mut out, &cfg).expect("rpc ok");
        let text = String::from_utf8(out).expect("utf8");
        assert_eq!(text.lines().count(), 2);
    }
}
