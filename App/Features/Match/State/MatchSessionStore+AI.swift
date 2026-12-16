import Foundation

extension MatchSessionStore {
    func startAIIfNeeded() {
        guard configuration.gameMode == .ai, startedAIConfigId != configuration.id else { return }
        stopAI()
        startedAIConfigId = configuration.id

        let engine = KataGoEngine()
        aiEngine = engine
        isAIThinking = true
        statusMessage = "Starting KataGo neural network…"

        let size = configuration.boardSize.rawValue
        let komi = configuration.komi
        let ruleset = configuration.ruleset
        let difficulty = configuration.aiDifficulty
        let playerColor = configuration.playerColor

        aiTask = Task { [weak self] in
            do {
                try await engine.start(boardSize: size, komi: komi, ruleset: ruleset, difficulty: difficulty)
                guard let self, !Task.isCancelled else { return }
                self.statusMessage = nil
                if playerColor == .white {
                    await self.requestAIMove()
                } else {
                    self.isAIThinking = false
                }
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.isAIThinking = false
                self.statusMessage = error.localizedDescription
            }
        }
    }

    func stopAI() {
        aiTask?.cancel()
        aiTask = nil
        isAIThinking = false
        startedAIConfigId = nil
        if let engine = aiEngine {
            aiEngine = nil
            Task {
                await engine.stop()
            }
        }
    }

    func requestAIMove() async {
        guard !Task.isCancelled else { return }
        guard let engine = aiEngine, configuration.gameMode == .ai, !isMatchFinished else {
            isAIThinking = false
            return
        }
        isAIThinking = true
        let aiColor = configuration.playerColor.opposite
        let size = configuration.boardSize.rawValue
        do {
            try? await Task.sleep(for: .milliseconds(550))
            guard !Task.isCancelled else { return }
            let result = try await engine.genmove(color: aiColor, boardSize: size)
            guard !Task.isCancelled else { return }
            isAIThinking = false
            viewingMoveIndex = nil
            switch result {
            case .move(let pt):
                let captured = applyMoveLocally(col: pt.col, row: pt.row)
                stonePlacement = StonePlacement(point: pt)
                SoundManager.shared.playStone()
                if captured > 0 {
                    SoundManager.shared.playCapture(count: captured)
                }
                statusMessage = nil
            case .pass:
                _ = applyMoveLocally(col: -1, row: -1)
                stonePlacement = nil
                SoundManager.shared.playPass()
                if moves.count >= 2, moves.suffix(2).allSatisfy({ $0.point == nil }) {
                    statusMessage = "Both players passed — ready to score."
                } else {
                    statusMessage = "KataGo passed."
                }
            case .resign:
                statusMessage = "KataGo resigned. \(configuration.playerColor.displayName) wins."
            }
        } catch {
            guard !Task.isCancelled else { return }
            isAIThinking = false
            statusMessage = error.localizedDescription
        }
    }

    func coachHint(language: LearnLanguage) {
        guard (configuration.gameMode == .ai || configuration.gameMode == .onlineOGS),
              !isAIThinking, !isReviewingHistory, !isMatchFinished else { return }
        let localColor: StoneColor
        if configuration.gameMode == .onlineOGS {
            guard let playerColor = ogsGame?.localPlayerColor else { return }
            localColor = playerColor
        } else {
            localColor = configuration.playerColor
        }
        guard currentTurn == localColor else {
            let msg = language == .vi ? "Chưa đến lượt của bạn." : "It's not your turn yet."
            appendCoachMessage(msg, language: language)
            return
        }
        let boardSize = configuration.boardSize.rawValue
        let turn = currentTurn
        let requestID = UUID()
        coachHintRequestID = requestID

        Task {
            do {
                let engine = try await ensureCoachEngine()
                guard coachHintRequestID == requestID else { return }
                let analysis = try await engine.analyzePosition(for: turn, boardSize: boardSize)
                guard coachHintRequestID == requestID else { return }
                coachHintPoint = analysis.bestMove
                let coord = analysis.bestMove?.coordinateLabel(boardSize: boardSize) ?? "Pass"
                let blackPct = Int((analysis.blackWinrate * 100).rounded())
                let playerPct = localColor == .black ? blackPct : (100 - blackPct)
                let zone: String = {
                    guard let pt = analysis.bestMove else { return "passing" }
                    let edgeDist = min(pt.row, pt.col, boardSize - 1 - pt.row, boardSize - 1 - pt.col)
                    if edgeDist <= 3 && (pt.row <= 3 || pt.row >= boardSize - 4) && (pt.col <= 3 || pt.col >= boardSize - 4) {
                        return "securing/contesting the corner"
                    } else if edgeDist <= 3 {
                        return "expanding along the side"
                    } else {
                        return "influencing the center"
                    }
                }()
                let text = language == .vi
                    ? "Gợi ý nước đi: Đánh tại \(coord) để \(zone == "securing/contesting the corner" ? "giữ/tranh góc" : zone == "expanding along the side" ? "mở rộng biên" : "phát triển trung tâm") (tỷ lệ thắng dự kiến: \(playerPct)%)."
                    : "Move Hint: Play at \(coord) — strong tactical choice for \(zone) (estimated winrate: \(playerPct)%)."
                appendCoachMessage(text, language: language)
            } catch {
                if coachHintRequestID == requestID {
                    appendCoachMessage(error.localizedDescription, language: language)
                }
            }
        }
    }

    func clearCoachHint() {
        coachHintPoint = nil
        coachHintRequestID = nil
    }

    func coachEvaluate(language: LearnLanguage) {
        guard (configuration.gameMode == .ai || configuration.gameMode == .onlineOGS), !isAIThinking else { return }
        let boardSize = configuration.boardSize.rawValue

        Task {
            do {
                let engine = try await ensureCoachEngine()
                let analysis = try await engine.analyzePosition(for: currentTurn, boardSize: boardSize)
                let blackPct = Int((analysis.blackWinrate * 100).rounded())
                let whitePct = 100 - blackPct
                let lead = abs(analysis.blackLead)
                let leaderEN = analysis.blackLead >= 0 ? "Black" : "White"
                let leaderVI = analysis.blackLead >= 0 ? "Đen" : "Trắng"
                let leadStr = String(format: "%.1f", lead)

                let text = language == .vi
                    ? "Đánh giá thế cờ: \(leaderVI) đang dẫn khoảng \(leadStr) điểm (Đen \(blackPct)% · Trắng \(whitePct)%)."
                    : "Position Evaluation: \(leaderEN) is ahead by ~\(leadStr) pts (Black \(blackPct)% · White \(whitePct)%)."
                appendCoachMessage(text, language: language)
            } catch {
                appendCoachMessage(error.localizedDescription, language: language)
            }
        }
    }

    private func ensureCoachEngine() async throws -> KataGoEngine {
        if let existing = aiEngine {
            if configuration.gameMode == .onlineOGS {
                try await existing.syncBoard(moves: moves, boardSize: configuration.boardSize.rawValue, initialStones: initialStones)
            }
            return existing
        }
        let engine = KataGoEngine()
        try await engine.start(
            boardSize: configuration.boardSize.rawValue,
            komi: configuration.komi,
            ruleset: configuration.ruleset,
            difficulty: .pro
        )
        try await engine.syncBoard(moves: moves, boardSize: configuration.boardSize.rawValue, initialStones: initialStones)
        aiEngine = engine
        return engine
    }

    func appendCoachMessage(_ text: String, language: LearnLanguage) {
        let sender = language == .vi ? "HLV" : "Coach"
        chatMessages.append(
            ChatMessage(
                sender: configuration.playerColor.opposite,
                senderName: sender,
                text: text
            )
        )
    }
}
