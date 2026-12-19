import Foundation

enum LearnLanguage: String, CaseIterable, Identifiable, Sendable {
    case en = "EN"
    case vi = "VI"

    var id: String { rawValue }
}

enum LearnL10n {
    // MARK: - UI Strings

    static func courseProgress(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Tiến độ khoá học" : "Course Progress"
    }

    static func chapterLabel(_ number: Int, title: String, lang: LearnLanguage) -> String {
        guard lang == .vi else { return "Chapter \(number): \(title)" }
        let viTitle = chapterTitle(number, fallback: title, lang: .vi)
        return "Chương \(number): \(viTitle)"
    }

    static func chapterTitle(_ number: Int, fallback: String, lang: LearnLanguage) -> String {
        guard lang == .vi else { return fallback }
        switch number {
        case 1: return "Kiến thức nền tảng"
        case 2: return "Nguyên lý cơ bản"
        case 3: return "Kỹ năng chiến thuật"
        case 4: return "Sơ cấp · Cấp độ 1"
        case 5: return "Sơ cấp · Cấp độ 2"
        case 6: return "Sơ cấp · Cấp độ 3"
        case 7: return "Sơ cấp · Cấp độ 4"
        default: return fallback
        }
    }

    static func chapterSubtitle(_ number: Int, fallback: String, lang: LearnLanguage) -> String {
        guard lang == .vi else { return fallback }
        switch number {
        case 1: return "7 bài · Luật chơi cốt lõi"
        case 2: return "18 bài · Khí, bắt quân & sống chết"
        case 3: return "29 bài · Chinh, Geta & Thủ cân"
        case 4: return "12 bài · OGS Tsumego"
        case 5: return "12 bài · OGS Tsumego"
        case 6: return "12 bài · OGS Tsumego"
        case 7: return "11 bài · OGS Tsumego"
        default: return fallback
        }
    }

    static func lessonHeader(_ lesson: LearnLesson, lang: LearnLanguage) -> String {
        "\(lesson.number) · \(lessonTitle(lesson, lang: lang))"
    }

    static func boardSubtitle(_ lesson: LearnLesson, lang: LearnLanguage) -> String {
        if lang == .vi {
            let color = lesson.playerColor == .black ? "Đen" : "Trắng"
            return "Bàn \(lesson.boardSize)×\(lesson.boardSize) · Cầm quân \(color)"
        }
        return "\(lesson.boardSize)×\(lesson.boardSize) Board · Play as \(lesson.playerColor.displayName)"
    }

    static func completedBadge(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Đã hoàn thành" : "Completed"
    }

    static func lessonSection(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Bài học" : "Lesson"
    }

    static func goalSection(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Mục tiêu" : "Goal"
    }

    static func hintButton(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Gợi ý" : "Hint"
    }

    static func resetButton(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Làm lại" : "Reset"
    }

    static func passButton(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Bỏ lượt" : "Pass"
    }

    static func previousButton(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Bài trước" : "Previous"
    }

    static func nextButton(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Bài tiếp" : "Next Lesson"
    }

    static func playBeginnerAI(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Đấu 9×9 với AI Tập sự" : "Play 9×9 vs Beginner AI"
    }

    static func hintBoardMessage(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Gợi ý: Hãy chú ý giao điểm được đánh dấu trên bàn cờ." : "Hint: Look at the highlighted intersection."
    }

    static func hintPassMessage(_ lang: LearnLanguage) -> String {
        lang == .vi ? "Gợi ý: Hãy thử bấm Bỏ lượt (Pass)." : "Hint: Try clicking Pass."
    }

    static func koIllegalMessage(_ lang: LearnLanguage) -> String {
        lang == .vi
            ? "Phạm luật Ko! Bạn phải đi một nước ở chỗ khác trước khi ăn lại đây."
            : "Illegal Ko recapture! You must play elsewhere before recapturing here."
    }

    static func selfCaptureIllegalMessage(_ lang: LearnLanguage) -> String {
        lang == .vi
            ? "Phạm luật tự sát: quân này sẽ không còn khí nào và không bắt được quân địch."
            : "Illegal self-capture: that stone would have 0 liberties and captures nothing."
    }

    static func defaultWrongMoveMessage(_ lang: LearnLanguage) -> String {
        lang == .vi
            ? "Chưa đúng rồi. Hãy quan sát kỹ khí và liên kết của các quân, hoặc bấm Gợi ý."
            : "Not quite. Try looking at the liberties and stone connections, or use Hint."
    }

    static func translateFeedback(_ text: String, lang: LearnLanguage) -> String {
        guard lang == .vi else { return text }
        if text == "Not quite. Try looking at the liberties and stone connections, or use Hint." {
            return defaultWrongMoveMessage(.vi)
        }
        return viFeedbackMap[text] ?? text
    }

    private static let viFeedbackMap: [String: String] = [
        "Great! You surrounded the empty intersection at C3. That empty space inside your wall is your territory.":
            "Tuyệt vời! Bạn đã bao vây giao điểm trống ở C3. Khoảng trống bên trong tường vây chính là đất của bạn.",
        "Illegal self-capture! Playing at C4 leaves your stone with 0 liberties and captures nothing.":
            "Phạm luật tự sát! Đi vào C4 sẽ khiến quân của bạn có 0 khí và không bắt được quân nào.",
        "Correct! You cannot play inside C4, so you attack from the outside.":
            "Chính xác! Không thể đi vào trong C4 nên bạn tấn công từ bên ngoài.",
        "Careful! Filling your own eye reduces your group's protection.":
            "Cẩn thận! Tự lấp mắt của mình sẽ làm giảm khả năng sống của nhóm quân.",
        "Well done! Your two eyes at C5 and E5 keep the top group alive forever.":
            "Làm tốt lắm! Hai mắt ở C5 và E5 giúp nhóm quân phía trên sống bất tử.",
        "Nice capture! You created a Ko. White cannot immediately recapture at D3 on the next turn.":
            "Bắt quân đẹp! Bạn đã tạo thế Ko. Trắng không thể ăn lại ngay ở D3 ở lượt tiếp theo.",
        "Good eye! Always check that your territory borders are completely sealed.":
            "Quan sát tốt! Luôn kiểm tra xem ranh giới đất đã được đóng kín hoàn toàn chưa.",
        "Exactly right! Passing when no useful moves remain ends the game cleanly.":
            "Chính xác! Bỏ lượt (Pass) khi không còn nước đi có lợi sẽ kết thúc ván cờ gọn gàng.",
        "Great opening move in the corner!":
            "Nước khai cuộc ở góc rất chuẩn!",
        "Good! White now has 3 liberties left.":
            "Tốt! Trắng giờ chỉ còn 3 khí.",
        "Connected! The three stones now share 8 liberties together.":
            "Đã nối! Ba quân giờ dùng chung 8 khí.",
        "Atari! White has only 1 liberty left.":
            "Atari! Trắng chỉ còn 1 khí duy nhất.",
        "Captured! Counting liberties accurately wins tactical fights.":
            "Bắt gọn! Đếm khí chính xác giúp bạn thắng các pha giao tranh.",
        "Captured! Corner stones have the fewest liberties.":
            "Bắt gọn! Quân ở góc có ít khí nhất.",
        "Clean capture! Both White stones are removed.":
            "Bắt đẹp! Cả hai quân Trắng đã bị nhấc khỏi bàn.",
        "Well played! Capturing White's stone immediately gives your B3 stone more liberties.":
            "Đánh hay lắm! Bắt quân Trắng giúp quân B3 của bạn có thêm khí ngay lập tức.",
        "Escaped! Your chain now has 3 liberties.":
            "Thoát rồi! Chuỗi quân của bạn giờ có 3 khí.",
        "Nice escape! Always check which way leads to open space.":
            "Thoát đẹp! Luôn kiểm tra hướng nào dẫn ra khoảng trống.",
        "Breakthrough! Capturing the surrounding stone saved your center stone.":
            "Phá vây thành công! Bắt quân vây đã cứu quân ở giữa của bạn.",
        "Solid connection! Your stones now form one unified group.":
            "Nối quân chắc chắn! Các quân của bạn đã thành một khối.",
        "Great cut! White's two stones are now separated.":
            "Cắt đẹp! Hai quân Trắng đã bị chia cắt.",
        "Legal and effective! Capturing takes priority over self-capture.":
            "Hợp lệ và hiệu quả! Bắt quân được ưu tiên hơn luật tự sát.",
        "Nice! Now you have a clean eye shape.":
            "Tốt! Giờ bạn đã có một hình mắt chuẩn.",
        "Ko captured! White cannot immediately retake at C3.":
            "Đã ăn Ko! Trắng không thể ăn lại ngay ở C3.",
        "Alive! Black now has two separate eyes at A5 and E5? Wait—A5 and C5/E5! White can never capture this group.":
            "Sống rồi! Đen đã có 2 mắt tách biệt, Trắng không bao giờ bắt được nhóm này.",
        "Two eyes! Your group is 100% alive.":
            "Hai mắt! Nhóm quân của bạn sống 100%.",
        "Vital point! White only has one eye left and cannot live.":
            "Điểm sống! Trắng chỉ còn 1 mắt và không thể sống.",
        "Atari! White is forced to run.":
            "Atari! Trắng buộc phải chạy.",
        "Keep chasing! White is driven toward the edge.":
            "Tiếp tục đuổi! Trắng đang bị ép sát ra cạnh bàn cờ.",
        "Trapped! White cannot escape in any direction.":
            "Bị nhốt rồi! Trắng không thể thoát theo hướng nào.",
        "Snapback! If White captures at C5, you immediately recapture all 3 White stones.":
            "Bắt ngược (Snapback)! Nếu Trắng ăn ở C5, bạn lập tức ăn ngược cả 3 quân Trắng.",
        "Great throw-in! White's group can no longer make two eyes.":
            "Ném quân tuyệt vời! Nhóm Trắng không thể tạo hai mắt nữa.",
        "Captured! White's shortage of liberties left them with no defense.":
            "Bắt gọn! Trắng thiếu khí nên không thể phòng thủ.",
        "Nice! White's A4 stone is in Atari and must connect at B4, destroying the eye.":
            "Hay lắm! Quân A4 của Trắng bị Atari và buộc phải nối ở B4, làm hỏng mắt.",
        "Vital point! White can only make one eye.":
            "Điểm sống! Trắng chỉ có thể tạo một mắt.",
        "Dead shape! White cannot make two eyes.":
            "Hình chết! Trắng không thể tạo hai mắt.",
        "Double Atari! One of White's stones will be captured.":
            "Atari kép! Một trong hai quân Trắng chắc chắn bị bắt.",
        "Solid Tiger's Mouth!":
            "Hình Miệng Hổ rất chắc chắn!",
        "Connected! Bamboo joints are super strong.":
            "Đã nối! Khớp Tre cực kỳ vững chắc.",
        "Good extension!":
            "Đi nước giãn quân hợp lý!",
        "Nice Hane! White's liberties are reduced.":
            "Nước Hane đẹp! Khí của Trắng đã bị giảm.",
        "Blocked! Your corner is safe.":
            "Đã chặn! Góc của bạn đã an toàn.",
        "Good cut!":
            "Cắt tốt!",
        "Smooth Knight's Move!":
            "Nước Mã (Keima) rất mượt!",
        "Good jump!":
            "Nước nhảy hợp lý!",
        "Great base!":
            "Tạo căn cứ vững chắc!",
        "Sharp wedge!":
            "Nước chêm (Warikomi) sắc bén!",
        "Effective clamp!":
            "Nước kẹp rất hiệu quả!",
        "Great squeeze!":
            "Ép quân (Shibori) rất hay!",
        "Nice!":
            "Tốt lắm!",
        "Alive with two eyes!":
            "Sống với hai mắt!",
        "White is dead!":
            "Trắng đã chết!",
        "Good descent!":
            "Nước đi xuống biên hợp lý!",
        "Good peep!":
            "Nước dòm (Peep) rất hay!",
        "Right direction!":
            "Đúng hướng rồi!",
        "Saved!":
            "Đã cứu được quân!",
        "Chapter 3 complete! Ready for Beginner Tsumego.":
            "Hoàn thành Chương 3! Sẵn sàng cho phần Tsumego Sơ cấp.",
        "Alive! B6 secures two eyes.":
            "Sống rồi! B6 đảm bảo đủ hai mắt.",
        "Well done! Taking the vital point C6 leaves White with only one eye.":
            "Làm tốt lắm! Chiếm điểm sống C6 khiến Trắng chỉ còn một mắt.",
        "Atari! White's two stones are captured.":
            "Atari! Hai quân Trắng đã bị bắt.",
        "Connected!":
            "Đã nối quân!",
        "Alive! Playing at C7 gives Black two clear eyes.":
            "Sống rồi! Đi vào C7 giúp Đen có hai mắt rõ ràng.",
        "Captured! Playing at A7 captures both White stones.":
            "Bắt gọn! Đi vào A7 bắt cả hai quân Trắng.",
        "Alive! Two separate eyes.":
            "Sống rồi! Hai mắt tách biệt.",
        "Killed!":
            "Đã giết được nhóm quân!",
        "Escaped!":
            "Đã thoát!",
        "Snapback!":
            "Bắt ngược!",
        "Clean cut!":
            "Cắt gọn!",
        "Double Atari!":
            "Atari kép!",
        "Alive!":
            "Sống rồi!",
        "Captured!":
            "Đã bắt gọn!",
        "Congratulations! You're ready to play a full 9×9 game against KataGo.":
            "Chúc mừng! Bạn đã sẵn sàng đấu một ván 9×9 hoàn chỉnh với KataGo.",
        "Well done! White is left with only one eye.":
            "Làm tốt lắm! Trắng chỉ còn lại một mắt.",
        "Atari! White's stones are captured.":
            "Atari! Các quân Trắng đã bị bắt.",
        "Solved! Great tactical reading.":
            "Giải chính xác! Khả năng đọc cờ rất tốt.",
        "Good move! Keep reading the sequence.":
            "Nước đi hay! Hãy tiếp tục đọc chuỗi nước tiếp theo."
    ]

    // MARK: - Lesson Content

    static func lessonTitle(_ lesson: LearnLesson, lang: LearnLanguage) -> String {
        guard lang == .vi else { return lesson.title }
        if let exact = viLessonTitles[lesson.id] {
            return exact
        }
        for (enPrefix, viPrefix) in viTemplateTitles where lesson.title.hasPrefix(enPrefix) {
            return lesson.title.replacingOccurrences(of: enPrefix, with: viPrefix)
        }
        return lesson.title
    }

    static func lessonIntro(_ lesson: LearnLesson, lang: LearnLanguage) -> String {
        guard lang == .vi else { return lesson.introText }
        if lesson.introText.hasPrefix("Official OGS puzzle (") {
            return lesson.introText
                .replacingOccurrences(of: "Official OGS puzzle (", with: "Bài tập OGS chính thức (")
                .replacingOccurrences(of: "). Read the board carefully and find the best move.", with: "). Hãy đọc kỹ bàn cờ và tìm nước đi tốt nhất.")
        }
        return viLessonIntros[lesson.id] ?? viTemplateIntros[lesson.introText] ?? lesson.introText
    }

    static func lessonGoal(_ lesson: LearnLesson, lang: LearnLanguage) -> String {
        guard lang == .vi else { return lesson.goalText }
        if lesson.goalText == "Black to play and solve the puzzle." {
            return "Đen đi trước và giải thế cờ."
        }
        if lesson.goalText == "White to play and solve the puzzle." {
            return "Trắng đi trước và giải thế cờ."
        }
        return viLessonGoals[lesson.id] ?? viTemplateGoals[lesson.goalText] ?? lesson.goalText
    }

    private static let viTemplateTitles: [String: String] = [
        "Make Two Eyes": "Tạo 2 mắt để sống",
        "Kill the Corner": "Giết quân trong góc",
        "Capturing Race": "Đua khí (Semeai)",
        "Connect Under": "Nối quân dưới biên",
        "Live in Corner": "Sống trong góc",
        "Corner Tesuji": "Thủ cân góc",
        "Straight Three": "Hình Ba Thẳng",
        "Double Atari Tesuji": "Thủ cân Atari kép"
    ]

    private static let viTemplateIntros: [String: String] = [
        "Black's corner group is surrounded by White. Find the move that secures two separate eyes.":
            "Nhóm quân Đen ở góc đang bị Trắng vây. Hãy tìm nước đi tạo đủ 2 mắt tách biệt.",
        "White has a wide eye space in the corner. Strike the vital point before White lives.":
            "Trắng có không gian mắt rộng ở góc. Hãy đánh vào điểm sống trước khi Trắng sống.",
        "In a capturing race (semeai), reduce the opponent's liberties from the outside.":
            "Trong cuộc đua khí (semeai), hãy giảm khí của đối thủ từ bên ngoài.",
        "Even when White blocks in the middle, connect underneath along the first line.":
            "Ngay cả khi Trắng chặn ở giữa, hãy nối quân ở dưới dọc theo hàng 1.",
        "White is pressing from the outside. Secure your second eye.":
            "Trắng đang ép từ bên ngoài. Hãy bảo vệ mắt thứ hai của bạn.",
        "Use the corner's shortage of liberties to capture White's stones.":
            "Tận dụng sự thiếu khí ở góc để bắt gọn các quân Trắng.",
        "A Straight Three space is dead if the attacker plays the center first.":
            "Hình Ba Thẳng sẽ chết nếu bên công đánh vào điểm giữa trước.",
        "Use Double Atari to win a stone.":
            "Dùng Atari kép để bắt quân đối thủ."
    ]

    private static let viTemplateGoals: [String: String] = [
        "Black to play and live.": "Đen đi trước và sống.",
        "Black to play and kill White's group.": "Đen đi trước và giết nhóm Trắng.",
        "Black to play and win the capturing race.": "Đen đi trước để thắng cuộc đua khí.",
        "Connect your two Black stones.": "Nối hai quân Đen của bạn.",
        "Black to play and capture.": "Đen đi trước và bắt quân.",
        "Play the vital point to kill White.": "Đánh vào điểm sống để giết Trắng.",
        "Play Double Atari.": "Đánh nước Atari kép."
    ]

    private static let viLessonTitles: [String: String] = [
        "1.1": "Làm quen Cờ Vây",
        "1.2": "Cấm tự sát",
        "1.3": "Mắt (Eyes)",
        "1.4": "Luật Ko (Cướp)",
        "1.5": "Lãnh thổ (Đất)",
        "1.6": "Kết thúc ván cờ",
        "1.7": "Bàn cờ & Khai cuộc",
        "2.1": "Khí (Liberties)",
        "2.2": "Chuỗi quân (Chains)",
        "2.3": "Atari (Báo động)",
        "2.4": "Đếm khí để bắt",
        "2.5": "Bắt 1 quân",
        "2.6": "Bắt cả chuỗi quân",
        "2.7": "Cùng Atari",
        "2.8": "Chạy thoát",
        "2.9": "Tìm đường thoát",
        "2.10": "Phá vòng vây",
        "2.11": "Nối quân",
        "2.12": "Cắt quân",
        "2.13": "Ngoại lệ tự sát",
        "2.14": "Tạo mắt chuẩn",
        "2.15": "Thực hành Ko",
        "2.16": "Nhóm quân sống",
        "2.17": "Hai mắt",
        "2.18": "Giết nhóm quân",
        "3.1": "Chinh (Ladder)",
        "3.2": "Geta (Lưới)",
        "3.3": "Bắt ngược (Snapback)",
        "3.4": "Ném quân (Throw-in)",
        "3.5": "Thiếu khí",
        "3.6": "Mắt giả",
        "3.7": "Thế Bent Four",
        "3.8": "Thế Bulky Five",
        "4.1": "Tạo 2 mắt để sống",
        "4.2": "Giết quân trong góc",
        "4.3": "Đua khí (Semeai)",
        "4.4": "Nối quân dưới biên",
        "4.5": "Sống trong góc",
        "4.6": "Thủ cân góc"
    ]

    private static let viLessonIntros: [String: String] = [
        "1.1": "Cờ Vây là trò chơi bao vây lãnh thổ. Hai bên lần lượt đặt quân Đen và Trắng lên các giao điểm trên bàn cờ.",
        "1.2": "Mỗi quân cờ cần ít nhất 1 giao điểm trống liền kề (gọi là khí) để tồn tại. Đặt quân vào chỗ không có khí mà không bắt được quân địch là tự sát (bị cấm).",
        "1.3": "Một giao điểm trống được bao kín hoàn toàn bởi quân mình gọi là 'mắt'. Nhóm quân có 2 mắt tách biệt sẽ sống bất tử.",
        "1.4": "Khi 1 quân ăn 1 quân tạo thế lặp lại (Ko), đối thủ không được ăn lại ngay lập tức ở lượt kế tiếp để tránh lặp vô tận.",
        "1.5": "Cuối ván, mỗi giao điểm trống bạn bao vây được tính 1 điểm đất, cộng thêm số quân địch đã bắt làm tù binh.",
        "1.6": "Khi ranh giới hai bên đã khép kín và không còn nước đi có lợi, hai bên bấm Bỏ lượt (Pass). Hai lần Pass liên tiếp sẽ kết thúc ván.",
        "1.7": "Đầu ván, góc là nơi dễ tạo đất nhất vì có 2 cạnh bàn cờ làm tường tự nhiên, tiếp đến là biên rồi mới tới trung tâm.",
        "2.1": "Mỗi quân cờ trên bàn cần các giao điểm trống liền kề (gọi là khí) để tồn tại. Một quân ở trung tâm có 4 khí.",
        "2.2": "Các quân cùng màu đặt sát nhau theo chiều ngang hoặc dọc sẽ nối thành một chuỗi (nhóm) và dùng chung toàn bộ khí.",
        "2.3": "Khi một quân hoặc chuỗi quân chỉ còn đúng 1 khí, nó đang ở trạng thái 'Atari' — chỉ cần 1 nước nữa là bị bắt.",
        "2.4": "Trước khi tấn công, hãy đếm số khí của đám quân địch. Chuỗi 2 quân Trắng này chỉ còn 1 khí duy nhất.",
        "2.5": "Quân ở góc ngay từ đầu chỉ có 2 khí nên rất dễ bị bao vây và bắt.",
        "2.6": "Khi một chuỗi quân mất hết khí cuối cùng, toàn bộ quân trong chuỗi đó sẽ bị bắt và nhấc khỏi bàn cờ cùng lúc.",
        "2.7": "Đôi khi cả quân mình và quân địch đều đang ở trạng thái Atari! Bên nào bắt trước sẽ thắng.",
        "2.8": "Khi quân của bạn bị Atari, bạn thường có thể cứu nó bằng cách đi tiếp ra giao điểm trống để tăng thêm khí.",
        "2.9": "Hãy tìm hướng duy nhất giúp quân của bạn mở rộng và có thêm khí.",
        "2.10": "Nếu bị bao vây, hãy quan sát các quân địch xung quanh — nếu có quân địch đang bị Atari, bắt nó sẽ mở đường thoát!",
        "2.11": "Giữ cho các quân của bạn liên kết với nhau giúp tránh bị đối thủ cắt thành nhiều nhóm yếu.",
        "2.12": "Cũng như bạn muốn nối quân mình, hãy tìm cách cắt rời quân đối thủ để họ phải phòng thủ hai nhóm riêng biệt.",
        "2.13": "Lưu ý: đi vào ô không có khí là phạm luật TRỪ KHI nước đi đó bắt được ngay quân của đối thủ.",
        "2.14": "Để tạo một mắt thật, bạn cần kiểm soát các giao điểm xung quanh để đối thủ không thể biến nó thành 'mắt giả'.",
        "2.15": "Thực hành nhận biết thế Ko. Ăn quân Trắng ở C3 khiến quân bạn bị Atari, nhưng Trắng phải đi chỗ khác trước.",
        "2.16": "Một nhóm quân có khoảng trống 3+ giao điểm thường có thể chia thành hai mắt để sống vô điều kiện.",
        "2.17": "Để sống, bạn phải tạo được hai mắt tách biệt. Nếu chỉ có một mắt, đối thủ sẽ dần bao vây và bắt bạn.",
        "2.18": "Để giết nhóm quân địch, hãy ngăn không cho họ tạo hai mắt bằng cách đánh vào điểm sống (vital point) bên trong.",
        "3.1": "Chinh (Shicho) là kỹ thuật đuổi bắt quân địch theo đường chéo bằng các nước Atari liên tiếp cho tới khi đụng cạnh bàn cờ.",
        "3.2": "Khi Chinh không thành công, bạn có thể vây lỏng quân địch từ xa bằng kỹ thuật Lưới (Geta).",
        "3.3": "Bắt ngược (Snapback) là hy sinh 1 quân cho địch ăn, sau đó lập tức ăn ngược lại cả đám quân địch.",
        "3.4": "Ném quân (Throw-in) vào không gian mắt của địch để làm giảm khí và biến mắt thật thành mắt giả.",
        "3.5": "Khi nhóm địch thiếu khí, họ không thể nối hoặc phòng thủ vì làm vậy sẽ tự đưa mình vào thế Atari.",
        "3.6": "Nếu các góc chéo của một mắt bị địch kiểm soát, đó là 'mắt giả' — các quân xung quanh không thực sự nối với nhau.",
        "3.7": "Thế 'Bent Four' ở góc sẽ sống nếu bỏ mặc, nhưng có thể bị giết nếu bên công đi vào điểm sống trước.",
        "3.8": "Thế 'Bulky Five' là hình chết kinh điển: đánh vào trung tâm chữ T sẽ ngăn bên thủ tạo hai mắt.",
        "3.9": "Atari kép đe dọa hai nhóm quân địch cùng lúc — đối thủ chỉ có thể cứu được một bên.",
        "3.10": "Hình Miệng Hổ bảo vệ điểm cắt: nếu đối thủ bước vào sẽ lập tức bị Atari.",
        "3.11": "Khớp Tre (Bamboo Joint) là kiểu nối quân không thể bị cắt giữa hai bức tường song song.",
        "3.12": "Tránh tạo Tam Giác Rỗng khi còn nước đi hiệu quả hơn — hãy giãn quân ra.",
        "3.13": "Nước Hane bẻ vòng quanh quân địch để hạn chế khí của họ dọc theo biên.",
        "3.14": "Khi đối thủ đẩy dọc theo hàng 2, hãy chặn lại để bảo vệ đất ở góc.",
        "3.15": "Quân đi chéo có hai điểm cắt. Tấn công một điểm thường mở ra giao tranh có lợi.",
        "3.16": "Nước Mã (Keima) là cách nhanh và linh hoạt để mở rộng hoặc vây góc.",
        "3.17": "Nước nhảy 1 ô (Ikken-tobi) là cách cân bằng và vững chắc để chạy ra trung tâm.",
        "3.18": "Dọc theo biên, nước giãn 2 ô tạo thành căn cứ ổn định.",
        "3.19": "Nước chêm (Warikomi) chia cắt hai quân địch bằng cách đánh thẳng vào giữa.",
        "3.20": "Nước kẹp (Hasami-tsuke) bên dưới hoặc bên cạnh quân địch giúp thu hẹp không gian mắt của họ.",
        "3.21": "Ép quân (Shibori) buộc đối thủ phải co cụm vào hình nặng và ít khí.",
        "3.22": "Sau khi thí quân, đôi khi bạn có thể đánh luồn dưới hình quân vừa bị bắt của địch.",
        "3.23": "Đảm bảo nhóm quân của bạn có đủ hai mắt bằng cách nối ở điểm sống.",
        "3.24": "Dùng nước ném quân (Throw-in) để ép góc của Trắng chỉ còn một mắt.",
        "3.25": "Đi xuống hàng 1 giúp giữ khí hoặc tạo không gian mắt trong góc.",
        "3.26": "Nước dòm (Peep) đe dọa cắt, buộc đối thủ phải phòng thủ bị động.",
        "3.27": "Đánh Atari từ phía sau để ép đối thủ chạy về phía bức tường mạnh của bạn.",
        "3.28": "Khi gặp nguy hiểm, hãy kiểm tra xem bắt một quân địch bên cạnh có cứu được nhóm mình không.",
        "3.29": "Kết hợp các kỹ năng cơ bản vừa học để bắt gọn quân địch.",
        "4.1": "Nhóm quân Đen ở góc đang bị Trắng vây. Hãy tìm nước đi tạo đủ 2 mắt tách biệt.",
        "4.2": "Trắng có không gian mắt rộng ở góc. Nếu Trắng đi vào C6, Trắng sẽ sống. Hãy đi trước để giết nhóm Trắng.",
        "4.3": "Trong cuộc đua khí (semeai), hãy giảm khí của đối thủ từ bên ngoài.",
        "4.4": "Ngay cả khi Trắng chặn ở giữa, bạn vẫn có thể nối quân ở dưới dọc theo hàng 1.",
        "4.5": "Trắng đang ép từ bên ngoài. Hãy bảo vệ mắt thứ hai trước khi Trắng kịp phá.",
        "4.6": "Tận dụng sự thiếu khí ở góc để bắt gọn các quân Trắng."
    ]

    private static let viLessonGoals: [String: String] = [
        "1.1": "Đặt quân Đen vào giao điểm D3 (được đánh dấu) để khép kín vòng vây.",
        "1.2": "Không được đi vào C4 (tự sát). Hãy đánh vào B5 từ bên ngoài để giảm khí của Trắng.",
        "1.3": "Đừng tự lấp mắt của mình! Hãy đi vào D3 để mở rộng đất phía dưới.",
        "1.4": "Ăn quân Trắng ở D3 bằng cách đánh vào C3.",
        "1.5": "Trắng quên đóng biên dưới ở D1! Hãy đánh vào D1 để xâm nhập đất Trắng.",
        "1.6": "Đất hai bên đã kín hoàn toàn. Bấm 'Bỏ lượt' (Pass) để kết thúc ván.",
        "1.7": "Đi nước khai cuộc vào một trong các điểm góc 3-3 hoặc 4-4 (ví dụ C7 hoặc G7).",
        "2.1": "Chiếm 1 trong 4 khí của quân Trắng bằng cách đặt quân sát bên cạnh.",
        "2.2": "Nối hai quân Đen ở B3 và D3 thành một chuỗi vững chắc bằng cách đi vào C3.",
        "2.3": "Đưa quân Trắng ở C3 vào thế Atari bằng cách lấy 1 trong 2 khí còn lại.",
        "2.4": "Đánh vào khí cuối cùng của chuỗi Trắng (D4) để bắt cả 2 quân.",
        "2.5": "Bắt quân Trắng ở góc E5 bằng cách lấy khí cuối cùng ở E4.",
        "2.6": "Bắt cả chuỗi quân Trắng bằng cách đánh vào D3.",
        "2.7": "Quân bạn ở B3 và quân Trắng ở C3 đều đang Atari. Hãy bắt quân Trắng bằng cách đi vào D3!",
        "2.8": "Quân Đen ở C3 đang bị Atari! Hãy chạy ra D3 để thoát.",
        "2.9": "Cứu quân Đen ở B4 bằng cách chạy ra C4.",
        "2.10": "Bắt quân Trắng ở D3 bằng cách đánh vào E3 để phá vòng vây.",
        "2.11": "Trắng đang dọa cắt giữa C4 và C2. Hãy đi vào C3 để nối quân.",
        "2.12": "Đánh vào C3 để cắt rời hai quân Trắng!",
        "2.13": "Đi vào A5 trông giống tự sát, nhưng thực ra bắt được 2 quân Trắng ở B5 và A4! Hãy đi vào A5.",
        "2.14": "Hoàn thiện mắt thứ hai ở góc trên phải bằng cách đi vào D4.",
        "2.15": "Đánh vào B3 để bắt quân Trắng ở C3 và tạo thế Ko.",
        "2.16": "Chia khoảng trống phía trên thành 2 mắt! Đi vào C5 để sống.",
        "2.17": "Đi vào C4 để hoàn thiện mắt thứ hai và giúp nhóm quân sống.",
        "2.18": "Đánh vào C5 để phá không gian mắt của Trắng.",
        "3.1": "Bắt đầu thế Chinh bằng cách đánh vào D3 để Atari và ép Trắng ra cạnh bàn cờ.",
        "3.2": "Vây quân Trắng ở D4 bằng nước Geta chéo tại E5.",
        "3.3": "Đánh vào C5 để thí 1 quân và tạo thế bắt ngược (Snapback).",
        "3.4": "Ném quân vào C5 để phá hình mắt của Trắng.",
        "3.5": "Đánh vào A5 để đưa Trắng vào thế Atari.",
        "3.6": "Đánh vào A5 để Atari quân góc của Trắng và lộ ra mắt giả ở B4.",
        "3.7": "Đánh vào điểm sống B4 để giết nhóm quân góc của Trắng.",
        "3.8": "Đánh vào điểm sống trung tâm B4 để giết nhóm quân Trắng.",
        "3.9": "Đánh vào D5 để đưa cả hai quân Trắng vào thế Atari.",
        "3.10": "Tạo hình Miệng Hổ ở C4 để bảo vệ quân của bạn.",
        "3.11": "Hoàn thiện Khớp Tre ở E4.",
        "3.12": "Giãn quân gọn gàng ra D3 để giữ áp lực lên Trắng.",
        "3.13": "Đánh nước Hane ở D6.",
        "3.14": "Chặn Trắng ở B6.",
        "3.15": "Cắt liên kết chéo của Trắng ở D5.",
        "3.16": "Đi nước Mã (Keima) ở E6.",
        "3.17": "Nhảy ra C6.",
        "3.18": "Giãn 2 ô ra E5.",
        "3.19": "Chêm vào giữa hai quân Trắng ở C5.",
        "3.20": "Kẹp ở B6.",
        "3.21": "Ép từ phía trên ở B7.",
        "3.22": "Đánh vào A6 để bắt quân.",
        "3.23": "Đánh vào C6 để sống.",
        "3.24": "Ném quân vào C7.",
        "3.25": "Đi xuống B7.",
        "3.26": "Dòm (Peep) ở C4.",
        "3.27": "Đánh Atari từ D5.",
        "3.28": "Bắt quân Trắng ở D6.",
        "3.29": "Bắt hai quân Trắng ở E5.",
        "4.1": "Đen đi trước và sống.",
        "4.2": "Đen đi trước và giết nhóm Trắng.",
        "4.3": "Đen đi trước để thắng cuộc đua khí.",
        "4.4": "Nối hai quân Đen ở B6 và D6.",
        "4.5": "Đen đi trước và sống.",
        "4.6": "Đen đi trước bắt nhóm quân Trắng trong góc."
    ]
}
