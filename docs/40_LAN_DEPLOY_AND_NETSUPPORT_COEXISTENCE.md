# Kết nối Teacher ↔ Student qua LAN và chạy song song NetSupport — 2026-11-02

Tài liệu bàn giao để tiếp tục ở nhà. Ghi lại: hiện trạng mạng đã quét, mô hình
kết nối, cách cài Student lên máy trạm, cách chạy song song với NetSupport, số
đo kiểm tra, giới hạn dung lượng và các việc còn lại.

## 0. Phạm vi và quyết định

Chủ dự án chọn hướng **chạy song song**: giữ nguyên NetSupport trên các máy
trong phòng, cài thêm Student của Classroom, Teacher của Classroom điều khiển
bằng giao thức của chính nó.

**Không** làm interop giao thức NetSupport. Lý do: giao thức riêng, có mã hoá,
không có spec công khai; phải reverse-engineer và phá mã hoá, dễ vỡ theo phiên
bản và có rủi ro pháp lý. Nếu sau này chủ dự án đổi ý, phải ghi bằng chứng và
phương án vào `checkpoints/PROGRESS.md` trước khi implement (theo `AGENTS.md`).

## 1. Hiện trạng LAN đã kiểm (2026-11-02)

Mac Teacher: `en0`, `192.168.9.4/24`, gateway `192.168.9.254`, Wi-Fi.
Không phải mạng dây, không phải dải `10.0.55.x` trong tài liệu gốc.

Quét toàn bộ `/24` (fping + TCP connect + NetBIOS node status + handshake 5405):

| IP | NetBIOS | Windows (445) | NetSupport (5405) |
|---|---|---|---|
| `192.168.9.105` | `M1-GV` (giáo viên) | có | **có** |
| `192.168.9.108` | `M1-065` | có | **có** |
| `192.168.9.2` | `DESKTOP-7F5DARC` | có | không |
| `192.168.9.252` | `IN-RJLTK1DUCGO` | có | không |

14 IP còn lại trả lời ping nhưng không phải Windows (AP/camera/thiết bị mạng).

Cách xác nhận NetSupport không chỉ dựa vào cổng: mở TCP `5405`, dịch vụ trả
handshake nhị phân chứa tên máy (`PM1-GV`, `PM1-065`) — đúng kiểu NetSupport
Student/Tutor service. Cổng phụ `5040` cũng chỉ mở trên hai máy này.

## 2. Mô hình kết nối

### 2.1 Cổng và giao thức

| Thành phần | Cổng | Giao thức |
|---|---|---|
| Teacher control (roster, handshake, lệnh) | `47800` TCP | protobuf, length-prefixed |
| Teacher monitoring (thumbnail) | `47801` TCP | khung riêng |
| Teacher tools (file, chat, clipboard, terminal…) | `47802` TCP | protobuf |
| Media Teacher → Student (RTP/H.264) | `47810` UDP | RTP, unicast fan-out (multicast là tuỳ chọn) |
| Feedback/NACK Student → Teacher | `47811` UDP | báo cáo + yêu cầu sửa |
| Share ZIP Student (chỉ khi bật) | `8080` TCP (mặc định trong code; UI cho đổi) | HTTP tải file |
| NetSupport (không đụng tới) | `5405`, `5040`, `5421`, `443` | riêng của NetSupport |

Không có cổng nào trùng giữa hai hệ thống. Đây là cơ sở để chạy song song.

### 2.2 Luồng bắt tay

1. Student đọc `classroom-bootstrap.toml` (hoặc `--teacher-ip`), kết nối TCP
   `teacher_ip:47800`, gửi hello kèm hostname/IP/phiên bản.
2. Teacher thêm vào roster, trả danh sách lớp và cấu hình phiên.
3. Student mở socket UDP tới `47810`, gửi feedback tới `47811`.
4. Teacher bật monitoring: Student chụp màn hình theo chu kỳ, gửi JPEG về
   `47801`.
5. Khi Teacher `share_class`: Teacher capture 1 lần, encode 1 lần, packetize 1
   lần rồi fan-out cho từng Student đã đăng ký. Student depacketize → decode →
   render toàn màn hình.

### 2.3 File cấu hình bootstrap

`classroom-bootstrap.toml`, đặt **cạnh** `ClassroomStudent.exe`:

```toml
teacher_ip = "192.168.9.4"
control_port = 47800
connection_popup = false
```

File này do Teacher sinh ra cho từng lượt tải, nên IP luôn khớp địa chỉ mà máy
trạm thực sự kết nối tới. Không chứa token, identity hay log của Teacher.
Profile/device ID của Student được tạo tại dữ liệu user theo khoá phòng
(IP/port), không nằm trong ZIP.

## 3. Triển khai Student lần đầu (đường chính thức)

Trên Teacher:

1. Mở `Classroom Console.app`.
2. **Settings → Student setup → Share bundled Student app**, cổng `8080`.
3. Kiểm tra Teacher báo `phase: sharing` và có URL.

Trên từng máy trạm Windows:

1. Mở Chrome → `http://<IP-Teacher>:8080/`.
2. **Extract All** ra thư mục local ghi được (không chạy trực tiếp trong ZIP,
   không chạy từ UNC share).
3. Giữ `classroom-bootstrap.toml` cạnh `ClassroomStudent.exe`.
4. Chạy `ClassroomStudent.exe`. Chạy **elevated một lần** để Guard service tự
   cài (`ClassroomGuardService.exe` nằm trong ZIP).

ZIP gồm: `ClassroomStudent.exe`, `ClassroomGuardService.exe`,
`classroom-bootstrap.toml`, `README.txt`. Không cần Internet, không cần nhập IP
Teacher.

## 4. Chạy Student thủ công (không dùng ZIP share)

```powershell
ClassroomStudent.exe --teacher-ip 192.168.9.4 --control-port 47800
```

Các cờ khác: `--config <file>`, `--launch-profile <file>`. Cờ CLI override
bootstrap và profile đã lưu.

## 5. Build Teacher + Student (cùng một revision)

Luật của chủ dự án: mỗi lần build phải build lại **cả** Teacher và Student và
đóng gói Student tươi vào Teacher.

macOS (máy dev hiện tại — script mặc định trỏ Flutter của `mvmanh`, phải
override):

```sh
FLUTTER_BIN=/Users/phongdang/development/flutter/bin/flutter \
CLASSROOM_MAC_SIGN_MODE=adhoc \
CLASSROOM_BUILD_LABEL="parallel-ns-$(date +%Y%m%d-%H%M%S)" \
  bash scripts/build-flutter-macos.sh
```

Kết quả:

| Đường dẫn | Nội dung |
|---|---|
| `target/Classroom Console.app` | Teacher (macOS), kèm `Resources/student-packages/student-windows-x64.zip` |
| `target/Classroom Student.app` | Student macOS |
| `target/updates/student-windows-x64.zip` | Student Windows x64 + Guard service |
| `target/updates/student-macos-arm64.zip` | Student macOS |
| `target/updates/classroom-student-guard-windows-x64.zip` | bản thư mục để copy tay |

Windows (cần máy Windows, Flutter Windows không cross-build từ macOS):

```powershell
powershell -File scripts/build-flutter-windows.ps1
# -> target/Classroom-Console-Windows-x64
```

Lưu ý: Flutter mới có thể tự sửa `apps/classroom_console/macos/Podfile*` và
`Runner.xcodeproj/*` (nâng deployment target, thêm SwiftPM). Đây là tác dụng phụ
của tool, không thuộc thay đổi tính năng — kiểm tra `git status` và revert nếu
không cần.

### 5.1 Giới hạn truyền tệp (2026-11-02)

Nâng từ 4 GiB lên **5 GiB** để gửi được file 2 GB kèm headroom:

| Nơi áp dụng | Giá trị |
|---|---|
| `tools.max_file_mb` (Settings → Truyền tệp) | mặc định `5120`, phạm vi `1..5120` |
| `MAX_FILE` trong `classroom_tools.rs` | `5 * 1024 * 1024 * 1024` byte |
| Filter nội bộ khi push/pull/collect | `MAX_FILE_MB` (một nguồn duy nhất) |
| Tổng dung lượng một lượt (folder/ZIP) | 32 GiB |
| Số item một lượt | 32 |

Cả Teacher **và** Student phải là build mới: Student cũ chặn ở `MAX_FILE` 4 GiB
khi nhận. Tốc độ mặc định `[transfer] rate_kib_s = 1000` (~1 MB/s) → 2 GB mất
khoảng 35 phút, 5 GB khoảng 87 phút. Muốn nhanh hơn thì tăng `rate_kib_s`
(mặc định không đổi vì phải nhường băng thông cho chiếu màn hình).

## 6. Chạy song song NetSupport — quy tắc

Được phép:

- Cài và chạy đồng thời NetSupport Student và Classroom Student trên cùng máy.
- Đã xác nhận sau khi cài Classroom, cổng `5405` của NetSupport vẫn mở.

Phải tránh:

1. **Không chiếu bằng cả hai hệ thống cùng lúc.** DXGI Desktop Duplication có
   thể bị driver giới hạn một client; hành vi khi NetSupport Tutor cũng capture
   chưa được kiểm.
2. **NetSupport lock / blank screen sẽ vô hiệu Classroom.** Overlay của
   NetSupport che nội dung và có thể chặn input; khi đó đừng kết luận Classroom
   lỗi.
3. **Firewall Windows** phải cho inbound `47800`, `47801`, `47802`,
   `47810/UDP`, `47811/UDP`, và `8080` trong lúc share.

## 7. Bằng chứng kiểm tra 2026-11-02

Máy: `M1-065` / `192.168.9.108`. Teacher: macOS `192.168.9.4` qua Wi-Fi.
Nội dung chiếu gần như tĩnh, 1 Student, thời lượng ~10 s rồi `stop`.

| Hạng mục | Kết quả |
|---|---|
| Đăng ký roster | `online=true`, TCP `47800` established |
| Thumbnail monitoring | 960×540 JPEG ~54 KB, decode ~10 ms |
| Show toàn lớp | chạy, Student `state=receiving` |
| Screen Recording (macOS) | đã cấp, không có lỗi permission |

Teacher (10 s):

- capture `29.7 fps`, capture latency p50 `7.2 ms` / p95 `9.7 ms`
- encode `27.1 fps`, p50 `13.5 ms` / p95 `14.6 ms`, `encoder_instances=1`
- `encoded_stream_mbps` trung bình `1.03`, `aggregate_send_mbps` `0.38`
- `process_cpu_percent` ~`26`, working set ~`110 MB`
- `send_errors=4`, `send_abandoned_packets=334` (tập trung ở đầu phiên)

Student (receiver report):

- decode `26.9 fps`, render `23.9 fps`
- `receiver_loss_percent=0.0`, `missing_packets=0`
- interval đầu bị đánh `receiver_render_slow_students=1`, sau đó về 0

Bất thường cần điều tra:

- `pointer_send_errors=110` — kênh con trỏ gửi lỗi toàn bộ trên Teacher macOS.
- Render thấp hơn decode ~3 fps.
- Thumbnail round-trip có lúc ~150 ms trong khi ping `7.1 ms` → độ trễ ở phía
  Student, không phải mạng.

**Không** dùng lượt đo này làm nghiệm thu: Wi-Fi, 1 máy, nội dung tĩnh.

### 7.1 Gửi tệp, thực thi tệp, khoá màn hình (2026-11-02)

Thực hiện trên `M1-065` với bản `5gb-20261102-121922`:

| Thao tác | Lệnh IPC | Kết quả |
|---|---|---|
| Đẩy tệp | `fs_transfer` `push=true`, `dest=C:\Users\Administrator\AppData\Local\Temp\classroom-probe` | `1/1 file`, 147 441 byte, `status=complete` |
| Kiểm tệp đã tới | `fs_list` + `fs_result` (side `student`) | thấy `ClassroomLaunchProbe.exe` đúng kích thước |
| Thực thi tệp vừa gửi | `tool_launch` `path=<đường dẫn tuyệt đối>` | chạy, sinh `classroom-launch-ok.txt` trong cùng thư mục |
| Khoá màn hình | `tool_power` `op=lock` | `tools.locked` chứa Student |
| Mở khoá | `tool_power` `op=unlock` | `tools.locked` rỗng |

Kết luận: cả ba hoạt động end-to-end trên máy thật, không cần NetSupport.
`fs_transfer` chạy theo job nên phải poll `tools.fs_jobs`; `fs_list` trả
`job_id` rồi đọc bằng `fs_result`.

Còn lại: chưa gửi file 2 GB thật (chỉ kiểm giới hạn bằng unit test và giá trị
`max_file_mb=5120` trong state), chưa thử khoá khi NetSupport đang mở.
Tệp probe còn nằm ở `%LOCALAPPDATA%\Temp\classroom-probe` trên máy đó.

## 8. Giới hạn dung lượng

Xem thêm `docs/39_BANDWIDTH_150_PCS.md`.

| Số máy | Yêu cầu |
|---|---|
| ≤ 10–15 | Wi-Fi + chế độ tiết kiệm băng thông dùng được để dạy/test |
| 40 | Bắt buộc dây 1 Gbps, unicast như hiện tại (phạm vi Phase 1) |
| 100 | Bắt buộc dây 1 Gbps **và** multicast (`multicast_show`, switch IGMP snooping, cùng VLAN) + ngân sách thumbnail |

Với unicast, 100 máy × 6 Mbps = 600 Mbps, cộng keyframe spike 2–3× thành
1.2–1.8 Gbps → vượt cổng 1 Gbps. Với multicast, cả lớp chỉ tốn 2–6 Mbps.

Wi-Fi:

1. 802.11 phát multicast ở basic rate thấp nhất, không ACK/retransmit → không
   dùng multicast trên Wi-Fi được.
2. Unicast trên Wi-Fi tốn N lần airtime; 100 client một AP là contention +
   power-save 100–300 ms.
3. Không có bằng chứng nào cho 100 máy. Con số 20/40 trước đây còn fail decode
   trên host chia sẻ (`checkpoints/diagnostics/2026-10-04-windows-teacher-followup.md`).

## 9. Lệnh tái lập nhanh

Tìm máy sống:

```sh
fping -a -q -r 1 -t 300 -g 192.168.9.1 192.168.9.254 | sort -t. -k4 -n
```

Quét cổng quan trọng (sửa danh sách IP):

```sh
for ip in 192.168.9.2 192.168.9.105 192.168.9.108 192.168.9.252; do
  for p in 445 5040 5405 47800 8080; do
    nc -z -G 2 -w 2 "$ip" "$p" && echo "$ip $p open"
  done
done
```

Xác nhận NetSupport bằng handshake (trả tên máy):

```sh
python3 - <<'PY'
import socket
s=socket.socket(); s.settimeout(2.5)
s.connect(("192.168.9.108",5405))
print(s.recv(64).hex())
PY
```

Kiểm tra share Student:

```sh
curl -sS -D - -o /tmp/ns-student.zip http://192.168.9.4:8080/
unzip -p /tmp/ns-student.zip classroom-bootstrap.toml
```

Bật share từ terminal (khi không tiện bấm UI). Đọc endpoint cục bộ của Teacher
(`~/Library/Application Support/com.classroom.classroomConsole/teacher-endpoint.json`,
có `port` + `token`), gửi hello rồi lệnh `student_download_start`:

```python
import json, pathlib, socket, struct
ep = json.loads(pathlib.Path.home().joinpath(
    "Library/Application Support/com.classroom.classroomConsole/teacher-endpoint.json").read_text())

def send(s, o):
    b = json.dumps(o).encode(); s.sendall(struct.pack(">I", len(b)) + b)

def recv(s):
    n = struct.unpack(">I", s.recv(4))[0]; d = b""
    while len(d) < n: d += s.recv(n - len(d))
    return json.loads(d)

s = socket.create_connection(("127.0.0.1", ep["port"]), timeout=10)
send(s, {"type": "hello", "protocol": ep["protocol"], "token": ep["token"], "ui_role": "automation"})
recv(s)
send(s, {"id": 1, "action": "student_download_start", "selected": [], "input": {"port": 8080}})
print(recv(s))
```

Lệnh khác dùng cùng khung: `student_download_stop`, `share_class`, `stop`,
`observe_open`, `observe_close`, `settings_apply`, `set_performance`.

Log Teacher:

```
~/Library/Application Support/com.classroom.classroomConsole/teacher-log.txt
```

Dòng cần xem: `teacher M3 media interval` (capture/encode/loss/send) và
`teacher M3 media complete` (tổng kết phiên).

## 10. Checklist về nhà làm tiếp

1. Build lại paired Teacher + Student bằng script ở mục 5; xác nhận ZIP trong
   `Contents/Resources/student-packages/` mới hơn `target/updates/`.
2. Cấp Screen Recording + Accessibility cho đúng đường dẫn `.app`.
3. Cài Student lên `M1-GV` và các máy còn lại nếu cần.
4. Kiểm Control (chuột/phím) trên `M1-065`, sau đó kiểm khi NetSupport đang
   mở/đang lock để biết xung đột thật.
5. Điều tra `pointer_send_errors` và chênh lệch render/decode.
6. Đo lại trên **dây 1 Gbps** thay vì Wi-Fi, với nội dung có chữ + cuộn trang.
7. Nếu hướng tới 100 máy: bật `multicast_show`, xác nhận switch IGMP snooping,
   đặt ngân sách thumbnail, rồi đo 10/40/100 theo `docs/06_PERFORMANCE_ACCEPTANCE.md`.

## 11. Điểm chưa xác minh

- Chưa test Control/input trên máy có NetSupport.
- Chưa test DXGI duplication khi NetSupport Tutor cùng capture.
- Chưa test Win 7 SP1 x64 trong phòng này (ZIP hiện là x64, chạy được trên
  Win 10/11 x64; Win 7 cần bản build riêng theo `docs/36_BATCH3_WIN7_WOL_PLAN.md`).
- Chưa có nghiệm thu 40 máy vật lý trên dây, chưa có 100 máy.
- Chưa xác định `M1-065` là dây hay Wi-Fi (ping 7 ms, chưa đủ kết luận).
