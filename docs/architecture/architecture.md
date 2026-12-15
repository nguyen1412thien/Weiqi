# Kế hoạch và kiến trúc Weiqi

## Mục tiêu

Ưu tiên một game cờ vây native trên macOS. Dùng SwiftUI cho cửa sổ, bàn cờ và điều khiển. Giữ luật cờ độc lập để iOS có thể dùng lại cùng mô hình ván và bộ kiểm thử.

## Ranh giới

| Thành phần | Trách nhiệm | Phụ thuộc |
| --- | --- | --- |
| `WeiqiCore` | Dữ liệu bàn cờ, trạng thái ván, nước đi, kiểm tra luật và tính điểm. | Thư viện chuẩn Swift. |
| `App/Features/Match` | Điều phối ván, chuyển input thành hành động, hiển thị bàn và phản hồi từ core. | SwiftUI, `WeiqiCore`. |
| `App/Platform/macOS` | Menu, phím tắt và tích hợp cửa sổ hoặc tài liệu khi cần. | SwiftUI, API macOS khi cần. |
| `WeiqiApp` | Khởi tạo cửa sổ và gắn các thành phần của app. | SwiftUI và các thành phần trên. |

Luồng dự kiến là **input → hành động của người chơi → luật cờ → trạng thái mới → SwiftUI**. Core là nơi duy nhất xác định tính hợp lệ của nước đi và trả lỗi có kiểu. Trạng thái ván có ngữ nghĩa giá trị để dễ kiểm thử và tái hiện. Phản hồi giao diện, lựa chọn đang hover và focus do lớp UI quản lý. Các tên kiểu và chữ ký hàm sẽ được xác định cùng bộ luật đầu tiên.

Khi có lưu ván, lớp app sẽ đọc và ghi tài liệu qua API nền tảng. Core tiếp nhận dữ liệu game độc lập với đường dẫn và cửa sổ. Chốt định dạng và cách tương thích với dữ liệu cũ trước khi phát hành tính năng lưu.

## Giao diện và hiệu năng

- Dùng toolbar, menu, sheet và nút hệ thống để nhận Liquid Glass. Giữ giao điểm, quân cờ và ký hiệu rõ nét ở Light Mode, Dark Mode và khi bật Reduce Transparency. [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- Cập nhật bàn theo nước đi và tương tác của người chơi. Bắt đầu bằng biểu diễn bàn đơn giản và đo bằng Instruments trên ván 19×19 trước khi thay đổi cấu trúc dữ liệu hoặc cách render.
- Kiểm tra con trỏ, bàn phím, VoiceOver và thay đổi kích thước cửa sổ trên Mac. Khi thêm iOS, kiểm tra riêng kích thước vùng chạm, màn hình nhỏ và bố cục theo hướng thiết bị.

## Các mốc phát triển

| Mốc | Phạm vi đề xuất | Tiêu chí hoàn thành |
| --- | --- | --- |
| 0. Khung | App macOS mở được, package local liên kết với app, sơ đồ kiến trúc và các thư mục trống được đưa vào Git. | Project và package build độc lập từ checkout sạch. |
| 1. Luật cờ | Chọn một bộ luật và bàn 9×9 cho lát cắt đầu tiên. Thêm đặt quân, lượt đi, bắt quân, tự sát, quy tắc lặp, pass, kết thúc và tính điểm theo bộ luật đã chọn. | Bộ Swift Testing kiểm tra các ván mẫu và tình huống biên của bộ luật. |
| 2. Chơi trên Mac | Chơi hai người cùng máy, hiển thị trạng thái ván, hỗ trợ bàn 13×13 và 19×19. | Chơi trọn ván trên Mac bằng giao diện native và kiểm tra bàn phím, VoiceOver cùng hiệu năng bàn 19×19. |
| 3. Quản lý ván | Lịch sử nước đi, mở và lưu ván. Đánh giá SGF khi cần trao đổi tệp với ứng dụng khác. | Mở lại một ván lưu được đúng vị trí, lượt đi và trạng thái kết thúc. Có kiểm thử dữ liệu cũ và lỗi đọc tệp. |
| 4. iOS | Bật iOS cho target SwiftUI nếu cấu hình vẫn dùng chung. Tách mã tương tác riêng của Mac và bổ sung thao tác chạm. | Dùng chung core và chạy được ván trên iPhone Simulator và thiết bị thật. [Configuring a multiplatform app](https://developer.apple.com/documentation/xcode/configuring-a-multiplatform-app-target) |

Bộ luật, quy tắc lặp, komi và cách xử lý quân chết cần được chốt trước mốc 1. AI, chơi online và đồng bộ ván là các hướng mở rộng sau khi luồng chơi tại máy ổn định.
