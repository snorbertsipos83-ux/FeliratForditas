import Foundation

/// A PS5 adatai és a párosítás kulcsai. Csak a telefonon tárolódnak.
struct PS5Config: Codable {
    var ip: String = ""
    var accountID: String = ""      // base64, 8 bájt
    var registKey: String = ""      // hex, 16 bájt
    var morning: String = ""        // hex, 16 bájt
    var resolution: Int = 3         // 1=360p 2=540p 3=720p 4=1080p

    var isPaired: Bool { !registKey.isEmpty && !morning.isEmpty && !accountID.isEmpty }

    static func load() -> PS5Config {
        guard let d = UserDefaults.standard.data(forKey: "ps5config"),
              let c = try? JSONDecoder().decode(PS5Config.self, from: d) else { return PS5Config() }
        return c
    }

    func save() {
        if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: "ps5config") }
    }
}

extension Data {
    init?(hex: String) {
        var bytes = [UInt8]()
        var it = hex.makeIterator()
        while let a = it.next(), let b = it.next() {
            guard let v = UInt8(String([a, b]), radix: 16) else { return nil }
            bytes.append(v)
        }
        self.init(bytes)
    }
    var hex: String { map { String(format: "%02x", $0) }.joined() }
}
