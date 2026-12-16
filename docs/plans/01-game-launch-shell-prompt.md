# Plan & Prompt thực thi: Phần mở game (Game Launch Shell — macOS)

Tài liệu này là **prompt thực thi trọn gói (zero-ambiguity)** dành cho AI Agent để dựng xong **100% phần mở game** (cửa sổ ván đấu chính, bàn cờ hiển thị/tương tác mức UI shell, Toolbar Liquid Glass, Menu Bar kiểu `Chess.app`, Inspector bên phải và Sheet Tạo ván mới) mà **không cần suy đoán hay hỏi lại**.

---

## PROMPT COPY-PASTE CHO AI AGENT

```markdown
# NHIỆM VỤ: Triển khai phần mở game (Main Match Window + Menu Bar + Toolbar + New Match Sheet) cho Weiqi (macOS 26)

Thực hiện **chính xác 100%** theo đặc tả dưới đây. Không hỏi lại, không tự ý mở rộng phạm vi sang luật cờ vây đầy đủ (`WeiqiCore` sẽ làm ở mốc sau), không sửa `Weiqi.xcodeproj/project.pbxproj` (project đã dùng `PBXFileSystemSynchronizedRootGroup`, mọi file `.swift` thêm vào thư mục `App/` sẽ tự động được biên dịch).

## 1. Bối cảnh kỹ thuật bắt buộc
- Repo: `/Users/nguyenthien1412/Documents/Weiqi`
- Target: macOS 26.0 (`MACOSX_DEPLOYMENT_TARGET = 26.0`), Swift 6 (`SWIFT_VERSION = 6.0` — bắt buộc không có lỗi/cảnh báo Strict Concurrency).
- Tham chiếu thiết kế đã chốt:
  - `docs/design/match-screen-light.jpg`
  - `docs/design/match-screen-dark.jpg`
  - `docs/design/menu-and-toolbar.jpg`
  - `docs/design/README.md`
- Không sửa bất kỳ file nào trong `Packages/WeiqiCore/`.

## 2. Danh sách file cần tạo / sửa / xóa

| Hành động | Đường dẫn | Vai trò |
| :--- | :--- | :--- |
| **TẠO** | `App/Features/Match/MatchModels.swift` | Kiểu dữ liệu UI-shell: `BoardSize`, `BoardMaterial`, `Ruleset`, `StoneColor`, `BoardPoint`, `MoveRecord`, `MatchConfiguration`. |
| **TẠO** | `App/Features/Match/MatchSessionStore.swift` | `@Observable @MainActor final class MatchSessionStore` quản lý trạng thái mở ván, bàn cờ tạm mức UI, lượt đi, lịch sử, tọa độ, chất liệu bàn, sheet/inspector. |
| **TẠO** | `App/Features/Match/GobanView.swift` | View vẽ bàn cờ (`9×9`, `13×13`, `19×19`), đường kẻ, điểm Hoshi, tọa độ viền (`A–T`, bỏ `I`), hover ghost stone, quân Đen/Trắng và vòng đánh dấu nước đi cuối. |
| **TẠO** | `App/Features/Match/MatchInspectorView.swift` | Panel Inspector bên phải: Thẻ người chơi Đen/Trắng (lượt hiện tại, tù binh, Komi) + Danh sách lịch sử nước đi. |
| **TẠO** | `App/Features/Match/NewMatchSheet.swift` | Sheet "Ván mới" chọn kích thước bàn, bộ luật, Komi, chế độ chơi. |
| **TẠO** | `App/Features/Match/MatchWindowView.swift` | Cửa sổ chính kết hợp `GobanView` + `.inspector(...)` + Liquid Glass `.toolbar(...)` + `.sheet(...)` + `@FocusedValue`. |
| **TẠO** | `App/Platform/macOS/WeiqiCommands.swift` | Hệ thống Menu Bar macOS (`Game`, `Moves`, `View`) kiểu `Chess.app` kèm phím tắt chuẩn, kết nối qua `@FocusedValue`. |
| **SỬA** | `App/WeiqiApp.swift` | Thay `ScaffoldView()` bằng `MatchWindowView()`, gắn `.commands { WeiqiCommands() }`, thiết lập `.defaultSize(width: 1080, height: 740)` và `.windowToolbarStyle(.unified)`. |
| **XÓA** | `App/ScaffoldView.swift` | Không còn sử dụng sau khi thay bằng `MatchWindowView`. |
| **XÓA (nếu có)** | `App/Features/Match/.gitkeep` và `App/Platform/macOS/.gitkeep` | Dọn file placeholder vì thư mục đã có source code. |

---

## 3. Đặc tả chi tiết từng file (Code Spec)

### 3.1. `App/Features/Match/MatchModels.swift`
Định nghĩa các kiểu `Sendable`, `Hashable`, `Identifiable`:
- `enum BoardSize: Int, CaseIterable, Identifiable, Sendable`:
  - `case nine = 9`, `case thirteen = 13`, `case nineteen = 19`
  - `var id: Int { rawValue }`
  - `var label: String` → `"9×9"`, `"13×13"`, `"19×19"`
  - `var subtitle: String` → `"Nhanh (~10p)"`, `"Trung bình"`, `"Tiêu chuẩn"`
  - `var starPoints: [BoardPoint]`:
    - `9`: `(2,2), (2,6), (4,4), (6,2), (6,6)`
    - `13`: `(3,3), (3,9), (6,6), (9,3), (9,9)`
    - `19`: `(3,3), (3,9), (3,15), (9,3), (9,9), (9,15), (15,3), (15,9), (15,15)`
- `enum BoardMaterial: String, CaseIterable, Identifiable, Sendable`:
  - `case kaya = "Gỗ Kaya"`
  - `case minimal = "Gỗ Sáng"`
  - `case slate = "Đá Slate"`
- `enum Ruleset: String, CaseIterable, Identifiable, Sendable`:
  - `case japanese = "Luật Nhật Bản"`
  - `case chinese = "Luật Trung Quốc"`
  - `var defaultKomi: Double` → `6.5` (Nhật), `7.5` (Trung).
- `enum StoneColor: String, Sendable`:
  - `case black`, `case white`
  - `var opposite: StoneColor`
  - `var displayName: String` → `"Đen"`, `"Trắng"`
- `struct BoardPoint: Hashable, Sendable`:
  - `let row: Int`, `let col: Int`
  - `func coordinateLabel(boardSize: Int) -> String`:
    - Cột dùng bảng `"ABCDEFGHJKLMNOPQRST"` (bỏ chữ `I`), hàng là `boardSize - row`. Ví dụ `(row: 0, col: 0)` trên bàn 9×9 là `"A9"`.
- `struct MoveRecord: Identifiable, Hashable, Sendable`:
  - `let id: UUID` (default `UUID()`)
  - `let number: Int`
  - `let color: StoneColor`
  - `let point: BoardPoint?` (`nil` nghĩa là Pass)
  - `func notation(boardSize: Int) -> String` → `point?.coordinateLabel(boardSize: boardSize) ?? "Pass"`
- `struct MatchConfiguration: Equatable, Sendable`:
  - `var boardSize: BoardSize = .nine`
  - `var ruleset: Ruleset = .japanese`
  - `var komi: Double = 6.5`

### 3.2. `App/Features/Match/MatchSessionStore.swift`
`@Observable @MainActor final class MatchSessionStore`:
- Properties:
  - `var configuration: MatchConfiguration = MatchConfiguration()`
  - `var stones: [BoardPoint: StoneColor] = [:]`
  - `var currentTurn: StoneColor = .black`
  - `var moves: [MoveRecord] = []`
  - `var blackCaptures: Int = 0`
  - `var whiteCaptures: Int = 0`
  - `var showsCoordinates: Bool = true`
  - `var showsLastMoveMarker: Bool = true`
  - `var showsInspector: Bool = true`
  - `var boardMaterial: BoardMaterial = .kaya`
  - `var isShowingNewMatchSheet: Bool = false`
  - `var isShowingScorePlaceholderAlert: Bool = false`
  - `var isShowingResignConfirmation: Bool = false`
  - `var statusMessage: String? = nil`
- Computed properties:
  - `var lastMovePoint: BoardPoint?` → `moves.last?.point`
  - `var canUndo: Bool` → `!moves.isEmpty`
  - `var windowSubtitle: String` → `"\(configuration.boardSize.label) · \(configuration.ruleset.rawValue) · Nước \(moves.count)"`
- Methods:
  - `func startNewMatch(with config: MatchConfiguration)`: gán `configuration = config`, xóa `stones`, `moves`, đặt `currentTurn = .black`, `blackCaptures = 0`, `whiteCaptures = 0`, `statusMessage = nil`, `isShowingNewMatchSheet = false`.
  - `func changeBoardSize(_ size: BoardSize)`: gọi `startNewMatch` giữ nguyên `ruleset` và `komi`, chỉ đổi `boardSize`.
  - `func placeStone(at point: BoardPoint)`:
    - Kiểm tra `stones[point] == nil` và trong biên `0..<configuration.boardSize.rawValue`.
    - `// TODO(Milestone 1): Replace UI-shell placement with WeiqiCore rule engine (captures, suicide, ko).`
    - Đặt `stones[point] = currentTurn`, append `MoveRecord(number: moves.count + 1, color: currentTurn, point: point)`, đảo `currentTurn = currentTurn.opposite`, `statusMessage = nil`.
  - `func passTurn()`:
    - Append `MoveRecord(number: moves.count + 1, color: currentTurn, point: nil)`, đảo `currentTurn`, nếu 2 nước cuối đều là Pass thì set `statusMessage = "Cả hai bên đã Pass — sẵn sàng tính điểm."`.
  - `func undoLastMove()`:
    - `guard let last = moves.popLast() else { return }`
    - Nếu `let pt = last.point`, xóa `stones.removeValue(forKey: pt)`.
    - Đặt `currentTurn = last.color`, `statusMessage = nil`.
  - `func resignCurrentPlayer()`:
    - Đặt `statusMessage = "\(currentTurn.displayName) đã xin thua. \(currentTurn.opposite.displayName) thắng."`

### 3.3. `App/Features/Match/GobanView.swift`
- Nhận `@Bindable var store: MatchSessionStore` (hoặc truyền read-only state + closure `onSelectPoint: (BoardPoint) -> Void`).
- Giữ tỷ lệ vuông (`aspectRatio(1, contentMode: .fit)`), căn giữa trong vùng trống, padding hợp lý (`20pt`) và bo góc `16pt` với đổ bóng nhẹ.
- Nền mặt bàn theo `store.boardMaterial`:
  - `.kaya`: LinearGradient gỗ ấm (`#E5BE7D` → `#D9AD64` → `#CFA054`), viền tối mảnh.
  - `.minimal`: LinearGradient gỗ sáng (`#EFE7D6` → `#E4D8C1`).
  - `.slate`: LinearGradient đá tối (`#2B303A` → `#1E2229`), màu đường kẻ và tọa độ chuyển sáng (`white.opacity(0.35)` / `white.opacity(0.65)`) để đảm bảo độ tương phản cao.
- Dùng `GeometryReader` + `Canvas` để vẽ:
  1. Lưới `N×N` sắc nét (`lineWidth: 1` với biên ngoài `1.4`).
  2. Điểm sao `starPoints` (hình tròn đặc).
  3. Nhãn tọa độ viền (trên/dưới `A…T`, trái/phải `N…1`) khi `store.showsCoordinates == true`, cỡ chữ `>= 10pt` monospaced.
  4. Quân cờ đặt trên các giao điểm:
     - Quân Đen: `RadialGradient` mô phỏng đá phiến đen + shadow nhẹ.
     - Quân Trắng: `RadialGradient` mô phỏng vỏ sò trắng + viền mảnh `black.opacity(0.18)` + shadow nhẹ.
     - Vòng tròn đánh dấu nước đi gần nhất (`store.showsLastMoveMarker && point == store.lastMovePoint`): stroke tròn tâm quân (trắng trên quân đen, đen trên quân trắng).
  5. Tương tác chuột macOS:
     - Dùng `.onContinuousHover` để tính `hoveredPoint: BoardPoint?` gần nhất (snap theo bước lưới) và vẽ bóng quân mờ (`opacity(0.38)`) tại giao điểm trống.
     - Dùng `SpatialTapGesture` để gọi `store.placeStone(at: tappedPoint)`.
  6. Hỗ trợ Accessibility cơ bản (`.accessibilityLabel("Bàn cờ vây \(store.configuration.boardSize.label)")`).

### 3.4. `App/Features/Match/MatchInspectorView.swift`
- Hiển thị trong `.inspector(isPresented: $store.showsInspector)` với `.inspectorColumnWidth(min: 260, ideal: 290, max: 340)`.
- Gồm 2 phần chính đặt trong `VStack(alignment: .leading, spacing: 16)`:
  1. **Khu vực Lượt & Tù binh:**
     - Tiêu đề section nhỏ: `"LƯỢT & TÙ BINH"` (`.caption`, `.semibold`, `.secondary`).
     - 2 thẻ `PlayerCardView` cho Đen (`Đi trước`) và Trắng (`Komi +\(formattedKomi)`):
       - Biểu tượng quân tròn 22×22pt.
       - Chấm xanh lá nhỏ + viền highlight `.tint` khi đang là lượt của bên đó.
       - Số tù binh bên phải dùng `.monospacedDigit()`.
  2. **Khu vực Lịch sử nước đi:**
     - Header: `"LỊCH SỬ NƯỚC ĐI"` bên trái, `"Nước \(store.moves.count)"` bên phải (`.monospacedDigit()`).
     - `ScrollView` + `LazyVStack` hiển thị `store.moves.reversed()` (nước mới nhất lên trên cùng), mỗi dòng gồm: số thứ tự, chấm màu quân, tên bên đi, và tọa độ (`.monospaced()`).
     - Nếu rỗng: hiển thị dòng chữ mờ `"Chưa có nước đi nào"`.
  - Nếu `store.statusMessage != nil`, hiển thị banner trạng thái nhỏ ở trên cùng Inspector.

### 3.5. `App/Features/Match/NewMatchSheet.swift`
- Nhận `@Bindable var store: MatchSessionStore` + `@Environment(\.dismiss) private var dismiss`.
- Khởi tạo bản nháp `@State private var draftConfig: MatchConfiguration` từ `store.configuration`.
- Bố cục gọn chuẩn macOS Sheet (`frame(width: 440)`):
  - Tiêu đề `"Bắt đầu ván cờ mới"` + mô tả ngắn.
  - Chọn kích thước bàn cờ dạng 3 card ngang (`9×9`, `13×13`, `19×19`) có trạng thái selected rõ ràng.
  - `Picker` chọn Bộ luật (`Luật Nhật Bản` / `Luật Trung Quốc`) — khi đổi bộ luật tự cập nhật `draftConfig.komi = ruleset.defaultKomi`.
  - `Picker` chọn Komi (`0.5`, `6.5`, `7.5`).
  - Dòng thông tin chế độ chơi: `"Hai người cùng máy"` (mặc định; hiển thị badge `"AI: Sắp có"` ở trạng thái disabled).
  - Hàng nút dưới cùng: `"Hủy"` (`.keyboardShortcut(.cancelAction)`) và `"Bắt đầu ván"` (`.buttonStyle(.glassProminent)` hoặc `.borderedProminent`, `.keyboardShortcut(.defaultAction)`).

### 3.6. `App/Features/Match/MatchWindowView.swift`
- Khởi tạo `@State private var store = MatchSessionStore()`.
- Layout chính:
  - `ZStack` chứa `GobanView(store: store)` căn giữa với nền cửa sổ hệ thống (`Color(nsColor: .windowBackgroundColor)`).
  - `.navigationTitle("Weiqi")`
  - `.navigationSubtitle(store.windowSubtitle)`
  - `.inspector(isPresented: $store.showsInspector) { MatchInspectorView(store: store) }`
  - `.toolbar`:
    - `ToolbarItem(placement: .navigation)`:
      - Nút `"Ván mới"` (`systemImage: "plus"`) mở `store.isShowingNewMatchSheet = true`.
    - `ToolbarItemGroup(placement: .primaryAction)`:
      - Nút `"Hoàn tác"` (`systemImage: "arrow.uturn.backward"`) gọi `store.undoLastMove()`, `.disabled(!store.canUndo)`.
      - Nút `"Pass"` gọi `store.passTurn()`.
      - Nút `"Tính điểm"` mở `store.isShowingScorePlaceholderAlert = true` (với `.buttonStyle(.glassProminent)` hoặc `.borderedProminent`).
    - `ToolbarItem(placement: .primaryAction)`:
      - Nút toggle Inspector (`systemImage: "sidebar.right"`) đảo `store.showsInspector`.
  - `.sheet(isPresented: $store.isShowingNewMatchSheet) { NewMatchSheet(store: store) }`
  - `.alert("Tính điểm", isPresented: $store.isShowingScorePlaceholderAlert)`: thông báo ngắn `"Tính năng tính điểm và đánh dấu quân chết sẽ được nối với WeiqiCore ở Mốc 1."`.
  - `.confirmationDialog("Xin thua ván hiện tại?", isPresented: $store.isShowingResignConfirmation)`: nút xác nhận gọi `store.resignCurrentPlayer()`.
  - Publish `store` qua `.focusedSceneValue(\.matchSession, store)` để `WeiqiCommands` điều khiển được cửa sổ đang focus.

### 3.7. `App/Platform/macOS/WeiqiCommands.swift`
- Khai báo `FocusedValueKey` cho `MatchSessionStore` (`matchSession`).
- `struct WeiqiCommands: Commands` với `@FocusedValue(\.matchSession) private var session`:
  1. Thay nhóm `CommandGroup(replacing: .newItem)` bằng các lệnh ván đấu (hoặc dùng `CommandMenu("Game")` + `CommandMenu("Moves")` + `CommandMenu("View")`, đảm bảo không xung đột phím tắt hệ thống):
     - **`CommandMenu("Game")`:**
       - `Ván mới…` (`⌘N`) → `session?.isShowingNewMatchSheet = true`
       - `Mở SGF…` (`⌘O`) → `.disabled(true)` (dành cho Mốc 3)
       - `Lưu SGF` (`⌘S`) → `.disabled(true)` (dành cho Mốc 3)
       - `Divider()`
       - `Tính điểm…` (`⌘E`) → `session?.isShowingScorePlaceholderAlert = true`
       - `Xin thua` → `session?.isShowingResignConfirmation = true`
     - **`CommandMenu("Moves")`:**
       - `Hoàn tác` (`⌘Z`) → `session?.undoLastMove()`, `.disabled(!(session?.canUndo ?? false))`
       - `Pass` (`⇧⌘P`) → `session?.passTurn()`
       - `Divider()`
       - `Toggle("Đánh dấu nước cuối", isOn: ...)`
       - `Toggle("Lịch sử nước đi", isOn: ...)` (`⌘L`) → liên kết `showsInspector`
     - **`CommandMenu("View")`:**
       - `Toggle("Tọa độ viền", isOn: ...)` (`⌘K`)
       - `Toggle("Hiện Inspector", isOn: ...)` (`⌘\`)
       - `Divider()`
       - `Menu("Kích thước bàn")`: `9×9` (`⌘1`), `13×13` (`⌘2`), `19×19` (`⌘3`)
       - `Menu("Chất liệu bàn")`: `Gỗ Kaya`, `Gỗ Sáng`, `Đá Slate`

### 3.8. `App/WeiqiApp.swift`
```swift
import SwiftUI

@main
struct WeiqiApp: App {
    var body: some Scene {
        WindowGroup {
            MatchWindowView()
        }
        .defaultSize(width: 1080, height: 740)
        .windowToolbarStyle(.unified)
        .commands {
            WeiqiCommands()
        }
    }
}
```

---

## 4. Ràng buộc & Tiêu chí nghiệm thu (Bắt buộc chạy lệnh kiểm chứng)

Sau khi viết xong code, chạy đủ 2 lệnh sau từ `/Users/nguyenthien1412/Documents/Weiqi` và đảm bảo **exit code = 0, không có lỗi biên dịch Swift 6**:

```sh
swift build --package-path Packages/WeiqiCore
xcodebuild -project Weiqi.xcodeproj -scheme Weiqi -destination 'generic/platform=macOS' -derivedDataPath DerivedData build
```

Nếu gặp API Liquid Glass khác tên nhỏ trong macOS 26 SDK (ví dụ `.buttonStyle(.glassProminent)` không tồn tại thì fallback sang `.buttonStyle(.borderedProminent)`), xử lý gọn và build lại đến khi pass 100%.

Khi hoàn tất, báo cáo ngắn gọn: danh sách file đã tạo/sửa/xóa và kết quả build.
```
