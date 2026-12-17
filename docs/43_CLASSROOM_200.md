# Kế hoạch vận hành lớp 200 máy

Một Teacher, 200 Student Windows x64, LAN dây. Ưu tiên danh sách máy, lệnh
điều khiển và ảnh giám sát. Giả định "frame gửi về" là thumbnail Student →
Teacher. Không thêm tính năng. Chiếu Teacher → lớp là bài thử riêng khi cần.
Đây là đề xuất, chưa đo ở 200 máy và không thay nghiệm thu [1080p/40](06_PERFORMANCE_ACCEPTANCE.md).

## 1. Giảm số lần yêu cầu ảnh tại Teacher

Trong apps/classroom/src/monitoring.rs, mở rộng interval của ThumbnailBudget
theo số Student online duy nhất toàn phòng, kể cả máy ngoài trang. Khi thiếu
số liệu dùng số peer giám sát đang kết nối. Giữ chu kỳ do người dùng đặt nếu
chậm hơn. Bảng là thời gian tối thiểu giữa hai yêu cầu cùng máy.

| Máy online | Đang hiện | Ngoài vùng nhìn | Tổng ảnh/s nếu hiện hết, mặc định 2 s |
|---|---:|---:|---:|
| 1–40 | theo cấu hình | 15 s | ≤20 |
| 41–80 | 4 s | 15 s | ≤20 |
| 81–120 | 6 s | 20 s | ≤20 |
| 121–160 | 8 s | 25 s | ≤20 |
| 161–200 | 10 s | 30 s | ≤20 |

- Chọn chu kỳ lớn nhất giữa cấu hình, bảng và số máy × byte JPEG trung bình
  × 8 / budget_kbps (ms, bỏ thành phần này khi budget bằng 0). Giữ quy tắc
  tắt HiDPI trên 40 máy. Tăng chu kỳ ngay, chỉ giảm khi sĩ số ổn định 30 s.
- Giãn lịch theo ID và phân phối lượt yêu cầu đều theo thời gian, kể cả lúc
  vào lớp hoặc đổi trang đồng loạt. Ưu tiên máy vừa hiện, bỏ lượt quá hạn,
  tối đa một yêu cầu đang chờ mỗi máy. Giảm ngay từ khâu chụp, tránh gửi rồi bỏ.
  Giữ trường interval_ms trong giới hạn giao thức 1–10 s, Teacher tự chờ
  giữa các lần hỏi. Kiểm tra timeout khi chờ 30 s. Lệnh và heartbeat độc lập.
- 200 máy × 29 KB × 8 / 10 s ≈ 4,64 Mbps JPEG. Nếu 40 máy hiện và 160 ẩn
  thì khoảng 2,17 Mbps. Đây là ước lượng theo [mẫu cũ](39_BANDWIDTH_150_PCS.md),
  chưa tính overhead. Nếu chu kỳ cần vượt trần 30 s để giữ ngân sách 10 Mbps,
  giảm kích thước/chất lượng JPEG và đo lại, không tích hàng đợi ảnh.

## 2. Gỡ giới hạn kết nối trước khi chạy cả lớp

1. Tái hiện ở 63/64/65 máy. Listener monitoring.rs giới hạn MAX_PEERS = 64
   và tạo một thread mỗi peer. Kiểm tra riêng số máy online và số máy trả ảnh.
   Rà giới hạn roster, hàng đợi sự kiện, socket và thời gian cập nhật lưới.
2. Thử trần 256 kết nối giám sát có giới hạn, dọn phiên trùng theo ID, đo
   thread, RAM, CPU, handle và thời gian chờ khóa. Nếu quá tải, tách I/O chờ
   khỏi nhóm worker giải mã JPEG có giới hạn. Không tăng hàng đợi video.
3. Kiểm thử các biên sĩ số, máy rời/vào lại, ảnh lớn, đổi trang và thao tác
   trên một máy đang chờ ảnh. So sánh cùng workload trước/sau ở 40 và 64 máy.

## 3. Khi cần chiếu cả lớp

Thử 720p20 trước (3 Mbps), sau đó 480p12 (đề xuất 1 Mbps, kiểm tra giới hạn
encoder và độ rõ chữ). Giữ một encoder. Với 200 unicast tương ứng 600 và
200 Mbps payload, đều vượt cổng 100 Mbps. Đo tốc độ cổng Teacher và từng
uplink. Dùng unicast làm đối chứng trên gigabit. Thử riêng đường Show multicast
đã có trong media_session.rs trên cùng VLAN, xác minh IGMP snooping, querier,
Windows join và lưu lượng từng switch. Không đổi mặc định Phase 1.
Với F máy fallback unicast, dự toán (1 + F) × bitrate khi còn nhóm multicast,
cộng NACK, IDR và overhead. Thử chặn multicast trên một nhánh, ngừng tăng tải
nếu vượt 70% đường truyền liên tục. Giảm FPS ảnh gửi về không giải quyết
nghẽn chiều chiếu đi.

Đo nhận UDP không decode rồi bật decode cùng nội dung ở 1/5/10/20/40 trước
khi mở rộng. Ghi loss, backlog, NACK/cache miss, recovery, decode/render FPS
và độ trễ quang học p95 theo tài liệu 06. Xác nhận chữ đọc được khi cuộn.

## 4. Điều kiện đề xuất để triển khai

Chạy 40 → 64 → 65 → 100 → 150 → 200, mỗi mức 10 phút, mức cuối 60 phút
trên máy thật. Thử đăng nhập đồng loạt, rút nối lại một switch và 10% máy
chậm. Đo riêng giai đoạn lỗi và thời gian phục hồi. Lưu log theo ID và switch.

- Khi ổn định, 200/200 máy online và có ảnh, không reconnect lặp. p95 tuổi
  ảnh từng máy ≤ 1,5 lần chu kỳ hiệu dụng. Không máy nào mất ảnh quá 3 chu kỳ.
- p95 phản hồi lệnh kiểm tra trạng thái ≤ 1 s. JPEG trung bình mỗi phút
  ≤ 10 Mbps. Không tăng liên tục RAM, handle hoặc số tác vụ chờ.
- Nếu trượt, dừng ở mức gần nhất đạt, lưu chẩn đoán và thử lại đúng mức lỗi.
  Báo cáo riêng giám sát và chiếu, không suy rộng từ máy giả lập.
