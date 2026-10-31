# Đợt code 4: bài học, thanh công cụ Student, thưởng, chọn ngẫu nhiên — 2026-10-31

Phần còn lại của Giai đoạn 4 trong `docs/32_NETSUPPORT_V11_REBUILD_PLAN.md`.
Khoá phòng / xác thực Teacher (v11 Security key [M287]) đụng tới mọi kênh
mạng (control, tools, thumbnail, media) nên để thành đợt riêng. Student chạy
nền có tự khởi động lại đã có sẵn ở `ClassroomGuardService` (docs/21).

## Bài học (Lesson details [M62], Lesson bar [M44])

- Teacher nhập: tên lớp/môn, giảng viên, mục tiêu, thời lượng (phút). Có thể
  kết thúc bài học bất kỳ lúc nào.
- Teacher Console: thanh bài học phía dưới (tên, mục tiêu, thời gian còn lại,
  Sửa / Kết thúc), mục **Bài học** trong menu Lớp học.
- Lưu ở Hub (`lesson`), đẩy xuống từng Student bằng gói `lesson` mỗi khi thay
  đổi hoặc khi Student kết nối lại; chỉ gửi cho Student có capability
  `toolbar`.

## Thanh công cụ Student [M258]

- Cửa sổ native mỏng ở mép trên màn hình Student (minifb), luôn nằm trên,
  không lấy focus: lớp · giảng viên · mục tiêu · thời gian còn lại · số sao
  thưởng · nút **Giơ tay** và **Nhắn GV**.
- Chỉ hiện khi đang có bài học; ẩn khi đang chiếu toàn màn hình hoặc bị khoá.

## Thưởng [M261] và Chọn ngẫu nhiên [M43]

- Thưởng: nút toolbar **Thưởng** cộng 1 sao cho máy đang chọn (menu: bớt 1 sao,
  xoá hết sao). Lưu ở Hub `rewards` (theo ID máy, mất khi Teacher khởi động
  lại, như buổi học), hiện badge sao + số trên biểu tượng máy và trên thanh
  công cụ Student.
- Chọn ngẫu nhiên: chọn một máy online trong nhóm đang mở, đánh dấu chọn và
  hiện hộp thoại tên học viên.

## Tin nhắn soạn sẵn [M170]

Liên lạc ▾ → **Tin nhắn mẫu**: gửi nhanh một câu đã lưu; **Quản lý tin nhắn
mẫu…** thêm/xoá. Lưu trong preferences Teacher.

## Kiểm chứng

Unit test Hub (lesson, rewards, gói theo từng Student), widget test Flutter.
Thanh công cụ Student chỉ kiểm tra bằng build (macOS, Windows cross-check),
chưa chạy cùng Teacher thật.
