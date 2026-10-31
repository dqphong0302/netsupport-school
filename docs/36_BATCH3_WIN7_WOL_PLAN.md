# Đợt code 3: Student chạy Windows 7 x64 và Wake-on-LAN — 2026-10-31

Giai đoạn 1 của `docs/32_NETSUPPORT_V11_REBUILD_PLAN.md` (rủi ro cao nhất) và
Wake-on-LAN còn thiếu của MVP.

## Hiện trạng đo được

Toolchain: Rust nightly-2026-10-20 + `rust-src`, target tier-3
`x86_64-win7-windows-gnu`, `-Zbuild-std=std,panic_abort`, MinGW-w64 làm C
compiler và linker. `ClassroomStudent.exe` **build được** (24 MB).

Bảng import của exe (`x86_64-w64-mingw32-objdump -p`) có 546 hàm. Những thứ
Windows 7 không có, khiến exe không khởi động được:

| Import | Có từ | Ai kéo vào | Cách xử lý |
|---|---|---|---|
| `user32!GetDpiForWindow`, `user32!SetThreadDpiAwarenessContext` | Win10 1607 | `monitoring_badge.rs`, `remote_input.rs` | Nạp động bằng `GetProcAddress`, fallback `GetDeviceCaps` |
| `api-ms-win-shcore-scaling-l1-1-1!SetProcessDpiAwareness` | Win8.1 | `remote_input.rs` | Nạp động, fallback `user32!SetProcessDPIAware` (Vista) |
| `d3dcompiler_47!D3DCompile` | Win8 (Win7 cần cài thêm) | `renderer-windows` | Nạp động; gói Win7 kèm `d3dcompiler_47.dll` (Microsoft cho phép phân phối lại từ Windows SDK) |
| `combase!CoIncrementMTAUsage`, `combase!CoCreateFreeThreadedMarshaler`, `api-ms-win-core-winrt-l1-1-0!RoGetActivationFactory`, `api-ms-win-core-winrt-error-l1-1-0!RoOriginateErrorW` | Win8 | crate `windows-core`/`windows-result` (3 phiên bản trong Cargo.lock) | DLL "shim" cho Win7 (xem dưới) |
| `api-ms-win-crt-*` (UCRT) | Win10; Win7 cần KB2999226 | C code (`ring`, `sqlite`) qua MinGW UCRT | Yêu cầu cài KB2999226 (có sẵn khi máy đã cập nhật hoặc cài VC++ 2015+ redist); installer kiểm tra |

### DLL shim cho Win7

Crate `crates/win7-shims` build 3 DLL nhỏ đặt cạnh `ClassroomStudent.exe`
**chỉ trên Win7**: `combase.dll`, `api-ms-win-core-winrt-l1-1-0.dll`,
`api-ms-win-core-winrt-error-l1-1-0.dll`. Trên Win8+ các tên này là KnownDLL
hoặc API set nên Windows luôn dùng bản hệ thống và bỏ qua file cạnh exe; trên
Win7 loader tìm thấy file cạnh exe. Hàm trong shim: chuyển tiếp sang `ole32`
khi Win7 có (`CoCreateFreeThreadedMarshaler`, `CoTaskMemAlloc/Free`), trả về
lỗi "không hỗ trợ" cho phần WinRT (`RoGetActivationFactory`,
`CoIncrementMTAUsage`), không làm gì với `RoOriginateErrorW`.

### Kiểm tra tự động

Script `scripts/check-win7-imports.py`: đọc bảng import của exe, so với danh
sách DLL/hàm được phép trên Win7 (gồm các shim), báo lỗi nếu có import mới
không có trên Win7. Chạy trong `scripts/build-student-win7.sh`.

## Chụp màn hình trên Win7

DXGI Desktop Duplication chỉ có từ Win8. Thêm backend GDI (`BitBlt` từ màn
hình vào DIB section, kèm con trỏ chuột) trong `capture-windows-dxgi`, tự chọn
khi tạo Duplication thất bại với `DXGI_ERROR_UNSUPPORTED`. Giới hạn 15 fps.

## Wake-on-LAN

- Student báo địa chỉ MAC của card mạng đang dùng (theo IP kết nối Teacher)
  trong capability `mac`.
- Teacher nhớ MAC theo ID máy (lưu trong kho dữ liệu Teacher, giữ qua lần
  khởi động lại).
- Lệnh `wake` gửi magic packet UDP tới broadcast của subnet Teacher (cổng 9)
  cho các máy offline được chọn (hoặc cả nhóm/lớp).
- Teacher: menu Học viên → "Bật máy (Wake-on-LAN)" và mục trong Quản lý máy.

## Ngoài phạm vi đợt này

Chạy thật trên Win7 (chưa có máy), PowerShell 2.0 cho hardware control,
service + installer (Giai đoạn 2), D3D11 không có Platform Update.
