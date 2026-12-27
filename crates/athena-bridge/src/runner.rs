//! Running a plan's commands in order, with live output.
use std::io::{Read, Write};
use std::process::Stdio;
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread;

use athena_core::{Command, process, progress, snapshots};
use serde_json::{Value, json};

use crate::args::{flag, number, text};
use crate::plans::{self, Plan};

static STOP: AtomicBool = AtomicBool::new(false);

pub fn stop_after_step() {
    STOP.store(true, Ordering::SeqCst);
}

/// Sends complete lines; tools redraw progress with carriage returns, so
/// those end lines too.
fn forward_lines(mut pipe: impl Read, line: &(dyn Fn(String) + Sync)) {
    let mut pending = Vec::new();
    let mut buffer = [0u8; 4096];
    while let Ok(n) = pipe.read(&mut buffer) {
        if n == 0 {
            break;
        }
        for &byte in &buffer[..n] {
            if byte == b'\n' || byte == b'\r' {
                line(String::from_utf8_lossy(&std::mem::take(&mut pending)).into_owned());
            } else {
                pending.push(byte);
            }
        }
    }
    if !pending.is_empty() {
        line(String::from_utf8_lossy(&pending).into_owned());
    }
}

/// The program a command line is about, past pkexec and env.
fn program(command: &Command) -> String {
    std::iter::once(&command.program)
        .chain(&command.args)
        .find(|w| !w.starts_with('-') && *w != "pkexec" && *w != "env" && !w.contains('='))
        .map(|w| w.rsplit('/').next().unwrap_or(w).to_owned())
        .unwrap_or_default()
}

fn run_one(command: &Command, line: &(dyn Fn(String) + Sync)) -> bool {
    let mut cmd = process::std_command(command);
    cmd.stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::piped());
    let Ok(mut child) = cmd.spawn() else {
        line(format!("(couldn't start {})", command.program));
        return false;
    };
    let (out, err) = (child.stdout.take(), child.stderr.take());
    let status = thread::scope(|scope| {
        if let Some(pipe) = out {
            scope.spawn(move || forward_lines(pipe, line));
        }
        if let Some(pipe) = err {
            scope.spawn(move || forward_lines(pipe, line));
        }
        child.wait()
    });
    match status {
        Ok(status) if status.success() => true,
        status => {
            line(format!("(exited with code {})", status.ok().and_then(|s| s.code()).unwrap_or(-1)));
            false
        }
    }
}

/// Appends to the user's log folder. Failing to log never fails a transaction.
fn log(folder: &str, level: &str, output: &str, failed: bool) {
    if folder.is_empty() || (!failed && level == "error") || std::fs::create_dir_all(folder).is_err() {
        return;
    }
    let path = std::path::Path::new(folder).join("athena.log");
    if let Ok(mut file) = std::fs::OpenOptions::new().create(true).append(true).open(path) {
        let text = if failed || level == "debug" { output } else { "Transaction completed successfully" };
        let _ = writeln!(file, "{:?} {text}", std::time::SystemTime::now());
    }
}

/// Arguments: `token`, `title`, `snapshot`, `logFolder`, `logLevel`.
/// Events: `started`, `output`, and one final `finished`.
pub fn run(args: &Value, event: &(dyn Fn(Value) + Sync)) {
    STOP.store(false, Ordering::SeqCst);
    let finish = |ok: bool, stopped: bool, message: &str| {
        event(json!({ "type": "finished", "ok": ok, "stopped": stopped, "message": message }));
    };
    let Some(Plan::Commands(mut commands)) = plans::take(number(args, "token")) else {
        return finish(false, false, "This transaction is no longer available. Start it again.");
    };
    if flag(args, "snapshot") && snapshots::is_transaction(&commands) {
        let Some(provider) = snapshots::Provider::detect() else {
            return finish(
                false,
                false,
                "Snapshots before transactions are on, but neither Snapper nor Timeshift is installed. Nothing was started. Install one, or turn the setting off in Preferences.",
            );
        };
        commands.insert(0, provider.create(&format!("Athena: {}", text(args, "title"))));
    }
    let output = Mutex::new(String::new());
    let record = |line: &str| {
        let mut output = output.lock().unwrap_or_else(|e| e.into_inner());
        output.push_str(line);
        output.push('\n');
    };
    let count = commands.len();
    let (mut ok, mut stopped) = (true, false);
    for (index, command) in commands.iter().enumerate() {
        if STOP.load(Ordering::SeqCst) {
            stopped = true;
            break;
        }
        let shown = command.display();
        record(&format!("$ {shown}"));
        event(json!({ "type": "started", "index": index + 1, "count": count, "line": shown, "program": program(command) }));
        ok = run_one(command, &|line| {
            record(&line);
            let progress = progress::parse_line(&line);
            event(json!({
                "type": "output",
                "text": line,
                "hidden": progress::is_status_line(&line),
                "label": progress.as_ref().map(|p| p.label.clone()),
                "fraction": progress.and_then(|p| p.fraction),
            }));
        });
        if !ok {
            break;
        }
    }
    let output = output.into_inner().unwrap_or_else(|e| e.into_inner());
    log(&text(args, "logFolder"), &text(args, "logLevel"), &output, !ok);
    finish(
        ok && !stopped,
        stopped,
        if ok { "" } else { progress::explain_failure(&output).unwrap_or_default() },
    );
}

#[cfg(test)]
mod tests {
    use super::*;

    fn events(commands: Vec<Command>, stop_on_first_output: bool) -> Vec<Value> {
        // One run at a time: stopping is global, as only one transaction runs.
        static ONE: Mutex<()> = Mutex::new(());
        let _one = ONE.lock().unwrap_or_else(|e| e.into_inner());
        let token = plans::keep(Plan::Commands(commands));
        let events = Mutex::new(Vec::new());
        run(&json!({ "token": token }), &|e| {
            if stop_on_first_output && e["type"] == "output" {
                stop_after_step();
            }
            events.lock().unwrap().push(e);
        });
        events.into_inner().unwrap()
    }
    fn sh(script: &str) -> Command {
        Command::new("sh", ["-c", script])
    }

    #[test]
    fn reports_progress_and_stops_at_the_first_failure() {
        let events = events(vec![sh("printf '( 1/2) upgrading a\\r( 2/2) upgrading b\\n'"), sh("exit 3"), sh("echo never")], false);
        assert_eq!(events.iter().filter(|e| e["type"] == "started").count(), 2);
        assert!(events.iter().any(|e| e["fraction"] == 0.5));
        assert!(events.iter().any(|e| e["text"] == "(exited with code 3)"));
        assert_eq!(events.last().unwrap()["ok"], false);
    }
    #[test]
    fn stopping_finishes_the_running_command_and_skips_the_rest() {
        let events = events(vec![sh("echo one; sleep 0.1; echo done"), sh("echo two")], true);
        assert!(events.iter().any(|e| e["text"] == "done"));
        assert!(!events.iter().any(|e| e["text"] == "two"));
        assert_eq!((&events.last().unwrap()["stopped"], &events.last().unwrap()["ok"]), (&json!(true), &json!(false)));
    }
    #[test]
    fn a_plan_runs_once() {
        let token = plans::keep(Plan::Commands(vec![sh("true")]));
        assert!(plans::take(token).is_some());
        let last = Mutex::new(Value::Null);
        run(&json!({ "token": token }), &|e| *last.lock().unwrap() = e);
        assert_eq!(last.into_inner().unwrap()["ok"], false);
    }
    #[test]
    fn names_the_program_behind_pkexec() {
        assert_eq!(program(&Command::privileged(["pacman", "-Syu"])), "pacman");
        assert_eq!(program(&Command::privileged(["env", "A=b", "/usr/bin/apt-get", "install"])), "apt-get");
    }
}
