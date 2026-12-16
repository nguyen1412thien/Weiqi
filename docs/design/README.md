# Thiết kế giao diện Weiqi — Màn hình Ván đấu chính

Thư mục này lưu các ảnh mockup đã chốt cho màn hình **Ván đấu chính (Main Match Screen)** trên macOS trước khi triển khai code SwiftUI.

## Tài liệu hình ảnh

- [match-screen-light.jpg](match-screen-light.jpg) — Phiên bản Light Mode (bàn `9×9`, gỗ Kaya truyền thống).
- [match-screen-dark.jpg](match-screen-dark.jpg) — Phiên bản Dark Mode (bàn `19×19`, gỗ Kaya tương phản trên nền tối).
- [menu-and-toolbar.jpg](menu-and-toolbar.jpg) — Thiết kế kết hợp **macOS Menu Bar** + **Window Toolbar Liquid Glass**.

## Cấu trúc bố cục đã chốt

1. **Toolbar Liquid Glass (phía trên):**
   - Cụm chọn kích thước bàn cờ dạng segmented pill: `9×9` · `13×13` · `19×19`.
   - Các nút điều khiển nhanh: `Undo`, `Pass`, bật/tắt `Tọa độ (Coordinates)`, và nút chính `Tính điểm (Score)`.
2. **Khu vực Bàn cờ (trung tâm / bên trái):**
   - Mặt bàn gỗ Kaya ấm, đường kẻ sắc nét, điểm sao (Hoshi) và tùy chọn hiển thị tọa độ (`A–J` / `A–T`, bỏ chữ `I`).
   - Quân Đen & Trắng có độ khối tự nhiên; nước đi gần nhất được đánh dấu bằng vòng tròn nhỏ ở tâm quân.
3. **Inspector nổi Liquid Glass (bên phải):**
   - **Thẻ người chơi (Đen / Trắng):** hiển thị lượt đi hiện tại, số quân tù binh và mức Komi (`+6.5`).
   - **Lịch sử nước đi:** danh sách đánh số theo lượt kèm màu quân và tọa độ.

## Phân chia Menu Bar & Thanh công cụ (macOS)

Thiết kế chốt phương án **kết hợp**: giữ **Window Toolbar Liquid Glass** ngay trên cửa sổ để thao tác nhanh, đồng thời tổ chức **macOS Menu Bar** theo chuẩn gọn gàng của `Chess.app`:

- **macOS Menu Bar (trên cùng màn hình):**
  - `Game`: Ván mới… (`⌘N`), Mở SGF… (`⌘O`), Mở gần đây, Lưu (`⌘S`), Lưu thành… (`⇧⌘S`), Tính điểm (`⌘E`), Xin thua.
  - `Moves`: Hoàn tác (`⌘Z`), Pass (`⇧⌘P`), Đánh dấu nước cuối, Lịch sử nước đi (`⌘L`).
  - `View`: Tọa độ viền (`⌘K`), Kích thước bàn (`9×9` / `13×13` / `19×19`), Chất liệu bàn, Ẩn/hiện Inspector (`⌘\`), Toàn màn hình.
- **Window Toolbar (Liquid Glass trên cửa sổ):** Giữ các nút thao tác trực tiếp khi đang đánh cờ:
  - Bên trái: Nút `+` (Ván mới nhanh) + Tiêu đề ván (`Weiqi — 9×9 · Luật Nhật`).
  - Bên phải: Cụm pill `Undo`, `Pass`, `Tính điểm`, và nút bật/tắt `Inspector` (`⌘\`).
