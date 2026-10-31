//! Stand-ins for Windows 8+ DLLs that ClassroomStudent.exe imports through
//! the `windows` crates (docs/36_BATCH3_WIN7_WOL_PLAN.md). The one DLL is
//! copied beside the executable under each missing name, **on Windows 7
//! only**: from Windows 8 on these names are KnownDLLs or API sets, so the
//! system copies are always used and these files are ignored.
//!
//! WinRT is absent on Windows 7: its entry points report "not available";
//! the COM helpers that Windows 7 does have forward to ole32.
#![cfg(windows)]
#![allow(non_snake_case, clippy::missing_safety_doc)]

use core::ffi::c_void;

type Hresult = i32;
const S_OK: Hresult = 0;
const E_NOTIMPL: Hresult = 0x8000_4001_u32 as i32;
const E_ACCESSDENIED: Hresult = 0x8007_0005_u32 as i32;
const REGDB_E_CLASSNOTREG: Hresult = 0x8004_0154_u32 as i32;

#[link(name = "kernel32")]
extern "system" {
    fn LoadLibraryA(name: *const u8) -> *mut c_void;
    fn GetProcAddress(module: *mut c_void, name: *const u8) -> *mut c_void;
}

/// ole32's own export (not this DLL's same-named one).
unsafe fn ole32(name: &[u8]) -> *mut c_void {
    let module = LoadLibraryA(b"ole32.dll\0".as_ptr());
    if module.is_null() {
        return core::ptr::null_mut();
    }
    GetProcAddress(module, name.as_ptr())
}

unsafe fn ole32_free_threaded_marshaler(outer: *mut c_void, marshal: *mut *mut c_void) -> Hresult {
    let f = ole32(b"CoCreateFreeThreadedMarshaler\0");
    if f.is_null() {
        return E_NOTIMPL;
    }
    let f: unsafe extern "system" fn(*mut c_void, *mut *mut c_void) -> Hresult =
        core::mem::transmute(f);
    f(outer, marshal)
}

unsafe fn ole32_alloc(size: usize) -> *mut c_void {
    let f = ole32(b"CoTaskMemAlloc\0");
    if f.is_null() {
        return core::ptr::null_mut();
    }
    let f: unsafe extern "system" fn(usize) -> *mut c_void = core::mem::transmute(f);
    f(size)
}

unsafe fn ole32_free(memory: *const c_void) {
    let f = ole32(b"CoTaskMemFree\0");
    if !f.is_null() {
        let f: unsafe extern "system" fn(*const c_void) = core::mem::transmute(f);
        f(memory);
    }
}

#[link(name = "user32")]
extern "system" {
    #[link_name = "SetProcessDPIAware"]
    fn user32_set_process_dpi_aware() -> i32;
}

// combase.dll

#[no_mangle]
pub unsafe extern "system" fn CoIncrementMTAUsage(cookie: *mut *mut c_void) -> Hresult {
    if !cookie.is_null() {
        *cookie = core::ptr::null_mut();
    }
    E_NOTIMPL
}

#[no_mangle]
pub unsafe extern "system" fn CoCreateFreeThreadedMarshaler(
    outer: *mut c_void,
    marshal: *mut *mut c_void,
) -> Hresult {
    ole32_free_threaded_marshaler(outer, marshal)
}

#[no_mangle]
pub unsafe extern "system" fn CoTaskMemAlloc(size: usize) -> *mut c_void {
    ole32_alloc(size)
}

#[no_mangle]
pub unsafe extern "system" fn CoTaskMemFree(memory: *const c_void) {
    ole32_free(memory);
}

// api-ms-win-core-winrt-l1-1-0.dll

#[no_mangle]
pub unsafe extern "system" fn RoGetActivationFactory(
    _class: *mut c_void,
    _iid: *const c_void,
    factory: *mut *mut c_void,
) -> Hresult {
    if !factory.is_null() {
        *factory = core::ptr::null_mut();
    }
    REGDB_E_CLASSNOTREG
}

// api-ms-win-core-winrt-error-l1-1-0.dll

/// Returns FALSE: no WinRT error information is recorded.
#[no_mangle]
pub unsafe extern "system" fn RoOriginateErrorW(
    _error: Hresult,
    _length: u32,
    _message: *const u16,
) -> i32 {
    0
}

// api-ms-win-shcore-scaling-l1-1-1.dll

/// Any requested awareness becomes system DPI awareness, the most Windows 7
/// offers.
#[no_mangle]
pub unsafe extern "system" fn SetProcessDpiAwareness(_value: i32) -> Hresult {
    if user32_set_process_dpi_aware() != 0 {
        S_OK
    } else {
        E_ACCESSDENIED
    }
}
