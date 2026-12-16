import AppKit
import SwiftUI

private enum OGSLobbyTab: String, CaseIterable, Identifiable {
    case play = "Play"
    case games = "Games"
    case friends = "Friends"
    case community = "Community"

    var id: String { rawValue }
}

private enum OGSGamesSubTab: String, CaseIterable, Identifiable {
    case myGames = "My Games"
    case liveSpectate = "Live Spectate"

    var id: String { rawValue }
}

struct OGSConnectSheet: View {
    private struct AccountRefresh: Equatable {
        let playerID: Int?
        let revision: Int
    }

    @Bindable var client: OGSClient
    let configuration: MatchConfiguration
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow

    @State private var selectedTab: OGSLobbyTab = .play
    @State private var gamesSubTab: OGSGamesSubTab = .myGames
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var errorMessage: String?
    @State private var respondingToFriendInvitation = false
    @State private var friendInvitationError: String?
    @State private var friends: [OGSUser] = []
    @State private var isLoadingFriends = false
    @State private var friendsError: String?

    // Quick match & challenge options
    @State private var quickBoardSize: BoardSize = .nine
    @State private var quickSpeed: OGSSpeedPreset = .live
    @State private var challengeBoardFilter: BoardSize? = nil
    @State private var challengeRankedOnly: Bool = false
    @State private var isShowingCustomChallenge = false
    @State private var isShowingPlayerSearch = false
    @State private var selectedOpponent: OGSUser?
    @State private var profilePlayer: OGSUser?
    @State private var challengeOptions = OGSChallengeOptions()
    @State private var playerQuery: String = ""
    @State private var searchedPlayers: [OGSUser] = []
    @State private var isSearchingPlayers = false

    // Games & Community state
    @State private var myGames: [OGSGameSummary] = []
    @State private var myGamesOwnerID: Int?
    @State private var myGamesRequestID: UUID?
    @State private var myGamesError: String?
    @State private var profile: OGSPlayerProfile?
    @State private var communityKind: OGSCommunityKind = .tournaments
    @State private var communityItems: [OGSCommunityItem] = []
    @State private var isLoadingCommunity = false
    @State private var communityError: String?
    @State private var lobbyChatInput: String = ""
    @Namespace private var tabNamespace

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            headerBar

            if let invitation = client.incomingChallenge, client.currentUser != nil {
                HStack(spacing: 10) {
                    Label(
                        invitation.rematchGameId == nil
                            ? "Challenge from \(invitation.challengerName)"
                            : "Rematch from \(invitation.challengerName)",
                        systemImage: "flag"
                    )
                    .font(.callout.weight(.medium))
                    Spacer()
                    Button("Decline") {
                        Task { await client.declineIncomingChallenge() }
                    }
                    Button("Accept") {
                        Task { await client.acceptIncomingChallenge() }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .controlSize(.small)
                .disabled(client.isRespondingToChallenge)
                .padding(10)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            }

            if client.isSearchingMatch {
                searchingStateView
            } else if client.createdChallengeId != nil {
                waitingChallengeView
            } else if let user = client.currentUser {
                lobbySegmentedBar

                if selectedTab != .friends, !client.friendInvitations.isEmpty {
                    Button("Friend requests (\(client.friendInvitations.count))") {
                        selectedTab = .friends
                    }
                    .buttonStyle(.link)
                }

                Group {
                    switch selectedTab {
                    case .play:
                        playTabContent
                    case .games:
                        gamesTabContent
                    case .friends:
                        friendsTabContent
                    case .community:
                        communityTabContent(user: user)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                if let lobbyError = client.lobbyError {
                    Text(lobbyError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                HStack {
                    Button("Back to Menu") {
                        openWindow(id: "new-match")
                        dismiss()
                    }
                    .keyboardShortcut(.cancelAction)
                    Spacer()
                }
            } else {
                signInContent
            }
        }
        .padding(20)
        .frame(width: client.currentUser != nil ? 660 : 420, height: client.currentUser != nil ? 580 : nil)
        .onAppear {
            quickBoardSize = configuration.boardSize
            challengeOptions.boardSize = configuration.boardSize
            if client.currentUser != nil {
                client.ensureConnected()
            }
        }
        .onChange(of: client.activeGameId, initial: true) { _, gameId in
            guard let gameId else { return }
            if let sourceID = client.activeGameSourceID, client.gameSessions[sourceID] != nil { return }
            client.activeGameId = nil
            client.activeGameSourceID = nil
            openMatchWindow(gameId: gameId)
        }
        .task(id: client.currentUser?.id) {
            friends = []
            await client.refreshIncomingChallenge()
            try? await client.refreshFriendInvitations()
        }
        .task(id: AccountRefresh(playerID: client.currentUser?.id, revision: client.gameHistoryRevision)) {
            await refreshProfile()
        }
        .onChange(of: client.connectionState) { _, state in
            if state == .connected {
                Task { await client.refreshIncomingChallenge() }
            }
        }
    }

    private func openMatchWindow(gameId: Int) {
        var matchConfig = configuration
        matchConfig.id = UUID()
        matchConfig.gameMode = .onlineOGS
        matchConfig.ogsGameId = gameId
        openWindow(id: "match", value: matchConfig)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            dismiss()
        }
    }

    @ViewBuilder
    private var headerBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "globe")
                .font(.title2)
                .foregroundStyle(.tint)

            VStack(alignment: .leading, spacing: 2) {
                Text(headerTitle)
                    .font(.title3.weight(.semibold))
                Text(headerSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let user = client.currentUser {
                HStack(spacing: 10) {
                    Button {
                        openWindow(id: "ogs-profile", value: user)
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(statusColor)
                                .frame(width: 7, height: 7)
                            Text(user.username)
                                .fontWeight(.semibold)
                                .lineLimit(1)
                            if let profile, profile.id == user.id, let rank = profile.rankLabel {
                                Text(rank)
                                    .font(.caption2.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.primary.opacity(0.08), in: Capsule())
                            }
                            if let profile, profile.id == user.id, let rating = profile.rating {
                                Text(rating.formatted(.number.precision(.fractionLength(0))))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .help("Overall OGS rating")
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    Divider()
                        .frame(height: 12)

                    Button("Sign Out") {
                        client.signOut()
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Color.accentColor)
                }
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.05), in: Capsule())
            }
        }
    }

    @ViewBuilder
    private var lobbySegmentedBar: some View {
        HStack(spacing: 4) {
            ForEach(OGSLobbyTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        selectedTab = tab
                    }
                } label: {
                    Text(tab.rawValue)
                        .font(.subheadline.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(.clear)
                                    .glassEffect(.regular.interactive(), in: .capsule)
                                    .matchedGeometryEffect(id: "ogs-lobby-tab", in: tabNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Color.primary.opacity(0.06), in: .capsule)
    }

    @ViewBuilder
    private var searchingStateView: some View {
        VStack(spacing: 12) {
            Spacer()
            ProgressView()
            Text("Waiting for a \(quickBoardSize.label) (\(quickSpeed.rawValue)) opponent…")
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer()
            HStack {
                Spacer()
                Button("Cancel Search") {
                    client.cancelQuickMatch()
                }
                .keyboardShortcut(.cancelAction)
            }
        }
    }

    @ViewBuilder
    private var waitingChallengeView: some View {
        VStack(spacing: 12) {
            Spacer()
            ProgressView()
            Text("Challenge posted to OGS. Waiting for opponent to accept…")
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer()
            HStack {
                Spacer()
                Button("Cancel Challenge") {
                    Task {
                        await client.cancelCreatedChallenge()
                    }
                }
                .keyboardShortcut(.cancelAction)
            }
        }
    }

    @ViewBuilder
    private var signInContent: some View {
        VStack(spacing: 10) {
            Button {
                openWindow(id: "ogs-login")
            } label: {
                Label("Sign in with Apple / Web", systemImage: "apple.logo")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            HStack {
                Rectangle().fill(.quaternary).frame(height: 1)
                Text("or")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Rectangle().fill(.quaternary).frame(height: 1)
            }
            .padding(.vertical, 2)

            TextField("OGS Username", text: $username)
                .textFieldStyle(.roundedBorder)
            SecureField("Password", text: $password)
                .textFieldStyle(.roundedBorder)
                .onSubmit(signIn)
        }

        if let errorMessage {
            Text(errorMessage)
                .font(.caption)
                .foregroundStyle(.red)
        }

        HStack {
            Button("Continue as Guest") {
                client.connectAnonymously()
            }
            .buttonStyle(.bordered)

            Spacer()

            Button("Cancel") {
                openWindow(id: "new-match")
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Button("Sign In", action: signIn)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(username.isEmpty || password.isEmpty || client.connectionState == .connecting)
        }
    }

    // MARK: - Play Tab

    @ViewBuilder
    private var playTabContent: some View {
        if let opponent = selectedOpponent {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "person.badge.plus")
                        .foregroundStyle(.tint)
                    Text("Challenge \(opponent.username)")
                        .font(.headline)
                    Spacer()
                }

                ScrollView {
                    OGSChallengeOptionsForm(options: $challengeOptions)
                }

                HStack {
                    Button("Back") {
                        selectedOpponent = nil
                    }
                    .buttonStyle(.bordered)
                    Spacer()
                    Button("Send Challenge") {
                        Task {
                            try? await client.challengePlayer(opponent, options: challengeOptions)
                            selectedOpponent = nil
                            isShowingPlayerSearch = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        } else if isShowingPlayerSearch {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    TextField("Search OGS username…", text: $playerQuery)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(runPlayerSearch)
                    Button("Search", action: runPlayerSearch)
                        .buttonStyle(.borderedProminent)
                        .disabled(playerQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSearchingPlayers)
                }

                if isSearchingPlayers {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else if searchedPlayers.isEmpty {
                    Text("Search by username to find an OGS player.")
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(searchedPlayers) { player in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(player.username)
                                            .font(.callout.weight(.medium))
                                        if let rank = player.ranking {
                                            Text("Rank \(Int(rank))")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Button("Profile") {
                                        profilePlayer = player
                                    }
                                    .controlSize(.small)
                                    .buttonStyle(.borderedProminent)

                                    Button("Challenge") {
                                        prepareChallenge(for: player)
                                    }
                                    .controlSize(.small)
                                    .buttonStyle(.bordered)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                }

                HStack {
                    Button("Back") {
                        isShowingPlayerSearch = false
                    }
                    .buttonStyle(.bordered)
                    Spacer()
                }
            }
        } else if isShowingCustomChallenge {
            VStack(alignment: .leading, spacing: 12) {
                Text("Create Open Challenge")
                    .font(.headline)

                ScrollView {
                    OGSChallengeOptionsForm(options: $challengeOptions)
                }

                HStack {
                    Button("Back") {
                        isShowingCustomChallenge = false
                    }
                    .buttonStyle(.bordered)
                    Spacer()
                    Button("Create Challenge") {
                        Task {
                            try? await client.createChallenge(options: challengeOptions)
                            isShowingCustomChallenge = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quick Match")
                            .font(.subheadline.weight(.semibold))
                        Text("Auto-match on OGS")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 2) {
                        ForEach(BoardSize.allCases) { size in
                            let isSelected = quickBoardSize == size
                            Button {
                                quickBoardSize = size
                            } label: {
                                Text(size.label)
                                    .font(.caption.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? .primary : .secondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .contentShape(Capsule())
                                    .background {
                                        if isSelected {
                                            Capsule()
                                                .fill(.clear)
                                                .glassEffect(.regular.interactive(), in: .capsule)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(Color.primary.opacity(0.06), in: .capsule)

                    Menu {
                        ForEach([OGSSpeedPreset.blitz, .live, .correspondence]) { preset in
                            Button {
                                quickSpeed = preset
                            } label: {
                                if quickSpeed == preset {
                                    Label(preset.rawValue, systemImage: "checkmark")
                                } else {
                                    Text(preset.rawValue)
                                }
                            }
                        }
                    } label: {
                        Text(quickSpeed.rawValue)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    Button {
                        if client.connectionState == .connected {
                            client.startQuickMatch(boardSize: quickBoardSize, speed: quickSpeed)
                        } else {
                            client.ensureConnected()
                        }
                    } label: {
                        Label("Play", systemImage: "bolt.fill")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.regular)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                HStack(spacing: 10) {
                    Button {
                        challengeOptions.name = "Weiqi Match"
                        challengeOptions.boardSize = quickBoardSize
                        challengeOptions.speed = quickSpeed
                        isShowingCustomChallenge = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.tint)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("New Game")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("Create open challenge")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        isShowingPlayerSearch = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .font(.title3)
                                .foregroundStyle(.tint)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Search Player")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("Find by username")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                let filteredChallenges = client.openChallenges.filter { challenge in
                    if let size = challengeBoardFilter, challenge.width != size.rawValue {
                        return false
                    }
                    if challengeRankedOnly && !challenge.ranked {
                        return false
                    }
                    return true
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("OPEN CHALLENGES")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        Menu {
                            Button("All Sizes") { challengeBoardFilter = nil }
                            ForEach(BoardSize.allCases) { size in
                                Button(size.label) { challengeBoardFilter = size }
                            }
                        } label: {
                            Text(challengeBoardFilter?.label ?? "All Sizes")
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .glassEffect(.regular.interactive(), in: .capsule)
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()

                        Button {
                            challengeRankedOnly.toggle()
                        } label: {
                            Text("Ranked")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(challengeRankedOnly ? .white : .secondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule()
                                        .fill(challengeRankedOnly ? Color.accentColor : Color.primary.opacity(0.06))
                                )
                        }
                        .buttonStyle(.plain)

                        Spacer()
                        Text("\(filteredChallenges.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    if filteredChallenges.isEmpty {
                        Text(client.openChallenges.isEmpty ? "No open challenges yet…" : "No challenges match the selected filter.")
                            .font(.callout)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 6) {
                                ForEach(filteredChallenges) { challenge in
                                    let isMine = challenge.userId != nil && challenge.userId == client.currentUser?.id
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(challenge.username)
                                                .font(.callout.weight(.semibold))
                                            Text("\(challenge.boardLabel) · \(challenge.rules.capitalized)\(challenge.ranked ? " · Ranked" : "")")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        if isMine {
                                            Button("Cancel") {
                                                Task {
                                                    await client.cancelChallenge(id: challenge.id)
                                                }
                                            }
                                            .controlSize(.small)
                                            .buttonStyle(.bordered)
                                        } else {
                                            Button("Join") {
                                                Task {
                                                    try? await client.acceptChallenge(challenge)
                                                }
                                            }
                                            .controlSize(.small)
                                            .buttonStyle(.bordered)
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
    }

    // MARK: - Games Tab

    @ViewBuilder
    private var gamesTabContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                HStack(spacing: 3) {
                    ForEach(OGSGamesSubTab.allCases) { sub in
                        let isSelected = gamesSubTab == sub
                        Button {
                            gamesSubTab = sub
                        } label: {
                            Text(sub.rawValue)
                                .font(.caption.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? .primary : .secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .contentShape(Capsule())
                                .background(
                                    Capsule()
                                        .fill(isSelected ? Color.primary.opacity(0.12) : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Color.primary.opacity(0.05), in: .capsule)

                Spacer()

                Button {
                    if gamesSubTab == .myGames {
                        Task {
                            async let games: Void = refreshMyGames()
                            await refreshProfile()
                            await games
                        }
                    } else {
                        client.queryLiveGames()
                    }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.medium))
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
            }

            if gamesSubTab == .myGames, let myGamesError {
                Text(myGamesError)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            let displayedGames = gamesSubTab == .liveSpectate ? client.liveGames
                : (myGamesOwnerID == client.currentUser?.id ? myGames : [])
            if displayedGames.isEmpty {
                Text(gamesSubTab == .myGames ? "No active or recent games." : "No live games loaded. Click Refresh.")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(displayedGames) { game in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text("\(game.blackUsername) vs \(game.whiteUsername)")
                                            .font(.callout.weight(.semibold))
                                        if !game.isFinished {
                                            Text("Live")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.green)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.green.opacity(0.14), in: Capsule())
                                        }
                                    }
                                    HStack {
                                        Text(game.boardLabel)
                                        if !game.resultLabel.isEmpty { Text(game.resultLabel) }
                                        if let endedAt = game.endedAt {
                                            Text(endedAt.formatted(date: .abbreviated, time: .omitted))
                                        }
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("SGF") {
                                    Task {
                                        if let sgf = try? await client.fetchSGF(gameId: game.id) {
                                            NSPasteboard.general.clearContents()
                                            NSPasteboard.general.setString(sgf, forType: .string)
                                        }
                                    }
                                }
                                .controlSize(.small)
                                .buttonStyle(.bordered)

                                Button("Open") {
                                    openMatchWindow(gameId: game.id)
                                }
                                .controlSize(.small)
                                .buttonStyle(.borderedProminent)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
        .task(id: AccountRefresh(playerID: client.currentUser?.id, revision: client.gameHistoryRevision)) {
            await refreshMyGames()
        }
        .onChange(of: gamesSubTab, initial: true) { _, tab in
            if tab == .liveSpectate {
                client.queryLiveGames()
            }
        }
    }

    // MARK: - Community Tab

    @ViewBuilder
    private func communityTabContent(user: OGSUser) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                if let profile, profile.id == user.id {
                    HStack {
                        if let rank = profile.rankLabel {
                            Text(rank)
                                .font(.caption.weight(.semibold))
                        }
                        if let rating = profile.rating {
                            Text("Rating \(rating.formatted(.number.precision(.fractionLength(0))))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }

                HStack(spacing: 4) {
                    ForEach(OGSCommunityKind.allCases) { kind in
                        let isSelected = communityKind == kind
                        Button {
                            guard communityKind != kind else { return }
                            communityItems = []
                            communityError = nil
                            isLoadingCommunity = true
                            communityKind = kind
                        } label: {
                            Text(kind.rawValue)
                                .font(.caption.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? .primary : .secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? Color.primary.opacity(0.12) : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Color.primary.opacity(0.05), in: .capsule)

                if isLoadingCommunity {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let communityError {
                    VStack(spacing: 8) {
                        Text(communityError)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Retry") {
                            Task { await loadCommunityItems(for: communityKind) }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if communityItems.isEmpty {
                    Text("No \(communityKind.rawValue.lowercased()) to show.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(communityItems) { item in
                                Link(destination: item.url) {
                                    HStack {
                                        Text(item.name)
                                            .lineLimit(1)
                                        Spacer()
                                        Image(systemName: "arrow.up.right")
                                            .foregroundStyle(.secondary)
                                            .accessibilityHidden(true)
                                    }
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 7)
                                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 6))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .help("Open \(item.name) on OGS")
                            }
                        }
                    }
                }
            }
            .frame(width: 250)
            .clipped()

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("GLOBAL CHAT")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(client.lobbyChatMessages) { msg in
                            VStack(alignment: .leading, spacing: 1) {
                                Text(msg.username)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(msg.body)
                                    .font(.caption)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(spacing: 6) {
                    TextField("Global chat…", text: $lobbyChatInput)
                        .textFieldStyle(.plain)
                        .font(.callout)
                        .onSubmit {
                            client.sendLobbyChat(lobbyChatInput)
                            lobbyChatInput = ""
                        }
                    Button {
                        client.sendLobbyChat(lobbyChatInput)
                        lobbyChatInput = ""
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title3)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.leading, 10)
                .padding(.trailing, 6)
                .padding(.vertical, 5)
                .glassEffect(.regular, in: .capsule)
            }
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            client.connectLobbyChat()
        }
        .task(id: communityKind) { await loadCommunityItems(for: communityKind) }
    }

    // MARK: - Helpers

    private func refreshProfile() async {
        guard let userID = client.currentUser?.id, userID > 0 else {
            profile = nil
            return
        }
        let revision = client.gameHistoryRevision
        if let updated = try? await client.fetchPlayerProfile(id: userID),
           !Task.isCancelled, client.currentUser?.id == userID, client.gameHistoryRevision == revision {
            profile = updated
        }
    }

    private func refreshMyGames() async {
        let requestID = UUID()
        myGamesRequestID = requestID
        let userID = client.currentUser?.id
        myGamesError = nil
        do {
            let games = try await client.fetchMyGames()
            guard !Task.isCancelled, myGamesRequestID == requestID, client.currentUser?.id == userID else { return }
            myGames = games
            myGamesOwnerID = userID
        } catch {
            guard !Task.isCancelled, myGamesRequestID == requestID, client.currentUser?.id == userID else { return }
            myGamesError = "Could not refresh your games."
        }
    }

    private func loadCommunityItems(for kind: OGSCommunityKind) async {
        isLoadingCommunity = true
        communityError = nil
        defer {
            if !Task.isCancelled && communityKind == kind { isLoadingCommunity = false }
        }
        do {
            let items = try await client.fetchCommunityItems(kind: kind)
            if !Task.isCancelled && communityKind == kind { communityItems = items }
        } catch {
            if !Task.isCancelled && communityKind == kind {
                communityError = "Could not load \(kind.rawValue.lowercased()) from OGS."
            }
        }
    }

    private var friendsTabContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Friends").font(.headline)
                Spacer()
                Button("Refresh", systemImage: "arrow.clockwise") {
                    Task { await refreshFriends() }
                }
                .disabled(isLoadingFriends)
            }

            if let message = friendInvitationError ?? friendsError {
                Text(message).font(.caption).foregroundStyle(.red)
            }

            if isLoadingFriends && friends.isEmpty && client.friendInvitations.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if friends.isEmpty && client.friendInvitations.isEmpty && friendsError == nil {
                ContentUnavailableView("No friends yet", systemImage: "person.2")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(client.friendInvitations) { invitation in
                            HStack {
                                Text("Friend request from \(invitation.username)")
                                Spacer()
                                Button("Decline") { respondToFriendInvitation(invitation, accept: false) }
                                Button("Accept") { respondToFriendInvitation(invitation, accept: true) }
                                    .buttonStyle(.borderedProminent)
                            }
                            .controlSize(.small)
                            .disabled(respondingToFriendInvitation)
                            .padding(10)
                            .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                        }
                        ForEach(friends) { friend in
                            HStack {
                                Label(friend.username, systemImage: "person.crop.circle")
                                Spacer()
                                Button("Profile") { openWindow(id: "ogs-profile", value: friend) }
                                Button("Message") { openWindow(id: "ogs-private-chat", value: friend) }
                            }
                            .controlSize(.small)
                            .padding(10)
                            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
        .task { await refreshFriends() }
    }

    private func refreshFriends() async {
        guard !isLoadingFriends else { return }
        isLoadingFriends = true
        friendsError = nil
        defer { isLoadingFriends = false }
        do {
            friends = try await client.fetchFriends()
            try await client.refreshFriendInvitations()
        } catch {
            if !Task.isCancelled { friendsError = error.localizedDescription }
        }
    }

    private func respondToFriendInvitation(_ invitation: OGSFriendInvitation, accept: Bool) {
        respondingToFriendInvitation = true
        friendInvitationError = nil
        Task {
            defer { respondingToFriendInvitation = false }
            do {
                try await client.respondToFriendInvitation(invitation, accept: accept)
                if accept { await refreshFriends() }
            } catch {
                friendInvitationError = error.localizedDescription
            }
        }
    }

    private func prepareChallenge(for player: OGSUser) {
        selectedTab = .play
        isShowingPlayerSearch = true
        challengeOptions.boardSize = quickBoardSize
        challengeOptions.speed = quickSpeed
        challengeOptions.name = "Weiqi vs \(player.username)"
        selectedOpponent = player
    }

    private func runPlayerSearch() {
        let query = playerQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        isSearchingPlayers = true
        Task {
            searchedPlayers = (try? await client.searchPlayers(query: query)) ?? []
            isSearchingPlayers = false
        }
    }

    private var statusColor: Color {
        switch client.connectionState {
        case .connected: .green
        case .connecting: .orange
        case .disconnected: .secondary
        case .error: .red
        }
    }

    private var headerTitle: String {
        if client.isSearchingMatch { return "Finding Match" }
        if client.createdChallengeId != nil { return "Waiting for Opponent" }
        if client.currentUser != nil { return "OGS Lobby" }
        return "Connect to OGS"
    }

    private var headerSubtitle: String {
        if client.isSearchingMatch {
            return "Searching for a \(quickBoardSize.label) (\(quickSpeed.rawValue)) opponent on online-go.com…"
        }
        if let notification = client.incomingNotification {
            return notification
        }
        if client.currentUser != nil {
            return client.connectionState.label
        }
        return "Sign in with your online-go.com account or continue as Guest."
    }

    private func signIn() {
        errorMessage = nil
        Task {
            do {
                try await client.signIn(username: username, password: password)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
