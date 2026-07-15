import Foundation

typealias Effect = ((@escaping (Deed) -> Void) async -> Void)?

@MainActor
final class Engine: ObservableObject {

    @Published private(set) var realm = Realm()

    private let cellar: Cellar
    private let relay: Relay
    private let bell: Bell
    private var hydrated = false

    init(cellar: Cellar, relay: Relay, bell: Bell) {
        self.cellar = cellar
        self.relay = relay
        self.bell = bell
    }

    convenience init() {
        self.init(cellar: DiskCellar(), relay: NetRelay(), bell: SysBell())
    }

    func send(_ deed: Deed) {
        let effect = reduce(deed)
        guard let effect else { return }
        Task { @MainActor in
            await effect { [weak self] next in self?.send(next) }
        }
    }

    private func reduce(_ deed: Deed) -> Effect {
        hydrate()

        switch deed {

        case .begin:
            return { send in
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                send(.expire)
            }

        case .connectivity(let up):
            if up == false { realm.offline = true }
            return nil

        case .deeplinks(let data):
            for (key, value) in data where realm.links[key] == nil { realm.links[key] = value }
            return nil

        case .conversion(let data):
            for (key, value) in data { realm.raw[key] = value }
            return advance()

        case .merged(let payload):
            realm.raw = payload
            cellar.save(realm)
            return nil

        case .reply(let reply):
            realm.busy = false
            switch reply {
            case .route(let url): finalize(url)
            case .miss: seal(.home)
            }
            return nil

        case .tapAllow:
            let bell = self.bell
            return { send in
                let granted = await bell.ask()
                send(.permission(granted))
            }

        case .permission(let granted):
            realm.consentGrant = granted
            realm.consentDeny = granted == false
            realm.consentAt = Date()
            cellar.save(realm)
            realm.stage = .web
            return nil

        case .tapSkip:
            realm.consentAt = Date()
            cellar.save(realm)
            realm.stage = .web
            return nil

        case .expire:
            seal(.home)
            return nil
        }
    }

    private func advance() -> Effect {
        guard realm.sealed == false, realm.busy == false else { return nil }

        if let hot = stashedPush() {
            finalize(hot)
            return nil
        }

        guard realm.hasRaw else {
            realm.stage = .idle
            return nil
        }

        realm.busy = true

        let organic = realm.organic && realm.virgin && realm.refetched == false
        if organic {
            realm.refetched = true
            cellar.save(realm)
        }

        let raw = realm.raw
        let links = realm.links
        let relay = self.relay

        return { send in
            var load = raw
            if organic {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                let fresh = await relay.scan()
                if fresh.isEmpty == false {
                    var merged = fresh
                    for (key, value) in links where merged[key] == nil { merged[key] = value }
                    load = merged
                    send(.merged(merged))
                }
            }
            let reply = await relay.post(load)
            send(.reply(reply))
        }
    }

    private func finalize(_ url: String) {
        guard seal(nil) else { return }

        let ripe = realm.consentRipe

        realm.routeURL = url
        realm.routeMode = "Active"
        realm.virgin = false
        cellar.save(realm)
        cellar.brand(url)
        cellar.prime()
        UserDefaults.standard.removeObject(forKey: AtlasKey.pushURL)

        realm.stage = ripe ? .ask : .web
    }

    @discardableResult
    private func seal(_ stage: Stage?) -> Bool {
        guard realm.sealed == false else { return false }
        realm.sealed = true
        if let stage { realm.stage = stage }
        return true
    }

    private func hydrate() {
        guard hydrated == false else { return }
        hydrated = true
        realm = cellar.load()
    }

    private func stashedPush() -> String? {
        let value = UserDefaults.standard.string(forKey: AtlasKey.pushURL) ?? ""
        return value.isEmpty ? nil : value
    }
}
