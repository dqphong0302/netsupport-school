# Kế hoạch làm mới theo NetSupport School v11 — 2026-10-30

Mục tiêu: giao diện và tính năng của Teacher (Tutor) và Student (Client)
tương đương NetSupport School v11 trên Windows.

| Vai trò | Nền tảng |
|---|---|
| Student | Windows 7 SP1 x64, Windows 10 x64, Windows 11 x64 |
| Teacher | Windows 10/11 x64, macOS 12+ |

Ngoài phạm vi: Teacher/Student Linux, Windows 32-bit, Student Android/iOS/
Chrome, Tutor Assistant trên điện thoại, Terminal Server, Name & Connectivity
Server (gateway qua Internet).

Quyết định của chủ dự án (2026-10-30): bỏ Linux; Win7 chỉ cần 64-bit; giao
diện tham chiếu từ tài liệu công khai trên mạng; icon làm sau.

## 1. Nguồn tham chiếu giao diện

Tài liệu chính: **NetSupport School 11.20 Manual (UK)**, 373 trang, bản lưu trữ
tháng 06/2013 trên Internet Archive:
<http://web.archive.org/web/20130618121245id_/http://netsupportsoftware.com/resources/manualpdfs/nss_manual_uk.pdf>

Số trang trong tài liệu này được trích ở dạng `[M43]` (trang 43 của manual).
Không đưa file PDF hoặc ảnh chụp màn hình của NetSupport vào repository; chỉ
lưu liên kết. Được làm theo bố cục, luồng thao tác và danh sách tính năng;
**không** dùng lại icon, ảnh, logo, tên "NetSupport" hay chuỗi văn bản của họ.
Icon sẽ được thiết kế sau; trong lúc chờ dùng icon tạm (Material/Fluent, giấy
phép MIT/Apache) đặt sau một lớp `AppIcons` để thay một chỗ.

## 2. Hướng tiếp cận: làm mới phần vỏ, giữ lõi

Repo hiện có khoảng 50k dòng Rust (engine media, protocol, Guard, tools) và 23k
dòng Flutter (Teacher Console). Engine đã đạt các bất biến quan trọng: encode
một lần cho cả lớp, UDP/RTP fan-out, NACK/IDR recovery, latest-frame-wins,
Observe/Control, file transfer có checksum, Guard Internet/ứng dụng, ghi hình.

1. **Giữ** các crate engine (`crates/*`) và phần lõi `apps/classroom` (agent,
   coordinator, tools Hub, Guard); refactor khi tính năng mới cần.
2. **Làm mới toàn bộ vỏ giao diện Teacher** (`apps/classroom_console`) theo
   Control Window của v11 (mục 4).
3. **Bổ sung tính năng còn thiếu** theo danh mục module của manual (mục 3).
4. **Student Windows 7 x64** và **Student chạy dạng Windows Service**.
5. Gỡ code Linux (`capture-linux`, `codec-linux`, `renderer-linux`, `*_linux.rs`,
   docs/28) khỏi workspace ở giai đoạn 0 để giảm chi phí bảo trì; giữ trong git
   history.

## 3. Danh mục tính năng v11 và hiện trạng

Ký hiệu: ✅ đã có · 🟡 có một phần / chưa test Windows thật · ❌ chưa có.

| Module v11 [trang manual] | Hiện trạng repo | Giai đoạn |
|---|---|---|
| Student Register, Class Wizard, Lesson details [M50, M62] | ❌ | 4 |
| Auto Login, Power on (WOL) / Power off, Reboot / Logout [M49, M58, M191] | 🟡 có power, thiếu WOL, auto login | 4 |
| Classroom Layout: xếp icon theo sơ đồ phòng, khoá layout, ảnh nền [M55] | ❌ | 3 |
| Known list, Room mode, Publish class [M60–M68] | 🟡 discovery theo IP Teacher | 3 |
| Groups, Group Leaders, Customise icon [M91–M96] | ❌ | 4 |
| Lock / Unlock, Blank screen, ảnh khi khoá [M98], Blank All [M105] | 🟡 có overlay lock | 4 |
| View: Watch / Share / Control, nhiều cửa sổ, Ctrl+Alt+Del, thanh điều hướng thumbnail [M101–M104] | ✅ Observe/Control (thiếu navigation panel, CAD) | 3 |
| Quick View bar [M44] | ❌ | 3 |
| Remote Clipboard [M106] | ✅ | — |
| Scan một / nhiều màn hình, Previous / Auto / Next [M108–M112] | ❌ | 4 |
| Monitor Mode: thumbnail, cỡ, auto-fit, refresh rate, app/web đang chạy, help request [M113] | ✅ (thiếu overlay app/web/help) | 3 |
| Messenger Monitoring [M116] | ❌ | 7 |
| Keyboard Monitoring, word list, typing history [M120] | ❌ | 7 |
| Screen Capture [M126] | ✅ screenshot | — |
| Show, Show Leader, Exhibit, Show Application [M128–M136, M164] | 🟡 có Show, Exhibit; thiếu Show Application, Show Leader | 5 |
| Interactive Whiteboard, Annotate [M137–M141] | ❌ | 5 |
| Audio Monitoring, Mute, Announce, Audio khi View/Show [M143–M149] | ❌ | 5 (Mute: 4) |
| Video Player, Replay Files [M150–M163] | 🟡 có ghi hình MP4, chưa phát cho lớp | 5 |
| Chat [M165] | ❌ | 4 |
| Message, Preset message [M169] | ✅ (thiếu preset) | 4 |
| Help Requests [M172] | ❌ | 4 |
| File Transfer 2 khung, Distribute, Send / Collect Work [M174–M183] | ✅ / 🟡 files window | 3 |
| Launch app, Quick Launch, User Defined Tools [M185–M189] | ✅ launch app/website | 4 |
| Web Control: approved / restricted, block all, safe search, history [M192–M203] | ✅ Guard (thiếu safe search, FTP) | 3 |
| Co-Browser [M205] | ❌ (đề xuất bỏ) | — |
| Application Control: approved / restricted, history [M209] | ✅ | 3 |
| Student Surveys, Survey Lists [M220] | ❌ | 6 |
| Question & Answer, Team mode, Peer assessment [M226–M234] | ❌ | 6 |
| Printer Management [M236] | ❌ | 7 |
| Device Control (USB, CD) [M243] | 🟡 hardware control, chưa test Windows | 7 |
| Tutor Profiles [M246] | ❌ | 3 |
| Student Resources [M248] | ❌ | 4 |
| Student Journal (PDF) [M249] | ❌ | 6 |
| Lesson Planner, Lesson bar [M253] | ❌ | 4 |
| Student Toolbar [M258] | ❌ | 4 |
| Student Rewards [M261] | ❌ | 4 |
| Student Configurator, Tutor Configurator [M262–M291] | 🟡 Settings hiện có | 3 |
| Tech Console: Inventory, Policy [M317–M324] | ❌ | 7 |
| Testing Module: Test Designer, Testing Console, Test Player [M327–M363] | ❌ | 6 |
| Random Student, Student Desktop (hiện/ẩn icon desktop) — nút trên toolbar [M43] | ❌ | 4 |

## 4. Đặc tả giao diện Teacher theo Control Window v11 [M43–M48]

### 4.1 Bố cục

```text
┌──────────────────────────────────────────────────────────────────────────┐
│ Title bar: "<Tên app> : <tên máy Teacher>"                               │
├──────────────────────────────────────────────────────────────────────────┤
│ Menu: School  Student  Group  View  Layout  Planner  Journal  Window  Help│
├──────────────────────────────────────────────────────────────────────────┤
│ Toolbar (icon lớn, nhãn 2 dòng, ▾ = dropdown):                           │
│ Manage▾ Student   Random  │ Journal▾ │ Show▾  View   │ File     Send/    │
│ Class   Register▾ Student │          │ Menu   Client │ Transfer Collect▾ │
│ │ Lock  Unlock  Blank All │ Web    Co-     Manage▾ │ Communicate▾ Help  │
│                           │ Access▾ Browse         │              Req.▾ │
│ Student  │ Student  Quick   │ ►(tràn)                                    │
│ Toolbar  │ Desktop▾ Launch▾ │                                            │
├──────────────────────────────────────────────────────────────────────────┤
│ Group bar: [All : 31] [Yr 2 : 11] [Yr 5 : 1]                 [+] [x] [≡] │
├────┬─────────────────────────────────────────────────────────────────────┤
│Mode│ List view: icon Student xếp theo Classroom Layout                   │
│bar │ (Large icons / Small icons / List / Details; Monitor = thumbnail)   │
│    │ Di chuột lên icon → thumbnail màn hình                              │
│ 🏠 │ Badge: wireless, pin, locked, help request, show, bị chặn web/app   │
│ ▦  │                                                                     │
│ 🎧 │                                                                     │
│ ?  │                                                                     │
│ 🌐 │                                                                     │
│ ▭  │                                                                     │
│ ◔  │                                                                     │
│ 🖨 │                                                                     │
│ 👤 │                                                                     │
│ 💿 │                                                                     │
│ ⌨  │                                                                     │
│ ✎  │                                                                     │
├────┴─────────────────────────────────────────────────────────────────────┤
│ Lesson bar (thu gọn được): Teacher, Description, Objectives, Outcome,    │
│ tiến độ và thời gian còn lại của bài                              [Save] │
├──────────────────────────────────────────────────────────────────────────┤
│ Status bar: Ready │ trạng thái Journal │ 31 Students │ All : 31          │
└──────────────────────────────────────────────────────────────────────────┘
```

### 4.2 Thành phần

- **Menu bar** đúng thứ tự v11: School, Student, Group, View, Layout, Planner,
  Journal, Window, Help. Mode đang mở thêm menu riêng (ví dụ Q&A, Survey, IM,
  Monitor, Print) như manual mô tả (`{Q&A}{Size}`, `{Survey}{Cancel Survey}`).
  Trên macOS menu nằm ở menu bar hệ thống.
- **Toolbar** nhóm các chức năng cùng loại vào một nút dropdown (Show gồm Show,
  Show Video, Show Replay, Show Application, Exhibit). Dropdown có ghim để biến
  thành cửa sổ nổi. Chuột phải → Customise toolbar (thêm/bớt/sắp xếp nút).
  Thiếu chỗ thì hiện nút ► chứa các nút tràn.
- **Quick View bar**: mỗi Student đang kết nối là một nút; bấm để mở/đóng View.
- **Group bar**: tab "All : n" và các nhóm "Tên : n"; nút thêm, xoá, thuộc tính.
- **Mode bar dọc bên trái**, 12 mode theo thứ tự manual [M46]: Normal, Monitor,
  Audio, Q&A, Web, Application, Survey, Print, IM, Device, Typing, Whiteboard.
  Mỗi mode thay nội dung vùng chính và có toolbar con. Mode chưa làm thì ẩn.
- **List view**: Large/Small icons, List, Details; F11 xem thumbnail toàn màn hình.
  Icon đặt theo Classroom Layout (kéo thả, khoá vị trí, ảnh nền sơ đồ phòng),
  lưu theo ID máy.
- **Context menu** chuột phải trên Student: View, Show to, Lock/Unlock, Blank,
  Message, Chat, File Transfer, Launch, Power, Rename, Properties.
- **Nhấp đôi** icon → View [M101].
- **Lesson bar** và **Status bar** bật/tắt trong menu View.
- **Tutor Toolbar** [M48]: khi thu nhỏ cửa sổ chính, hiện thanh nổi gồm Mute
  Sound, Notes, Scan, Chat, Send a message, Announce, Show, Lock, Blank All,
  Block All (Internet).
- **Cửa sổ View**: chế độ Share / Watch / Control, Fit to window, Full screen,
  bảng điều hướng thumbnail, Ctrl+Alt+Del, Clipboard, Capture, Annotate, Chat,
  Audio, Blank screen khi đang View.
- Theme sáng mặc định theo v11; tiếng Việt và tiếng Anh.

### 4.3 Student

- Icon tray: Request help, Chat, Register, About; không có Exit khi được quản lý.
- **Student Toolbar** [M258] trên đỉnh màn hình, luôn hiện hoặc tự ẩn: ảnh và
  tên Student, lớp/giáo viên/môn/phòng, thời gian còn lại, trạng thái Web,
  Application, Print, Audio, Keyboard, IM monitoring, nút Chat, Help, Journal,
  Work, Resources, USB. Teacher chọn mục nào hiện.
- Màn hình toàn phần: Show, Lock (ảnh tuỳ chỉnh), Blank, Register, Survey,
  Q&A, Test Player, Whiteboard.

## 5. Lộ trình

Ước lượng cho một developer toàn thời gian quen codebase. Mỗi giai đoạn kết
thúc bằng một cặp build Teacher + Student cùng revision và test trên máy thật.

### Giai đoạn 0 — Chuẩn bị (1 tuần)

- Tải manual 11.20 về máy, lập bảng ánh xạ từng menu/nút v11 → lệnh Agent.
- Gỡ các crate/backend Linux khỏi workspace và CI.
- Lab: 1 Win7 SP1 x64 thật (có Platform Update KB2670838), 1 Win10, 1 Win11;
  Teacher trên Windows 11 và macOS.
- CI GitHub Actions: Windows MSVC, macOS; job riêng cho Student Win7.

### Giai đoạn 1 — Student Windows 7 x64 (2–3 tuần, rủi ro cao nhất)

| Vấn đề | Nguyên nhân | Hướng xử lý |
|---|---|---|
| Rust không còn chạy Win7 | Rust ≥ 1.78 bỏ hỗ trợ Win7 ở `x86_64-pc-windows-msvc` | Build Student bằng target tier-3 `x86_64-win7-windows-msvc` (nightly ghim ngày + `-Zbuild-std`). Rà dependency (`windows`, `tokio`, TLS...) có gọi API Win8+ không |
| Không có DXGI Desktop Duplication | API có từ Win8 | Backend capture GDI `BitBlt` + so khớp dirty-rect theo khối, 15–20 fps; chọn backend theo phiên bản OS lúc chạy |
| Encoder H.264 | MF H.264 encoder của Win7 hạn chế | Thử Media Foundation trước, fallback OpenH264 (binary của Cisco để miễn phí license H.264) |
| Renderer full-screen | D3D11 cần Platform Update | Installer kiểm tra KB2670838; fallback GDI `StretchDIBits` |
| Script PowerShell | Win7 chỉ có PowerShell 2.0 | Chuyển `hardware_control/windows.ps1` và các script khác sang Rust gọi SetupAPI/CfgMgr32, registry |
| DPI | `GetDpiForMonitor` từ Win8.1 | Nạp động API, fallback `GetDeviceCaps` |
| Thông báo | Không có WinRT toast | Cửa sổ native tự vẽ (đã có popup message) |

Kết quả: `ClassroomStudent.exe` cho Win7 x64 chạy được Show, thumbnail,
View/Control, message, file, lock trên máy thật. Student báo capability theo OS;
Teacher ẩn hoặc làm mờ lệnh không hỗ trợ.

### Giai đoạn 2 — Student dạng Windows Service + installer (2 tuần)

- Service chạy session 0, khởi động trước đăng nhập; helper trong phiên người
  dùng tạo bằng `WTSQueryUserToken` + `CreateProcessAsUser`, chạy lại khi đổi
  user (giống client32 của v11). Cần cho Auto Login và Power on/off [M49, M58].
- User thường không tắt được service; gỡ cài cần mật khẩu.
- Installer MSI (WiX) x64 cho Win7/10/11: mở firewall, cài service, tham số
  dòng lệnh để cài hàng loạt qua GPO, nhập Room khi cài [M19]. Teacher: MSI
  trên Windows, DMG trên macOS.
- Security key / mã phòng giữa Teacher và Student, mã hoá kênh control
  [M287] để chống Teacher giả mạo.

### Giai đoạn 3 — Vỏ giao diện Teacher kiểu v11 (4 tuần)

- Viết lại `main.dart` (2.5k dòng) thành shell theo mục 4: menu, toolbar có
  dropdown và customise, Quick View bar, Group bar, Mode bar, List view 4 kiểu
  và Monitor, Lesson bar, Status bar. Tách `lib/shell/`, `lib/modes/<mode>/`,
  `lib/dialogs/`.
- Đưa các cửa sổ rời hiện có (Internet, Apps, Hardware, Files, Recording,
  Terminal, Settings) vào mode hoặc dialog tương ứng; cửa sổ View vẫn rời.
- Classroom Layout, Known list / Room mode, Tutor Profiles, Configurator.
- Widget test và golden test cho shell trên Windows và macOS.

### Giai đoạn 4 — Quản lý lớp học (3–4 tuần)

Student Register, Class Wizard, Lesson Planner + Lesson bar, Student Toolbar,
Groups + Group Leaders, Lock/Blank/Blank All + ảnh khoá, Mute Sound, Scan
(một và nhiều màn hình), Chat, Help Requests, preset message, Random Student,
Rewards, Student Resources, Student Desktop, Quick Launch + User Defined
Tools, Power on (WOL) / Auto Login, Tutor Toolbar khi thu nhỏ.

### Giai đoạn 5 — Trình chiếu mở rộng (3 tuần)

Show Application, Show Leader, Interactive Whiteboard, Annotate (khi Show,
View, Exhibit), Audio (Announce, âm thanh khi Show/View), Video Player phát cho
lớp, Replay Files (dùng bộ ghi MP4 hiện có, thêm phát lại và Show Replay).

### Giai đoạn 6 — Đánh giá (5 tuần)

Student Surveys + Survey Lists, Question & Answer (First to Answer, Enter an
Answer, Pot Luck, Team mode, Peer assessment), Testing Module (Test Designer,
Testing Console, Test Player; trắc nghiệm, đúng/sai, điền khuyết, ghép cặp,
ảnh; tự chấm, xuất CSV/Excel), Student Journal xuất PDF.

### Giai đoạn 7 — Giám sát mở rộng (3 tuần)

Printer Management, Device Control (hoàn thiện và test Windows thật), Keyboard
Monitoring (word list; mặc định tắt, Student được thông báo qua Student
Toolbar), Messenger Monitoring, Audio Monitoring, Tech Console Inventory
(WMI). Co-Browser đề xuất bỏ vì Web Control đã đủ dùng.

### Giai đoạn 8 — Nghiệm thu (2 tuần)

- Phòng 35–40 máy trộn Win7 x64 / Win10 / Win11 trên mạng dây; Teacher lần
  lượt Windows và macOS; đo FPS, độ trễ, CPU Student, băng thông theo
  `docs/06_PERFORMANCE_ACCEPTANCE.md`.
- Đối chiếu từng dòng mục 3: ✅ hoặc ghi rõ giới hạn.
- Hướng dẫn sử dụng tiếng Việt cho giảng viên, tài liệu cài đặt cho IT.

Tổng khoảng 6 tháng cho một developer; giai đoạn 5 và 7 chạy song song được
nếu có hai người.

## 6. Rủi ro

| Rủi ro | Ảnh hưởng | Giảm thiểu |
|---|---|---|
| Dependency Rust không build/chạy trên Win7 | Chặn Student Win7 | Làm giai đoạn 1 đầu tiên; nếu kẹt, tách Student Win7 thành binary tối giản |
| Capture GDI trên Win7 chậm | Thumbnail / View giật | Giới hạn fps, dirty-rect, scale trước khi encode |
| Phạm vi v11 rất rộng (~40 module) | Trễ tiến độ | Làm theo MVP (mục 7), mode chưa làm thì ẩn |
| Quyền riêng tư (keyboard, audio, IM) | Vi phạm quy định trường | Mặc định tắt, bật theo phòng, Student thấy trạng thái trên toolbar |
| Icon chưa có | UI chưa giống v11 khi demo | Icon tạm qua `AppIcons`, thay một chỗ khi có bộ icon |

## 7. MVP đề xuất

Giai đoạn 0 → 3, cộng phần dùng hằng ngày của giai đoạn 4: Lock/Blank, Scan,
Chat, Help Requests, Student Register, Groups, WOL.

## 8. Còn chờ chủ dự án quyết định

1. Đã chốt ngày 2026-10-30: **Classroom** (title bar, installer, tray).
2. Sau MVP, ưu tiên giai đoạn 6 (Đánh giá) hay 7 (Giám sát mở rộng)?
3. Có bỏ Co-Browser và Messenger Monitoring không (ít giá trị năm 2026)?
