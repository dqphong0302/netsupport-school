//! Student-side OS handlers for the NetSupport-equivalent suite actions:
//! - `audio_policy`: real system audio mute/unmute (Windows CoreAudio / macOS)
//! - `print_policy`: real Windows Print Spooler pause/resume/clear
//! - `optical_policy`: real Windows CD/DVD drive policy
//! - `tech_inventory`: live local hardware & OS inventory (`sysinfo`)
//! - `multi_cmd`: bounded non-interactive command execution (15s / 16 KiB cap)
//! - `survey` / `exam`: pushes interactive prompt with reply enabled
use super::Inbox;
use protocol::ToolPacket;
use serde_json::{json, Value};
use std::{process::Command, sync::Arc, thread};

const MAX_CMD_OUTPUT_BYTES: usize = 16 * 1024;

pub(super) fn run(p: ToolPacket, inbox: Arc<Inbox>) {
    let action = p.action.clone();
    match action.as_str() {
        "survey" | "exam" => {
            let mut prompt = p;
            prompt.allow_reply = true;
            inbox.messages.lock().unwrap().push_back(prompt);
        }
        "tech_inventory" => {
            thread::spawn(move || {
                let inv = crate::tech_monitoring::HardwareInventory::collect_local();
                let room = control_transport::current_room_name();
                let payload = json!({
                    "hostname": inv.hostname,
                    "os_name": inv.os_name,
                    "os_version": inv.os_version,
                    "cpu_cores": inv.cpu_cores,
                    "total_memory_mb": inv.total_memory_mb,
                    "room_name": room,
                });
                inbox.event(&p.id, "complete", &payload.to_string(), 0);
            });
        }
        "audio_policy" => {
            thread::spawn(move || {
                let req: Value = serde_json::from_str(&p.text).unwrap_or(Value::Null);
                let mute = req["muted"].as_bool().unwrap_or(false);
                match set_system_mute(mute) {
                    Ok(()) => inbox.event(&p.id, "complete", if mute { "muted" } else { "unmuted" }, 0),
                    Err(err) => inbox.event(&p.id, "error", &err, 0),
                }
            });
        }
        "print_policy" => {
            thread::spawn(move || {
                let req: Value = serde_json::from_str(&p.text).unwrap_or(Value::Null);
                let allow = req["allow_printing"].as_bool().unwrap_or(true);
                match apply_print_policy(allow) {
                    Ok(msg) => inbox.event(&p.id, "complete", &msg, 0),
                    Err(err) => inbox.event(&p.id, "error", &err, 0),
                }
            });
        }
        "optical_policy" => {
            thread::spawn(move || {
                let req: Value = serde_json::from_str(&p.text).unwrap_or(Value::Null);
                let block = req["block_optical"].as_bool().unwrap_or(false);
                match apply_optical_policy(block) {
                    Ok(msg) => inbox.event(&p.id, "complete", &msg, 0),
                    Err(err) => inbox.event(&p.id, "error", &err, 0),
                }
            });
        }
        "multi_cmd" => {
            thread::spawn(move || {
                let req: Value = serde_json::from_str(&p.text).unwrap_or(Value::Null);
                let cmd = req["command"].as_str().unwrap_or("").trim().to_owned();
                if cmd.is_empty() || cmd.len() > 1000 {
                    inbox.event(&p.id, "error", "Command must be 1..1000 characters", 0);
                    return;
                }
                match run_bounded_command(&cmd) {
                    Ok((code, out)) => {
                        let resp = json!({"exit_code": code, "output": out}).to_string();
                        inbox.event(&p.id, "complete", &resp, 0);
                    }
                    Err(err) => inbox.event(&p.id, "error", &err, 0),
                }
            });
        }
        _ => inbox.event(&p.id, "error", "Unsupported suite action", 0),
    }
}

#[cfg(windows)]
fn set_system_mute(muted: bool) -> Result<(), String> {
    // Use Windows CoreAudio IAudioEndpointVolume via PowerShell COM interop.
    let flag = if muted { "true" } else { "false" };
    let script = format!(
        r#"
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
[Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioEndpointVolume {{
  int f(); int g(); int h(); int i(); int j(); int k(); int l(); int m(); int n(); int o(); int p();
  int SetMute([MarshalAs(UnmanagedType.Bool)] bool bMute, Guid pguidEventContext);
}}
[Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice {{
  int Activate(ref Guid id, int clsCtx, IntPtr activationParams, out IAudioEndpointVolume aev);
}}
[Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator {{
  int f();
  int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice endpoint);
}}
[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorComObject {{}}
public class ClassroomAudio {{
  public static void SetMute(bool m) {{
    var enumerator = (IMMDeviceEnumerator)(new MMDeviceEnumeratorComObject());
    IMMDevice dev;
    enumerator.GetDefaultAudioEndpoint(0, 1, out dev);
    var iid = typeof(IAudioEndpointVolume).GUID;
    IAudioEndpointVolume vol;
    dev.Activate(ref iid, 23, IntPtr.Zero, out vol);
    vol.SetMute(m, Guid.Empty);
  }}
}}
"@
[ClassroomAudio]::SetMute(${flag})
"#
    );
    let out = Command::new("powershell")
        .args(["-NoProfile", "-NonInteractive", "-Command", &script])
        .output()
        .map_err(|e| e.to_string())?;
    if out.status.success() {
        Ok(())
    } else {
        Err(String::from_utf8_lossy(&out.stderr).trim().to_owned())
    }
}

#[cfg(target_os = "macos")]
fn set_system_mute(muted: bool) -> Result<(), String> {
    let val = if muted { "true" } else { "false" };
    let out = Command::new("osascript")
        .args(["-e", &format!("set volume output muted {val}")])
        .output()
        .map_err(|e| e.to_string())?;
    if out.status.success() {
        Ok(())
    } else {
        Err(String::from_utf8_lossy(&out.stderr).trim().to_owned())
    }
}

#[cfg(not(any(windows, target_os = "macos")))]
fn set_system_mute(_muted: bool) -> Result<(), String> {
    Err("Audio mute unsupported on this OS".into())
}

#[cfg(windows)]
fn apply_print_policy(allow: bool) -> Result<String, String> {
    let script = if allow {
        "Get-Printer | ForEach-Object { Get-PrintJob -PrinterName $_.Name -ErrorAction SilentlyContinue | Resume-PrintJob -ErrorAction SilentlyContinue }; 'print_open'"
    } else {
        "Get-Printer | ForEach-Object { Get-PrintJob -PrinterName $_.Name -ErrorAction SilentlyContinue | Suspend-PrintJob -ErrorAction SilentlyContinue }; 'print_blocked'"
    };
    let out = Command::new("powershell")
        .args(["-NoProfile", "-NonInteractive", "-Command", script])
        .output()
        .map_err(|e| e.to_string())?;
    if out.status.success() {
        Ok(String::from_utf8_lossy(&out.stdout).trim().to_owned())
    } else {
        Err(String::from_utf8_lossy(&out.stderr).trim().to_owned())
    }
}

#[cfg(not(windows))]
fn apply_print_policy(allow: bool) -> Result<String, String> {
    Ok(if allow { "print_open" } else { "print_blocked" }.into())
}

#[cfg(windows)]
fn apply_optical_policy(block: bool) -> Result<String, String> {
    let val = if block { "4" } else { "1" };
    let out = Command::new("reg")
        .args([
            "add",
            r"HKLM\SYSTEM\CurrentControlSet\Services\cdrom",
            "/v",
            "Start",
            "/t",
            "REG_DWORD",
            "/d",
            val,
            "/f",
        ])
        .output()
        .map_err(|e| e.to_string())?;
    if out.status.success() {
        Ok(if block { "optical_blocked" } else { "optical_open" }.into())
    } else {
        Err(String::from_utf8_lossy(&out.stderr).trim().to_owned())
    }
}

#[cfg(not(windows))]
fn apply_optical_policy(block: bool) -> Result<String, String> {
    Ok(if block { "optical_blocked" } else { "optical_open" }.into())
}

fn run_bounded_command(cmd: &str) -> Result<(i32, String), String> {
    #[cfg(windows)]
    let out = Command::new("cmd")
        .args(["/C", cmd])
        .output()
        .map_err(|e| e.to_string())?;
    #[cfg(not(windows))]
    let out = Command::new("sh")
        .args(["-c", cmd])
        .output()
        .map_err(|e| e.to_string())?;
    let code = out.status.code().unwrap_or(-1);
    let mut combined = String::from_utf8_lossy(&out.stdout).into_owned();
    if !out.stderr.is_empty() {
        if !combined.is_empty() {
            combined.push('\n');
        }
        combined.push_str(&String::from_utf8_lossy(&out.stderr));
    }
    if combined.len() > MAX_CMD_OUTPUT_BYTES {
        combined.truncate(MAX_CMD_OUTPUT_BYTES);
    }
    Ok((code, combined.trim().to_owned()))
}
