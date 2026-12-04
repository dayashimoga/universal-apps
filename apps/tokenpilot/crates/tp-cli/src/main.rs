//! TokenPilot CLI and stdio JSON-RPC server binary.

use std::env;
use std::io::{self, BufRead, Write};
use std::path::PathBuf;
use tp_core::{handle_rpc_line, CoreConfig, CORE_VERSION};

enum Command {
    Version,
    Health,
    StdioRpc,
    Help,
}

fn parse_args(args: &[String]) -> Result<(Command, CoreConfig), String> {
    let mut workspace = env::current_dir().unwrap_or_else(|_| PathBuf::from("."));
    let mut local_only = true;
    let mut cmd = Command::Help;

    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "--version" | "-V" => cmd = Command::Version,
            "--help" | "-h" => cmd = Command::Help,
            "--stdio-rpc" => cmd = Command::StdioRpc,
            "health" => cmd = Command::Health,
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
            println!("Usage: tokenpilot [health | --stdio-rpc | --version] [--workspace <path>] [--allow-remote]");
        }
        Command::Health => {
            let resp = handle_rpc_line(r#"{"jsonrpc":"2.0","id":1,"method":"health.ping"}"#, &cfg);
            println!("{}", serde_json::to_string_pretty(&resp.result).unwrap_or_default());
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
        assert!(cfg.local_only);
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
        let lines: Vec<&str> = text.lines().collect();
        assert_eq!(lines.len(), 2);
        assert!(lines[0].contains(r#""status":"ok""#));
        assert!(lines[1].contains(r#""workspace_root":"/tmp/proj""#));
    }
}
