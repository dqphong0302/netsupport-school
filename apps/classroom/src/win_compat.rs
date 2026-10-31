//! Windows APIs newer than Windows 7, looked up at run time so the Student
//! still starts on Windows 7 (docs/36_BATCH3_WIN7_WOL_PLAN.md). A statically
//! imported function the OS lacks stops the whole executable from loading.
#![allow(unsafe_code)] // GetProcAddress lookups and calls through the result.

use std::sync::OnceLock;
use windows::{
    core::{s, w, PCSTR, PCWSTR},
    Win32::{
        Foundation::HWND,
        Graphics::Gdi::{GetDC, GetDeviceCaps, ReleaseDC, LOGPIXELSX},
        System::LibraryLoader::{GetModuleHandleW, GetProcAddress, LoadLibraryW},
        UI::HiDpi::{DPI_AWARENESS_CONTEXT, DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2},
        UI::WindowsAndMessaging::SetProcessDPIAware,
    },
};

/// Address of `name` in `dll`, loading the DLL when needed.
fn resolve(dll: PCWSTR, name: PCSTR) -> Option<usize> {
    // SAFETY: both strings are static NUL-terminated literals.
    unsafe {
        let module = GetModuleHandleW(dll).or_else(|_| LoadLibraryW(dll)).ok()?;
        GetProcAddress(module, name).map(|f| f as usize)
    }
}

type SetThreadDpiAwarenessContextFn =
    unsafe extern "system" fn(DPI_AWARENESS_CONTEXT) -> DPI_AWARENESS_CONTEXT;
type GetDpiForWindowFn = unsafe extern "system" fn(HWND) -> u32;

fn set_thread_dpi_awareness_context() -> Option<SetThreadDpiAwarenessContextFn> {
    static F: OnceLock<Option<usize>> = OnceLock::new();
    let address =
        (*F.get_or_init(|| resolve(w!("user32.dll"), s!("SetThreadDpiAwarenessContext"))))?;
    // SAFETY: the exported function has exactly this signature.
    Some(unsafe { std::mem::transmute::<usize, SetThreadDpiAwarenessContextFn>(address) })
}

/// Makes this thread per-monitor DPI aware until dropped (Windows 10 1607+).
/// On older Windows it does nothing: there the process-wide awareness from
/// the manifest already gives physical pixels.
pub struct ThreadDpiScope(Option<DPI_AWARENESS_CONTEXT>);

impl ThreadDpiScope {
    pub fn per_monitor() -> Self {
        let previous = set_thread_dpi_awareness_context().and_then(|f| {
            // SAFETY: a valid predefined context; the previous one is restored on drop.
            let previous = unsafe { f(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2) };
            (!previous.0.is_null()).then_some(previous)
        });
        Self(previous)
    }
}

impl Drop for ThreadDpiScope {
    fn drop(&mut self) {
        if let (Some(previous), Some(f)) = (self.0, set_thread_dpi_awareness_context()) {
            // SAFETY: restores the context this scope replaced on the same thread.
            unsafe { f(previous) };
        }
    }
}

/// DPI of a window: `GetDpiForWindow` where it exists, else the system DPI.
pub fn dpi_for_window(window: HWND) -> u32 {
    static F: OnceLock<Option<usize>> = OnceLock::new();
    if let Some(address) = *F.get_or_init(|| resolve(w!("user32.dll"), s!("GetDpiForWindow"))) {
        // SAFETY: the exported function has exactly this signature.
        let f = unsafe { std::mem::transmute::<usize, GetDpiForWindowFn>(address) };
        // SAFETY: borrowed window handle; the call keeps no reference.
        let dpi = unsafe { f(window) };
        if dpi > 0 {
            return dpi;
        }
    }
    // SAFETY: the window DC is released before returning.
    unsafe {
        let dc = GetDC(Some(window));
        let dpi = GetDeviceCaps(Some(dc), LOGPIXELSX);
        ReleaseDC(Some(window), dc);
        u32::try_from(dpi).unwrap_or(96).max(96)
    }
}

/// Before Windows 10 1607 there is no per-thread DPI awareness, so the
/// process asks for physical pixels once (Windows Vista+ API). Newer systems
/// keep their default and scope awareness per thread with [`ThreadDpiScope`].
pub fn legacy_process_dpi_awareness() {
    if set_thread_dpi_awareness_context().is_none() {
        // SAFETY: no arguments; only changes this process's DPI mode.
        let _ = unsafe { SetProcessDPIAware() };
    }
}
