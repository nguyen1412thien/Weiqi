# Weiqi

Khung game cờ vây thuần native cho macOS, viết bằng Swift và SwiftUI. Cửa sổ mẫu dùng toolbar hệ thống và nút Liquid Glass. Swift package nội bộ dành cho luật cờ có thể được dùng lại khi mở rộng sang iOS.

## Chạy trên macOS

Cần macOS 26 trở lên và Xcode 26 trở lên, có toolchain Swift 6.2 trở lên. Project dùng SDK của Xcode và một Swift package cục bộ.

Mở `Weiqi.xcodeproj`, chọn scheme **Weiqi** và đích **My Mac**, rồi nhấn **Run**. Hoặc build bằng dòng lệnh.

```sh
xcodebuild -project Weiqi.xcodeproj -scheme Weiqi \
  -destination 'generic/platform=macOS' -derivedDataPath DerivedData build

swift build --package-path Packages/WeiqiCore
```

## Cấu trúc

| Vị trí | Nội dung |
| --- | --- |
| `App/` | Entry point và cửa sổ SwiftUI mẫu. |
| `App/Features/Match/` | Vị trí cho giao diện bàn cờ và điều phối ván. |
| `App/Platform/macOS/` | Vị trí cho tích hợp riêng của Mac khi cần. |
| `Packages/WeiqiCore/` | Package khai báo hỗ trợ macOS và iOS, sẵn chỗ cho luật cờ và unit test. |
| `Weiqi.xcconfig` | Thiết lập SDK, deployment target và bundle ID của app. |

Các thư mục dành cho bước sau được theo dõi bằng `.gitkeep`. Mốc hiện tại là scaffold mở và build được. Xem [kế hoạch và kiến trúc](docs/architecture/architecture.md) để biết phạm vi từng mốc.
