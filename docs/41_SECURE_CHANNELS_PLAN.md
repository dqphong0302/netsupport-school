# Mã hoá hai đầu Teacher ↔ Student — đặc tả và kế hoạch

Trạng thái: **đã implement toàn bộ kênh** (2026-11-02), chưa đo trên dây.
Bật bằng `[security] mode = "required"` và một `room_key` 32 byte; Student nhận
khoá qua `classroom-bootstrap.toml`.

Đã phủ: media Teacher↔Student (kể cả presenter/relay), **kênh con trỏ**,
control (kèm feedback và NACK/keyframe vì đi trên control), monitoring, tools
(ToolPacket + khối dữ liệu file). `PROTOCOL_VERSION` = 9, `HelloStudent` có cờ
`secure`; `mode = required` từ chối Student không có khoá. Settings có dòng
trạng thái mode (chỉ đọc).

Còn hở: công cụ CLI `observation::receive` không giải mã (đường dev), và
Settings chưa cho bật/đổi khoá trong UI (phải sửa cấu hình + khởi động lại).
Mục tiêu: phần mềm khác bắt gói trên LAN không đọc được nội dung lớp học.

## 1. Mô hình mối đe doạ

Chặn được:

- Máy khác trong cùng LAN bắt gói thụ động (wiretap, mirror port, ARP spoof
  trên unicast).
- Đọc/sửa nội dung trên đường truyền: màn hình, file, clipboard, chat,
  hostname, lệnh điều khiển.

**Không** chặn được (phải nói rõ với người dùng):

- Máy Student đã bị chiếm quyền: nó phải giải mã để hiển thị.
- Phần mềm quay/chụp màn hình chạy trên chính máy Student hoặc Teacher
  (ví dụ NetSupport, Snagit) — đó là capture ở mức OS, không phải đọc gói.
- Kẻ tấn công có khoá phòng (ví dụ tải được ZIP Student).

## 2. Hiện trạng

| Kênh | Cổng | Định dạng | Điểm vào |
|---|---|---|---|
| Control | 47800 TCP | `Envelope` protobuf | `crates/control-transport/src/lib.rs` `write_envelope`/`read_envelope` |
| Monitoring | 47801 TCP | `Envelope` + JPEG | `apps/classroom/src/monitoring.rs` `send`/`read` |
| Tools | 47802 TCP | `ToolPacket` protobuf | `apps/classroom/src/classroom_tools.rs` `send`/`read` |
| Media | 47810 UDP | RTP/H.264 | `crates/media-transport/src/lib.rs` `RtpPacket::to_bytes`/`parse` |
| Feedback/NACK | 47811 UDP | protobuf | `apps/classroom/src/udp_ingress.rs` |
| Pointer | trong media | RTP | `crates/media-transport/src/pointer.rs` |
| Remote terminal | riêng | TLS 1.3 + pinning | `apps/classroom/src/remote_terminal/trust.rs` |

Ngoài terminal, mọi kênh đang là **plaintext**. `phase1.security_hardening`
tồn tại nhưng bị `validate()` từ chối (`crates/classroom-config/src/lib.rs:906`).

## 3. Thiết kế

Chọn **AEAD đối xứng với khoá phòng**, không dùng PKI/TLS cho media.

- Thuật toán: AES-256-GCM qua `ring` (đã có trong `Cargo.lock` 0.17.14, có
  AES-NI trên x86-64).
- Khoá: 32 byte ngẫu nhiên do Teacher sinh, lưu trong profile/database.
- Mỗi bản ghi: `nonce(12) || ciphertext || tag(16)`, nonce ngẫu nhiên 96-bit.
  Gói tin tự chứa, không cần handshake, không cần đồng bộ bộ đếm giữa hai đầu,
  không có rủi ro tái sử dụng nonce khi restart.
- Chống replay: 4 byte counter nằm trong plaintext; bên nhận bỏ qua counter
  không tăng (TCP). Với UDP media, packet trùng bị loại bởi RTP sequence như
  hiện tại; retransmit NACK gửi lại **đúng ciphertext cũ**, không mã hoá lại.
- Miền khoá riêng theo kênh để một nonce không bao giờ lặp giữa hai kênh:
  `key_channel = HKDF-SHA256(room_key, "classroom/<channel>")` với channel ∈
  {control, monitor, tools, media, feedback, pointer}.

### 3.1 Media (quan trọng nhất)

- Chỉ mã hoá **payload**; giữ nguyên 12 byte RTP header (và 20 byte timing
  extension) để NACK, jitter, depacketize và fan-out không đổi.
- Overhead: 12 + 16 = 28 byte/gói. Giảm `MAX_RTP_PAYLOAD_BYTES` 1188 → 1160 để
  datagram vẫn ≤ 1200 byte.
- Mã hoá **một lần** trong `packetize`, trước fan-out — đúng bất biến "encode
  một lần, packetize một lần".
- Multicast dùng chung khoá phòng: một ciphertext cho cả lớp.

### 3.2 TCP (control, monitoring, tools)

- Mã hoá toàn bộ body sau tiền tố độ dài 4 byte: `len = 12 + sealed`.
- Counter 4 byte đầu plaintext, tăng dần mỗi frame; bên nhận từ chối frame
  không tăng (chống replay lệnh/file).
- Giới hạn frame hiện có (`MAX_CONTROL_FRAME_BYTES`, `MAX_PACKET`,
  `MAX_MONITOR_FRAME`) tăng thêm 28 byte.

### 3.3 Feedback / pointer

- Dùng cùng wrapper; pointer nằm trong RTP nên theo đường media.

### 3.4 Bắt tay và tương thích

- `PROTOCOL_VERSION` 8 → 9.
- `HelloStudent` thêm `secure: bool`. Teacher ở `mode = "required"` từ chối
  hello không có `secure`, trả lỗi rõ ràng thay vì im lặng.
- `classroom-bootstrap.toml` thêm `room_key = "<base64 32 byte>"`.
- CLI: `--room-key <base64>`, hoặc `--room-key-file`.
- `[security] mode = "off" | "prefer" | "required"` (mặc định `off` khi phát
  hành để không phá các máy còn build cũ; bật `required` sau khi đã cập nhật).

## 4. Quản lý khoá và triển khai

1. Teacher sinh khoá lần đầu, lưu cạnh profile; hiện fingerprint 8 ký tự trong
   Settings để đối chiếu giữa Teacher và Student.
2. ZIP Student do Teacher phát hành mang `room_key` của phòng đó.
3. Cập nhật Teacher + toàn bộ Student cùng lúc; máy cũ sẽ không kết nối được
   khi `mode = "required"`.
4. Đổi khoá = phát hành ZIP mới, cập nhật Student, rồi chuyển Teacher sang khoá
   mới (không hỗ trợ hai khoá song song ở giai đoạn đầu).

## 5. Thay đổi theo file (dự kiến)

| File | Việc |
|---|---|
| `crates/classroom-crypto/` (mới) | khoá, HKDF theo kênh, `seal`/`open`, counter, test vector |
| `crates/media-transport/src/lib.rs` | mã hoá payload trong `packetize`, giải mã trong ingress; `MAX_RTP_PAYLOAD_BYTES` |
| `crates/control-transport/src/lib.rs` | `write_envelope`/`read_envelope` |
| `apps/classroom/src/monitoring.rs` | `send`/`read` |
| `apps/classroom/src/classroom_tools.rs` | `send`/`read` |
| `apps/classroom/src/udp_ingress.rs` | mở gói feedback trước khi parse |
| `apps/classroom/src/student_bootstrap.rs` | `room_key` trong bootstrap |
| `crates/protocol/src/lib.rs` | version 9, `secure` trong hello |
| `crates/classroom-config/src/lib.rs` | `[security]`, bỏ chặn `security_hardening` |
| `apps/classroom_console/lib/settings.dart` | mục Bảo mật: mode + fingerprint |
| `docs/05_NETWORK_PROTOCOL_SPEC.md` | ghi định dạng gói đã mã hoá |

## 6. Test và nghiệm thu

- Unit: seal/open round-trip, sai khoá → lỗi, sửa 1 bit ciphertext → lỗi,
  replay counter → bị từ chối, nonce không lặp trong 1 triệu bản ghi.
- Tích hợp: Teacher secure + Student secure (Show, monitoring, file, lock);
  Teacher secure + Student cũ → từ chối kèm thông báo.
- Hiệu năng: so sánh trước/sau trên cùng nội dung — encode latency p95, CPU
  Teacher, bitrate tăng (kỳ vọng ≤ 2.5%), decode/render fps, loss.
- Multicast: 1 luồng mã hoá, nhiều máy giải mã được.

## 7. Phương án bị loại

- **TLS cho TCP**: cần cert, pinning, handshake, và không dùng được cho UDP
  fan-out; nhiều mã hơn, thêm RTT. Chỉ terminal cần TLS vì có phiên tương tác
  dài và cần xác thực hai chiều.
- **SRTP/DTLS-SRTP**: đúng chuẩn nhưng kéo theo DTLS handshake cho từng máy,
  không phù hợp mục tiêu "gói tin tự chứa, không handshake" ở đây.
- **Mã hoá cả RTP header**: làm mất khả năng NACK/seq/jitter hiện có.

## 8. Rủi ro

- Đụng hot path media: phải đo lại sau khi implement, không được giả định.
- Nếu triển khai nửa vời (chỉ media) thì file/clipboard vẫn lộ — phải nói rõ
  phạm vi đã bật.
- Khoá nằm trong ZIP: ai có ZIP là có khoá. Chấp nhận cho phòng lab; nếu cần
  chặt hơn phải enroll từng máy.
- Quên đổi `mode` sau khi cập nhật Student sẽ khiến lớp không kết nối — cần
  thông báo lỗi rõ và ghi trong Settings.

## 9. Cần chủ dự án chốt

1. Phạm vi: toàn bộ kênh (khuyến nghị) hay chỉ media.
2. `mode` mặc định khi phát hành: `off` (an toàn để roll-out) hay `required`
   (bảo vệ ngay, buộc cập nhật mọi máy).
3. Có cần hiển thị fingerprint khoá trong Settings không.
