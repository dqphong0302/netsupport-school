# Kế hoạch hoàn thiện Classroom — 2026-12-24

Mục tiêu của chủ dự án: đủ tính năng tương đương NetSupport School, mã nguồn
mở, một phòng 200 máy, dễ quản lý.

Tài liệu này thay bảng hiện trạng và lộ trình (mục 3, 5) của
[docs/32](32_NETSUPPORT_V11_REBUILD_PLAN.md), vốn đã cũ. Đặc tả giao diện ở mục 4
của docs/32 vẫn dùng. Hiện trạng dưới đây lấy từ mã nguồn ở `88b0825` và
`checkpoints/PROGRESS.md`; "đã có" nghĩa là có code, không có nghĩa đã nghiệm thu
trên phòng máy.

## 1. "100%" nghĩa là gì

Mốc so sánh gồm hai phần:

- **A. Manual 11.20**: toàn bộ module trong docs/32.
- **B. Phần mới đáng dùng của bản 15.x**, theo trang
  [What's new](https://help.netsupportschool.com/en-windows/Content/Windows/Introduction/Whats-new.htm)
  (bản mới nhất ghi ở đó: 15.12.0005).

Đạt 100% khi mọi dòng ở mục 2 và 3 là "đã nghiệm thu trên Windows thật" hoặc
nằm trong danh sách loại trừ được chủ dự án duyệt.

Loại trừ đã chốt trong docs/32: Linux, Windows 32-bit, Student Android/iOS/ChromeOS,
Tutor Assistant, Terminal Server, Name & Connectivity Server.
Đề xuất loại thêm (chờ duyệt): Messenger Monitoring (nhắm tới các ứng dụng chat
đời cũ; ứng dụng hiện nay mã hoá nội dung), Co-Browser (dùng Show + mở website).

Chỉ làm tương đương về chức năng. Không dùng lại tên, icon, ảnh, câu chữ hoặc mã
của NetSupport.

## 2. Hiện trạng theo manual 11.20

✅ đã có code · 🟡 có một phần · ❌ chưa có. Cột M là mốc ở mục 5.

| Nhóm | Tính năng | Hiện trạng | Còn thiếu | M |
|---|---|---|---|---|
| Vỏ Teacher | Menu, toolbar, group bar, Quick View, status bar, Tutor Toolbar, F11 | ✅ | 7/12 mode chưa có | M3–M6 |
| Lớp học | Nhóm, sơ đồ phòng, Known list, Room mode | ✅ | Nhóm trưởng, avatar tuỳ chọn | M3 |
| Lớp học | Điểm danh, bài học, thưởng, chọn ngẫu nhiên | ✅ | Class Wizard, giáo án nhiều bước | M3 |
| Lớp học | Hồ sơ giảng viên, tài nguyên học viên | ❌ | Toàn bộ | M3 |
| Lớp học | Hiện/ẩn desktop học viên, Quick Launch, công cụ tự định nghĩa | 🟡 | Chỉ có mở ứng dụng | M3 |
| Nguồn | WOL, tắt, khởi động lại, đăng xuất | ✅ | Tự đăng nhập (Auto Login) | M2 |
| Khoá | Lock, Blank, Blank All | ✅ | Ảnh khoá tuỳ chỉnh | M0 |
| Xem | Watch/Share/Control, clipboard, CAD, chụp ảnh, Scan, lưới giám sát | ✅ | CAD chưa thử qua service thật | M2 |
| Trình chiếu | Show, Exhibit, bảng trắng, chú thích | ✅ | Show Application, Show Leader | M4 |
| Trình chiếu | Ghi hình MP4 | ✅ | Phát lại cho lớp, Video Player | M4 |
| Âm thanh | Mute, Announce, nghe, âm thanh khi Show/View | ❌ | Toàn bộ | M4 |
| Liên lạc | Tin nhắn, tin mẫu, chat, giơ tay | ✅ | Lưu lịch sử chat | M3 |
| Tệp | Gửi/thu, cây thư mục hai bên | ✅ | Thử tệp 2 GB và 200 máy | M1 |
| Web | Cho phép/chặn/chặn hết | ✅ | Safe search, FTP, lịch sử web đầy đủ | M3 |
| Ứng dụng | Chặn, lịch sử hoạt động | ✅ | Nghiệm thu Windows | M1 |
| Đánh giá | Khảo sát | ❌ | Toàn bộ | M5 |
| Đánh giá | Hỏi đáp: trả lời nhanh, nhập đáp án, Pot Luck, đội, chấm chéo | ❌ | Toàn bộ | M5 |
| Đánh giá | Soạn đề, giám sát thi, làm bài, chấm, xuất kết quả | ❌ | Toàn bộ | M5 |
| Đánh giá | Nhật ký học viên (PDF) | ❌ | Toàn bộ | M5 |
| Giám sát | Quản lý in | ❌ | Toàn bộ | M6 |
| Giám sát | USB, CD, camera, micro | 🟡 | CD/DVD; nghiệm thu Windows | M6 |
| Giám sát | Theo dõi gõ phím, danh sách từ | ❌ | Toàn bộ | M6 |
| Kỹ thuật | Remote Terminal | ✅ | Chạy một lệnh trên nhiều máy | M6 |
| Kỹ thuật | Tech Console: kiểm kê phần cứng/phần mềm, chính sách | ❌ | Toàn bộ | M6 |
| Student | Thanh công cụ học viên | 🟡 | Trạng thái web/app/in/âm thanh, tài nguyên, bài làm | M3 |
| Cấu hình | Configurator Teacher/Student | 🟡 | Cấu hình tập trung, mật khẩu cài đặt | M2 |
| Triển khai | Service giám sát Student | ✅ | Helper chạy trước đăng nhập, mất phụ thuộc scheduled task | M2 |
| Triển khai | Installer, triển khai hàng loạt | ❌ | Chỉ có ZIP và bootstrap qua LAN | M2 |

## 3. Phần chọn từ bản 15.x

| Tính năng | Hiện trạng | M |
|---|---|---|
| Người vào trễ xem tiếp Show đang chạy | ✅ | M1 (đo lại ở 200) |
| Tìm học viên theo tên, IP, ứng dụng, website | 🟡 có ô tìm | M2 |
| Hiện phiên bản Student, báo có bản mới | 🟡 có trong chẩn đoán | M2 |
| Mở nhiều phòng, xoá máy khỏi lớp | 🟡 | M2 |
| Tắt máy chưa đăng nhập | ❌ | M2 |
| ADMX / Group Policy | ❌ | M2 |
| Bỏ hộp xác nhận theo tuỳ chọn | ❌ | M3 |
| Hẹn giờ lớp và hành động khi hết giờ | 🟡 có đếm giờ | M3 |
| Tệp gần đây, thư mục yêu thích, mở và sửa tệp từ xa | 🟡 | M3 |
| Chặn trang AI | ✅ | — |
| Chọn từng màn hình khi học viên có nhiều màn hình | ❌ | M4 |
| Câu hỏi tô đoạn văn, đáp án nhiễu, lưu bài dở khi mất kết nối | ❌ | M5 |

## 4. Bốn việc chặn mục tiêu

1. **Giấy phép.** `Cargo.toml` ghi `UNLICENSED`, repo không có file LICENSE. 115 trên
   136 commit là của Mai Van Manh, nên cần người đó đồng ý bằng văn bản trước
   khi công bố giấy phép.
2. **Chưa có số đo phòng thật.** 200 máy mới chạy bằng phiên TCP giả lập trên loopback.
   Nghiệm thu 1080p/40 của [docs/06](06_PERFORMANCE_ACCEPTANCE.md) cũng chưa đạt.
3. **Audio đang ngoài phạm vi** theo `AGENTS.md`, và mục 14 ở đó cấm làm tính năng
   tương lai trước khi nghiệm thu Phase 1. Cần chủ dự án sửa hai điểm này để
   làm M4–M6.
4. **Khoá phòng đi qua HTTP** trong gói tải Student. Ai tải được gói trong LAN thì
   có khoá. Phải đổi cách cấp khoá (M2) trước khi gọi là an toàn.

## 5. Các mốc

Cỡ việc: S, M, L là so sánh tương đối, không phải số ngày.

### M0 — Dọn nền và icon (S)

Hiện 233 hình đã vẽ xong, mã nguồn mới gọi tên 69 hình.

- Thay logo Flutter mặc định bằng `app_teacher` cho Teacher Windows và macOS.
- Nhúng `app_student.ico` vào `ClassroomStudent.exe` (`apps/classroom/build.rs`).
- Dùng 6 icon tray theo trạng thái thay hình vẽ bằng code trong `desktop_tray.rs`.
- Dùng ảnh khoá và ảnh chờ cho Student; 21 icon thanh công cụ Student nối ở M3.
- Icon của mode chưa có thì chờ đúng mốc của mode đó, không hiện nút rỗng.
- Thêm LICENSE, NOTICE, CONTRIBUTING, SECURITY; ghi nguồn ảnh do AI tạo.
- Quét toàn bộ lịch sử Git tìm khoá, IP, tên máy trước khi mở công khai.
- CI chạy test Rust và Flutter mỗi lần push (hiện chỉ có build bấm tay).

Xong khi: bản build Windows và macOS không còn logo Flutter, CI xanh, giấy phép đã duyệt.

### M1 — Lõi 200 máy (L, cần phòng máy)

Phần mềm:

- Nâng giới hạn 40 của `benchmark.rs`, `benchmark_report.rs`, `transport_probe.rs` lên 200.
- Chuyển chiếu màn hình học viên cho cả lớp sang multicast. `student_broadcast.rs`
  hiện đặt `multicast: false`: 3 Mbps × 200 = 600 Mbps.
- Gộp NACK trùng: nhiều máy xin cùng gói thì gửi lại multicast một lần.
- Giới hạn số máy rơi về unicast theo tốc độ cổng; vượt thì hạ chất lượng và báo rõ.
- Giao diện 200 máy: chỉ dựng ô đang thấy, đo FPS bằng bản profile.
- Lệnh cả lớp hiện kết quả tổng: thành công, chờ, lỗi, thử lại máy lỗi.

Băng thông dự toán ở cổng Teacher 1 Gbps:

| Luồng | Cách tính | Tải |
|---|---|---|
| Show unicast | 6 Mbps × 200 | 1.200 Mbps, không chạy được |
| Show multicast, 5 máy rơi về unicast | 6 × (1 + 5) | 36 Mbps |
| Ảnh giám sát | docs/43 | khoảng 5 Mbps, trần 10 |
| Cập nhật Student 22 MB × 200 | tối đa 16 máy × 1.000 KiB/s | khoảng 4,5 phút |

Điều kiện mạng: có dây, cùng VLAN, IGMP snooping và querier; dải DHCP đủ trên
200 địa chỉ. Đo theo thang 1 → 5 → 10 → 20 → 40 → 64 → 65 → 100 → 150 → 200.

Xong khi: đạt docs/06 ở 40 máy và mục 4 của [docs/43](43_CLASSROOM_200.md) ở 200 máy;
Show 200 máy giữ trễ p95 ≤ 200 ms (đề xuất, lấy theo mức của 40 máy).

### M2 — Cài đặt và quản lý dễ (L)

- **MSI** cho Teacher và Student: mở firewall, cài service, tham số im lặng, gỡ sạch.
- **Service** tự mở Student trong phiên người dùng, có mặt trước đăng nhập; từ đó làm
  Auto Login, CAD, tắt máy chưa đăng nhập.
- **Ghép máy bằng mã phòng**: Teacher hiện mã ngắn hạn, Student trao đổi khoá có xác
  thực, có thu hồi và đổi khoá. Bỏ khoá khỏi gói HTTP. Bật mã hoá mặc định.
- **Trang Quản lý phòng**: 200 máy với phiên bản, OS, IP, MAC, lần cuối online, lỗi;
  tìm, lọc, sửa hàng loạt, nhập/xuất CSV.
- **Cập nhật cuốn chiếu**: 1 máy → 10 máy → cả phòng, tự dừng khi lỗi, tự lùi bản.
- **Cấu hình một nơi**: hồ sơ phòng lưu ở Teacher, đẩy xuống Student; mật khẩu cài đặt;
  xuất/nhập hồ sơ; ADMX cho trường có domain.
- Ký số installer và exe để giảm cảnh báo của SmartScreen và antivirus.

Xong khi: một người cài được phòng trắng 200 máy bằng một gói và một lệnh/GPO, đổi
cấu hình cả phòng từ một màn hình, và một bản cập nhật lỗi không làm mất máy nào.

### M3 — Hoàn thiện lớp học (M)

Class Wizard, hồ sơ giảng viên, giáo án và hành động khi hết giờ, nhóm trưởng, avatar,
tài nguyên học viên, thanh công cụ Student đầy đủ, ẩn/hiện desktop, công cụ tự định
nghĩa, lưu chat, safe search, tệp gần đây/yêu thích, thời hạn quy tắc chặn, tiếng Anh.

Xong khi: chạy trọn một buổi học thật không cần mở phần mềm khác.

### M4 — Trình chiếu và âm thanh (L)

Show Application, Show Leader, chọn màn hình, phát video và bản ghi cho lớp, Mute,
Announce, âm thanh khi Show/View, nghe máy học viên. Âm thanh dùng luồng riêng (đề
xuất Opus qua RTP multicast), không dùng chung hàng đợi với video.

Xong khi: bật âm thanh không làm trễ p95 của video vượt mức M1.

### M5 — Đánh giá (L)

Làm chung một lõi câu hỏi, rồi theo thứ tự: Khảo sát → Hỏi đáp → Đề thi → Nhật ký PDF.
Student lưu bài cục bộ và gửi lại khi có mạng; Teacher là nơi chấm và giữ đáp án.
Nhập đề từ Excel/CSV, xuất kết quả Excel/CSV.

Xong khi: 200 máy nộp bài cùng lúc, rút mạng 10% số máy giữa bài thi mà không mất câu
trả lời nào đã lưu.

### M6 — Giám sát và kỹ thuật (L)

Quản lý in, CD/DVD, theo dõi gõ phím theo danh sách từ, kiểm kê phần cứng/phần mềm,
lệnh từ xa trên nhiều máy. Gõ phím và nghe âm thanh mặc định tắt, học viên luôn thấy
trạng thái, không ghi ô mật khẩu, có thời hạn xoá dữ liệu.

Xong khi: nghiệm thu từng mục trên Win7, Win10, Win11 thật.

### M7 — Phát hành (M)

Đối chiếu lại từng dòng mục 2 và 3, chạy 60 phút ở 200 máy, thử nâng cấp từ bản cũ, viết
hướng dẫn cho giảng viên và IT, phát hành bản nguồn cùng binary đã ký.

## 6. Thứ tự

M0 và M2 không cần phòng máy để bắt đầu. Phần mềm của M1 làm trước, đo khi mượn được
phòng. M3 sau M2. M4, M5, M6 chỉ bắt đầu khi thang 40 máy của M1 đạt; ưu tiên
M5 trước M4 và M6 nếu phải chọn, vì phục vụ thi và học trực tiếp.

Bước đầu tiên: M0 phần icon. Nó nhỏ, không chờ ai, và sửa được thứ nhìn thấy ngay.

Mỗi mốc chia thành đợt nhỏ. Mỗi đợt có test, cặp build Teacher + Student cùng revision,
và một mục trong `checkpoints/PROGRESS.md`.

## 7. Rủi ro

| Rủi ro | Xử lý |
|---|---|
| Switch phòng không hỗ trợ IGMP | Đo sớm ở M1; không đạt thì cần đổi cấu hình hoặc thiết bị |
| Một thread giám sát mỗi máy không chịu nổi 200 | Đo ở M1, nếu cần chuyển sang nhóm worker có giới hạn |
| Win7 chưa từng chạy thật | Cần 1 máy Win7 x64 trong M1; hỏng thì đề nghị bỏ Win7 |
| Antivirus chặn service, chặn phím, WFP | Ký số, gửi mẫu xác minh, tài liệu ngoại lệ |
| Theo dõi gõ phím, âm thanh trái quy định trường | Xin ý kiến trường trước khi bật |
| Phạm vi quá rộng | Mốc nào cũng dùng được độc lập, dừng sau mốc nào cũng có sản phẩm |

## 8. Cần chủ dự án quyết định

1. Giấy phép. Đề xuất **Apache-2.0**: cho phép dùng rộng, hợp với các thư viện đang dùng.
   Chọn GPL-3.0 nếu muốn bản sửa đổi khi phân phối cũng phải mở.
2. Cho phép âm thanh và sửa điều kiện dừng trong `AGENTS.md`.
3. Loại Messenger Monitoring và Co-Browser hay vẫn làm.
4. Giữ hay bỏ Student Windows 7.
5. Phòng 200 máy nào, khi nào mượn được, switch loại gì.
