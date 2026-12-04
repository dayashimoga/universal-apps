use std::io::Write;
use std::process::{Command, Stdio};

#[test]
fn cli_evaluates_single_and_stdio_commands() {
    let bin = env!("CARGO_BIN_EXE_chrono-cli");
    let ver = Command::new(bin).output().expect("run version");
    assert!(ver.status.success());
    assert!(String::from_utf8_lossy(&ver.stdout).contains("chrono-cli"));

    let eval = Command::new(bin)
        .args(["eval", r#"{"op":"leap_check","params":{"year":2000}}"#])
        .output()
        .expect("run eval");
    assert!(eval.status.success());
    assert!(String::from_utf8_lossy(&eval.stdout).contains(r#""is_leap":true"#));

    let mut child = Command::new(bin)
        .arg("--stdio-rpc")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .expect("spawn stdio");
    {
        let stdin = child.stdin.as_mut().expect("stdin");
        writeln!(stdin, r#"{{"op":"milestones","params":{{}}}}"#).unwrap();
    }
    let out = child.wait_with_output().expect("wait");
    assert!(out.status.success());
    assert!(String::from_utf8_lossy(&out.stdout).contains("Gregorian Calendar Reform"));
}
