# Đợt code 5: Bảng trắng và vẽ chú thích — 2026-10-31

Phần "Trình chiếu mở rộng" (Giai đoạn 5) của
`docs/32_NETSUPPORT_V11_REBUILD_PLAN.md`.

## Làm trong đợt này

| v11 | Thiết kế |
|---|---|
| Interactive Whiteboard [M137] | Cửa sổ bảng trắng toàn màn hình trên máy Teacher. Khi đang chiếu, học viên thấy bảng qua luồng chiếu hiện có |
| Annotate [M140] | Cửa sổ trong suốt, luôn nằm trên, phủ toàn màn hình Teacher; giáo viên vẽ chú thích lên bất kỳ nội dung nào đang chiếu |
| Annotate toolbar [M141] | Bút, bút dạ quang, đường thẳng, mũi tên, chữ nhật, ellipse, chữ, tẩy (xoá nét), xoá hết, hoàn tác, 8 màu, 3 độ dày |

Thiết kế chung:

- Một thành phần vẽ dùng chung (`lib/draw/`): mô hình nét vẽ, hoàn tác, vẽ bằng
  `CustomPainter`, thanh công cụ dùng icon trong `assets/modes/whiteboard/`.
- Cửa sổ con mở theo đúng cách các cửa sổ Observe/Hardware: Flutter gửi lệnh
  `draw_window` (`mode`: `whiteboard` | `annotate`), Rust Teacher Agent khởi
  chạy tiến trình console với `--draw-mode`, nhấn lại thì đưa cửa sổ đang mở
  lên trước, Teacher thoát thì đóng theo.
- Không cần thay đổi Student hay giao thức: nét vẽ nằm trên màn hình Teacher và
  đi theo luồng chiếu H.264 (capture một lần, encode một lần).

## Không làm (và lý do)

- Âm thanh (Announce, âm thanh khi Show/View): `AGENTS.md` đặt audio ngoài
  phạm vi hiện tại.
- Show Video / Show Replay: phát video hoặc bản ghi lên máy Teacher rồi chiếu
  đã dùng được bằng trình phát sẵn có; một trình phát riêng chưa đáng làm khi
  chưa có audio.
- Show Application (chỉ chiếu một cửa sổ) và Show Leader: cần cắt khung hình
  theo cửa sổ trong pipeline capture, để đợt sau.

## Kiểm chứng

Unit/widget test cho mô hình nét vẽ, công cụ và nút mở cửa sổ; build macOS và
mở thử cửa sổ bảng trắng / chú thích để xem hiển thị.
