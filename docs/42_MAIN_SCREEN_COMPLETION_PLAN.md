# Kế hoạch hoàn thiện màn hình chính Teacher Console — 2026-11-02

Phạm vi: cửa sổ Control của Teacher (`apps/classroom_console/lib/main.dart`,
`console_shell.dart`, `lib/shell/*`). Không gồm cửa sổ View/observe, các dialog
(Internet, Apps, Hardware, Files, Recording, Terminal) trừ phần đưa chúng vào
mode tương ứng.

Mốc so sánh: `docs/32_NETSUPPORT_V11_REBUILD_PLAN.md` mục 4; các đợt đã xong
trong `docs/34`–`docs/38`.

## 1. Hiện trạng (đo trong code, 2026-11-02)

Đã có:

| Vùng | Trạng thái | Nơi code |
|---|---|---|
| Menu bar | 9 menu theo thứ tự v11 | `shell/menu_bar.dart`, `shellMenus()` |
| Toolbar + dropdown + nút tràn ► | có | `shell/toolbar.dart` |
| Group bar | tab "Tất cả : n" + nhóm lưu theo ID | `shell/group_bar.dart` |
| Mode bar | **chỉ Normal và Monitor** | `shell/mode_bar.dart` |
| List view | Large / Small / List / Details / **Sơ đồ phòng** | `shell/student_icons.dart`, `class/layout_view.dart` |
| Double-click → View | có | `student_icons.dart:143` |
| Context menu | có menu chuột phải cơ bản | `student_icons.dart:144` |
| Lesson bar, Status bar | có | `shell/status_bar.dart`, batch 4 |
| Toolbar actions | Show/Whiteboard/Lock/Blank/Web/App/Manage/Communicate/Scan/Recording/Quick Launch/Settings | `console_shell.dart` |

Chưa có (không tìm thấy trong code):

- **Quick View bar** (dải nút từng Student dưới toolbar).
- **Tutor Toolbar** khi thu nhỏ cửa sổ chính.
- **Customise toolbar** (thêm/bớt/sắp xếp) và **ghim dropdown** thành cửa sổ nổi.
- **F11** xem thumbnail toàn màn hình và phím tắt điều hướng.
- **10/12 mode** còn lại (Web, Application, Audio, Q&A, Survey, Print, IM, Device, Typing, Whiteboard); các cửa sổ tương ứng vẫn mở rời.
- Trong View: **bảng điều hướng thumbnail**, **Ctrl+Alt+Del**, blank/annotate khi đang xem (một phần đã có ở cửa sổ observe).
- Known list / Room mode / Publish class (mới có discovery theo IP).

## Trạng thái thực hiện (2026-11-02)

Đã xong: **P0.1** Quick View bar (mặc định tắt, bật trong menu View →
"Thanh xem nhanh"; bấm mở View, máy đang chiếu được tô), **P0.3** F11 wall
thumbnail toàn màn hình, Enter mở View máy đang chọn, Ctrl/Cmd+A chọn máy online,
**P0.4** context menu đầy đủ (View, Lock/Blank/Unlock, Message, Chat, Launch,
Website, Reboot/Shutdown/Logout, Properties), **P0.5** status bar thêm nhãn mã
hoá + fingerprint; **P0.2** tùy chỉnh thanh công cụ (ẩn/hiện, sắp xếp, lưu
preferences; menu Xem → "Tùy chỉnh thanh công cụ…") và ghim dropdown thành panel
nổi kéo được (nhấn giữ nút toolbar). `flutter test` 181 pass.

**P0.6** đã đưa **Web**, **Application** và **Device** vào mode bar; các nút
toolbar tương ứng chuyển mode thay vì mở cửa sổ rời. Typing/Audio không làm vì
chưa có backend (Typing ở Phase 7, Audio ngoài phạm vi Phase 1).

### Cập nhật thực hiện P1 (2026-12-17)

Đã hoàn thành toàn bộ **P1.1–P1.5**:
- **P1.1** Tutor Toolbar khi thu nhỏ (`shell/tutor_toolbar.dart`): hiện thanh nổi
  gồm Mute (disable kèm lý do Phase 1), Ghi chú (lưu `tutor_notes`), Quét, Chat,
  Nhắn tin, Thông báo (disable kèm lý do Phase 1), Trình chiếu, Khóa, Tắt màn
  hình (Blank All), Chặn Internet (`tool_policy`), và Khôi phục cửa sổ chính;
  tự hiện khi `onWindowMinimize` (bật/tắt trong menu Xem).
- **P1.2** Cửa sổ View (`observe.dart`): thêm dải điều hướng thumbnail
  (`observe-nav-strip`), nút Trước/Sau (`observe-nav-prev`/`observe-nav-next`),
  chuyển máy trực tiếp không cần đóng cửa sổ View.
- **P1.3** Cửa sổ View (`observe.dart` + Rust `teacher_agent.rs`,
  `classroom_tools.rs`, `power.rs`): thêm action `observe_cad` gửi `Ctrl+Alt+Del`
  (dùng `sas.dll` `SendSAS` trên Windows), nút Blank tạm khi đang xem (tự mở
  khóa khi đóng View hoặc chuyển máy); cả hai ẩn nếu Student không báo
  capability (`cad == 1` / `blank == 1`). Đã bổ sung chuyển tiếp `blank`/`cad`/
  `notes` trong `st.capabilities`.
- **P1.4** Known list / Room mode (`class/rooms.dart`): lưu danh sách máy đã
  biết theo ID/MAC kèm phòng trong `known_machines` và `active_room`, lọc danh
  sách, Group bar và lệnh lớp theo phòng đang chọn; hiện `Phòng : <tên>` ở
  Status bar.
- **P1.5** Menu ngữ cảnh nhóm (`shell/group_bar.dart`, `console_shell.dart`):
  nhấp chuột phải trên tab nhóm để tạo nhóm từ máy chọn, thêm/bớt máy, đổi tên,
  xóa nhóm; đồng bộ lệnh `shareClass`, `toolRecipients`, `openScan`, `Ctrl+A`
  theo nhóm và phòng đang mở.

Xác minh: `flutter test` 185/185 pass, `flutter analyze` sạch (chỉ còn 1 info
cũ ở `test/observe_test.dart`), `cargo fmt --check` sạch, `classroom_tools`
Rust unit tests 25/25 pass. Còn lại: P2 (phụ thuộc backend Phase 6/7).

## 2. Ưu tiên

### P0 — Đủ dùng hằng ngày (5–7 ngày)

| # | Việc | Tiêu chí nghiệm thu | File |
|---|---|---|---|
| P0.1 | Quick View bar | Mỗi Student online là một nút; bấm mở/đóng View đúng máy đó; cập nhật khi roster đổi; ẩn/hiện qua View menu; không làm chậm grid khi 40 máy | `shell/quick_view_bar.dart` (mới), `console_shell.dart` |
| P0.2 | Customise toolbar + ghim dropdown | Menu chuột phải toolbar → chọn/bỏ/sắp nút; lưu theo profile; ghim một dropdown thành cửa sổ nổi, không mất khi đóng dropdown | `shell/toolbar.dart`, `agent.preferences` |
| P0.3 | Phím tắt + F11 | F11 mở lưới thumbnail toàn màn hình; Esc thoát; Enter mở View máy đang chọn; Ctrl+A chọn tất cả online; các phím không đụng phím tắt OS | `main.dart` (`Shortcuts`/`Focus`) |
| P0.4 | Context menu đầy đủ | View, Show to, Lock/Unlock, Blank, Message, Chat, File, Launch, Website, Power, Rename, Properties, Add to group; disable khi offline/không hỗ trợ capability | `shell/student_icons.dart` |
| P0.5 | Status bar đúng v11 | Ready/đang chiếu, trạng thái Journal, số Student online/tổng, tên nhóm đang mở, cảnh báo mã hoá nếu `security.mode != off` | `shell/status_bar.dart`, `console_shell.dart` |
| P0.6 | Đưa cửa sổ có sẵn vào mode | Bật mode Web/Application/Device/Typing/Audio: mode bar hiện, vùng chính hiện nội dung tương ứng (tái dùng `internet_access.dart`, `app_access.dart`, `hardware_control`, `activity_window`), không mở trùng cửa sổ rời | `shell/mode_bar.dart`, `lib/modes/*` (mới) |

Ghi chú P0.6: chỉ bật mode khi backend đã có; mode Q&A/Survey/Print/IM để P2 vì
phụ thuộc tính năng Phase 6/7.

### P1 — Hoàn thiện trải nghiệm v11 (4–5 ngày)

| # | Việc | Tiêu chí |
|---|---|---|
| P1.1 | Tutor Toolbar khi thu nhỏ | Cửa sổ chính minimize → thanh nổi: Mute, Notes, Scan, Chat, Message, Announce, Show, Lock, Blank All, Block Internet; bấm khôi phục cửa sổ |
| P1.2 | View: bảng điều hướng | Dải thumbnail các máy trong nhóm, chuyển máy không đóng cửa sổ; nút Trước/Sau |
| P1.3 | View: Ctrl+Alt+Del + Blank khi xem | Gửi CAD qua action mới ở agent; blank tạm khi đang View; cả hai ẩn nếu Student không báo capability |
| P1.4 | Known list / Room mode | Danh sách máy đã biết (theo ID/MAC), gán phòng, chỉ hiện máy đúng phòng; lưu trong store |
| P1.5 | Menu ngữ cảnh nhóm | Tạo nhóm từ máy chọn, thêm/bớt, đổi tên, xoá; đồng bộ Group bar và lệnh áp cho nhóm đang mở |

### P2 — Phụ thuộc tính năng khác (không chặn P0/P1)

- Mode Q&A, Survey, Print, IM, Whiteboard trong mode bar — mở khi Phase 6/7 có backend.
- Messenger/Keyboard monitoring overlay trên icon — sau khi có dữ liệu từ Student.

## 3. Ràng buộc kỹ thuật

- Không thêm phụ thuộc UI mới nếu widget Flutter có sẵn đủ dùng.
- Mọi action mới phải đi qua IPC hiện có (`agent.request`), không gọi thẳng mạng.
- Không giữ state toàn cục mới; ưu tiên `agent.preferences` cho bố cục/toolbar.
- 40 máy: Quick View bar và status bar phải cập nhật theo state 1 giây mà không
  rebuild toàn bộ grid; đo bằng `flutter run --profile` trên Windows thật.
- Giữ tương thích macOS + Windows; test widget/golden cho shell.

## 4. Thứ tự thực hiện đề xuất

1. P0.4 + P0.5 (rẻ, ít rủi ro, làm rõ hành vi hiện có).
2. P0.1 + P0.3 (Quick View + phím tắt) — cùng một vòng sửa `main.dart`.
3. P0.2 (customise toolbar) — đụng preferences, làm sau khi ổn định P0.1.
4. P0.6 (mode) — lớn nhất, tách từng mode một, mỗi mode một commit.
5. P1.1 → P1.2 → P1.3 → P1.4/P1.5.

Mỗi mục xong: `flutter analyze`, widget test của shell, chạy app thật trên macOS,
và ghi checkpoint. Build paired Teacher+Student chỉ khi có thay đổi Rust.

## 5. Định nghĩa hoàn thành

- Không còn nút/menu hiện ra mà bấm không có tác dụng; mục chưa hỗ trợ thì ẩn
  hoặc disable kèm tooltip lý do.
- Bố cục và hành vi khớp mục 4 của `docs/32`, trừ những chỗ ghi rõ "khác v11".
- Chạy được với roster 40 máy giả lập mà không tụt FPS giao diện.
- Tài liệu ngắn trong `docs/34`-style cho đợt làm, kèm ảnh chụp màn hình.
