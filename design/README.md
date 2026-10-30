# Classroom — bộ ảnh giao diện

Ngày: 2026-10-30. Đầu vào: [đặc tả](../docs/33_UI_ASSETS.md).
Chủ dự án chọn tên **Classroom**, yêu cầu toàn bộ icon và ảnh nền/banner,
sau đó yêu cầu gom nhóm để tiết kiệm hạn mức tạo ảnh mỗi ngày.

## Kết quả

- 233 tài nguyên có tên riêng: 218 icon master 512×512 và 15 ảnh/logo/banner.
- 11 sheet theo nhóm, một lần sửa sheet sơ đồ phòng học để đủ 6 dãy bàn;
  tái sử dụng 8 ảnh riêng đã tạo trước khi đổi sang phương án gom nhóm.
- Dùng **imagegen tích hợp**. Không dùng API/CLI dự phòng.
- 1.015 file xuất đã kiểm tra: 1.004 PNG, 8 ICO, 1 ICNS, 2 BMP 24-bit.
  Số này bao gồm master và các kích thước/biến thể tái sử dụng.
- [Trang xem trước](asset-preview.html), [ảnh xem trước theo nhóm](previews/),
  [báo cáo file/kích thước/nguồn](imagegen/export-report.json).

## Vị trí file

| Nội dung | Thư mục |
|---|---|
| Icon master 512×512 | `design/icons-master/` |
| Master ảnh, logo ngang, banner | `design/artwork-master/` |
| Sheet gốc và ảnh đã cắt | `design/imagegen/sheets/`, `design/imagegen/cut/` |
| Teacher PNG | `apps/classroom_console/assets/` |
| Student PNG và tray ICO | `apps/classroom/assets/student/` |
| App ICO, banner/dialog BMP 24-bit | `packaging/windows/` |
| Teacher ICNS, PNG đa cỡ, nền DMG | `packaging/macos/` |

Teacher: file 1x ở thư mục nhóm, 2x ở `2.0x/`.
Icon nhiều cỡ có cỡ cơ sở ở thư mục nhóm và các cỡ bổ sung ở
`sizes/<cỡ>/`, mỗi cỡ có `2.0x/`.
Student Toolbar: `24×24`, `1.5x/36×36`, `2.0x/48×48`.
Tray: ICO 16/20/24/32 và PNG các mức DPI.
Màn hình Student: mặc định 1920×1080, bản nhỏ ở `1366x768/`.
Logo ngang: 600×180 và 1200×360; logo mark: 128/256/512.
PNG app đa cỡ nằm ở `packaging/macos/png/<cỡ>/`.

Các hình toolbar dùng lại cho menu và Tutor Toolbar đã có bản xuất đúng cỡ.
Trạng thái disabled, hover, selected và blank đen không tạo ảnh riêng theo đặc tả.

## Nguồn và giới hạn chất lượng

Giữ nguyên toàn bộ ảnh/sheet gốc. [Prompt đã dùng](imagegen/prompts.json) và
[sơ đồ ô/tên file](imagegen/sheets.json) đủ để truy nguyên mỗi tài nguyên.

Công cụ trả sheet icon khoảng 1254×1254 hoặc 1374×1145, thấp hơn canvas yêu cầu.
Ô icon gốc thường khoảng 180–420 px; master 512×512 được phóng từ các ô này.
Ảnh nền 1080p, sơ đồ 3200×2000 và logo ngang 1200×360 cũng là **bản xuất phóng lớn**,
không phải chi tiết nguyên bản ở độ phân giải đó. Các cỡ icon giao diện thông dụng
16–64 px phù hợp với kích thước nguồn; artwork lớn có thể mềm khi xem sát.

Đã cắt theo ranh giới thực tế, loại mảnh nhiễu alpha rời, giữ antialiasing,
chuẩn hoá lề khoảng 7,5% và chuyển mode bar thành trắng đơn sắc.
Đã xem các sheet, kiểm tra bản xem trước ở cỡ nhỏ trên nền sáng/tối,
kiểm tra không có hình đáng kể chạm mép cắt, đủ tên file và đúng kích thước,
ICO đủ frame, BMP đúng 24-bit.
Đây là kiểm tra tài nguyên; chưa kiểm chứng trong ứng dụng đang chạy.

Hai ký hiệu chức năng trong đặc tả có chữ (dấu ? và chữ i) được giữ;
logo có đúng tên Classroom. `draw_text` dùng caret và nét trừu tượng,
`print_page_limit` dùng chấm đếm để tránh chữ/số cố định.

## Xuất lại

Script `design/imagegen/export_assets.py` cần Pillow và NumPy.
Chạy từ bất kỳ thư mục nào:

```sh
python3 design/imagegen/export_assets.py
```

Script đọc ảnh đã lưu, không gọi dịch vụ tạo ảnh và không tiêu tốn hạn mức imagegen.
Nó ghi lại các file xuất, contact sheet, preview HTML và báo cáo kiểm tra.

## Tích hợp tiếp theo

Chưa thay icon trong source Flutter/Rust, chưa khai báo các thư mục mới vào
asset bundle, chưa build/ký/deploy Teacher/Student.
Khi triển khai vỏ UI mới, ánh xạ qua lớp AppIcons theo tên file trong manifest,
khai báo thư mục tài nguyên tương ứng, rồi kiểm tra DPI trên Windows/macOS.

