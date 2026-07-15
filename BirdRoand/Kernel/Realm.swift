import Foundation

enum Stage: Equatable {
    case idle
    case ask
    case web
    case home
}

struct Realm: Codable {

    var raw: [String: String] = [:]
    var links: [String: String] = [:]
    var routeURL: String?
    var routeMode: String?
    var virgin: Bool = true
    var refetched: Bool = false
    var consentGrant: Bool = false
    var consentDeny: Bool = false
    var consentAt: Date?

    var stage: Stage = .idle
    var sealed: Bool = false
    var busy: Bool = false
    var offline: Bool = false

    enum CodingKeys: String, CodingKey {
        case raw, links, routeURL, routeMode, virgin, refetched
        case consentGrant, consentDeny, consentAt
    }

    var hasRaw: Bool { raw.isEmpty == false }

    var organic: Bool {
        (raw["af_status"] ?? "").caseInsensitiveCompare("Organic") == .orderedSame
    }

    var consentRipe: Bool {
        if consentGrant || consentDeny { return false }
        guard let at = consentAt else { return true }
        return Date().timeIntervalSince(at) / 86_400 >= 3
    }
}
