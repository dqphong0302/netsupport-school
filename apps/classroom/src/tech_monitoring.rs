//! Print management, optical-drive blocking, opt-in privacy-safe keyboard
//! monitoring, hardware inventory, and multi-host remote command tracking
//! (`docs/44_COMPLETION_PLAN.md`, M6).
use serde::{Deserialize, Serialize};
use std::{
    collections::{BTreeMap, VecDeque},
    time::{Duration, Instant},
};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PrintPolicy {
    pub allow_printing: bool,
    pub page_limit_per_student: Option<u32>,
    pub require_approval: bool,
    pub blocked_printers: Vec<String>,
}

impl Default for PrintPolicy {
    fn default() -> Self {
        Self {
            allow_printing: true,
            page_limit_per_student: None,
            require_approval: false,
            blocked_printers: Vec::new(),
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum PrintDecision {
    Allow,
    HoldForApproval,
    Deny(String),
}

#[must_use]
pub fn evaluate_print_job(
    policy: &PrintPolicy,
    used_pages: u32,
    job_pages: u32,
    printer_name: &str,
) -> PrintDecision {
    if !policy.allow_printing {
        return PrintDecision::Deny("Printing is disabled by teacher".into());
    }
    if policy
        .blocked_printers
        .iter()
        .any(|p| p.eq_ignore_ascii_case(printer_name))
    {
        return PrintDecision::Deny(format!("Printer '{printer_name}' is blocked"));
    }
    if let Some(limit) = policy.page_limit_per_student {
        if used_pages.saturating_add(job_pages) > limit {
            return PrintDecision::Deny(format!(
                "Page limit exceeded ({} + {} > {limit})",
                used_pages, job_pages
            ));
        }
    }
    if policy.require_approval {
        PrintDecision::HoldForApproval
    } else {
        PrintDecision::Allow
    }
}

/// Extended device policy including CD/DVD optical drives.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ExtendedDevicePolicy {
    pub block_usb_storage: bool,
    pub block_optical_drives: bool,
    pub block_camera: bool,
    pub block_microphone: bool,
}

/// Opt-in keyboard monitor (`docs/44_COMPLETION_PLAN.md` M6):
/// - Default OFF (`enabled = false`).
/// - Never records when `is_password_field` is true.
/// - Bounded alert buffer with automatic retention expiry.
/// - Always requires a visible Student indicator when enabled.
#[derive(Clone, Debug)]
pub struct KeyboardMonitor {
    pub enabled: bool,
    pub target_words: Vec<String>,
    pub retention: Duration,
    buffer: String,
    alerts: VecDeque<(Instant, String)>,
}

impl Default for KeyboardMonitor {
    fn default() -> Self {
        Self {
            enabled: false,
            target_words: Vec::new(),
            retention: Duration::from_secs(3600),
            buffer: String::new(),
            alerts: VecDeque::new(),
        }
    }
}

impl KeyboardMonitor {
    #[must_use]
    pub const fn indicator_required(&self) -> bool {
        self.enabled
    }

    /// Feed a typed character; returns any matched target word.
    /// Password fields are unconditionally dropped and clear the rolling buffer.
    pub fn record_char(
        &mut self,
        ch: char,
        is_password_field: bool,
        now: Instant,
    ) -> Option<String> {
        self.prune(now);
        if !self.enabled || is_password_field {
            self.buffer.clear();
            return None;
        }
        if ch.is_alphanumeric() || ch == ' ' {
            self.buffer.push(ch.to_ascii_lowercase());
            if self.buffer.len() > 128 {
                let drop_n = self.buffer.len() - 128;
                self.buffer.drain(..drop_n);
            }
        } else {
            self.buffer.clear();
        }
        for word in &self.target_words {
            let needle = word.trim().to_ascii_lowercase();
            if !needle.is_empty() && self.buffer.ends_with(&needle) {
                if self.alerts.len() >= 256 {
                    self.alerts.pop_front();
                }
                self.alerts.push_back((now, word.clone()));
                return Some(word.clone());
            }
        }
        None
    }

    pub fn prune(&mut self, now: Instant) {
        while self
            .alerts
            .front()
            .is_some_and(|(at, _)| now.saturating_duration_since(*at) > self.retention)
        {
            self.alerts.pop_front();
        }
    }

    #[must_use]
    pub fn alert_count(&self) -> usize {
        self.alerts.len()
    }
}

/// Hardware & OS inventory collected locally for Tech Console.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct HardwareInventory {
    pub hostname: String,
    pub os_name: String,
    pub os_version: String,
    pub cpu_cores: usize,
    pub total_memory_mb: u64,
}

impl HardwareInventory {
    #[must_use]
    pub fn collect_local() -> Self {
        let mut sys = sysinfo::System::new();
        sys.refresh_memory();
        sys.refresh_cpu_list(sysinfo::CpuRefreshKind::nothing());
        Self {
            hostname: sysinfo::System::host_name().unwrap_or_else(|| "unknown".into()),
            os_name: sysinfo::System::name().unwrap_or_else(|| std::env::consts::OS.into()),
            os_version: sysinfo::System::os_version().unwrap_or_default(),
            cpu_cores: sys.cpus().len().max(1),
            total_memory_mb: sys.total_memory() / (1024 * 1024),
        }
    }
}

/// Result tracker for running one Remote Terminal command across many machines.
#[derive(Clone, Debug, Default)]
pub struct MultiHostCommandBatch {
    pub command: String,
    /// student_id -> (exit_code, output)
    pub results: BTreeMap<String, (i32, String)>,
}

impl MultiHostCommandBatch {
    pub fn new(command: impl Into<String>) -> Self {
        Self {
            command: command.into(),
            results: BTreeMap::new(),
        }
    }

    pub fn record(&mut self, student_id: impl Into<String>, exit_code: i32, output: String) {
        self.results.insert(student_id.into(), (exit_code, output));
    }

    #[must_use]
    pub fn summary(&self) -> (usize, usize) {
        let ok = self.results.values().filter(|(code, _)| *code == 0).count();
        (ok, self.results.len() - ok)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn print_policy_enforces_block_printer_and_page_limits() {
        let mut p = PrintPolicy::default();
        assert_eq!(evaluate_print_job(&p, 0, 5, "HP-Lab"), PrintDecision::Allow);
        p.page_limit_per_student = Some(10);
        assert!(matches!(
            evaluate_print_job(&p, 8, 3, "HP-Lab"),
            PrintDecision::Deny(_)
        ));
        p.blocked_printers.push("Color-Admin".into());
        assert!(matches!(
            evaluate_print_job(&p, 0, 1, "color-admin"),
            PrintDecision::Deny(_)
        ));
        p.require_approval = true;
        assert_eq!(
            evaluate_print_job(&p, 0, 2, "HP-Lab"),
            PrintDecision::HoldForApproval
        );
    }

    #[test]
    fn keyboard_monitor_defaults_off_skips_passwords_and_expires_alerts() {
        let start = Instant::now();
        let mut km = KeyboardMonitor::default();
        assert!(!km.enabled);
        assert!(!km.indicator_required());
        km.target_words = vec!["cheat".into()];
        // Disabled: nothing matched.
        for c in "cheat".chars() {
            assert!(km.record_char(c, false, start).is_none());
        }
        km.enabled = true;
        assert!(km.indicator_required());
        // Password field: never recorded.
        for c in "cheat".chars() {
            assert!(km.record_char(c, true, start).is_none());
        }
        assert_eq!(km.alert_count(), 0);
        // Normal field: matches target word.
        let mut matched = None;
        for c in "do not cheat".chars() {
            matched = matched.or_else(|| km.record_char(c, false, start));
        }
        assert_eq!(matched.as_deref(), Some("cheat"));
        assert_eq!(km.alert_count(), 1);
        // Expires after retention window.
        km.prune(start + Duration::from_secs(3601));
        assert_eq!(km.alert_count(), 0);
    }

    #[test]
    fn local_hardware_inventory_and_multi_host_batch() {
        let inv = HardwareInventory::collect_local();
        assert!(!inv.hostname.is_empty());
        assert!(inv.cpu_cores >= 1);
        assert!(inv.total_memory_mb > 0);

        let mut batch = MultiHostCommandBatch::new("ipconfig /flushdns");
        batch.record("pc-1", 0, "Successfully flushed".into());
        batch.record("pc-2", 0, "Successfully flushed".into());
        batch.record("pc-3", 1, "Access denied".into());
        assert_eq!(batch.summary(), (2, 1));
    }
}
