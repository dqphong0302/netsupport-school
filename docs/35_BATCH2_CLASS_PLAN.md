# Đợt code 2: quản lý lớp học — 2026-10-30

Phần MVP của Giai đoạn 4 trong `docs/32_NETSUPPORT_V11_REBUILD_PLAN.md`:
nhóm, sơ đồ phòng, Scan, Blank, giơ tay, chat, điểm danh.

## Chỉ phía Teacher (Flutter)

| Tính năng | v11 | Thiết kế |
|---|---|---|
| Nhóm [M91] | Group bar, menu Group | Tab "Tất cả" + các nhóm tự đặt tên; menu **Nhóm**: tạo từ máy đã chọn, thêm/bớt máy đã chọn, đổi tên, xoá. Lưu trong preferences theo ID máy. Không chọn máy thì lệnh áp dụng cho nhóm đang mở |
| Sơ đồ phòng [M55] | Layout menu | Kiểu xem **Sơ đồ phòng** trong chế độ Bình thường: kéo thả biểu tượng, khoá bố cục, ảnh nền (trống / phòng học / phòng máy), xếp lại tự động. Vị trí lưu theo ID máy, toạ độ chuẩn hoá 0–1 |
| Scan [M108] | Group → Scan | Cửa sổ xem lần lượt thumbnail từng máy của nhóm đang mở: 1/2/4 màn hình một lúc, Trước / Tự động / Sau, chu kỳ 3–30 giây, nút Xem máy |

## Teacher + Student (Rust + Flutter)

### Blank màn hình [M98, M105]

- Lệnh power mới `blank`: Student hiện màn hình khoá màu đen hoàn toàn, khoá
  chuột/bàn phím như Lock. `unlock` gỡ cả Lock và Blank.
- Student báo capability `blank`; Teacher theo dõi tập `blanked` để hiện badge.

### Kênh Student → Teacher (giơ tay, chat)

- Gói mới `student_note` (status `help` | `help_cancel` | `chat`, text ≤ 500 ký tự).
- Tương thích ngược: Teacher mới ghi `{"notes":1}` vào `ack.text` khi bắt tay;
  Student chỉ gửi `student_note` khi thấy cờ này. Student báo capability `notes`.
- Tray Student thêm **Yêu cầu trợ giúp…** và **Nhắn giảng viên…**, mở popup soạn
  tin dùng lại popup tin nhắn hiện có.
- Teacher lưu: `help_requests` (mỗi máy một yêu cầu mới nhất), `chat` (200 dòng
  gần nhất của buổi). Lệnh `tool_help_clear` xoá yêu cầu đã xử lý.

### Teacher → Student

- Job `chat`: popup "Tin nhắn chat từ giảng viên" có ô trả lời; câu trả lời đi
  về như reply của message và được ghi vào log chat.
- Job `register`: popup điểm danh hỏi họ tên / mã SV; câu trả lời lưu vào
  `register` (theo ID máy) và hiện thay tên máy trong danh sách.
- Chỉ gửi tới Student có capability `notes`; bản cũ báo lỗi rõ ràng.

## Giao diện Teacher

- Toolbar: thêm **Blank**, **Giơ tay** (badge số yêu cầu), **Điểm danh**, **Scan**;
  Liên lạc ▾ thêm **Chat…**.
- Badge `badge_help`, `badge_blank` trên biểu tượng máy.
- Cửa sổ Chat: log hội thoại, chọn người nhận (máy chọn / nhóm / cả lớp).
- Cửa sổ Giơ tay: danh sách máy, giờ, nội dung; Xem máy, Xoá, Xoá tất cả.
- Cột "Tên đăng ký" trong kiểu Chi tiết; xuất CSV danh sách điểm danh.

## Kiểm chứng

Unit test Rust cho hub (note, chat, register, help clear, blank), widget test
Flutter cho nhóm, sơ đồ, Scan, các cửa sổ mới. Chạy được trên macOS; chưa có
máy Windows nên phần Student Windows chỉ được kiểm tra bằng build macOS.
