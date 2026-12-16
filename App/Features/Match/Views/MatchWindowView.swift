import SwiftUI

struct MatchWindowView: View {
    @Environment(\.openWindow) private var openWindow
    @State private var store: MatchSessionStore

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
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    openWindow(id: "new-match")
                } label: {
                    Label("New Match", systemImage: "plus")
                }

                Button {
                    store.undoLastMove()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .disabled(!store.canUndo)

                Button {
                    store.passTurn()
                } label: {
                    Text("Pass")
                        .padding(.horizontal, 6)
                }

                Button {
                    store.isShowingScorePlaceholderAlert = true
                } label: {
                    Text("Score")
                        .padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.showsInspector.toggle()
                } label: {
                    Label("Inspector", systemImage: "sidebar.right")
                }
            }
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
    }
}
