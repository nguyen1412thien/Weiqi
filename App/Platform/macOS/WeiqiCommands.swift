import SwiftUI

struct MatchSessionFocusedValueKey: FocusedValueKey {
    typealias Value = MatchSessionStore
}

extension FocusedValues {
    var matchSession: MatchSessionStore? {
        get { self[MatchSessionFocusedValueKey.self] }
        set { self[MatchSessionFocusedValueKey.self] = newValue }
    }
}

struct WeiqiCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    @FocusedValue(\.matchSession) private var session
    @AppStorage("weiqi.app.language") private var appLanguage: String = "en"
    private var showsPlayerControls: Bool { session?.showsPlayerControls ?? false }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}

        CommandGroup(replacing: .undoRedo) {
            Button("Undo") {
                session?.undoLastMove()
            }
            .keyboardShortcut("z", modifiers: .command)
            .disabled(!showsPlayerControls || !(session?.canUndo ?? false))
        }

        CommandMenu("Game") {
            Button(AppL10n.t("New Match…", "Ván đấu mới…", lang: appLanguage)) {
                openWindow(id: "new-match")
            }
            .keyboardShortcut("n", modifiers: .command)

            Button(AppL10n.t("Learn Go…", "Học Cờ Vây…", lang: appLanguage)) {
                openWindow(id: "learn")
            }
            .keyboardShortcut("l", modifiers: [.command, .shift])

            Button("Open SGF…") {}
                .keyboardShortcut("o", modifiers: .command)
                .disabled(true)

            Button("Save SGF") {}
                .keyboardShortcut("s", modifiers: .command)
                .disabled(true)

            Divider()

            Toggle(
                AppL10n.t("Estimate Score", "Ước tính điểm", lang: appLanguage),
                isOn: Binding(
                    get: { session?.showsScoreEstimate ?? false },
                    set: { session?.showsScoreEstimate = $0 }
                )
            )
            .keyboardShortcut("e", modifiers: .command)
            .disabled(session?.canEstimateScore != true)

            Button("Resign") {
                session?.isShowingResignConfirmation = true
            }
            .disabled(!showsPlayerControls)
        }

        CommandMenu("Moves") {
            Button("Pass") {
                session?.passTurn()
            }
            .keyboardShortcut("p", modifiers: [.command, .shift])
            .disabled(!showsPlayerControls)

            Divider()

            Toggle(
                "Last Move Marker",
                isOn: Binding(
                    get: { session?.showsLastMoveMarker ?? true },
                    set: { session?.showsLastMoveMarker = $0 }
                )
            )
            .disabled(session == nil)

            Toggle(
                "Move History",
                isOn: Binding(
                    get: { session?.showsInspector ?? true },
                    set: { session?.showsInspector = $0 }
                )
            )
            .keyboardShortcut("l", modifiers: .command)
            .disabled(session == nil)
        }

        CommandMenu("View") {
            Toggle(
                "Coordinates",
                isOn: Binding(
                    get: { session?.showsCoordinates ?? true },
                    set: { session?.showsCoordinates = $0 }
                )
            )
            .keyboardShortcut("k", modifiers: .command)
            .disabled(session == nil)

            Toggle(
                "Show Inspector",
                isOn: Binding(
                    get: { session?.showsInspector ?? true },
                    set: { session?.showsInspector = $0 }
                )
            )
            .keyboardShortcut("\\", modifiers: .command)
            .disabled(session == nil)

            Divider()

            Menu("Board Size") {
                Button("9×9") {
                    session?.changeBoardSize(.nine)
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("13×13") {
                    session?.changeBoardSize(.thirteen)
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("19×19") {
                    session?.changeBoardSize(.nineteen)
                }
                .keyboardShortcut("3", modifiers: .command)
            }
            .disabled(session == nil)

            Menu("Board Material") {
                ForEach(BoardMaterial.allCases) { material in
                    Button {
                        session?.boardMaterial = material
                    } label: {
                        if session?.boardMaterial == material {
                            Label(material.rawValue, systemImage: "checkmark")
                        } else {
                            Text(material.rawValue)
                        }
                    }
                }
            }
            .disabled(session == nil)
        }
    }
}
