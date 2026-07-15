import Foundation

enum Atlas {
    static let appCode = "6783389327"
    static let radarKey = "tpvSBfkz3kPTcq6Fstcx6n"
    static let suiteLoft = "group.routebird.loft"
    static let cookieLoft = "rt_loft_cookies"
    static let endpoint = "https://routebirrd.com/config.php"
    static let tag = "🕊 [RouteBird]"
    static let logFile = "rt_course_log.dat"
    static let loftFolder = "RouteBirdLoft"
    static let storeTag = "id6783389327"
    static let shift: UInt8 = 0x2b
    static let legs: [TimeInterval] = [124, 248, 496]
}

enum AtlasKey {
    static let pushURL = "temp_url"
    static let fcm = "fcm_token"
    static let push = "push_token"
    static let sharedFcm = "shared_fcm"
    static let attStatus = "rt_att_status"
    static let primed = "rt_primed"
    static let routeURL = "rt_route_url"
    static let routeMode = "rt_route_mode"
    static let consentGrant = "rt_consent_locked"
    static let consentDeny = "rt_consent_drifted"
    static let consentAt = "rt_consent_mapped_at"
}

extension Notification.Name {
    static let bearingsIn = Notification.Name("ConversionDataReceived")
    static let marksIn = Notification.Name("deeplink_values")
    static let loftWake = Notification.Name("LoadTempURL")
}
