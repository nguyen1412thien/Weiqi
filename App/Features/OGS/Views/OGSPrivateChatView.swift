import SwiftUI

struct OGSPrivateChatView: View {
    let client: OGSClient
    let player: OGSUser

    @State private var draft = ""
    @State private var isSending = false
    @State private var sendError: String?
    @FocusState private var composerFocused: Bool

    private var messages: [OGSPrivateMessage] { client.privateMessages[player.id] ?? [] }
    private var trimmedDraft: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSend: Bool {
        client.connectionState == .connected && client.currentUser?.id != player.id
            && !trimmedDraft.isEmpty && trimmedDraft.utf8.count <= 500 && !isSending
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(String(player.username.prefix(1)).uppercased())
                    .font(.headline)
                    .foregroundStyle(.tint)
                    .frame(width: 36, height: 36)
                    .background(Color.accentColor.opacity(0.15), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.username).font(.headline)
                    Text("Private chat on OGS")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if client.connectionState != .connected {
                    Button("Reconnect") { client.ensureConnected() }
                        .controlSize(.small)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)

            Divider()

            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(messages) { message in
                        HStack {
                            if message.isOutgoing { Spacer(minLength: 52) }
                            VStack(alignment: message.isOutgoing ? .trailing : .leading, spacing: 4) {
                                Text(message.text)
                                    .textSelection(.enabled)
                                    .foregroundStyle(message.isOutgoing ? Color.white : Color.primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        message.isOutgoing ? Color.accentColor : Color.primary.opacity(0.08),
                                        in: RoundedRectangle(cornerRadius: 15)
                                    )
                                Text(message.sentAt, style: .time)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            if !message.isOutgoing { Spacer(minLength: 52) }
                        }
                    }
                }
                .padding(18)
            }
            .defaultScrollAnchor(.bottom)
            .overlay {
                if messages.isEmpty {
                    Text("No messages yet")
                        .foregroundStyle(.secondary)
                        .allowsHitTesting(false)
                }
            }

            if let sendError {
                Text(sendError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 6)
            } else if trimmedDraft.utf8.count > 500 {
                Text("OGS allows up to 500 UTF-8 bytes per message.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 6)
            }

            HStack(spacing: 10) {
                TextField("Message \(player.username)…", text: $draft)
                    .textFieldStyle(.plain)
                    .focused($composerFocused)
                    .onSubmit(send)
                    .disabled(isSending)
                Button(action: send) {
                    if isSending {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                    }
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.tint)
                .disabled(!canSend)
                .accessibilityLabel("Send message")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
            .padding(.horizontal, 18)
            .padding(.bottom, 14)
        }
        .frame(minWidth: 340, minHeight: 300)
        .onAppear {
            composerFocused = true
            client.loadPrivateMessages(with: player.id)
        }
        .onChange(of: client.connectionState) { _, state in
            if state == .connected {
                client.loadPrivateMessages(with: player.id)
            }
        }
    }

    private func send() {
        guard canSend else { return }
        let text = trimmedDraft
        isSending = true
        sendError = nil
        Task {
            do {
                try await client.sendPrivateMessage(to: player, text: text)
                draft = ""
            } catch {
                sendError = error.localizedDescription
            }
            isSending = false
            composerFocused = true
        }
    }
}
