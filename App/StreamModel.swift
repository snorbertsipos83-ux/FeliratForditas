import Combine
import CoreMedia
import Foundation
import UIKit

/// A Remote Play kapcsolat és a kép kezelése.
@MainActor
final class StreamModel: ObservableObject {
    @Published var status = "Nincs kapcsolat"
    @Published var connected = false
    @Published var framesReceived = 0
    @Published var framesDecoded = 0

    let display = DisplayView()
    private let rp = RemotePlay()
    private let decoder = VideoDecoder()
    private let decodeQueue = DispatchQueue(label: "decode")
    private var timer: Timer?
    nonisolated(unsafe) private var received = 0
    /// A legutóbbi kép (a feliratfelismeréshez – következő lépés).
    nonisolated(unsafe) private(set) var lastImage: CVPixelBuffer?

    func start(config: PS5Config) {
        stop()
        status = "Kapcsolódás a PS5-höz…"
        decoder.onImage = { [weak self] image, pts in
            guard let self else { return }
            self.lastImage = image
            self.display.show(image, pts: pts)
        }
        let ok = rp.connect(config: config) { [weak self] data in
            guard let self else { return }
            self.received += 1
            self.decodeQueue.async { self.decoder.decode(data) }
        }
        guard ok else { status = "Nem sikerült elindítani a kapcsolatot"; return }
        UIApplication.shared.isIdleTimerDisabled = true
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.poll() }
        }
    }

    private func poll() {
        framesReceived = received
        framesDecoded = decoder.decodedCount
        switch rp.status {
        case 1:
            connected = true
            status = received == 0 ? "Csatlakozva, várakozás a képre…" : "Kép érkezik"
        case 0:
            status = "Kapcsolódás a PS5-höz…"
        default:
            let reason = rp.quitReason
            stop()
            status = "Megszakadt: \(reason.isEmpty ? "ismeretlen ok" : reason)"
        }
    }

    func stop() {
        timer?.invalidate(); timer = nil
        rp.close()
        decodeQueue.sync { decoder.reset() }
        received = 0
        connected = false
        status = "Nincs kapcsolat"
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
