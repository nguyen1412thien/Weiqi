import SwiftUI

struct MatchInspectorView: View {
    @Bindable var store: MatchSessionStore
    @State private var draftMessage: String = ""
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
                            Text(tab.rawValue)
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

            if let statusMessage = store.statusMessage {
                Text(statusMessage)
                    .font(.callout)
                    .foregroundStyle(.primary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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

    @ViewBuilder
    private var matchTabContent: some View {

            VStack(alignment: .leading, spacing: 8) {
                Text("TURN & CAPTURES")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                PlayerCardView(
                    color: .black,
                    subtitle: "Plays first",
                    captures: store.blackCaptures,
                    isActive: store.currentTurn == .black
                )

                PlayerCardView(
                    color: .white,
                    subtitle: "Komi +\(formattedKomi)",
                    captures: store.whiteCaptures,
                    isActive: store.currentTurn == .white
                )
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

                                        moveCell(move: pair.black, isLatest: pair.black.id == store.moves.last?.id)

                                        if let white = pair.white {
                                            moveCell(move: white, isLatest: white.id == store.moves.last?.id)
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
                            let isBlack = message.sender == .black
                            HStack {
                                if isBlack { Spacer(minLength: 36) }

                                VStack(alignment: isBlack ? .trailing : .leading, spacing: 2) {
                                    Text(message.text)
                                        .font(.callout)
                                        .foregroundStyle(isBlack ? .white : .primary)
                                        .textSelection(.enabled)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .fill(isBlack ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.primary.opacity(0.1)))
                                        )

                                    Text("\(message.sender.displayName) · \(message.timestamp.formatted(date: .omitted, time: .shortened))")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                        .padding(.horizontal, 4)
                                }

                                if !isBlack { Spacer(minLength: 36) }
                            }
                            .id(message.id)
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .bottom)
                                        .combined(with: .scale(scale: 0.8, anchor: isBlack ? .bottomTrailing : .bottomLeading))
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

            HStack(spacing: 8) {
                TextField("Message…", text: $draftMessage)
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

    private func submitChat() {
        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
            store.sendChatMessage(draftMessage)
        }
        draftMessage = ""
    }

    private var formattedKomi: String {
        store.configuration.komi.formatted(.number.precision(.fractionLength(1)))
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
    private func moveCell(move: MoveRecord, isLatest: Bool) -> some View {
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
                .fill(isLatest ? Color.primary.opacity(0.08) : Color.clear)
        )
    }
}

private struct PlayerCardView: View {
    let color: StoneColor
    let subtitle: String
    let captures: Int
    let isActive: Bool

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(
                    RadialGradient(
                        colors: color == .black
                            ? [Color(white: 0.34), Color(white: 0.08)]
                            : [Color.white, Color(white: 0.85)],
                        center: .topLeading,
                        startRadius: 1,
                        endRadius: 20
                    )
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color.black.opacity(color == .white ? 0.2 : 0.4), lineWidth: 0.8)
                )
                .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(color.displayName)
                        .font(.subheadline.weight(.semibold))
                    if isActive {
                        Text("Turn")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(.quaternary, in: Capsule())
                    }
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 0) {
                Text("\(captures)")
                    .font(.title3.weight(.semibold).monospacedDigit())
                Text("captures")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isActive ? Color.primary.opacity(0.08) : Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isActive ? Color.primary.opacity(0.18) : Color.clear, lineWidth: 1)
        )
        .opacity(isActive ? 1.0 : 0.82)
    }
}
