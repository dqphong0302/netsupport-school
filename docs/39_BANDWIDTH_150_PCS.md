# Băng thông cho phòng 150 máy trên mạng 100 Mbps — 2026-10-31

Câu hỏi của chủ dự án: 150 máy, mạng 100 Mbps có chạy được không, cần tối ưu
gì.

## Trả lời ngắn

**Với thiết kế hiện tại: không.** Chiếu màn hình đang gửi unicast, mỗi học
viên một bản riêng, nên băng thông tăng tuyến tính theo số máy và vượt xa cổng
100 Mbps của máy giảng viên.

**Sau khi tối ưu (multicast cho chiếu + ngân sách thumbnail): được.** Ước
tính tổng tải trên cổng giảng viên khoảng 15–20 Mbps, với điều kiện mạng là
mạng dây cùng một VLAN/subnet và switch cho multicast đi qua (xem điều kiện).

## Số liệu hiện tại

### Chiếu màn hình (Teacher → học viên), unicast

| Chế độ | Bitrate / máy | 40 máy | 150 máy |
|---|---|---|---|
| Bình thường (1080p30) | 6 Mbps | 240 Mbps | **900 Mbps** |
| Tiết kiệm (720p20) | 3 Mbps | 120 Mbps | **450 Mbps** |
| Tối thiểu (540p12) | 1,2 Mbps | 48 Mbps | **180 Mbps** |
| Giới hạn tổng 75 Mbps | 0,5 Mbps | — | 640×360 @10 fps, chữ không đọc được |

Chưa tính sóng keyframe (2–3× bitrate trung bình) và gói sửa lỗi (NACK).

### Thumbnail (học viên → Teacher)

Đo trên ảnh chụp màn hình nhiều chữ (JPEG như cấu hình hiện tại):

| Cỡ thumbnail | Kích thước | Chu kỳ | / máy | 150 máy |
|---|---|---|---|---|
| 960×540 q85 (Teacher màn Retina) | 97 KB | 2 s | 0,39 Mbps | **58 Mbps** |
| 480×270 q85 (mặc định) | 29 KB | 2 s | 0,12 Mbps | **17 Mbps** |
| 360×203 q60 (tiết kiệm) | 9 KB | 4 s | 0,02 Mbps | 2,7 Mbps |

Hiện mọi máy đều gửi thumbnail liên tục, kể cả khi giảng viên đang ở chế độ
biểu tượng hoặc máy đó không hiện trên màn hình.

### Các luồng khác

- Observe/Control một máy: 5–15 Mbps, một máy mỗi lúc: chấp nhận được.
- Điều khiển, heartbeat, hoạt động, giơ tay, chat: dưới 1 Mbps cho 150 máy.
- **Gửi tệp / cập nhật Student**: mỗi máy một bản. Tệp 50 MB × 150 máy =
  7,5 GB ≈ 10–12 phút ở 100 Mbps; bản cập nhật Student 22 MB × 150 ≈ 5 phút.

## Kế hoạch tối ưu

### B1 — Chiếu bằng multicast (quan trọng nhất)

Mục O5 trong `docs/17_BROADCAST_OPTIMIZATION_PLAN.md`, bỏ cờ cấm
`phase1.multicast`.

- Teacher gửi **một** luồng RTP tới một địa chỉ multicast của phòng
  (239.255.x.y, TTL 1, chỉ trong subnet). 150 máy tốn như 1 máy: 2–6 Mbps.
- Học viên join nhóm multicast; gói mất vẫn sửa bằng NACK như hiện tại nhưng
  gửi lại **unicast** cho đúng máy xin; nhiều máy cùng xin một gói thì gửi lại
  multicast một lần.
- Gộp yêu cầu keyframe (đã có `keyframe_gate`) để 150 máy không gây bão IDR.
- Tự động: máy nào không nhận được multicast trong 3 giây (switch chặn, Wi-Fi)
  thì Teacher chuyển riêng máy đó sang unicast; bảng chẩn đoán hiện số máy
  multicast / unicast.
- Có thể thêm FEC XOR nhẹ (5–10 %) để giảm NACK khi mạng hay rơi gói.

### B2 — Ngân sách thumbnail

- Teacher đặt **tổng ngân sách** thumbnail (mặc định 10 % tốc độ cổng, tức
  10 Mbps trên mạng 100 Mbps) và tự tính chu kỳ cho từng máy:
  150 máy × 29 KB ⇒ khoảng 3,5 s/ảnh thay vì 2 s.
- Chỉ xin thumbnail của máy **đang hiện** trong lưới Giám sát; máy ngoài
  vùng nhìn, chế độ biểu tượng, Scan: chu kỳ chậm (15–30 s) hoặc theo yêu cầu
  khi rê chuột.
- Tắt thumbnail 960×540 (Retina) khi lớp trên 40 máy.

### B3 — Tự chọn cấu hình theo tốc độ mạng

- Đọc tốc độ cổng mạng của Teacher (đã có trong `platform::discover_adapters`).
  Cổng ≤ 100 Mbps: mặc định chế độ Tiết kiệm cho unicast, giới hạn tổng băng
  thông, cảnh báo khi số máy × bitrate vượt cổng.
- Cửa sổ Cài đặt hiện ước tính tải: chiếu, thumbnail, tổng / tốc độ cổng.

### B4 — Gửi tệp và cập nhật cho nhiều máy

- Giới hạn số máy nhận đồng thời (ví dụ 10) để tệp đến lần lượt, không làm
  nghẽn chiếu và thumbnail; hiện thời gian ước tính.
- Về sau: gửi tệp bằng multicast (một bản cho cả phòng) nếu cần.

### B5 — Đo nghiệm thu

Thêm vào `docs/06_PERFORMANCE_ACCEPTANCE.md` bậc 150 máy: đo trên cổng
Teacher (tổng Mbps, gói/s), tỉ lệ máy nhận multicast, độ trễ, NACK, thời gian
phục hồi keyframe; chạy cả trên switch có và không có IGMP snooping.

## Điều kiện mạng

- **Mạng dây**, Teacher và 150 học viên trong **cùng VLAN / subnet** (/24 tối
  đa 254 máy là đủ). Multicast TTL 1 không qua router.
- Switch quản lý được: bật **IGMP snooping** (và một IGMP querier trong VLAN)
  để luồng chỉ tới máy cần. Switch không quản lý: multicast bị phát ra mọi
  cổng như broadcast; với 2–6 Mbps trên cổng 100 Mbps vẫn chấp nhận được.
- 150 máy thường nối qua nhiều switch: đường uplink giữa các switch chỉ mang
  một bản luồng chiếu, nên 100 Mbps là đủ; thumbnail gom về switch của
  Teacher cũng nằm trong ngân sách B2.
- **Wi-Fi không phù hợp** cho multicast (phát ở tốc độ thấp nhất); máy Wi-Fi
  tự rơi về unicast theo B1.

## Ước tính sau tối ưu (150 máy, 100 Mbps)

| Luồng | Trước | Sau |
|---|---|---|
| Chiếu màn hình 1080p | 900 Mbps | 3–6 Mbps (+ sửa lỗi) |
| Thumbnail | 17–58 Mbps | ≤ 10 Mbps |
| Điều khiển, chat, … | < 1 Mbps | < 1 Mbps |
| **Tổng trên cổng Teacher** | **> 900 Mbps** | **≈ 15–20 Mbps** |

Những con số "sau" là ước tính, cần đo trên phòng máy thật (B5).

## Trạng thái — 2026-10-31

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| B1 multicast cho chiếu | Đã làm, chưa thử trên phòng máy | `multicast.rs`; `network.multicast_show` (mặc định bật); nhóm `239.255.<o3>.<o4>` của IP Teacher, TTL 1; `HelloStudent.multicast` (tag 7), `StartPresentation.multicast_group` (tag 10); máy không có tiến triển 3 s khi đã gửi ≥ 10 gói multicast thì chuyển unicast và xin IDR; con trỏ chuột cũng đi multicast; NACK vẫn unicast |
| B2 ngân sách thumbnail | Đã làm | `monitoring.budget_kbps` (mặc định 10 000); chu kỳ = max(cấu hình, số máy × JPEG trung bình × 8 / ngân sách); máy không hiện trên màn hình Teacher: 15 s; > 40 máy: tắt thumbnail Retina |
| B3, B4, B5 | Chưa làm | |

Đã kiểm chứng trên máy dev: join + nhận multicast loopback, fan-out thật gửi
10 gói **một lần** và 3 socket học viên cùng nhận đủ 10 gói; logic chuyển
unicast và tính chu kỳ thumbnail có unit test; Flutter báo đúng các máy đang
hiện. Chưa kiểm chứng: switch thật (có/không IGMP snooping), Windows Student
join multicast, 150 máy.

Còn unicast: chiếu màn hình của một học viên cho cả lớp (relay qua Teacher)
và đường CLI `Classroom --role teacher`.
