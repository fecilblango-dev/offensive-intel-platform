import AudioToolbox
import Foundation

/// Geiger-counter style feedback: clicks speed up as the signal gets stronger,
/// so you can walk around without looking at the screen.
final class ProximityClicker: ObservableObject {
    @Published var isEnabled = false {
        didSet { isEnabled ? start() : stop() }
    }

    /// 0…1 signal strength. Values ≤ 0 silence the clicker.
    var strength: Double = 0

    private var timer: Timer?
    private var lastClick = Date.distantPast
    private let clickSound: SystemSoundID = 1104 // keyboard "tock"

    /// 1.5 s between clicks when faint, 0.05 s when right on top of it.
    private var interval: TimeInterval {
        let s = min(max(strength, 0), 1)
        return 1.5 * pow(0.05 / 1.5, s)
    }

    private func start() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard strength > 0 else { return }
        let now = Date()
        if now.timeIntervalSince(lastClick) >= interval {
            AudioServicesPlaySystemSound(clickSound)
            lastClick = now
        }
    }

    deinit { timer?.invalidate() }
}
