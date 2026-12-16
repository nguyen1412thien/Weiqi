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
        guard let engine = aiEngine, configuration.gameMode == .ai, !isMatchFinished else {
            isAIThinking = false
            return
        }
        isAIThinking = true
        let aiColor = configuration.playerColor.opposite
        let size = configuration.boardSize.rawValue
        do {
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
}
