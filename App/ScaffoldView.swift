import SwiftUI

struct ScaffoldView: View {
    @State private var showsAbout = false

    var body: some View {
        ContentUnavailableView(
            "Weiqi",
            systemImage: "square.grid.3x3",
            description: Text("The game board will appear here.")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Weiqi")
        .toolbar {
            ToolbarItem {
                Button("About Weiqi", systemImage: "info.circle") {
                    showsAbout = true
                }
            }
        }
        .sheet(isPresented: $showsAbout) {
            VStack(spacing: 16) {
                Text("Weiqi")
                    .font(.title)
                Text("A native Go game for macOS.")
                Button("Done") {
                    showsAbout = false
                }
                .buttonStyle(.glass)
                .keyboardShortcut(.defaultAction)
            }
            .padding(32)
        }
    }
}
