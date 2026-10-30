# Đợt code 1: gỡ Linux và vỏ giao diện kiểu v11 — 2026-10-30

Thực hiện Giai đoạn 0 (một phần) và Giai đoạn 3 (phần vỏ) của
`docs/32_NETSUPPORT_V11_REBUILD_PLAN.md`. Mọi bước kiểm chứng được trên macOS;
phần Rust Windows chỉ kiểm tra lại khi có máy Windows hoặc toolchain cross C
(máy dev hiện không có MinGW/clang-cl nên `cargo check --target
x86_64-pc-windows-msvc` dừng ở `ring`/`libsqlite3-sys`).

## A. Gỡ Linux (Giai đoạn 0)

1. Bỏ `capture-linux`, `codec-linux`, `renderer-linux` khỏi workspace và khỏi
   `apps/classroom/Cargo.toml`; xoá thư mục crate.
2. Xoá module chỉ dùng cho Linux (`*_linux.rs`, smoke test Linux, Guard helper
   nftables) và các nhánh `#[cfg(target_os = "linux")]`.
3. Xoá script `*linux*`, `*ubuntu*` và `docs/28_UBUNTU_STUDENT.md`; cập nhật README.
4. Kiểm chứng: `cargo fmt --check`, `cargo check --workspace`,
   `cargo test --workspace`, `cargo clippy --workspace --all-targets`.

## B. Vỏ giao diện Teacher kiểu v11 (Giai đoạn 3, phần 1)

Thay thanh tiêu đề + ribbon 4 tab + thanh trạng thái hiện tại bằng bố cục
Control Window v11; giữ nguyên toàn bộ hành động, cửa sổ và IPC đang có.

| Thành phần | File | Nội dung |
|---|---|---|
| Asset icon | `lib/shell/assets.dart` | Đường dẫn ảnh từ `assets/`, widget `AssetIcon` có trạng thái mờ khi disabled |
| Menu bar | `lib/shell/menu_bar.dart` | School, Student, Group, View, Layout, Planner, Journal, Window, Help; mục chưa làm thì ẩn |
| Toolbar | `lib/shell/toolbar.dart` | Nút icon 32 px + nhãn 2 dòng, dropdown ▾, nút tràn ► khi hẹp |
| Group bar | `lib/shell/group_bar.dart` | Tab "Tất cả : n" (nhóm thật làm ở Giai đoạn 4) |
| Mode bar | `lib/shell/mode_bar.dart` | Dọc bên trái; bật Normal và Monitor, các mode khác ẩn tới khi làm |
| Vùng Student | `lib/shell/student_icons.dart` | Normal: Large icons / Small icons / List / Details với avatar, nhãn tên, badge trạng thái, di chuột hiện thumbnail; Monitor: lưới thumbnail hiện có |
| Status bar | `lib/shell/status_bar.dart` | Trạng thái, số Student kết nối, nhóm đang mở |

Chọn máy theo kiểu Windows: click, Ctrl/Cmd-click, Shift-click, click vùng
trống để bỏ chọn; lệnh áp dụng cho máy đã chọn, không chọn thì cả lớp. Nhấp
đôi mở View (Observe). Chuột phải mở menu máy hiện có.

Ánh xạ toolbar → hành động hiện có:

| Nút | Hành động |
|---|---|
| Show ▾ | Chiếu cho cả lớp, chiếu cho máy chọn, Exhibit (điều khiển & chiếu máy học viên), quay lại giảng viên, dừng |
| View Client | Mở Observe máy đang chọn |
| File Transfer | Gửi tệp |
| Send/Collect Work ▾ | Thu tệp, tiến độ thu |
| Lock / Unlock | Khoá / mở khoá |
| Web Access ▾ | Internet, Website AI, mở website |
| App Access ▾ | Chặn ứng dụng, VS Code |
| Manage ▾ | Đăng xuất, khởi động lại, tắt máy, phần cứng |
| Communicate ▾ | Gửi tin nhắn, phản hồi học viên |
| Record ▾ | Ghi màn hình, theo dõi hoạt động, huy hiệu giám sát, cảnh báo mất kết nối |
| Quick Launch | Chạy ứng dụng |
| Settings | Cài đặt lớp học, chẩn đoán, quyền macOS |

Kiểm chứng: `flutter analyze`, `flutter test` (sửa test cũ phụ thuộc ribbon),
widget test mới cho shell, build `scripts/build-flutter-macos.sh` và mở thử.

## Chưa làm trong đợt này

Nhóm, Classroom Layout kéo thả, Register, Blank, Scan, Chat, Help request,
Lesson bar, Student Win7, service/installer: các đợt sau.
