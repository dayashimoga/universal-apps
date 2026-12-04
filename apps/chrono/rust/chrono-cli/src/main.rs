use chrono_core::dispatch_json_command;
use std::io::{self, BufRead, Write};

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() >= 3 && args[1] == "eval" {
        println!("{}", dispatch_json_command(&args[2]));
        return;
    }
    if args.len() >= 2 && args[1] == "--stdio-rpc" {
        let stdin = io::stdin();
        let mut stdout = io::stdout();
        for line in stdin.lock().lines().map_while(Result::ok) {
            if line.trim().is_empty() {
                continue;
            }
            let out = dispatch_json_command(&line);
            let _ = writeln!(stdout, "{out}");
            let _ = stdout.flush();
        }
        return;
    }
    println!("chrono-cli v{}", env!("CARGO_PKG_VERSION"));
}
