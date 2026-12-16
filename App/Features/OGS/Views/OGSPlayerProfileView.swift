import AppKit
import SwiftUI

struct OGSPlayerProfileView: View {
    @Bindable var client: OGSClient
    let player: OGSUser
    let onChallenge: (OGSUser) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow
    @State private var profile: OGSPlayerProfile?
    @State private var isLoading = true
    @State private var statusBanner: String?

    @State private var isShowingNoteEditor = false
    @State private var noteText: String = ""

    @State private var isSendingFriendRequest = false
    @State private var didSendFriendRequest = false

    @State private var isShowingBlockConfirm = false

    private var noteStorageKey: String { "ogs.playerNote.\(player.id)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            profileHeader

            Divider()

            ScrollView {
                profileContent
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20)
        .frame(width: 420, height: 350)
        .presentationSizing(.fitted)
        .presentationBackground(Color(nsColor: .windowBackgroundColor))
        .task {
            profile = try? await client.fetchPlayerProfile(id: player.id)
            isLoading = false
        }
        .confirmationDialog("Block \(player.username)?", isPresented: $isShowingBlockConfirm, titleVisibility: .visible) {
            Button("Block", role: .destructive) {
                Task {
                    do {
                        try await client.blockPlayer(playerId: player.id)
                        statusBanner = "Blocked \(player.username)."
                    } catch {
                        statusBanner = "Could not block player."
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var profileHeader: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color.accentColor.opacity(0.16))
                .frame(width: 44, height: 44)
                .overlay {
                    Text(String(player.username.prefix(1)).uppercased())
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.tint)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(profile?.username ?? player.username)
                    .font(.title3.weight(.semibold))
                if let profile {
                    HStack(spacing: 8) {
                        if let rank = profile.ranking {
                            Text("Rank \(Int(rank))")
                        }
                        Text("W: \(profile.wins) / L: \(profile.losses)")
                        if let country = profile.country, !country.isEmpty {
                            Text(country.uppercased())
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                } else if isLoading {
                    Text("Loading profile…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button("Close") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
        }
    }

    private var profileContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let statusBanner {
                Text(statusBanner)
                    .font(.caption)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            }

            if client.currentUser?.id != player.id {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                Button {
                    dismiss()
                    onChallenge(player)
                } label: {
                    Label("Challenge", systemImage: "slider.horizontal.3")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    noteText = UserDefaults.standard.string(forKey: noteStorageKey) ?? ""
                    isShowingNoteEditor.toggle()
                } label: {
                    Label("Add notes", systemImage: "note.text")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    dismiss()
                    openWindow(id: "ogs-private-chat", value: player)
                } label: {
                    Label("Message", systemImage: "bubble.left")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    isSendingFriendRequest = true
                    Task {
                        defer { isSendingFriendRequest = false }
                        do {
                            try await client.addFriend(playerId: player.id)
                            didSendFriendRequest = true
                            statusBanner = "Friend request sent to \(player.username)."
                        } catch {
                            statusBanner = error.localizedDescription
                        }
                    }
                } label: {
                    Label(didSendFriendRequest ? "Request sent" : "Add friend", systemImage: "person.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(isSendingFriendRequest || didSendFriendRequest || client.currentUser?.id == player.id)

                Button(role: .destructive) {
                    if let url = URL(string: "https://online-go.com/user/view/\(player.id)") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Label("Report", systemImage: "exclamationmark.triangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button(role: .destructive) {
                    isShowingBlockConfirm = true
                } label: {
                    Label("Block", systemImage: "nosign")
                        .frame(maxWidth: .infinity)
                }
                    .buttonStyle(.bordered)
                }
            }

            if isShowingNoteEditor {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Personal Notes")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField("Add note about \(player.username)…", text: $noteText)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Spacer()
                        Button("Save Note") {
                            UserDefaults.standard.set(noteText, forKey: noteStorageKey)
                            isShowingNoteEditor = false
                            statusBanner = "Note saved."
                        }
                        .controlSize(.small)
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(10)
                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
            }

        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
