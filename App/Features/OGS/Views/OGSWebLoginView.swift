import SwiftUI
import WebKit

struct OGSWebLoginView: View {
    @Bindable var client: OGSClient
    @Environment(\.dismiss) private var dismiss
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Sign in to online-go.com")
                    .font(.headline)
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            ZStack {
                OGSWebViewRepresentable(
                    client: client,
                    isLoading: $isLoading,
                    errorMessage: $errorMessage
                ) {
                    dismiss()
                }
                .frame(minWidth: 520, minHeight: 580)

                if isLoading {
                    ProgressView("Loading online-go.com…")
                        .padding(16)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                }

                if let errorMessage {
                    VStack(spacing: 8) {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.title2)
                            .foregroundStyle(.red)
                        Text(errorMessage)
                            .font(.callout)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .padding(20)
                }
            }
        }
        .frame(width: 520, height: 640)
    }
}

private struct OGSWebViewRepresentable: NSViewRepresentable {
    let client: OGSClient
    @Binding var isLoading: Bool
    @Binding var errorMessage: String?
    let onAuthenticated: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(client: client, isLoading: $isLoading, errorMessage: $errorMessage, onAuthenticated: onAuthenticated)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 520, height: 590), configuration: config)
        webView.navigationDelegate = context.coordinator
        if let url = URL(string: "https://online-go.com/") {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        private let client: OGSClient
        @Binding private var isLoading: Bool
        @Binding private var errorMessage: String?
        private let onAuthenticated: () -> Void
        private var didComplete = false
        private var pollTask: Task<Void, Never>?

        init(client: OGSClient, isLoading: Binding<Bool>, errorMessage: Binding<String?>, onAuthenticated: @escaping () -> Void) {
            self.client = client
            self._isLoading = isLoading
            self._errorMessage = errorMessage
            self.onAuthenticated = onAuthenticated
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            isLoading = true
            errorMessage = nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoading = false
            guard !didComplete else { return }
            checkSession(in: webView)
            startPolling(in: webView)
        }

        private func startPolling(in webView: WKWebView) {
            pollTask?.cancel()
            pollTask = Task { [weak self, weak webView] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1.5))
                    guard let self, let webView, !self.didComplete else { break }
                    self.checkSession(in: webView)
                }
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            errorMessage = error.localizedDescription
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            errorMessage = error.localizedDescription
        }

        private func checkSession(in webView: WKWebView) {
            let script = """
            try {
                const res = await fetch('/api/v1/ui/config', { credentials: 'include' });
                if (!res.ok) return null;
                const cfg = await res.json();
                if (cfg && cfg.user && cfg.user.id && cfg.user.id > 0 && !cfg.user.anonymous) {
                    return JSON.stringify({
                        user: { id: cfg.user.id, username: cfg.user.username },
                        user_jwt: cfg.user_jwt || null,
                        chat_auth: cfg.chat_auth || null,
                        csrf_token: cfg.csrf_token || null
                    });
                }
                return null;
            } catch (e) {
                return null;
            }
            """

            webView.callAsyncJavaScript(script, in: nil, in: .page) { [weak self] result in
                guard let self, !self.didComplete else { return }
                if case .success(let value) = result,
                   let jsonString = value as? String,
                   let data = jsonString.data(using: .utf8) {
                    struct ConfigPayload: Decodable {
                        struct UserPayload: Decodable {
                            let id: Int
                            let username: String
                        }
                        let user: UserPayload
                        let user_jwt: String?
                        let chat_auth: String?
                        let csrf_token: String?
                    }
                    if let payload = try? JSONDecoder().decode(ConfigPayload.self, from: data) {
                        self.didComplete = true
                        self.pollTask?.cancel()
                        let ogsUser = OGSUser(id: payload.user.id, username: payload.user.username, ranking: nil)
                        webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
                            for cookie in cookies where cookie.domain.contains("online-go.com") {
                                HTTPCookieStorage.shared.setCookie(cookie)
                            }
                            Task { @MainActor in
                                self.client.completeWebSignIn(
                                    user: ogsUser,
                                    jwt: payload.user_jwt,
                                    chatAuth: payload.chat_auth,
                                    csrfToken: payload.csrf_token
                                )
                                self.onAuthenticated()
                            }
                        }
                    }
                }
            }
        }
    }
}
