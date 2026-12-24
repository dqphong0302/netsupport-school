//! Student side of class-wide power and screen-lock controls. The result is
//! reported to the Teacher *before* a command that ends this session runs.
use super::{Inbox, LockView};
use anyhow::{Context, Result};
use protocol::ToolPacket;
use serde_json::Value;
use std::{process::Command, sync::Arc, thread, time::Duration};
use tracing::info;

/// Grace period before restart/shutdown so the Student sees it coming; the
/// Teacher chooses it (Settings), this is only the fallback for older Teachers.
const DEFAULT_GRACE_SECONDS: u32 = 15;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Op {
    Lock,
    Blank,
    Unlock,
    Reboot,
    Shutdown,
    Logout,
    ClipboardBlock,
    ClipboardAllow,
    Cad,
}
fn parse(op: &str) -> Option<Op> {
    Some(match op {
        "lock" => Op::Lock,
        "blank" => Op::Blank,
        "unlock" => Op::Unlock,
        "reboot" => Op::Reboot,
        "shutdown" => Op::Shutdown,
        "logout" => Op::Logout,
        "clipboard_block" => Op::ClipboardBlock,
        "clipboard_allow" => Op::ClipboardAllow,
        "cad" => Op::Cad,
        _ => return None,
    })
}

#[cfg(windows)]
#[allow(unsafe_code)]
fn send_cad() -> Result<()> {
    use windows::core::{s, w};
    use windows::Win32::System::LibraryLoader::{GetProcAddress, LoadLibraryW};
    type SendSasFn = unsafe extern "system" fn(i32);
    // SAFETY: Loading sas.dll and invoking SendSAS(FALSE) is the documented
    // Windows API for synthesizing Ctrl+Alt+Del; we check for null handles.
    unsafe {
        let module = LoadLibraryW(w!("sas.dll")).context("Could not load sas.dll")?;
        let proc = GetProcAddress(module, s!("SendSAS"))
            .ok_or_else(|| anyhow::anyhow!("SendSAS export not found in sas.dll"))?;
        let func: SendSasFn = std::mem::transmute(proc);
        func(0);
    }
    Ok(())
}

#[cfg(not(windows))]
fn send_cad() -> Result<()> {
    anyhow::bail!("Ctrl+Alt+Del is only supported on Windows")
}

#[cfg(windows)]
fn system(op: Op, grace_seconds: u32) -> Result<()> {
    use std::os::windows::process::CommandExt;
    let mut command = Command::new("shutdown.exe");
    match op {
        Op::Reboot => command.args([
            "/r",
            "/f",
            "/t",
            &grace_seconds.to_string(),
            "/c",
            "Restarting: requested by your teacher",
        ]),
        Op::Shutdown => command.args([
            "/s",
            "/f",
            "/t",
            &grace_seconds.to_string(),
            "/c",
            "Shutting down: requested by your teacher",
        ]),
        _ => command.arg("/l"),
    };
    command.creation_flags(0x0800_0000);
    let status = command.status().context("Could not run shutdown.exe")?;
    anyhow::ensure!(status.success(), "shutdown.exe failed ({status})");
    Ok(())
}
#[cfg(not(windows))]
fn system(op: Op, grace_seconds: u32) -> Result<()> {
    // loginwindow handles these events without a confirmation sheet.
    let event = match op {
        Op::Reboot => "aevtrrst",
        Op::Shutdown => "aevtrsdn",
        _ => "aevtrlgo",
    };
    if matches!(op, Op::Reboot | Op::Shutdown) {
        thread::sleep(Duration::from_secs(u64::from(grace_seconds)));
    }
    let status = Command::new("osascript")
        .args([
            "-e",
            &format!("tell application \"loginwindow\" to «event {event}»"),
        ])
        .status()
        .context("Could not run osascript")?;
    anyhow::ensure!(
        status.success(),
        "macOS refused the request; allow Classroom Student to control loginwindow in Privacy & Security → Automation"
    );
    Ok(())
}

pub(super) fn run(p: ToolPacket, inbox: Arc<Inbox>) {
    let request: Value = serde_json::from_str(&p.text).unwrap_or(Value::Null);
    let Some(op) = request["op"].as_str().and_then(parse) else {
        inbox.event(&p.id, "error", "Unknown power action", 0);
        return;
    };
    match op {
        Op::Lock => {
            let message = request["message"].as_str().unwrap_or("").trim().to_owned();
            let image_png = request["image_b64"]
                .as_str()
                .filter(|s| !s.is_empty() && s.len() <= 6 * 1024 * 1024)
                .and_then(|s| {
                    use base64::Engine as _;
                    base64::engine::general_purpose::STANDARD.decode(s).ok()
                })
                .or_else(|| {
                    request["image_path"]
                        .as_str()
                        .filter(|p| !p.is_empty())
                        .and_then(|p| std::fs::read(p).ok())
                        .filter(|b| b.len() <= 4 * 1024 * 1024)
                });
            inbox.set_lock(Some(LockView {
                message,
                blank: false,
                image_png,
            }));
            info!(job_id=%p.id,"Student screen locked by Teacher");
            inbox.event(&p.id, "complete", "", 0);
        }
        Op::Blank => {
            inbox.set_lock(Some(LockView {
                message: String::new(),
                blank: true,
                image_png: None,
            }));
            info!(job_id=%p.id,"Student screen blanked by Teacher");
            inbox.event(&p.id, "complete", "", 0);
        }
        Op::Unlock => {
            inbox.set_lock(None);
            info!(job_id=%p.id,"Student screen unlocked by Teacher");
            inbox.event(&p.id, "complete", "", 0);
        }
        Op::Cad => match send_cad() {
            Ok(()) => {
                info!(job_id=%p.id,"Sent Ctrl+Alt+Del (SAS) on Student");
                inbox.event(&p.id, "complete", "", 0);
            }
            Err(error) => {
                inbox.event(&p.id, "error", &error.to_string(), 0);
            }
        },
        Op::ClipboardBlock | Op::ClipboardAllow => {
            match inbox.set_clipboard_block(op == Op::ClipboardBlock) {
                Ok(()) => {
                    info!(job_id=%p.id,blocked=(op == Op::ClipboardBlock),"Student clipboard control changed by Teacher");
                    inbox.event(&p.id, "complete", "", 0);
                }
                Err(error) => inbox.event(&p.id, "error", &format!("{error:#}"), 0),
            }
        }
        Op::Reboot | Op::Shutdown | Op::Logout => {
            // Report first; the command may end this process and connection.
            inbox.event(&p.id, "complete", "", 0);
            let id = p.id;
            let grace = request["grace"]
                .as_u64()
                .and_then(|g| u32::try_from(g).ok())
                .map_or(DEFAULT_GRACE_SECONDS, |g| g.min(300));
            thread::spawn(move || {
                thread::sleep(Duration::from_millis(2500));
                info!(job_id=%id,?op,"Student executing power action");
                if let Err(error) = system(op, grace) {
                    info!(job_id=%id,%error,"Student power action failed");
                }
            });
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_known_operations_parse() {
        assert_eq!(parse("lock"), Some(Op::Lock));
        assert_eq!(parse("blank"), Some(Op::Blank));
        assert_eq!(parse("logout"), Some(Op::Logout));
        assert_eq!(parse("rm -rf"), None);
    }

    #[test]
    fn lock_and_unlock_change_the_inbox_without_touching_the_system() {
        let inbox = Arc::new(Inbox::default());
        let lock = |op: &str, message: &str| {
            let mut p = ToolPacket::default();
            p.id = "job".into();
            p.text = serde_json::json!({"op":op,"message":message}).to_string();
            run(p, Arc::clone(&inbox));
        };
        lock("lock", " Eyes on the board ");
        let view = inbox.lock_state().1.unwrap();
        assert_eq!(view.message, "Eyes on the board");
        assert!(!view.blank);
        lock("blank", "ignored");
        let view = inbox.lock_state().1.unwrap();
        assert!(view.blank);
        assert!(view.message.is_empty());
        lock("unlock", "");
        assert!(inbox.lock_state().1.is_none());
    }
}
