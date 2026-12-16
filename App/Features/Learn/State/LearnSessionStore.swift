import Foundation
import Observation

@Observable
@MainActor
final class LearnSessionStore {
    let chapters: [LearnChapter]
    let progress = LearnProgressStore.shared

    var language: LearnLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "weiqi.learn.language")
        }
    }

    private(set) var selectedChapterID: String
    private(set) var selectedLesson: LearnLesson
    private(set) var stones: [BoardPoint: StoneColor]
    private(set) var currentTurn: StoneColor
    private(set) var lastMovePoint: BoardPoint?
    private(set) var activeMarkers: [BoardMarker]
    private(set) var hintPoint: BoardPoint?
    private(set) var feedbackMessage: String?
    private(set) var feedbackIsPositive: Bool?
    private(set) var isCompleted: Bool = false
    private(set) var isWaitingForReply: Bool = false
    private(set) var blackCaptures: Int = 0
    private(set) var whiteCaptures: Int = 0

    private var currentNodes: [LearnMoveNode]
    private var koPoint: BoardPoint?
    private var replyTask: Task<Void, Never>?

    init(chapters: [LearnChapter] = [
        Chapter1Fundamentals.chapter,
        Chapter2BasicPrinciples.chapter,
        Chapter3BasicSkills.chapter,
        Chapter4to7BeginnerLevels.chapter4,
        Chapter4to7BeginnerLevels.chapter5,
        Chapter4to7BeginnerLevels.chapter6,
        Chapter4to7BeginnerLevels.chapter7
    ]) {
        self.chapters = chapters
        let savedLang = UserDefaults.standard.string(forKey: "weiqi.learn.language")
        self.language = savedLang.flatMap(LearnLanguage.init(rawValue:)) ?? .en
        let firstChapter = chapters[0]
        let firstLesson = firstChapter.lessons[0]
        self.selectedChapterID = firstChapter.id
        self.selectedLesson = firstLesson
        self.stones = firstLesson.initialStones
        self.currentTurn = firstLesson.initialTurn
        self.activeMarkers = firstLesson.markers
        self.currentNodes = firstLesson.solutionTree
    }

    var totalLessonCount: Int {
        chapters.reduce(0) { $0 + $1.lessons.count }
    }

    var completedLessonCount: Int {
        chapters.flatMap(\.lessons).filter { progress.isCompleted($0.id) }.count
    }

    var canLocalPlayerMove: Bool {
        !isCompleted && !isWaitingForReply && currentTurn == selectedLesson.playerColor
    }

    var allLessonsFlat: [(chapterID: String, lesson: LearnLesson)] {
        chapters.flatMap { chapter in
            chapter.lessons.map { (chapter.id, $0) }
        }
    }

    var canGoPrevious: Bool {
        guard let idx = allLessonsFlat.firstIndex(where: { $0.lesson.id == selectedLesson.id }) else { return false }
        return idx > 0
    }

    var canGoNext: Bool {
        guard let idx = allLessonsFlat.firstIndex(where: { $0.lesson.id == selectedLesson.id }) else { return false }
        return idx + 1 < allLessonsFlat.count
    }

    func selectLesson(_ lesson: LearnLesson, inChapterID chapterID: String? = nil) {
        replyTask?.cancel()
        isWaitingForReply = false

        if let chapterID {
            selectedChapterID = chapterID
        } else if let found = chapters.first(where: { $0.lessons.contains(where: { $0.id == lesson.id }) }) {
            selectedChapterID = found.id
        }

        selectedLesson = lesson
        stones = lesson.initialStones
        currentTurn = lesson.initialTurn
        lastMovePoint = nil
        activeMarkers = lesson.markers
        currentNodes = lesson.solutionTree
        hintPoint = nil
        feedbackMessage = nil
        feedbackIsPositive = nil
        isCompleted = false
        koPoint = nil
        blackCaptures = 0
        whiteCaptures = 0
    }

    func resetLesson() {
        selectLesson(selectedLesson, inChapterID: selectedChapterID)
    }

    func goToPreviousLesson() {
        let flat = allLessonsFlat
        guard let idx = flat.firstIndex(where: { $0.lesson.id == selectedLesson.id }), idx > 0 else { return }
        let prev = flat[idx - 1]
        selectLesson(prev.lesson, inChapterID: prev.chapterID)
    }

    func goToNextLesson() {
        let flat = allLessonsFlat
        guard let idx = flat.firstIndex(where: { $0.lesson.id == selectedLesson.id }), idx + 1 < flat.count else { return }
        let next = flat[idx + 1]
        selectLesson(next.lesson, inChapterID: next.chapterID)
    }

    func showHint() {
        guard !isCompleted else { return }
        if let correctNode = currentNodes.first(where: { $0.isCorrect }) {
            if let point = correctNode.point {
                hintPoint = point
                feedbackMessage = LearnL10n.hintBoardMessage(language)
                feedbackIsPositive = nil
            } else {
                feedbackMessage = LearnL10n.hintPassMessage(language)
                feedbackIsPositive = nil
            }
        }
    }

    func playMove(at point: BoardPoint) {
        guard canLocalPlayerMove else { return }
        guard point.row >= 0, point.row < selectedLesson.boardSize,
              point.col >= 0, point.col < selectedLesson.boardSize else { return }
        guard stones[point] == nil else { return }

        if point == koPoint {
            feedbackMessage = LearnL10n.koIllegalMessage(language)
            feedbackIsPositive = false
            return
        }

        // Check if this move is explicitly in the solution tree first (for self-capture / special lessons)
        let matchingNode = currentNodes.first(where: { $0.point == point })

        // Simulate board placement
        guard let result = applyMove(at: point, color: currentTurn, on: stones, boardSize: selectedLesson.boardSize) else {
            let raw = matchingNode?.feedback
            feedbackMessage = raw.map { LearnL10n.translateFeedback($0, lang: language) } ?? LearnL10n.selfCaptureIllegalMessage(language)
            feedbackIsPositive = false
            return
        }

        hintPoint = nil

        if let node = matchingNode {
            if node.isCorrect {
                commitMove(result: result, at: point, color: currentTurn)
                handleCorrectNode(node)
            } else {
                feedbackMessage = LearnL10n.translateFeedback(node.feedback, lang: language)
                feedbackIsPositive = false
            }
        } else {
            feedbackMessage = LearnL10n.translateFeedback(selectedLesson.wrongMoveFeedback, lang: language)
            feedbackIsPositive = false
        }
    }

    func playPass() {
        guard canLocalPlayerMove, selectedLesson.allowPass else { return }
        hintPoint = nil

        if let node = currentNodes.first(where: { $0.point == nil }) {
            if node.isCorrect {
                SoundManager.shared.playPass()
                currentTurn = currentTurn.opposite
                handleCorrectNode(node)
            } else {
                feedbackMessage = node.feedback
                feedbackIsPositive = false
            }
        } else {
            feedbackMessage = selectedLesson.wrongMoveFeedback
            feedbackIsPositive = false
        }
    }

    private func handleCorrectNode(_ node: LearnMoveNode) {
        feedbackMessage = LearnL10n.translateFeedback(node.feedback, lang: language)
        feedbackIsPositive = true
        if let override = node.markersOverride {
            activeMarkers = override
        }

        if let reply = node.opponentReply {
            isWaitingForReply = true
            let nextNodes = node.nextNodes
            replyTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(360))
                guard !Task.isCancelled, let self else { return }
                if let replyResult = self.applyMove(at: reply, color: self.currentTurn, on: self.stones, boardSize: self.selectedLesson.boardSize) {
                    self.commitMove(result: replyResult, at: reply, color: self.currentTurn)
                }
                self.isWaitingForReply = false
                self.currentNodes = nextNodes
                if nextNodes.isEmpty {
                    self.completeCurrentLesson()
                }
            }
        } else if node.nextNodes.isEmpty {
            completeCurrentLesson()
        } else {
            currentNodes = node.nextNodes
        }
    }

    private func completeCurrentLesson() {
        isCompleted = true
        progress.markCompleted(selectedLesson.id)
    }

    private func commitMove(result: MoveApplicationResult, at point: BoardPoint, color: StoneColor) {
        stones = result.stones
        koPoint = result.koPoint
        lastMovePoint = point
        if color == .black {
            blackCaptures += result.capturedCount
        } else {
            whiteCaptures += result.capturedCount
        }
        if result.capturedCount > 0 {
            SoundManager.shared.playCapture(count: result.capturedCount)
        } else {
            SoundManager.shared.playStone()
        }
        currentTurn = color.opposite
    }

    // MARK: - Go Rules Engine (5x5 / 7x7 / 9x9)

    private struct MoveApplicationResult {
        let stones: [BoardPoint: StoneColor]
        let capturedCount: Int
        let koPoint: BoardPoint?
    }

    private func applyMove(
        at point: BoardPoint,
        color: StoneColor,
        on board: [BoardPoint: StoneColor],
        boardSize: Int
    ) -> MoveApplicationResult? {
        var next = board
        next[point] = color

        var capturedPoints: [BoardPoint] = []
        for neighbor in neighbors(of: point, boardSize: boardSize) {
            guard next[neighbor] == color.opposite else { continue }
            let group = connectedGroup(from: neighbor, on: next, boardSize: boardSize)
            if group.liberties.isEmpty {
                for p in group.stones {
                    next.removeValue(forKey: p)
                    capturedPoints.append(p)
                }
            }
        }

        let ownGroup = connectedGroup(from: point, on: next, boardSize: boardSize)
        if ownGroup.liberties.isEmpty && capturedPoints.isEmpty {
            return nil
        }

        let nextKo: BoardPoint? = (capturedPoints.count == 1 && ownGroup.stones.count == 1 && ownGroup.liberties.count == 1)
            ? capturedPoints.first
            : nil

        return MoveApplicationResult(stones: next, capturedCount: capturedPoints.count, koPoint: nextKo)
    }

    private func neighbors(of point: BoardPoint, boardSize: Int) -> [BoardPoint] {
        let candidates = [
            BoardPoint(row: point.row - 1, col: point.col),
            BoardPoint(row: point.row + 1, col: point.col),
            BoardPoint(row: point.row, col: point.col - 1),
            BoardPoint(row: point.row, col: point.col + 1)
        ]
        return candidates.filter { $0.row >= 0 && $0.row < boardSize && $0.col >= 0 && $0.col < boardSize }
    }

    private func connectedGroup(
        from start: BoardPoint,
        on board: [BoardPoint: StoneColor],
        boardSize: Int
    ) -> (stones: Set<BoardPoint>, liberties: Set<BoardPoint>) {
        guard let color = board[start] else { return ([], []) }
        var visited: Set<BoardPoint> = [start]
        var liberties: Set<BoardPoint> = []
        var stack: [BoardPoint] = [start]

        while let current = stack.popLast() {
            for neighbor in neighbors(of: current, boardSize: boardSize) {
                if let neighborColor = board[neighbor] {
                    if neighborColor == color && !visited.contains(neighbor) {
                        visited.insert(neighbor)
                        stack.append(neighbor)
                    }
                } else {
                    liberties.insert(neighbor)
                }
            }
        }
        return (visited, liberties)
    }
}
