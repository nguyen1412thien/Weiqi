import Foundation
import WebKit

extension OGSClient {
    // MARK: - Auth & Connection

    func connectAnonymously() {
        Task {
            await refreshUIConfig()
            connectSocket()
        }
    }

    func signIn(username: String, password: String) async throws {
        connectionState = .connecting

        var request = URLRequest(url: baseURL.appendingPathComponent("api/v0/login"))
        request.httpMethod = "POST"
        applyAuthHeaders(to: &request)
        request.httpBody = try JSONEncoder().encode([
            "username": username,
            "password": password
        ])

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            connectionState = .error(OGSError.invalidResponse.localizedDescription)
            throw OGSError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            let error: OGSError = http.statusCode == 401 ? .invalidCredentials : .serverError(http.statusCode)
            connectionState = .error(error.localizedDescription)
            throw error
        }

        struct LoginResponse: Decodable {
            let user: OGSUser
            let user_jwt: String?
            let chat_auth: String?
            let csrf_token: String?
        }

        let decoded = try JSONDecoder().decode(LoginResponse.self, from: data)
        completeWebSignIn(
            user: decoded.user,
            jwt: decoded.user_jwt,
            chatAuth: decoded.chat_auth,
            csrfToken: decoded.csrf_token
        )
    }

    func completeWebSignIn(user: OGSUser, jwt: String?, chatAuth: String? = nil, csrfToken: String? = nil) {
        currentUser = user
        jwtToken = jwt
        self.chatAuth = chatAuth
        self.csrfToken = csrfToken
        saveSession(user: user, jwt: jwt, chatAuth: chatAuth, csrfToken: csrfToken)
        Task {
            await syncCookiesFromWebKit()
            if self.jwtToken == nil || self.chatAuth == nil {
                await refreshUIConfig()
            }
            connectSocket()
        }
    }

    func signOut() {
        disconnect()
        currentUser = nil
        gameHistoryRefreshTask?.cancel()
        gameHistoryRefreshTask = nil
        recentlyFinishedGameIDs.removeAll()
        jwtToken = nil
        chatAuth = nil
        csrfToken = nil
        activeGameId = nil
        activeGameSourceID = nil
        for game in gameSessions.values {
            game.cancelLoading()
            game.isLoaded = false
        }
        incomingChallenge = nil
        incomingNotification = nil
        handledChallengeIds.removeAll()
        gameAuthByGameId.removeAll()
        lobbyChatMessages.removeAll()
        privateMessages.removeAll()
        friendInvitations.removeAll()
        UserDefaults.standard.removeObject(forKey: userDefaultsKey)
        UserDefaults.standard.removeObject(forKey: jwtDefaultsKey)
        UserDefaults.standard.removeObject(forKey: chatAuthDefaultsKey)
        UserDefaults.standard.removeObject(forKey: csrfDefaultsKey)
        if let cookies = HTTPCookieStorage.shared.cookies {
            for cookie in cookies where cookie.domain.contains("online-go.com") {
                HTTPCookieStorage.shared.deleteCookie(cookie)
            }
        }
        Task {
            let store = WKWebsiteDataStore.default().httpCookieStore
            let wkCookies = await store.allCookies()
            for cookie in wkCookies where cookie.domain.contains("online-go.com") {
                await store.deleteCookie(cookie)
            }
        }
    }

    func ensureConnected() {
        guard connectionState != .connected && connectionState != .connecting else { return }
        connectionState = .connecting
        Task {
            await syncCookiesFromWebKit()
            await refreshUIConfig()
            connectSocket()
        }
    }

    func disconnect(preservingCreatedChallenge: Bool = false) {
        receiveTask?.cancel()
        receiveTask = nil
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        isSearchingMatch = false
        challengeKeepaliveTask?.cancel()
        challengeKeepaliveTask = nil
        if !preservingCreatedChallenge {
            clearCreatedChallenge()
        }
        connectedSocketGameIds.removeAll()
        hasJoinedLobbyChat = false
        openChallenges.removeAll()
        let pendingAcks = ackHandlers.values
        ackHandlers.removeAll()
        for handler in pendingAcks {
            handler(["error": "Disconnected from OGS."])
        }
        connectionState = .disconnected
    }

    func syncCookiesFromWebKit() async {
        let cookies = await WKWebsiteDataStore.default().httpCookieStore.allCookies()
        for cookie in cookies where cookie.domain.contains("online-go.com") {
            HTTPCookieStorage.shared.setCookie(cookie)
        }
    }

    func refreshUIConfig() async {
        var request = URLRequest(url: baseURL.appendingPathComponent("api/v1/ui/config"), timeoutInterval: 6)
        applyAuthHeaders(to: &request)
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }

        if let jwt = json["user_jwt"] as? String {
            jwtToken = jwt
        }
        if let auth = json["chat_auth"] as? String {
            chatAuth = auth
        }
        if let csrf = json["csrf_token"] as? String {
            csrfToken = csrf
        }
        if let userDict = json["user"] as? [String: Any],
           let id = userDict["id"] as? Int,
           let username = userDict["username"] as? String {
            let isAnonymous = userDict["anonymous"] as? Bool ?? (id <= 0)
            let ranking = userDict["ranking"] as? Double
            if !isAnonymous {
                let user = OGSUser(id: id, username: username, ranking: ranking)
                currentUser = user
                saveSession(user: user, jwt: jwtToken, chatAuth: chatAuth, csrfToken: csrfToken)
            } else if currentUser == nil {
                currentUser = OGSUser(id: id, username: username, ranking: ranking)
            }
        }
    }


    func authenticateSocketIfNeeded() {
        guard let user = currentUser else { return }
        var payload: [String: Any] = [
            "player_id": user.id,
            "username": user.username
        ]
        if let auth = chatAuth {
            payload["auth"] = auth
        }
        if let jwt = jwtToken {
            payload["jwt"] = jwt
        }
        emit("authenticate", payload: payload)
    }

}
