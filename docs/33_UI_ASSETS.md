# Danh sách ảnh và icon cần tạo — 2026-10-30

Danh sách đầy đủ ảnh cho giao diện kiểu NetSupport School v11 (xem
`docs/32_NETSUPPORT_V11_REBUILD_PLAN.md`). Dùng file này làm đầu vào để gen
ảnh; mỗi dòng là một file cần tạo.

## 1. Quy ước chung

### Phong cách

- Icon nhiều màu, bóng nhẹ, hơi nổi khối, kiểu Windows 7 / Office 2010 giống
  toolbar v11; góc nhìn chính diện hoặc 3/4 nhẹ; viền tối mảnh để rõ trên nền
  sáng và nền xám.
- Bảng màu chủ đạo: xanh dương `#2B6CB0`, xanh lá `#2F9E44`, cam `#F08C00`,
  đỏ `#E03131`, vàng `#FAB005`, xám kim loại `#868E96`.
- **Không** có chữ trong icon (nhãn do code vẽ), **không** dùng logo, icon hay
  tên NetSupport, không chép icon của Microsoft/Apple/Google.
- Nền trong suốt (PNG RGBA). Hình chiếm khoảng 85% khung, chừa lề đều.
- Icon cùng một nhóm phải cùng góc nhìn, cùng độ dày viền, cùng nguồn sáng
  (từ trên bên trái).

### Trạng thái do code tự tạo — không cần vẽ

- Disabled: code chuyển xám + giảm độ mờ.
- Hover / pressed / selected: code vẽ nền ô.
- Mũi tên dropdown `▾` cạnh nút toolbar.
- Màn hình Blank (đen hoàn toàn).

### Kích thước và cách xuất

- Mỗi icon gen một **master 512×512 PNG**, rồi xuất các cỡ ghi trong bảng.
- Icon ≤ 24 px: hình đơn giản hơn master (bỏ chi tiết nhỏ), kiểm tra lại
  bằng mắt ở 100% zoom; nếu nhoè thì gen riêng bản nhỏ.
- Teacher (Flutter, Windows + macOS) cần 1x và 2x theo quy ước Flutter:
  `assets/<nhóm>/<tên>.png` (1x) và `assets/<nhóm>/2.0x/<tên>.png` (2x).
- Student (Rust native, Windows 7/10/11) cần 1x, 1.5x, 2x vì Win7 hay chạy
  DPI 100%/125%/150%.
- Tên file: chữ thường, gạch dưới, tiếng Anh, đúng cột **Tên file** bên dưới.

### Mẫu prompt

```text
A <mô tả> icon, glossy Windows 7 / Office 2010 toolbar style, soft shading,
top-left lighting, thin dark outline, vivid colors, centered, transparent
background, no text, no logo, 512x512 PNG
```

## 2. Thương hiệu và đóng gói

Tên sản phẩm đã được chủ dự án chốt ngày 2026-10-30: **Classroom**.
Đã tạo toàn bộ bộ ảnh bằng imagegen theo sheet nhóm để tiết kiệm hạn mức;
xem [bàn giao và giới hạn độ phân giải](../design/README.md),
[trang xem trước](../design/asset-preview.html).

| Tên file | Mô tả | Kích thước xuất | Dùng ở |
|---|---|---|---|
| `app_teacher` | Icon app Teacher: bảng giảng + màn hình | `.ico`: 16, 20, 24, 32, 40, 48, 64, 256; `.icns`/PNG: 16, 32, 64, 128, 256, 512, 1024 | Shortcut, taskbar, Dock, installer |
| `app_student` | Icon app Student: màn hình + người học | `.ico`: 16, 20, 24, 32, 40, 48, 64, 256 | Service, Add/Remove Programs |
| `logo_full` | Logo + tên sản phẩm, nền trong suốt | 600×180, 1200×360 | About, watermark góc phải vùng Student |
| `logo_mark` | Logo chỉ phần hình | 128, 256, 512 vuông | About, title bar Student Toolbar |
| `splash` | Màn hình chờ khi mở Teacher | 640×400, 1280×800 | Khởi động Teacher |
| `installer_banner` | Banner đầu các trang MSI (WiX), **BMP 24-bit** | 493×58 | MSI Teacher + Student |
| `installer_dialog` | Ảnh trang Welcome/Finish MSI, **BMP 24-bit** | 493×312 | MSI Teacher + Student |
| `dmg_background` | Nền cửa sổ cài DMG, có mũi tên kéo vào Applications | 660×400, 1320×800 | DMG macOS |

## 3. Tray Student (Windows)

Định dạng `.ico` đa cỡ: 16, 20, 24, 32. Nền trong suốt; phải rõ trên taskbar
sáng và tối.

| Tên file | Trạng thái |
|---|---|
| `tray_disconnected` | Chưa kết nối Teacher (xám) |
| `tray_connected` | Đã kết nối (xanh) |
| `tray_viewed` | Teacher đang xem màn hình (có con mắt) |
| `tray_controlled` | Teacher đang điều khiển (có con trỏ chuột) |
| `tray_locked` | Đang bị khoá (ổ khoá) |
| `tray_help` | Đã gửi yêu cầu trợ giúp (phao cứu sinh) |

## 4. Toolbar chính của Teacher

Cỡ: **32×32** (1x) và **64×64** (2x). Thứ tự theo toolbar v11 [M43].

| # | Tên file | Mô tả hình | Nút |
|---|---|---|---|
| 1 | `tb_manage_class` | Bảng lớp học + bánh răng nhỏ | Manage Class |
| 2 | `tb_student_register` | Bìa hồ sơ + danh sách tick | Student Register |
| 3 | `tb_random_student` | Hai viên xúc xắc | Random Student |
| 4 | `tb_journal` | Cuốn sổ gáy lò xo | Journal |
| 5 | `tb_show` | Màn chiếu trên giá ba chân | Show |
| 6 | `tb_view_client` | Màn hình + kính lúp | View Client |
| 7 | `tb_file_transfer` | Thư mục vàng + mũi tên hai chiều | File Transfer |
| 8 | `tb_send_collect` | Cặp tài liệu + mũi tên ra/vào | Send/Collect Work |
| 9 | `tb_lock` | Ổ khoá đóng | Lock |
| 10 | `tb_unlock` | Ổ khoá mở | Unlock |
| 11 | `tb_blank_all` | Màn hình tắt màu đen | Blank All |
| 12 | `tb_web_access` | Quả địa cầu + khiên | Web Access |
| 13 | `tb_app_access` | Cửa sổ ứng dụng + khiên | Application Access |
| 14 | `tb_manage` | Màn hình + công tắc nguồn | Manage (power, login, launch) |
| 15 | `tb_communicate` | Hai bong bóng chat | Communicate (message, chat, announce) |
| 16 | `tb_help_requests` | Phao cứu sinh đỏ trắng | Help Requests |
| 17 | `tb_student_toolbar` | Màn hình có dải thanh ở cạnh trên | Student Toolbar |
| 18 | `tb_student_desktop` | Màn hình có các icon desktop | Student Desktop |
| 19 | `tb_quick_launch` | Tên lửa | Quick Launch |
| 20 | `tb_survey` | Biểu đồ tròn + dấu tick | Survey |
| 21 | `tb_qa` | Dấu hỏi trong bong bóng | Q&A |
| 22 | `tb_test` | Tờ đề thi + bút chì | Test |
| 23 | `tb_whiteboard` | Bảng trắng + bút dạ | Whiteboard |
| 24 | `tb_mute` | Loa gạch chéo | Mute Sound |
| 25 | `tb_scan` | Bốn màn hình nhỏ + mũi tên vòng | Scan |
| 26 | `tb_recording` | Chấm tròn đỏ + cuộn phim | Record / Replay |
| 27 | `tb_settings` | Bánh răng | Settings / Configuration |

## 5. Mode bar dọc bên trái

Cỡ: **24×24** (1x) và **48×48** (2x). Hình đơn sắc trắng hoặc sáng trên
nền thanh xám đậm `#4A4F57`; mode đang chọn có nền cam (code vẽ nền). Thứ tự
theo [M46].

| # | Tên file | Mô tả hình | Mode |
|---|---|---|---|
| 1 | `mode_normal` | Ngôi nhà | Normal |
| 2 | `mode_monitor` | Lưới 2×2 ô màn hình | Monitor |
| 3 | `mode_audio` | Tai nghe | Audio |
| 4 | `mode_qa` | Dấu hỏi trong đám mây | Q&A |
| 5 | `mode_web` | Quả địa cầu | Web |
| 6 | `mode_application` | Cửa sổ ứng dụng | Application |
| 7 | `mode_survey` | Biểu đồ tròn | Survey |
| 8 | `mode_print` | Máy in | Print |
| 9 | `mode_im` | Người + bong bóng chat | IM (Messenger) |
| 10 | `mode_device` | Đĩa CD + USB | Device |
| 11 | `mode_typing` | Bàn phím | Typing |
| 12 | `mode_whiteboard` | Bảng + đường kẻ đồ thị | Whiteboard |

## 6. Icon Student trong List view

v11 hiển thị mỗi Student bằng một hình người nhiều màu kèm nhãn tên.

| Tên file | Mô tả | Kích thước xuất |
|---|---|---|
| `student_online` | Hình người bán thân, áo xanh lá | 16, 32, 48, 64 (1x) + 2x mỗi cỡ |
| `student_offline` | Như trên, xám nhạt | 16, 32, 48, 64 + 2x |
| `student_female_online` | Biến thể nữ, áo đỏ | 16, 32, 48, 64 + 2x |
| `student_group_leader` | Hình người + vương miện / sao nhỏ | 16, 32, 48, 64 + 2x |
| `student_custom_1` … `student_custom_12` | 12 avatar để giáo viên chọn (đổi màu áo, kiểu tóc, kính...) | 48, 64 + 2x |
| `group_default` | Ba hình người chồng lên nhau | 16, 32, 48 + 2x |
| `group_custom_1` … `group_custom_8` | 8 icon nhóm để chọn (màu khác nhau) | 16, 32, 48 + 2x |

### Badge trạng thái chồng lên icon Student

Cỡ: **12×12** và **16×16** (1x), **24×24** và **32×32** (2x). Hình tròn có viền
trắng để nổi trên avatar.

| Tên file | Ý nghĩa |
|---|---|
| `badge_locked` | Đang khoá |
| `badge_blank` | Đang blank màn hình |
| `badge_help` | Có yêu cầu trợ giúp |
| `badge_showing` | Đang nhận Show |
| `badge_viewed` | Đang được View |
| `badge_controlled` | Đang bị điều khiển |
| `badge_web_blocked` | Web bị giới hạn |
| `badge_app_blocked` | Ứng dụng bị giới hạn |
| `badge_print_blocked` | In bị chặn |
| `badge_usb_blocked` | USB bị chặn |
| `badge_typing` | Keyboard monitoring đang bật |
| `badge_muted` | Âm thanh bị tắt |
| `badge_recording` | Đang ghi hình |
| `badge_reward` | Có điểm thưởng (ngôi sao) |
| `wifi_0` … `wifi_4` | Mức sóng Wi-Fi 0–4 vạch |
| `battery_0`, `battery_25`, `battery_50`, `battery_75`, `battery_100`, `battery_charging` | Mức pin |

## 7. Menu, context menu và Group bar

Cỡ: **16×16** (1x) và **32×32** (2x). Dùng lại hình của toolbar nhưng vẽ đơn
giản hơn; chỉ liệt kê icon không có ở mục 4.

| Tên file | Mô tả | Dùng ở |
|---|---|---|
| `mi_connect` | Phích cắm | School → Connect |
| `mi_disconnect` | Phích cắm rút ra | School → Disconnect |
| `mi_rename` | Thẻ tên + bút | Student → Rename |
| `mi_properties` | Trang giấy + chữ i | Properties |
| `mi_power_on` | Nút nguồn xanh | Power On (WOL) |
| `mi_power_off` | Nút nguồn đỏ | Power Off |
| `mi_reboot` | Nút nguồn + mũi tên vòng | Reboot |
| `mi_logout` | Cửa + mũi tên ra | Logout |
| `mi_login` | Chìa khoá | Auto Login |
| `mi_message` | Phong bì | Send Message |
| `mi_chat` | Hai bong bóng | Chat |
| `mi_announce` | Micro | Announce |
| `mi_launch` | Cửa sổ + tia sét | Launch Application |
| `mi_website` | Địa cầu + mũi tên | Open Website |
| `mi_screenshot` | Máy ảnh | Capture |
| `mi_clipboard` | Bảng kẹp giấy | Remote Clipboard |
| `mi_ctrl_alt_del` | Ba phím bàn phím | Send Ctrl+Alt+Del |
| `mi_layout_lock` | Lưới + ổ khoá | Layout → Lock |
| `mi_layout_background` | Khung ảnh | Layout → Background |
| `mi_lesson_plan` | Lịch + đồng hồ | Planner |
| `mi_profile` | Thẻ người dùng | Tutor Profiles |
| `mi_help` | Dấu hỏi tròn xanh | Help |
| `gb_add` | Dấu cộng xanh lá | Group bar: thêm nhóm |
| `gb_delete` | Dấu X đỏ | Group bar: xoá nhóm |
| `gb_properties` | Thẻ danh sách | Group bar: thuộc tính |

## 8. Cửa sổ View (Observe/Control)

Cỡ: **24×24** (1x) và **48×48** (2x).

| Tên file | Mô tả | Chức năng |
|---|---|---|
| `view_watch` | Con mắt | Watch |
| `view_share` | Mắt + con trỏ | Share |
| `view_control` | Con trỏ chuột đậm | Control |
| `view_fit` | Bốn mũi tên chụm vào | Fit to window |
| `view_fullscreen` | Bốn mũi tên toả ra | Full screen |
| `view_navigation` | Màn hình nhỏ có khung chọn | Bảng điều hướng thumbnail |
| `view_stats` | Đồng hồ tốc độ | Thống kê FPS/bitrate |
| `view_annotate` | Bút đánh dấu | Annotate |
| `view_audio` | Loa + sóng âm | Audio |
| `view_blank` | Màn hình đen | Blank khi View |

## 9. Thanh nổi Tutor Toolbar [M48]

Cỡ **32×32** + 2x. Dùng lại `tb_mute`, `tb_scan`, `mi_chat`, `mi_message`,
`mi_announce`, `tb_show`, `tb_lock`, `tb_blank_all`; vẽ thêm:

| Tên file | Mô tả |
|---|---|
| `tt_notes` | Tờ giấy ghi chú vàng + bút |
| `tt_block_all_web` | Địa cầu + ổ khoá |
| `tt_restore` | Cửa sổ + mũi tên lên (mở lại cửa sổ chính) |

## 10. Student Toolbar [M258] (Rust native trên Student)

Cỡ: **24×24**, **36×36**, **48×48**. Thanh nền xanh đậm `#1F3A5F`, icon sáng màu.

| Tên file | Mô tả |
|---|---|
| `st_lesson` | Quyển sách mở |
| `st_timer` | Đồng hồ cát |
| `st_web_on` / `st_web_limited` / `st_web_blocked` | Địa cầu: bình thường / khiên vàng / gạch đỏ |
| `st_app_on` / `st_app_limited` / `st_app_blocked` | Cửa sổ ứng dụng: ba trạng thái |
| `st_print_on` / `st_print_blocked` | Máy in |
| `st_audio_on` / `st_audio_muted` | Loa |
| `st_typing_monitored` | Bàn phím + con mắt |
| `st_chat` | Bong bóng chat |
| `st_help` | Phao cứu sinh |
| `st_journal` | Cuốn sổ |
| `st_work` | Cặp tài liệu |
| `st_resources` | Kệ sách / thư mục |
| `st_usb` | USB |
| `st_pin` / `st_unpin` | Ghim (luôn hiện / tự ẩn) |

## 11. Toolbar con của từng mode

Cỡ **24×24** + 2x.

| Mode | Tên file và mô tả |
|---|---|
| Web | `web_approved` (địa cầu + tick xanh), `web_restricted` (địa cầu + gạch đỏ), `web_block_all` (địa cầu + ổ khoá), `web_history` (đồng hồ + danh sách), `web_close_site` (tab trình duyệt + X), `web_safe_search` (kính lúp + khiên) |
| Application | `app_approved`, `app_restricted`, `app_close_all` (nhiều cửa sổ + X), `app_history` |
| Print | `print_block`, `print_allow`, `print_page_limit` (tờ giấy + số), `print_queue` |
| Device | `device_usb_block`, `device_cd_block`, `device_allow_all` |
| Typing | `typing_word_list` (danh sách + bút), `typing_target` (hồng tâm), `typing_inappropriate` (dấu chấm than đỏ), `typing_history` |
| Audio | `audio_listen` (tai nghe + sóng), `audio_record` (micro + chấm đỏ), `audio_volume` (thanh trượt) |
| Q&A | `qa_first_answer` (đồng hồ bấm giờ), `qa_enter_answer` (ô nhập + bút), `qa_pot_luck` (bánh xe may mắn), `qa_team` (hai đội), `qa_bounce` (mũi tên dội), `qa_peer` (ngón tay cái) |
| Survey | `survey_new`, `survey_list`, `survey_show_results` (biểu đồ cột), `survey_cancel` |
| Whiteboard / Annotate | `draw_pen`, `draw_highlighter`, `draw_line`, `draw_arrow`, `draw_rect`, `draw_ellipse`, `draw_text`, `draw_eraser`, `draw_clear`, `draw_undo`, `draw_color` (bảng màu), `draw_width` (ba nét dày mỏng) |
| Test | `test_designer` (tờ đề + thước), `test_console` (màn hình + biểu đồ), `test_start` (cờ đua), `test_stop`, `test_results` (huy chương) |
| Replay / Video | `media_play`, `media_pause`, `media_stop`, `media_rewind`, `media_prev_marker`, `media_next_marker`, `media_frame_advance`, `media_mute` |

## 12. Ảnh toàn màn hình phía Student

PNG không trong suốt; xuất **1920×1080** và **1366×768** (máy Win7 hay dùng);
code scale cho độ phân giải khác. Không có chữ cố định (code vẽ chữ đã dịch).

| Tên file | Mô tả |
|---|---|
| `screen_locked` | Nền xanh đậm, ổ khoá lớn ở giữa, chừa khoảng trống phía dưới cho dòng chữ |
| `screen_show_waiting` | Nền trung tính, biểu tượng màn chiếu, chờ Teacher bắt đầu Show |
| `screen_register` | Nền dịu cho form đăng ký tên, chừa ô giữa 600×400 |
| `screen_test` | Nền nhẹ cho Test Player, phần đầu 1920×120 làm header |
| `screen_survey` | Nền cho câu hỏi khảo sát, giống `screen_test` khác màu |

## 13. Ảnh khác của Teacher

| Tên file | Mô tả | Kích thước |
|---|---|---|
| `layout_bg_classroom` | Sơ đồ phòng học nhìn từ trên: bàn giáo viên, 6 dãy bàn, cửa ra vào, nét mảnh màu nhạt | 1600×1000 + 3200×2000 |
| `layout_bg_lab` | Sơ đồ phòng máy hình chữ U | 1600×1000 + 3200×2000 |
| `empty_no_students` | Minh hoạ: phòng trống, chưa có Student kết nối | 240×180 + 480×360 |
| `empty_no_results` | Minh hoạ: chưa có kết quả khảo sát/test | 240×180 + 480×360 |
| `empty_no_help` | Minh hoạ: không có yêu cầu trợ giúp | 240×180 + 480×360 |
| `reward_star` | Ngôi sao vàng điểm thưởng | 16, 24, 32, 48 + 2x |
| `qa_wheel` | Bánh xe chọn ngẫu nhiên (Pot Luck), không chữ | 512×512 |

## 14. Tổng kết số lượng

| Nhóm | Số hình |
|---|---|
| Thương hiệu và đóng gói | 8 |
| Tray Student | 6 |
| Toolbar chính | 27 |
| Mode bar | 12 |
| Icon Student, nhóm | 25 |
| Badge, Wi-Fi, pin | 25 |
| Menu, Group bar | 25 |
| Cửa sổ View | 10 |
| Tutor Toolbar | 3 |
| Student Toolbar | 21 |
| Toolbar con các mode | 59 |
| Ảnh toàn màn hình Student | 5 |
| Ảnh khác Teacher | 7 |
| **Tổng** | **233 tài nguyên (218 icon + 15 ảnh/logo/banner)** |

Thứ tự gen đề xuất theo MVP: mục 2 (`app_teacher`, `app_student`), 3, 4, 5,
6, 7, 8, rồi mới đến 9–13.

## 15. Bàn giao

Đặt file đã xuất vào:

```text
apps/classroom_console/assets/
  brand/   toolbar/   mode/   student/   badge/   menu/   view/
  tutor_toolbar/   modes/<mode>/   layout/   empty/
  (mỗi thư mục có thư mục con 2.0x/)
apps/classroom/assets/student/
  tray/   toolbar/   screens/
packaging/
  windows/   macos/
```

Kèm theo master 512×512 trong `design/icons-master/` để xuất lại khi cần.
