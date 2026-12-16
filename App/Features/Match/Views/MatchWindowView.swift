import SwiftUI

struct MatchWindowView: View {
    @Environment(\.openWindow) private var openWindow
    @AppStorage("weiqi.app.language") private var appLanguage = "en"
    @State private var store: MatchSessionStore
    @State private var isShowingOGSConnectSheet = false

    init(configuration: MatchConfiguration = MatchConfiguration()) {
        _store = State(initialValue: MatchSessionStore(configuration: configuration))
    }

    var body: some View {
        let scorePosition = store.scoreEstimatePosition
        let estimate = store.scoreEstimate.flatMap { $0.position == scorePosition ? $0.result : nil }
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()

            GobanView(store: store, scoreMarks: estimate?.marks ?? [:])
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay(alignment: .top) {
            if scorePosition != nil {
                scoreEstimateLabel(estimate)
                    .padding(.top, 6)
                    .allowsHitTesting(false)
            }
        }
        .navigationTitle("Weiqi")
        .navigationSubtitle(store.windowSubtitle)
        .inspector(isPresented: $store.showsInspector) {
            MatchInspectorView(store: store)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    openWindow(id: "new-match")
                } label: {
                    Label("New Match", systemImage: "plus")
                }
            }

            if store.showsPlayerControls {
                ToolbarSpacer(.fixed, placement: .primaryAction)

                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        store.undoLastMove()
                    } label: {
                        Label("Undo", systemImage: "arrow.uturn.backward")
                    }
                    .disabled(!store.canUndo)

                    Button {
                        store.isShowingResignConfirmation = true
                    } label: {
                        Label("Resign", systemImage: "flag")
                    }
                    .help("Resign Match")
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        store.passTurn()
                    } label: {
                        Text("Pass")
                            .padding(.horizontal, 6)
                    }
                }
            }

            if store.canEstimateScore {
                ToolbarItem(placement: .primaryAction) {
                    Toggle(isOn: $store.showsScoreEstimate) {
                        Label(scoreEstimateTitle, systemImage: "gauge.with.dots.needle.50percent")
                    }
                    .toggleStyle(.button)
                    .help(scoreEstimateTitle)
                }
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.showsInspector.toggle()
                } label: {
                    Label("Inspector", systemImage: "sidebar.right")
                }
            }
        }
        .sheet(isPresented: $isShowingOGSConnectSheet) {
            OGSConnectSheet(client: store.ogsClient, configuration: store.configuration)
        }
        .confirmationDialog("Resign current match?", isPresented: $store.isShowingResignConfirmation, titleVisibility: .visible) {
            Button("Resign", role: .destructive) {
                store.resignCurrentPlayer()
            }
            Button("Cancel", role: .cancel) {}
        }
        .focusedSceneValue(\.matchSession, store)
        .task(id: store.configuration.ogsGameId) {
            store.connectToOGSIfNeeded()
        }
        .task(id: store.configuration.id) {
            store.startAIIfNeeded()
        }
        .task(id: scorePosition) {
            if let scorePosition {
                await store.refreshScoreEstimate(for: scorePosition)
            }
        }
        .onChange(of: store.showsScoreEstimate) { _, isEnabled in
            if !isEnabled { store.stopScoreEstimate() }
        }
        .onChange(of: store.canEstimateScore) { _, canEstimate in
            if !canEstimate { store.stopScoreEstimate() }
        }
        .onKeyPress(.escape) {
            guard store.showsScoreEstimate else { return .ignored }
            store.stopScoreEstimate()
            return .handled
        }
        .onChange(of: store.ogsClient.activeGameId) { _, newGameId in
            guard let newGameId, let game = store.ogsGame,
                  store.ogsClient.activeGameSourceID == game.id else { return }
            store.ogsClient.activeGameId = nil
            store.ogsClient.activeGameSourceID = nil
            guard newGameId != game.gameId else { return }
            if store.isMatchFinished {
                store.switchToOGSGame(newGameId)
            } else {
                var configuration = store.configuration
                configuration.id = UUID()
                configuration.ogsGameId = newGameId
                openWindow(id: "match", value: configuration)
            }
        }
        .onDisappear {
            store.stopAI()
            store.stopScoreEstimate()
            store.disconnectFromOGS()
            if store.configuration.gameMode == .onlineOGS {
                openWindow(id: "ogs-lobby")
            } else {
                openWindow(id: "new-match")
            }
        }
    }

    private var scoreEstimateTitle: String {
        AppL10n.t("Estimate Score", "Ước tính điểm", lang: appLanguage)
    }

    private func scoreEstimateLabel(_ estimate: ScoreEstimate?) -> some View {
        let text: String
        if let estimate {
            let lead = estimate.blackLead
            let points = abs(lead).formatted(.number.precision(.fractionLength(1)))
            if abs(lead) < 0.05 {
                text = AppL10n.t("Estimated tie", "Ước tính hòa", lang: appLanguage)
            } else if lead > 0 {
                text = AppL10n.t("Black ahead by ~\(points)", "Đen dẫn khoảng \(points) điểm", lang: appLanguage)
            } else {
                text = AppL10n.t("White ahead by ~\(points)", "Trắng dẫn khoảng \(points) điểm", lang: appLanguage)
            }
        } else {
            text = AppL10n.t("Estimating score…", "Đang ước tính điểm…", lang: appLanguage)
        }
        return Text(text)
            .font(.callout.weight(.medium).monospacedDigit())
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(.regularMaterial, in: .capsule)
    }
}
