import Foundation

enum KataGoMoveResult: Sendable {
    case move(BoardPoint)
    case pass
    case resign
}

enum KataGoError: LocalizedError, Sendable {
    case binaryNotFound
    case modelNotFound
    case engineNotRunning
    case gtpError(String)
    case invalidMoveResponse(String)

    var errorDescription: String? {
        switch self {
        case .binaryNotFound:
            "KataGo binary not found. Install via `brew install katago`."
        case .modelNotFound:
            "KataGo neural network model (.bin.gz) not found."
        case .engineNotRunning:
            "KataGo engine is not running."
        case .gtpError(let message):
            "KataGo error: \(message)"
        case .invalidMoveResponse(let raw):
            "Unexpected KataGo move: \(raw)"
        }
    }
}

actor KataGoEngine {
    private var process: Process?
    private var stdinHandle: FileHandle?
    private var stdoutHandle: FileHandle?
    private var readBuffer = Data()
    private var currentBoardSize: Int = 9

    private static let columnLetters = Array("ABCDEFGHJKLMNOPQRST")

    deinit {
        process?.terminate()
    }

    static func locateBinary() -> URL? {
        let candidates = [
            Bundle.main.url(forResource: "katago", withExtension: nil),
            URL(fileURLWithPath: "/opt/homebrew/bin/katago"),
            URL(fileURLWithPath: "/usr/local/bin/katago")
        ].compactMap { $0 }

        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    static func locateModel() -> URL? {
        let fm = FileManager.default
        let appSupportModels = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Weiqi/Models", isDirectory: true)

        let searchDirs = [
            appSupportModels,
            URL(fileURLWithPath: "/opt/homebrew/share/katago", isDirectory: true),
            URL(fileURLWithPath: "/usr/local/share/katago", isDirectory: true),
            Bundle.main.resourceURL
        ].compactMap { $0 }

        for dir in searchDirs {
            let resolvedDir = dir.resolvingSymlinksInPath()
            guard let files = try? fm.contentsOfDirectory(at: resolvedDir, includingPropertiesForKeys: nil) else {
                continue
            }
            let models = files.filter { $0.lastPathComponent.hasSuffix(".bin.gz") || $0.lastPathComponent.hasSuffix(".txt.gz") }
            if let preferred = models.first(where: { $0.lastPathComponent.hasPrefix("kata1-") }) {
                return preferred
            }
            if let first = models.first {
                return first
            }
        }
        return nil
    }

    static func ensureConfigFile(maxVisits: Int, filename: String = "gtp_weiqi.cfg") throws -> URL {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Weiqi", isDirectory: true)
        try fm.createDirectory(at: appSupport, withIntermediateDirectories: true)
        let configURL = appSupport.appendingPathComponent(filename)

        let configText = """
        logAllGTPCommunication = false
        logSearchInfo = false
        logToStderr = false
        rules = japanese
        allowResignation = true
        resignThreshold = -0.92
        resignConsecTurns = 3
        maxVisits = \(maxVisits)
        numSearchThreads = 4
        nnCacheSizePowerOfTwo = 18
        nnMutexPoolSizePowerOfTwo = 15
        ponderingEnabled = false
        """
        try configText.write(to: configURL, atomically: true, encoding: .utf8)
        return configURL
    }

    func start(
        boardSize: Int, komi: Double, ruleset: Ruleset, difficulty: AIDifficulty,
        configFilename: String = "gtp_weiqi.cfg"
    ) throws {
        stop()

        guard let binaryURL = Self.locateBinary() else {
            throw KataGoError.binaryNotFound
        }
        guard let modelURL = Self.locateModel() else {
            throw KataGoError.modelNotFound
        }
        let configURL = try Self.ensureConfigFile(maxVisits: difficulty.maxVisits, filename: configFilename)

        let proc = Process()
        proc.executableURL = binaryURL
        proc.arguments = [
            "gtp",
            "-model", modelURL.path,
            "-config", configURL.path
        ]

        let inPipe = Pipe()
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardInput = inPipe
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        errPipe.fileHandleForReading.readabilityHandler = { handle in
            _ = handle.availableData
        }

        try proc.run()

        self.process = proc
        self.stdinHandle = inPipe.fileHandleForWriting
        self.stdoutHandle = outPipe.fileHandleForReading
        self.readBuffer = Data()
        self.currentBoardSize = boardSize

        _ = try sendCommand("boardsize \(boardSize)")
        _ = try sendCommand("clear_board")
        _ = try sendCommand("komi \(String(format: "%.1f", komi))")
        let rulesArg = ruleset == .chinese ? "chinese" : "japanese"
        _ = try? sendCommand("kata-set-rules \(rulesArg)")
        _ = try? sendCommand("kata-set-param maxVisits \(difficulty.maxVisits)")
    }

    func stop() {
        if let proc = process, proc.isRunning {
            try? writeLine("quit")
            proc.terminate()
        }
        process = nil
        stdinHandle = nil
        stdoutHandle = nil
        readBuffer.removeAll()
    }

    func setDifficulty(_ difficulty: AIDifficulty) throws {
        _ = try sendCommand("kata-set-param maxVisits \(difficulty.maxVisits)")
    }

    func play(color: StoneColor, point: BoardPoint?, boardSize: Int) throws {
        try Task.checkCancellation()
        let colorToken = color == .black ? "B" : "W"
        let coord = point?.coordinateLabel(boardSize: boardSize) ?? "PASS"
        _ = try sendCommand("play \(colorToken) \(coord)")
    }

    func genmove(color: StoneColor, boardSize: Int) throws -> KataGoMoveResult {
        try Task.checkCancellation()
        let colorToken = color == .black ? "B" : "W"
        return try moveResult(from: sendCommand("genmove \(colorToken)"), boardSize: boardSize)
    }

    private func moveResult(from reply: String, boardSize: Int) throws -> KataGoMoveResult {
        let trimmed = reply.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if trimmed == "PASS" {
            return .pass
        }
        if trimmed == "RESIGN" {
            return .resign
        }
        guard let point = parseGTPPoint(trimmed, boardSize: boardSize) else {
            throw KataGoError.invalidMoveResponse(reply)
        }
        return .move(point)
    }

    func syncBoard(moves: [MoveRecord], boardSize: Int, initialStones: [BoardPoint: StoneColor] = [:]) throws {
        try Task.checkCancellation()
        _ = try sendCommand("clear_board")
        if !initialStones.isEmpty {
            let placements = initialStones.map { point, color in
                let token = color == .black ? "B" : "W"
                return "\(token) \(point.coordinateLabel(boardSize: boardSize))"
            }
            _ = try sendCommand("set_position " + placements.joined(separator: " "))
        }
        for move in moves {
            try play(color: move.color, point: move.point, boardSize: boardSize)
        }
    }

    struct PositionAnalysis: Sendable {
        let blackWinrate: Double
        let blackLead: Double
        let bestMove: BoardPoint?
    }

    func analyzePosition(for color: StoneColor, boardSize: Int) throws -> PositionAnalysis {
        try Task.checkCancellation()
        let player = color == .black ? "B" : "W"
        let search = try sendCommand("kata-search \(player)")
        let bestPoint: BoardPoint? = switch try moveResult(from: search, boardSize: boardSize) {
        case .move(let pt): pt
        case .pass, .resign: nil
        }

        let raw = try sendCommand("kata-raw-nn \(player) 0")

        var whiteWin = 0.5
        var whiteLead = 0.0

        for line in raw.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("whiteWin ") {
                whiteWin = Double(trimmed.dropFirst("whiteWin ".count)) ?? 0.5
            } else if trimmed.hasPrefix("whiteLead ") {
                whiteLead = Double(trimmed.dropFirst("whiteLead ".count)) ?? 0.0
            }
        }

        return PositionAnalysis(
            blackWinrate: max(0, min(1, 1.0 - whiteWin)),
            blackLead: -whiteLead,
            bestMove: bestPoint
        )
    }

    func estimateScore(for position: ScoreEstimatePosition) throws -> ScoreEstimate {
        try Task.checkCancellation()
        let boardSize = position.boardSize
        if process?.isRunning != true {
            try start(
                boardSize: boardSize, komi: position.komi, ruleset: position.ruleset, difficulty: .beginner,
                configFilename: "gtp_weiqi_score.cfg"
            )
        }
        if currentBoardSize != boardSize {
            _ = try sendCommand("boardsize \(boardSize)")
            currentBoardSize = boardSize
        }
        _ = try sendCommand("komi \(position.komi)")
        let rules = position.ruleset == .chinese ? "chinese" : "japanese"
        _ = try sendCommand("kata-set-rules \(rules)")
        try syncBoard(moves: position.moves, boardSize: boardSize, initialStones: position.initialStones)
        let player = position.playerToMove == .black ? "B" : "W"
        let response = try sendCommand("kata-raw-nn \(player) 0")
        return try ScoreEstimate.fromKataGo(response, for: position)
    }

    // MARK: - GTP I/O

    private func writeLine(_ command: String) throws {
        guard let stdinHandle, let proc = process, proc.isRunning else {
            throw KataGoError.engineNotRunning
        }
        let data = Data((command + "\n").utf8)
        try stdinHandle.write(contentsOf: data)
    }

    private func sendCommand(_ command: String) throws -> String {
        try writeLine(command)

        guard let stdoutHandle else {
            throw KataGoError.engineNotRunning
        }

        let delimiter = Data("\n\n".utf8)
        while true {
            if let range = readBuffer.range(of: delimiter) {
                let responseData = readBuffer.subdata(in: readBuffer.startIndex..<range.lowerBound)
                readBuffer.removeSubrange(readBuffer.startIndex..<range.upperBound)
                let text = String(data: responseData, encoding: .utf8) ?? ""
                return try parseGTPResponse(text)
            }

            let chunk = stdoutHandle.availableData
            if chunk.isEmpty {
                throw KataGoError.engineNotRunning
            }
            readBuffer.append(chunk)
        }
    }

    private func parseGTPResponse(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("=") {
            return String(trimmed.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if trimmed.hasPrefix("?") {
            let errMsg = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
            throw KataGoError.gtpError(errMsg)
        }
        return trimmed
    }

    private func parseGTPPoint(_ coord: String, boardSize: Int) -> BoardPoint? {
        guard let first = coord.first,
              let col = Self.columnLetters.firstIndex(of: first),
              let rowNumber = Int(coord.dropFirst()),
              rowNumber >= 1, rowNumber <= boardSize else {
            return nil
        }
        let row = boardSize - rowNumber
        guard col >= 0, col < boardSize, row >= 0, row < boardSize else { return nil }
        return BoardPoint(row: row, col: col)
    }
}
