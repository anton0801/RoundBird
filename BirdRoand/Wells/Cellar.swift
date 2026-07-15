import Foundation

protocol Cellar {
    func load() -> Realm
    func save(_ realm: Realm)
    func brand(_ url: String)
    func prime()
}

final class DiskCellar: Cellar {

    private let home = UserDefaults.standard
    private let loft = UserDefaults(suiteName: Atlas.suiteLoft)

    private var file: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent(Atlas.loftFolder, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(Atlas.logFile)
    }

    func load() -> Realm {
        if let bytes = try? Data(contentsOf: file),
           let clear = unmask(bytes),
           let realm = try? decoder.decode(Realm.self, from: clear) {
            return realm
        }
        return fromMirror()
    }

    func save(_ realm: Realm) {
        if let clear = try? encoder.encode(realm), let bytes = mask(clear) {
            try? bytes.write(to: file, options: .atomic)
        }
        for store in [loft, home].compactMap({ $0 }) {
            store.set(realm.consentGrant, forKey: AtlasKey.consentGrant)
            store.set(realm.consentDeny, forKey: AtlasKey.consentDeny)
            if let at = realm.consentAt {
                store.set(at.timeIntervalSince1970, forKey: AtlasKey.consentAt)
            }
        }
    }

    func brand(_ url: String) {
        home.set(url, forKey: AtlasKey.routeURL)
        loft?.set("Active", forKey: AtlasKey.routeMode)
    }

    func prime() {
        home.set(true, forKey: AtlasKey.primed)
        loft?.set(true, forKey: AtlasKey.primed)
    }

    private func fromMirror() -> Realm {
        var realm = Realm()
        realm.consentGrant = (loft?.bool(forKey: AtlasKey.consentGrant) ?? false)
            || home.bool(forKey: AtlasKey.consentGrant)
        realm.consentDeny = (loft?.bool(forKey: AtlasKey.consentDeny) ?? false)
            || home.bool(forKey: AtlasKey.consentDeny)
        let stamp = loft?.double(forKey: AtlasKey.consentAt) ?? home.double(forKey: AtlasKey.consentAt)
        realm.consentAt = stamp > 0 ? Date(timeIntervalSince1970: stamp) : nil
        realm.routeURL = home.string(forKey: AtlasKey.routeURL)
        realm.routeMode = loft?.string(forKey: AtlasKey.routeMode)
        realm.virgin = home.bool(forKey: AtlasKey.primed) == false
        return realm
    }

    private func mask(_ data: Data) -> Data? {
        let rolled = data.map { $0 &+ Atlas.shift }
        return Data(rolled).base64EncodedData()
    }

    private func unmask(_ data: Data) -> Data? {
        guard let decoded = Data(base64Encoded: data) else { return nil }
        return Data(decoded.map { $0 &- Atlas.shift })
    }

    private var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .millisecondsSince1970
        return e
    }

    private var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .millisecondsSince1970
        return d
    }
}
