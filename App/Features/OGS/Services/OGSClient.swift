import Foundation
import Observation
import WebKit

@Observable
@MainActor
final class OGSClient {
    static let shared = OGSClient()

    var connectionState: OGSConnectionState = .disconnected
    var serverTimeOffset: TimeInterval = 0
    private var socketLatency: TimeInterval = 0
    var currentUser: OGSUser?
    var jwtToken: String?
    var chatAuth: String?
    var csrfToken: String?

    var isSearchingMatch: Bool = false
    var activeGameId: Int?
    var pendingConfiguration: MatchConfiguration = MatchConfiguration()
    var openChallenges: [OGSChallenge] = []
    var createdChallengeId: Int?
    var lobbyError: String?

    var incomingNotification: String?
    var incomingChallenge: OGSChallengeInvitation?
    var isRespondingToChallenge = false

    // Lobby, spectate & community
    var liveGames: [OGSGameSummary] = []
    var lobbyChatMessages: [OGSLobbyChatMessage] = []
    var privateMessages: [Int: [OGSPrivateMessage]] = [:]
    var friendInvitations: [OGSFriendInvitation] = []
    var gameHistoryRevision = 0
    var recentlyFinishedGameIDs: Set<Int> = []
    var gameHistoryRefreshTask: Task<Void, Never>?

    var gameSessions: [UUID: OGSGameSession] = [:]
    var connectedSocketGameIds: Set<Int> = []
    var activeGameSourceID: UUID?
    var pendingChallengeSourceID: UUID?
    var pendingChallengeGameId: Int?
    var keepsChallengeAlive = false
    var challengeKeepaliveTask: Task<Void, Never>?
    var handledChallengeIds: Set<Int> = []
    var wantsLobbyChat: Bool = false
    var hasJoinedLobbyChat: Bool = false
    var gameAuthByGameId: [Int: String] = [:]
    var nextAckId: Int = 1
    var ackHandlers: [Int: (Any) -> Void] = [:]

    let session: URLSession
    var webSocketTask: URLSessionWebSocketTask?
    var receiveTask: Task<Void, Never>?

    let baseURL = URL(string: "https://online-go.com")!
    let socketURL = URL(string: "wss://online-go.com/socket.io/?EIO=4&transport=websocket")!
    let userDefaultsKey = "ogs.savedUser"
    let jwtDefaultsKey = "ogs.savedJWT"
    let chatAuthDefaultsKey = "ogs.savedChatAuth"
    let csrfDefaultsKey = "ogs.savedCSRF"

    init(session: URLSession = .shared) {
        self.session = session
        restoreSession()
    }


    // MARK: - Transport & Session Helpers

    func applyAuthHeaders(to request: inout URLRequest) {
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("https://online-go.com", forHTTPHeaderField: "Origin")
        request.setValue("https://online-go.com/", forHTTPHeaderField: "Referer")
        request.setValue("Weiqi-macOS/1.0", forHTTPHeaderField: "User-Agent")
        if let cookieCsrf = HTTPCookieStorage.shared.cookies(for: baseURL)?.first(where: { $0.name == "csrftoken" })?.value {
            request.setValue(cookieCsrf, forHTTPHeaderField: "X-CSRFToken")
        } else if let csrf = csrfToken, !csrf.isEmpty {
            request.setValue(csrf, forHTTPHeaderField: "X-CSRFToken")
        }
    }

    func saveSession(user: OGSUser, jwt: String?, chatAuth: String?, csrfToken: String?) {
        if let data = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(data, forKey: userDefaultsKey)
        }
        UserDefaults.standard.set(jwt, forKey: jwtDefaultsKey)
        UserDefaults.standard.set(chatAuth, forKey: chatAuthDefaultsKey)
        UserDefaults.standard.set(csrfToken, forKey: csrfDefaultsKey)
    }

    func restoreSession() {
        if let data = UserDefaults.standard.data(forKey: userDefaultsKey),
           let user = try? JSONDecoder().decode(OGSUser.self, from: data) {
            currentUser = user
            jwtToken = UserDefaults.standard.string(forKey: jwtDefaultsKey)
            chatAuth = UserDefaults.standard.string(forKey: chatAuthDefaultsKey)
            csrfToken = UserDefaults.standard.string(forKey: csrfDefaultsKey)
        }
    }

    func connectSocket() {
        disconnect(preservingCreatedChallenge: true)
        connectionState = .connecting

        var request = URLRequest(url: socketURL)
        request.assumesHTTP3Capable = false
        request.setValue("https://online-go.com", forHTTPHeaderField: "Origin")
        let task = session.webSocketTask(with: request)
        webSocketTask = task
        task.resume()

        receiveTask = Task { [weak self] in
            await self?.listen(on: task)
        }
    }

    func listen(on task: URLSessionWebSocketTask) async {
        while !Task.isCancelled {
            do {
                let message = try await task.receive()
                handleSocketMessage(message)
            } catch {
                if !Task.isCancelled {
                    connectionState = .error(error.localizedDescription)
                }
                break
            }
        }
    }

    func handleSocketMessage(_ message: URLSessionWebSocketTask.Message) {
        guard case .string(let text) = message else { return }

        if text.hasPrefix("0") {
            sendRaw("40")
            return
        }

        if text == "2" {
            sendRaw("3")
            if connectionState == .connected { pingServerClock() }
            return
        }

        if text.hasPrefix("40") {
            connectionState = .connected
            authenticateSocketIfNeeded()
            pingServerClock()
            emit("seek_graph/connect", payload: ["channel": "global"])
            for game in gameSessions.values where game.bootstrapTask == nil {
                emitGameConnect(game.gameId)
            }
            watchCreatedChallenge()
            if wantsLobbyChat {
                connectLobbyChat()
            }
            return
        }

        // Socket.IO ACK response ("43<id>[...]")
        if text.hasPrefix("43") {
            let body = text.dropFirst(2)
            let digits = body.prefix(while: { $0.isNumber })
            if let ackId = Int(digits),
               let jsonData = String(body.dropFirst(digits.count)).data(using: .utf8),
               let array = try? JSONSerialization.jsonObject(with: jsonData) as? [Any],
               let handler = ackHandlers.removeValue(forKey: ackId) {
                handler(array.first ?? NSNull())
            }
            return
        }

        // Socket.IO event ("42[...]")
        if text.hasPrefix("42") {
            let body = text.dropFirst(2)
            let jsonStart = body.drop(while: { $0.isNumber })
            if let jsonData = String(jsonStart).data(using: .utf8),
               let array = try? JSONSerialization.jsonObject(with: jsonData) as? [Any],
               let eventName = array.first as? String {
                handleSocketEvent(eventName, payloadObject: array.dropFirst().first)
            }
        }
    }

    func handleSocketEvent(_ eventName: String, payloadObject: Any?) {
        switch eventName {
        case "net/pong":
            if let payload = payloadObject as? [String: Any],
               let sent = payload["client"] as? Double,
               let server = payload["server"] as? Double {
                let received = Date().timeIntervalSince1970 * 1_000
                let roundTrip = received - sent
                if (0..<10_000).contains(roundTrip) {
                    socketLatency = roundTrip
                    serverTimeOffset = (server - (sent + roundTrip / 2)) / 1_000
                }
            }
        case "automatch/start":
            if let payload = payloadObject as? [String: Any],
               let gameId = payload["game_id"] as? Int {
                announceGame(gameId)
                isSearchingMatch = false
            }
        case "seekgraph/global":
            if let events = payloadObject as? [[String: Any]] {
                handleSeekGraphEvents(events)
            }
        case "active_game":
            if let payload = payloadObject as? [String: Any],
               let gameId = payload["id"] as? Int {
                if gameId == pendingChallengeGameId {
                    openAcceptedChallenge(gameId: gameId)
                } else if isSearchingMatch {
                    announceGame(gameId)
                    isSearchingMatch = false
                }
            }
        case "notification":
            if let payload = payloadObject as? [String: Any],
               let type = payload["type"] as? String {
                if type == "challenge" {
                    handleChallengeNotification(payload)
                } else if type == "friendRequest",
                          let id = payload["id"] as? String,
                          let sender = payload["user"] as? [String: Any],
                          let playerId = sender["id"] as? Int,
                          let username = sender["username"] as? String {
                    let invitation = OGSFriendInvitation(playerId: playerId, username: username, notificationId: id)
                    if let index = friendInvitations.firstIndex(where: { $0.playerId == playerId }) {
                        friendInvitations[index] = invitation
                    } else {
                        friendInvitations.append(invitation)
                    }
                } else if type == "gameStarted" {
                    incomingNotification = "Match started on OGS"
                    if let gameId = payload["game_id"] as? Int {
                        openAcceptedChallenge(gameId: gameId)
                    }
                }
            }
        case "private-message":
            if let line = payloadObject as? [String: Any] {
                receivePrivateMessage(line)
            }
        case "chat-message":
            if let payload = payloadObject as? [String: Any],
               let username = payload["username"] as? String {
                let text: String?
                var msgId: String?
                if let msgDict = payload["message"] as? [String: Any], let m = msgDict["m"] as? String {
                    text = m
                    msgId = msgDict["i"] as? String
                } else if let m = payload["message"] as? String {
                    text = m
                } else {
                    text = payload["body"] as? String
                }
                if let text, !text.isEmpty {
                    if let msgId, lobbyChatMessages.contains(where: { $0.messageId == msgId }) {
                        return
                    }
                    lobbyChatMessages.append(OGSLobbyChatMessage(messageId: msgId, username: username, body: text))
                    if lobbyChatMessages.count > 100 {
                        lobbyChatMessages.removeFirst()
                    }
                }
            }
        default:
            handleGameScopedEvent(eventName, payloadObject: payloadObject)
        }
    }

    private func pingServerClock() {
        emit("net/ping", payload: [
            "client": Date().timeIntervalSince1970 * 1_000,
            "drift": -serverTimeOffset * 1_000,
            "latency": socketLatency
        ])
    }


    func emit(_ event: String, payload: [String: Any]) {
        if let data = try? JSONSerialization.data(withJSONObject: [event, payload]),
           let json = String(data: data, encoding: .utf8) {
            sendRaw("42" + json)
        }
    }

    func emitWithAck(_ event: String, payload: [String: Any], completion: @escaping (Any) -> Void) {
        let ackId = nextAckId
        nextAckId += 1
        ackHandlers[ackId] = completion
        if let data = try? JSONSerialization.data(withJSONObject: [event, payload]),
           let json = String(data: data, encoding: .utf8) {
            sendRaw("42\(ackId)" + json)
        }
    }

    func sendRaw(_ text: String) {
        webSocketTask?.send(.string(text)) { _ in }
    }
}
