# Weiqi

Weiqi là dự án game cờ vây thuần native cho macOS, viết bằng Swift và SwiftUI. Giao diện dùng Liquid Glass cho các điều khiển. Luật cờ sẽ nằm trong Swift package riêng để phiên bản iOS có thể dùng chung logic và bộ kiểm thử.

**Trạng thái hiện tại · Khung dự án.** App chạy tới cửa sổ mẫu với toolbar và hộp thoại giới thiệu. Bàn cờ, luật chơi và tính điểm nằm trong các mốc tiếp theo.

## Chạy trên Mac

**Yêu cầu** · macOS 26 trở lên, Xcode 26 trở lên và toolchain Swift 6.2 trở lên. Project dùng SDK của Apple và một Swift package cục bộ.

```sh
git clone https://github.com/nguyen1412thien/Weiqi.git
cd Weiqi
open Weiqi.xcodeproj
```

Trong Xcode, chọn scheme **Weiqi**, chọn đích **My Mac**, rồi nhấn **Run** (⌘R).

### Build từ terminal

```sh
xcodebuild -project Weiqi.xcodeproj -scheme Weiqi \
  -destination 'generic/platform=macOS' -derivedDataPath DerivedData build
```

Build riêng package dùng chung từ thư mục gốc của repo.

```sh
swift build --package-path Packages/WeiqiCore
```

## Cấu trúc project

| Đường dẫn | Vai trò |
| --- | --- |
| [`App/`](App/) | Entry point và cửa sổ SwiftUI mẫu. |
| [`App/Features/Match/`](App/Features/Match/) | Vị trí dành cho giao diện bàn cờ và điều phối ván. |
| [`App/Platform/macOS/`](App/Platform/macOS/) | Vị trí dành cho menu, phím tắt và tích hợp riêng của Mac. |
| [`Packages/WeiqiCore/`](Packages/WeiqiCore/) | Package Swift độc lập với SwiftUI, dành cho luật cờ và kiểm thử dùng chung. |
| [`Weiqi.xcconfig`](Weiqi.xcconfig) | Cấu hình SDK, phiên bản macOS tối thiểu và bundle ID. |

Các thư mục dành cho code ở mốc sau được giữ trong Git bằng `.gitkeep`. App hiện có một target macOS. Package đã khai báo hỗ trợ macOS và iOS.

## Lộ trình

- [x] Dựng khung SwiftUI trên macOS và liên kết `WeiqiCore`.
- [ ] Chốt bộ luật đầu tiên và kiểm thử luật cờ trên bàn 9×9.
- [ ] Chơi hai người trên cùng máy Mac, sau đó mở rộng sang bàn 13×13 và 19×19.
- [ ] Thêm lịch sử nước đi, mở và lưu ván. Đánh giá SGF để trao đổi tệp.
- [ ] Mở rộng sang iOS, dùng chung `WeiqiCore` và bổ sung thao tác chạm.

Xem ranh giới giữa các thành phần và tiêu chí hoàn thành từng mốc trong [Kế hoạch và kiến trúc](docs/architecture/architecture.md).
