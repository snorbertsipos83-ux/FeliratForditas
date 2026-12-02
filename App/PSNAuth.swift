import Foundation
import SwiftUI
import WebKit

/// PSN bejelentkezés közvetlenül a Sony oldalán. Csak a fiókazonosítót kérjük le, tokent nem tárolunk.
enum PSNAuth {
    static let clientID = "ba495a24-818c-472b-b12d-ff231c1b5745"
    static let clientSecret = "mvaiZkRsAsI1IBkY"
    static let redirect = "https://remoteplay.dl.playstation.net/remoteplay/redirect"
    static let scope = "psn:clientapp referenceDataService:countryConfig.read pushNotification:webSocket.desktop.connect sessionManager:remotePlaySession.system.update"
    static let tokenURL = URL(string: "https://auth.api.sonyentertainmentnetwork.com/2.0/oauth/token")!

    static var loginURL: URL {
        var c = URLComponents(string: "https://auth.api.sonyentertainmentnetwork.com/2.0/oauth/authorize")!
        c.queryItems = [
            .init(name: "service_entity", value: "urn:service-entity:psn"),
            .init(name: "response_type", value: "code"),
            .init(name: "client_id", value: clientID),
            .init(name: "redirect_uri", value: redirect),
            .init(name: "scope", value: scope),
            .init(name: "request_locale", value: "hu_HU"),
            .init(name: "ui", value: "pr"),
            .init(name: "service_logo", value: "ps"),
            .init(name: "layout_type", value: "popup"),
            .init(name: "smcid", value: "remoteplay"),
            .init(name: "prompt", value: "always"),
            .init(name: "PlatformPrivacyWs1", value: "minimal"),
        ]
        return c.url!
    }

    private static var basicAuth: String {
        "Basic " + Data("\(clientID):\(clientSecret)".utf8).base64EncodedString()
    }

    /// A bejelentkezés után kapott kódból lekéri a fiókazonosítót (base64).
    static func accountID(code: String) async throws -> String {
        var req = URLRequest(url: tokenURL)
        req.httpMethod = "POST"
        req.setValue(basicAuth, forHTTPHeaderField: "Authorization")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var form = URLComponents()
        form.queryItems = [
            .init(name: "grant_type", value: "authorization_code"),
            .init(name: "code", value: code),
            .init(name: "scope", value: scope),
            .init(name: "redirect_uri", value: redirect),
        ]
        req.httpBody = form.percentEncodedQuery?.data(using: .utf8)
        let (d1, _) = try await URLSession.shared.data(for: req)
        guard let j1 = try JSONSerialization.jsonObject(with: d1) as? [String: Any],
              let token = j1["access_token"] as? String else {
            throw NSError(domain: "PSN", code: 1, userInfo: [NSLocalizedDescriptionKey: "Nem jött belépési token a Sonytól."])
        }
        var req2 = URLRequest(url: tokenURL.appendingPathComponent(token))
        req2.setValue(basicAuth, forHTTPHeaderField: "Authorization")
        let (d2, _) = try await URLSession.shared.data(for: req2)
        guard let j2 = try JSONSerialization.jsonObject(with: d2) as? [String: Any],
              let uidStr = j2["user_id"] as? String, let uid = UInt64(uidStr) else {
            throw NSError(domain: "PSN", code: 2, userInfo: [NSLocalizedDescriptionKey: "Nem jött fiókazonosító a Sonytól."])
        }
        var le = uid.littleEndian
        return withUnsafeBytes(of: &le) { Data($0) }.base64EncodedString()
    }
}

/// Beágyazott böngésző a Sony bejelentkezéshez; a végén elkapja az átirányítás kódját.
struct PSNLoginView: UIViewRepresentable {
    let onCode: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()      // a bejelentkezés nem marad meg a telefonon
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.load(URLRequest(url: PSNAuth.loginURL))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onCode: (String) -> Void
        var done = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let url = navigationAction.request.url, url.absoluteString.hasPrefix(PSNAuth.redirect),
               let code = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "code" })?.value {
                decisionHandler(.cancel)
                if !done { done = true; onCode(code) }
                return
            }
            decisionHandler(.allow)
        }
    }
}
