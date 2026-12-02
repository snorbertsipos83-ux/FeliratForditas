import Foundation

/// Swift-burkoló a saját Remote Play hídhoz (native/rpbridge.c).
final class RemotePlay {
    private var handle: UnsafeMutableRawPointer?
    private var onFrame: ((Data) -> Void)?

    static func register(ip: String, accountID: String, pin: UInt32) throws -> (key: Data, morning: Data) {
        guard let acc = Data(base64Encoded: accountID), acc.count == 8 else {
            throw NSError(domain: "RP", code: 1, userInfo: [NSLocalizedDescriptionKey: "Hibás fiókazonosító."])
        }
        var key = [UInt8](repeating: 0, count: 16)
        var morning = [UInt8](repeating: 0, count: 16)
        let r = acc.withUnsafeBytes { a in
            rp_register(ip, a.bindMemory(to: UInt8.self).baseAddress, pin, &key, &morning)
        }
        guard r == 0 else {
            throw NSError(domain: "RP", code: Int(r), userInfo: [NSLocalizedDescriptionKey:
                "A párosítás nem sikerült: \(String(cString: rp_last_log()))"])
        }
        return (Data(key), Data(morning))
    }

    func connect(config c: PS5Config, onFrame: @escaping (Data) -> Void) -> Bool {
        guard let acc = Data(base64Encoded: c.accountID), let key = Data(hex: c.registKey),
              let morning = Data(hex: c.morning) else { return false }
        self.onFrame = onFrame
        let user = Unmanaged.passUnretained(self).toOpaque()
        let cb: rp_video_cb = { buf, size, user in
            guard let buf, let user else { return }
            let me = Unmanaged<RemotePlay>.fromOpaque(user).takeUnretainedValue()
            me.onFrame?(Data(bytes: buf, count: size))
        }
        handle = acc.withUnsafeBytes { a in
            key.withUnsafeBytes { k in
                morning.withUnsafeBytes { m in
                    rp_connect(c.ip, k.bindMemory(to: UInt8.self).baseAddress,
                               m.bindMemory(to: UInt8.self).baseAddress,
                               a.bindMemory(to: UInt8.self).baseAddress,
                               Int32(c.resolution), cb, user)
                }
            }
        }
        return handle != nil
    }

    /// 1 = csatlakozva, 0 = csatlakozik, -1 = megszakadt
    var status: Int { handle.map { Int(rp_status($0)) } ?? -1 }
    var quitReason: String { handle.map { String(cString: rp_quit_reason($0)) } ?? "" }

    func close() {
        if let h = handle {
            handle = nil
            rp_close(h)
        }
        onFrame = nil
    }

    deinit { close() }
}
