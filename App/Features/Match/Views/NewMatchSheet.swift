import SwiftUI

private enum PlayAsChoice: String, CaseIterable, Identifiable {
    case random = "Random"
    case black = "Black"
    case white = "White"

    var id: String { rawValue }
}

struct NewMatchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow
    @AppStorage("weiqi.app.language") private var appLanguage: String = "en"
    @State private var draftConfig = MatchConfiguration()
    @State private var playAsChoice: PlayAsChoice = .random

    private let komiOptions: [Double] = [0.5, 6.5, 7.5]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(AppL10n.t("New Match", "Ván đấu mới", lang: appLanguage))
                    .font(.title3.weight(.semibold))
                Text(AppL10n.t("Choose game mode and board settings.", "Chọn chế độ chơi và thiết lập bàn cờ.", lang: appLanguage))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(AppL10n.t("Game Mode", "Chế độ chơi", lang: appLanguage))
                    .font(.subheadline.weight(.medium))

                HStack(spacing: 10) {
                    ForEach(GameMode.allCases) { mode in
                        Button {
                            draftConfig.gameMode = mode
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: mode.systemImage)
                                    .font(.headline)
                                Text(mode.rawValue)
                                    .font(.subheadline.weight(.semibold))
                                Text(mode.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(draftConfig.gameMode == mode ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(draftConfig.gameMode == mode ? Color.accentColor : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if draftConfig.gameMode != .onlineOGS {
                VStack(alignment: .leading, spacing: 8) {
                    Text(AppL10n.t("Board Size", "Kích thước bàn cờ", lang: appLanguage))
                        .font(.subheadline.weight(.medium))

                    HStack(spacing: 10) {
                        ForEach(BoardSize.allCases) { size in
                            Button {
                                draftConfig.boardSize = size
                            } label: {
                                VStack(spacing: 4) {
                                    Text(size.label)
                                        .font(.headline)
                                    Text(size.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(draftConfig.boardSize == size ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(draftConfig.boardSize == size ? Color.accentColor : Color.clear, lineWidth: 1.5)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(spacing: 0) {
                    HStack {
                        Text("Ruleset")
                        Spacer()
                        Picker("Ruleset", selection: $draftConfig.ruleset) {
                            ForEach(Ruleset.allCases) { ruleset in
                                Text(ruleset.rawValue).tag(ruleset)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                        .onChange(of: draftConfig.ruleset) { _, newValue in
                            draftConfig.komi = newValue.defaultKomi
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    Divider()
                        .padding(.horizontal, 14)

                    HStack {
                        Text("Komi")
                        Spacer()
                        Picker("Komi", selection: $draftConfig.komi) {
                            ForEach(komiOptions, id: \.self) { value in
                                Text(value.formatted(.number.precision(.fractionLength(1)))).tag(value)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    if draftConfig.gameMode == .ai {
                        Divider()
                            .padding(.horizontal, 14)

                        HStack {
                            Text("AI Strength")
                            Spacer()
                            Picker("AI Strength", selection: $draftConfig.aiDifficulty) {
                                ForEach(AIDifficulty.allCases) { level in
                                    Text("\(level.rawValue) (\(level.subtitle))").tag(level)
                                }
                            }
                            .labelsHidden()
                            .fixedSize()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)

                        Divider()
                            .padding(.horizontal, 14)

                        HStack {
                            Text("Play As")
                            Spacer()
                            Picker("Play As", selection: $playAsChoice) {
                                ForEach(PlayAsChoice.allCases) { choice in
                                    Text(choice.rawValue).tag(choice)
                                }
                            }
                            .labelsHidden()
                            .fixedSize()
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .foregroundStyle(.secondary)
                    Text("Board size and rules are configured in the OGS Lobby.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)
            }

            HStack {
                Button {
                    openWindow(id: "learn")
                    dismiss()
                } label: {
                    Label(AppL10n.t("Learn Go", "Học Cờ Vây", lang: appLanguage), systemImage: "graduationcap")
                }

                Spacer()
                Button(AppL10n.t("Cancel", "Huỷ", lang: appLanguage)) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(draftConfig.gameMode == .onlineOGS
                    ? AppL10n.t("Open OGS Lobby", "Mở sảnh OGS", lang: appLanguage)
                    : AppL10n.t("Start Match", "Bắt đầu", lang: appLanguage)) {
                    if draftConfig.gameMode == .onlineOGS {
                        OGSClient.shared.pendingConfiguration = draftConfig
                        openWindow(id: "ogs-lobby")
                    } else {
                        var finalConfig = draftConfig
                        if finalConfig.gameMode == .ai {
                            switch playAsChoice {
                            case .random:
                                finalConfig.playerColor = Bool.random() ? .black : .white
                            case .black:
                                finalConfig.playerColor = .black
                            case .white:
                                finalConfig.playerColor = .white
                            }
                        }
                        openWindow(id: "match", value: finalConfig)
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
