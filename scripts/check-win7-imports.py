#!/usr/bin/env python3
"""Fails when a Windows executable imports something Windows 7 x64 lacks.

Usage: check-win7-imports.py EXE [OBJDUMP]

Windows 7 refuses to start a program whose import table names a missing DLL
or function. This checks the DLLs against the Windows 7 system DLLs plus the
stand-ins shipped by scripts/build-student-win7.sh, and the functions against
APIs known to be newer than Windows 7. See docs/36_BATCH3_WIN7_WOL_PLAN.md.
"""
import re
import subprocess
import sys

WIN7_DLLS = {
    "advapi32.dll", "bcrypt.dll", "comctl32.dll", "d3d11.dll", "dxgi.dll",
    "fwpuclnt.dll", "gdi32.dll", "iphlpapi.dll", "kernel32.dll", "mfplat.dll",
    "ntdll.dll", "ole32.dll", "oleaut32.dll", "pdh.dll", "powrprof.dll",
    "propsys.dll", "psapi.dll", "rpcrt4.dll", "shell32.dll", "shlwapi.dll",
    "user32.dll", "userenv.dll", "winmm.dll", "ws2_32.dll", "dwmapi.dll",
    "crypt32.dll", "secur32.dll", "setupapi.dll", "wtsapi32.dll", "version.dll",
    "imm32.dll", "uxtheme.dll", "msimg32.dll", "mf.dll", "mfreadwrite.dll",
}
# Universal CRT: present once KB2999226 (or a VC++ 2015+ redistributable) is installed.
UCRT_PREFIX = "api-ms-win-crt-"
# Stand-ins from crates/win7-shims, copied beside the executable on Windows 7.
SHIMS = {
    "combase.dll": {"CoIncrementMTAUsage", "CoCreateFreeThreadedMarshaler",
                    "CoTaskMemAlloc", "CoTaskMemFree"},
    "api-ms-win-core-winrt-l1-1-0.dll": {"RoGetActivationFactory"},
    "api-ms-win-core-winrt-error-l1-1-0.dll": {"RoOriginateErrorW"},
    "api-ms-win-shcore-scaling-l1-1-1.dll": {"SetProcessDpiAwareness"},
}
# Functions newer than Windows 7 in DLLs that Windows 7 does have.
NEWER = {
    "GetDpiForWindow", "GetDpiForSystem", "SetThreadDpiAwarenessContext",
    "SetProcessDpiAwarenessContext", "GetSystemMetricsForDpi",
    "AdjustWindowRectExForDpi", "EnableNonClientDpiScaling",
    "SystemParametersInfoForDpi", "GetThreadDpiAwarenessContext",
    "GetWindowDpiAwarenessContext", "AreDpiAwarenessContextsEqual",
    "GetAwarenessFromDpiAwarenessContext", "SetThreadDpiHostingBehavior",
    "GetSystemTimePreciseAsFileTime", "SetThreadDescription",
    "GetThreadDescription", "CreateFile2", "CopyFile2", "WaitOnAddress",
    "WakeByAddressSingle", "WakeByAddressAll", "GetPointerType",
    "GetPointerInfo", "EnableMouseInPointer", "InitializeTouchInjection",
    "InjectTouchInput", "SetCoalescableTimer", "GetProcessMitigationPolicy",
    "SetProcessMitigationPolicy", "GetFirmwareType", "ProcessPrng",
    "PrefetchVirtualMemory", "GetPackageFamilyName",
    "GetCurrentPackageFullName", "GetCurrentPackageId", "MapViewOfFile3",
    "VirtualAlloc2", "GetOverlappedResultEx", "QueryInterruptTime",
    "GetCurrentThreadStackLimits", "SetDefaultDllDirectories",
    "AddDllDirectory", "RemoveDllDirectory", "GetDpiForMonitor",
    "DiscardVirtualMemory", "OfferVirtualMemory", "SetWindowDisplayAffinity2",
}


def imports(exe, objdump):
    text = subprocess.run([objdump, "-p", exe], check=True, capture_output=True,
                          text=True).stdout
    table = text.split("The Import Tables", 1)[1].split("The Export Tables", 1)[0]
    found, dll = {}, None
    for line in table.splitlines():
        m = re.match(r"\s*DLL Name: (\S+)", line)
        if m:
            dll = m.group(1).lower()
            found.setdefault(dll, set())
            continue
        m = re.match(r"\t[0-9a-f]{8}\s+<none>\s+[0-9a-f]{4}\s+(\S+)", line)
        if m and dll:
            found[dll].add(m.group(1))
    return found


def main():
    exe = sys.argv[1]
    objdump = sys.argv[2] if len(sys.argv) > 2 else "x86_64-w64-mingw32-objdump"
    problems = []
    for dll, names in sorted(imports(exe, objdump).items()):
        if dll in SHIMS:
            extra = names - SHIMS[dll]
            if extra:
                problems.append(f"{dll}: not provided by the Win7 shim: {sorted(extra)}")
        elif dll not in WIN7_DLLS and not dll.startswith(UCRT_PREFIX):
            problems.append(f"{dll}: not a Windows 7 system DLL")
        else:
            newer = names & NEWER
            if newer:
                problems.append(f"{dll}: newer than Windows 7: {sorted(newer)}")
    if problems:
        print("Windows 7 import check FAILED for", exe)
        for p in problems:
            print("  -", p)
        sys.exit(1)
    print("Windows 7 import check passed for", exe)


if __name__ == "__main__":
    main()
