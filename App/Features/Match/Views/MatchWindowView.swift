import SwiftUI

struct MatchWindowView: View {
    @Environment(\.openWindow) private var openWindow
    @State private var store: MatchSessionStore
    @State private var isShowingOGSConnectSheet = false

    init(configuration: MatchConfiguration = MatchConfiguration()) {
        _store = State(initialValue: MatchSessionStore(configuration: configuration))
    }

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()

            GobanView(store: store)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        store.isShowingScorePlaceholderAlert = true
                    } label: {
                        Text("Score")
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.borderedProminent)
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
        .alert("Score", isPresented: $store.isShowingScorePlaceholderAlert) {
            Button("Close", role: .cancel) {}
        } message: {
            Text("Scoring and dead-stone marking will be connected to WeiqiCore in Milestone 1.")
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
        .onChange(of: store.ogsClient.activeGameId) { _, newGameId in
            if store.configuration.gameMode == .onlineOGS, let newGameId, newGameId != store.configuration.ogsGameId {
                store.switchToOGSGame(newGameId)
            }
        }
        .onDisappear {
            store.stopAI()
            if store.configuration.gameMode == .onlineOGS {
                openWindow(id: "ogs-lobby")
            } else {
                openWindow(id: "new-match")
            }
        }
    }
}
