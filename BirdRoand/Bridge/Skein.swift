import Foundation

final class Skein {

    private var bearings: [AnyHashable: Any] = [:]
    private var marks: [AnyHashable: Any] = [:]
    private var glide: Task<Void, Never>?

    func takeBearings(_ data: [AnyHashable: Any]) {
        bearings = data
        arm()
        if marks.isEmpty == false { blend() }
    }

    func takeMarks(_ data: [AnyHashable: Any]) {
        guard UserDefaults.standard.bool(forKey: AtlasKey.primed) == false else { return }
        marks = data
        NotificationCenter.default.post(name: .marksIn, object: nil, userInfo: ["deeplinksData": data])
        glide?.cancel()
        glide = nil
        if bearings.isEmpty == false { blend() }
    }

    private func arm() {
        glide?.cancel()
        glide = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard Task.isCancelled == false else { return }
            await MainActor.run { self?.blend() }
        }
    }

    private func blend() {
        glide?.cancel()
        glide = nil
        var joined = bearings
        for (key, value) in marks {
            let tag = "deep_\(key)"
            if joined[tag] == nil { joined[tag] = value }
        }
        NotificationCenter.default.post(name: .bearingsIn, object: nil, userInfo: ["conversionData": joined])
    }
}

final class Ping {

    func scatter(_ payload: [AnyHashable: Any]) {
        let trails: [[String]] = [["url"], ["data", "url"], ["aps", "data", "url"], ["custom", "url"]]
        var found: String?
        for trail in trails where found == nil {
            var node: Any? = payload
            for key in trail { node = (node as? [AnyHashable: Any])?[key] }
            if let leaf = node as? String, leaf.isEmpty == false { found = leaf }
        }
        guard let link = found else { return }

        UserDefaults.standard.set(link, forKey: AtlasKey.pushURL)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            NotificationCenter.default.post(name: .loftWake, object: nil, userInfo: ["temp_url": link])
        }
    }
}
