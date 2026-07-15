import Foundation
import WebKit
import AppsFlyerLib
import FirebaseCore
import FirebaseMessaging

protocol Relay {
    func scan() async -> [String: String]
    func post(_ load: [String: String]) async -> Reply
}

final class NetRelay: Relay {

    private enum Hit {
        case win(String)
        case dead
        case again(TimeInterval?)
    }

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 30
        cfg.waitsForConnectivity = true
        return URLSession(configuration: cfg)
    }()

    func scan() async -> [String: String] {
        let uid = AppsFlyerLib.shared().getAppsFlyerUID()
        let raw = "https://gcdsdk.appsflyer.com/install_data/v4.0/\(Atlas.appCode)?devkey=\(Atlas.radarKey)&device_id=\(uid)"
        guard let url = URL(string: raw) else { return [:] }
        do {
            let (temp, response) = try await session.download(from: url)
            guard let code = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(code) else { return [:] }
            let data = try Data(contentsOf: temp)
            guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
            return dict.mapValues { "\($0)" }
        } catch {
            return [:]
        }
    }

    func post(_ load: [String: String]) async -> Reply {
        let request = await forge(load)
        var idx = 0
        while true {
            switch await knock(request) {
            case .win(let url):
                return .route(url)
            case .dead:
                return .miss
            case .again(let cool):
                guard idx < Atlas.legs.count - 1 else { return .miss }
                let wait = cool ?? Atlas.legs[idx]
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                idx += 1
            }
        }
    }

    private func knock(_ request: URLRequest) async -> Hit {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return .again(nil) }

            if http.statusCode == 404 { return .dead }
            if http.statusCode == 429 {
                let after = http.value(forHTTPHeaderField: "Retry-After") ?? "60"
                return .again(TimeInterval(after) ?? 60)
            }
            guard (200..<300).contains(http.statusCode) else { return .again(nil) }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return .again(nil) }
            guard let ok = json["ok"] as? Bool else { return .again(nil) }
            guard ok else { return .dead }
            guard let url = json["url"] as? String, url.isEmpty == false else { return .again(nil) }
            return .win(url)
        } catch {
            return .again(nil)
        }
    }

    @MainActor
    private func forge(_ load: [String: String]) -> URLRequest {
        var body: [String: Any] = load
        body["os"] = "iOS"
        body["af_id"] = AppsFlyerLib.shared().getAppsFlyerUID()
        body["bundle_id"] = Bundle.main.bundleIdentifier ?? ""
        body["firebase_project_id"] = FirebaseApp.app()?.options.gcmSenderID
        body["store_id"] = Atlas.storeTag
        body["push_token"] = UserDefaults.standard.string(forKey: AtlasKey.push) ?? Messaging.messaging().fcmToken
        body["locale"] = Locale.preferredLanguages.first?.prefix(2).uppercased() ?? "EN"

        var request = URLRequest(url: URL(string: Atlas.endpoint)!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(WKWebView().value(forKey: "userAgent") as? String ?? "", forHTTPHeaderField: "User-Agent")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        return request
    }
}
