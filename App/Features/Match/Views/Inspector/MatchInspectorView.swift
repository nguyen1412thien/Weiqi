import SwiftUI

struct MatchInspectorView: View {
    @Bindable var store: MatchSessionStore
    @State private var draftMessage: String = ""
    @AppStorage("weiqi.app.language") private var appLanguage: String = "en"
    private var coachLanguage: LearnLanguage { appLanguage == "vi" ? .vi : .en }
    @Namespace private var tabNamespace

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 4) {
                ForEach(InspectorTab.allCases) { tab in
                    let isSelected = store.selectedInspectorTab == tab
                    Button {
                        withAnimation(.snappy(duration: 0.22)) {
                            store.selectInspectorTab(tab)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            let tabTitle: String = {
                                if tab == .chat {
                                    if store.configuration.gameMode == .ai {
                                        return coachLanguage == .vi ? "HLV" : "Coach"
                                    }
                                    return AppL10n.t("Chat", "Trò chuyện", lang: appLanguage)
                                }
                                return AppL10n.t("Match", "Trận đấu", lang: appLanguage)
                            }()
                            Text(tabTitle)
                                .font(.subheadline.weight(isSelected ? .semibold : .medium))
                            if tab == .chat, store.hasUnreadChat {
                                Circle()
                                    .fill(.red)
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(.clear)
                                    .glassEffect(.regular.interactive(), in: .capsule)
                                    .matchedGeometryEffect(id: "inspector-tab", in: tabNamespace)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(Color.primary.opacity(0.06), in: .capsule)

            if store.configuration.gameMode == .onlineOGS {
                HStack(spacing: 6) {
                    Circle()
                        .fill(store.ogsClient.connectionState == .connected ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    if let gameId = store.configuration.ogsGameId {
                        Text("OGS #\(gameId)")
                            .font(.caption.weight(.semibold).monospacedDigit())
                    }
                    Spacer()
                    if !store.hasLoadedOGSGame {
                        if store.ogsClient.gameError != nil {
                            Button("Retry", action: store.retryLoadingOGSGame)
                                .controlSize(.small)
                        } else {
                            HStack(spacing: 6) {
                                Text(store.ogsClient.connectionState == .connected ? "Loading game…" : "Connecting…")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Button("Retry", action: store.retryLoadingOGSGame)
                                    .controlSize(.mini)
                            }
                        }
                    } else if let myColor = store.ogsClient.localPlayerColor {
                        Text("You: \(myColor.displayName)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    } else if store.isSpectatingOGS {
                        Text("Spectating")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Viewing game")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            if store.configuration.gameMode == .ai {
                HStack(spacing: 8) {
                    if store.isAIThinking {
                        ProgressView()
                            .controlSize(.small)
                        Text("KataGo is thinking…")
                            .font(.caption.weight(.medium))
                    } else {
                        Image(systemName: "cpu")
                            .font(.caption)
                            .foregroundStyle(.tint)
                        Text("KataGo · \(store.configuration.aiDifficulty.rawValue)")
                            .font(.caption.weight(.semibold))
                    }
                    Spacer()
                    Text("You: \(store.configuration.playerColor.displayName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            let onlineError = store.configuration.gameMode == .onlineOGS ? store.ogsClient.gameError : nil
            if let statusMessage = onlineError ?? store.statusMessage {
                Text(statusMessage)
                    .font(.callout)
                    .foregroundStyle(.primary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if store.configuration.gameMode == .onlineOGS,
               let myColor = store.ogsClient.localPlayerColor,
               let undoMove = store.ogsClient.pendingUndoMoveNumber {
                let isMyOwnRequest = undoMove == store.ogsClient.localRequestedUndoMoveNumber
                    || (undoMove > 0 && undoMove <= store.moves.count && store.moves[undoMove - 1].color == myColor)
                HStack {
                    if isMyOwnRequest {
                        Text("Undo requested (move \(undoMove)) — waiting for opponent…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Opponent requested undo (move \(undoMove))")
                            .font(.caption)
                        Spacer()
                        Button("Accept") {
                            store.acceptOGSUndo()
                        }
                        .controlSize(.small)
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if store.isMatchFinished {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        if store.configuration.gameMode == .onlineOGS, let winner = store.ogsClient.gameWinner {
                            Text("\(playerName(for: winner)) wins")
                                .font(.caption.weight(.semibold))
                            Text("\(playerName(for: winner.opposite)) loses")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            if let outcome = store.ogsClient.gameOutcome {
                                Text(outcome)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            Text(store.ogsClient.gameIsDraw ? "Draw" : store.ogsClient.gameOutcome ?? "Match Finished")
                                .font(.caption.weight(.semibold))
                        }
                        if store.showsPlayerControls && store.ogsClient.rematchSent {
                            Text("Rematch sent — waiting…")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if store.showsPlayerControls && !store.ogsClient.rematchSent {
                        Button("Rematch") {
                            store.requestRematch()
                        }
                        .controlSize(.small)
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(10)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if store.configuration.gameMode == .onlineOGS,
               store.showsPlayerControls,
               let invitation = store.ogsClient.incomingChallenge {
                let isRematch = store.isMatchFinished
                    && invitation.rematchGameId != nil
                    && invitation.rematchGameId == store.configuration.ogsGameId
                HStack(spacing: 8) {
                    Text(isRematch
                         ? "\(invitation.challengerName) invited you to a Rematch"
                         : "\(invitation.challengerName) challenged you")
                        .font(.caption)
                    Spacer()
                    Button("Decline") {
                        Task {
                            await store.ogsClient.declineIncomingChallenge()
                        }
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)

                    Button("Accept") {
                        store.acceptIncomingOGSChallenge()
                    }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                }
                .disabled(store.ogsClient.isRespondingToChallenge)
                .padding(10)
                .background(Color.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if store.configuration.gameMode == .onlineOGS, store.ogsClient.gamePhase == .stoneRemoval {
                HStack {
                    Text("Scoring phase")
                        .font(.caption.weight(.semibold))
                    Spacer()
                    if store.showsPlayerControls {
                        Button("Accept Score") {
                            store.acceptOGSScore()
                        }
                        .controlSize(.small)
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(10)
                .background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if store.selectedInspectorTab == .match {
                matchTabContent
            } else {
                chatTabContent
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .inspectorColumnWidth(min: 260, ideal: 290, max: 340)
    }

    private func playerName(for color: StoneColor) -> String {
        if store.configuration.gameMode == .ai {
            if color == store.configuration.playerColor {
                return "You"
            }
            return "KataGo (\(store.configuration.aiDifficulty.rawValue))"
        }
        guard store.configuration.gameMode == .onlineOGS else { return color.displayName }
        let name = color == .black ? store.ogsClient.blackPlayerName : store.ogsClient.whitePlayerName
        return name ?? color.displayName
    }

    @ViewBuilder
    private var matchTabContent: some View {
            VStack(alignment: .leading, spacing: 8) {
                Text("TURN & CAPTURES")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                TimelineView(.periodic(from: .now, by: 1.0)) { context in
                    VStack(spacing: 8) {
                        PlayerCardView(
                            color: .black,
                            name: playerName(for: .black),
                            subtitle: clockSubtitle(for: .black, now: context.date, defaultText: "Plays first"),
                            captures: store.blackCaptures,
                            isActive: !store.isMatchFinished && store.currentTurn == .black
                        )

                        PlayerCardView(
                            color: .white,
                            name: playerName(for: .white),
                            subtitle: clockSubtitle(for: .white, now: context.date, defaultText: "Komi +\(formattedKomi)"),
                            captures: store.whiteCaptures,
                            isActive: !store.isMatchFinished && store.currentTurn == .white
                        )
                    }
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("MOVE HISTORY")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Move \(store.moves.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if store.moves.isEmpty {
                    Text("No moves yet")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(.top, 8)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 4) {
                                ForEach(movePairs) { pair in
                                    HStack(spacing: 6) {
                                        Text("\(pair.number).")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .frame(width: 24, alignment: .leading)

                                        moveCell(
                                            move: pair.black,
                                            isSelected: store.effectiveViewingMoveNumber == pair.black.number
                                        )

                                        if let white = pair.white {
                                            moveCell(
                                                move: white,
                                                isSelected: store.effectiveViewingMoveNumber == white.number
                                            )
                                        } else {
                                            Text("—")
                                                .font(.callout.monospaced())
                                                .foregroundStyle(.tertiary)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .padding(.horizontal, 6)
                                                .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                                        }
                                    }
                                    .id(pair.id)
                                }
                            }
                        }
                        .onChange(of: store.moves.count) { _, _ in
                            if let lastId = movePairs.last?.id {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    proxy.scrollTo(lastId, anchor: .bottom)
                                }
                            }
                        }
                    }

                    replayBar
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 4)
                }
            }
    }

    @ViewBuilder
    private var chatTabContent: some View {
        VStack(spacing: 10) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(store.chatMessages) { message in
                            let isOutgoing: Bool = {
                                if store.configuration.gameMode == .onlineOGS, let myName = store.ogsClient.currentUser?.username {
                                    return message.senderName == myName
                                }
                                return message.sender == .black
                            }()
                            HStack {
                                if isOutgoing { Spacer(minLength: 36) }

                                VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 2) {
                                    Text(message.senderName ?? message.sender.displayName)
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 6)

                                    Text(message.text)
                                        .font(.callout)
                                        .foregroundStyle(isOutgoing ? .white : .primary)
                                        .textSelection(.enabled)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .fill(isOutgoing ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.primary.opacity(0.1)))
                                        )

                                    Text(message.timestamp.formatted(date: .omitted, time: .shortened))
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                        .padding(.horizontal, 6)
                                }

                                if !isOutgoing { Spacer(minLength: 36) }
                            }
                            .id(message.id)
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .bottom)
                                        .combined(with: .scale(scale: 0.8, anchor: isOutgoing ? .bottomTrailing : .bottomLeading))
                                        .combined(with: .opacity),
                                    removal: .opacity
                                )
                            )
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .overlay {
                    if store.chatMessages.isEmpty {
                        VStack(spacing: 6) {
                            Image(systemName: "bubble.left.and.bubble.right")
                                .font(.title2)
                                .foregroundStyle(.tertiary)
                            Text("No messages yet")
                                .font(.callout)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .onChange(of: store.chatMessages.count) { _, _ in
                    if let lastId = store.chatMessages.last?.id {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                            proxy.scrollTo(lastId, anchor: .bottom)
                        }
                    }
                }
            }

            if store.configuration.gameMode == .ai || store.configuration.gameMode == .onlineOGS {
                HStack(spacing: 8) {
                    if !store.isSpectatingOGS {
                        Button {
                            store.coachHint(language: coachLanguage)
                        } label: {
                            Label(AppL10n.t("Hint", "Gợi ý", lang: appLanguage), systemImage: "lightbulb")
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .glassEffect(.regular.interactive(), in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .disabled(store.isAIThinking)
                    }

                    Button {
                        store.coachEvaluate(language: coachLanguage)
                    } label: {
                        Label(AppL10n.t("Evaluate", "Đánh giá thế cờ", lang: appLanguage), systemImage: "chart.bar.xaxis")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isAIThinking)

                    Spacer()
                }
            }

            HStack(spacing: 8) {
                TextField(
                    store.configuration.gameMode == .ai
                        ? (coachLanguage == .vi ? "Hỏi HLV…" : "Ask Coach…")
                        : "Message…",
                    text: $draftMessage
                )
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .onSubmit(submitChat)

                Button(action: submitChat) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(
                            draftMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? AnyShapeStyle(.tertiary)
                            : AnyShapeStyle(Color.accentColor)
                        )
                }
                .buttonStyle(.plain)
                .disabled(draftMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.leading, 12)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
            .glassEffect(.regular, in: .capsule)
        }
    }

    @ViewBuilder
    private var replayBar: some View {
        let current = store.effectiveViewingMoveNumber
        let total = store.moves.count

        HStack(spacing: 10) {
            Button {
                store.jumpToStart()
            } label: {
                Image(systemName: "backward.end.fill")
            }
            .disabled(current == 0)

            Button {
                store.stepReplayBackward()
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(current == 0)

            Text("Move \(current) / \(total)")
                .font(.caption.weight(.medium).monospacedDigit())
                .foregroundStyle(store.isReviewingHistory ? Color.accentColor : .secondary)
                .frame(minWidth: 74)

            Button {
                store.stepReplayForward()
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(current >= total)

            Button {
                store.jumpToLatest()
            } label: {
                Image(systemName: "forward.end.fill")
            }
            .disabled(current >= total)
        }
        .buttonStyle(.plain)
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .glassEffect(.regular, in: .capsule)
    }

    private func submitChat() {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
            store.sendChatMessage(draftMessage)
        }
        draftMessage = ""
    }

    private var formattedKomi: String {
        store.configuration.komi.formatted(.number.precision(.fractionLength(1)))
    }

    private func clockSubtitle(for color: StoneColor, now: Date, defaultText: String) -> String {
        guard store.configuration.gameMode == .onlineOGS, let clock = store.ogsClient.clockState else {
            return defaultText
        }
        let rawBaseSeconds = color == .black ? clock.blackTimeLeft : clock.whiteTimeLeft
        let periods = color == .black ? clock.blackPeriodsLeft : clock.whitePeriodsLeft
        let periodTime = color == .black ? clock.blackPeriodTime : clock.whitePeriodTime
        let baseSeconds: Double = (rawBaseSeconds <= 0 && (periods ?? 0) > 0) ? Double(periodTime ?? 0) : rawBaseSeconds
        let isClockRunning = store.ogsClient.gamePhase == .play && store.currentTurn == color
        let elapsed = isClockRunning ? max(0, now.timeIntervalSince(clock.lastUpdate)) : 0
        let remaining = max(0, Int((baseSeconds - elapsed).rounded(.down)))
        if isClockRunning && store.ogsClient.localPlayerColor == color {
            SoundManager.shared.playCountdownTickIfNeeded(secondsRemaining: remaining)
        }

        let formatted: String
        if remaining >= 3600 {
            let hours = remaining / 3600
            let mins = (remaining % 3600) / 60
            formatted = String(format: "%dh %02dm", hours, mins)
        } else {
            let mins = remaining / 60
            let secs = remaining % 60
            formatted = String(format: "%d:%02d", mins, secs)
        }

        if let periods, periods > 0, let periodTime {
            return "\(formatted) · \(periods)×\(periodTime)s"
        }
        return formatted
    }

    private struct MovePair: Identifiable {
        let number: Int
        let black: MoveRecord
        let white: MoveRecord?
        var id: Int { number }
    }

    private var movePairs: [MovePair] {
        var pairs: [MovePair] = []
        var index = 0
        while index < store.moves.count {
            let blackMove = store.moves[index]
            let whiteMove = (index + 1 < store.moves.count) ? store.moves[index + 1] : nil
            pairs.append(MovePair(number: (index / 2) + 1, black: blackMove, white: whiteMove))
            index += 2
        }
        return pairs
    }

    @ViewBuilder
    private func moveCell(move: MoveRecord, isSelected: Bool) -> some View {
        Button {
            store.viewMove(at: move.number)
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(move.color == .black ? Color.black : Color.white)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.black.opacity(0.25), lineWidth: 0.75)
                    )
                    .frame(width: 9, height: 9)

                Text(move.notation(boardSize: store.configuration.boardSize.rawValue))
                    .font(.callout.monospaced())
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
