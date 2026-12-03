import Foundation

/// One-dimensional Kalman filter tuned for BLE RSSI.
///
/// Raw RSSI readings jump around by ±10 dB because of multipath, body
/// shadowing and antenna orientation. The filter turns them into a stable
/// value you can steer by while still following real movement.
struct RSSIKalmanFilter {
    /// How much the true signal is expected to drift between readings (dB²).
    /// Higher = follows movement faster but stays noisier.
    var processNoise: Double = 0.6
    /// How noisy a single reading is (dB²).
    var measurementNoise: Double = 9.0

    private(set) var estimate: Double?
    private var errorCovariance: Double = 1.0

    mutating func update(_ measurement: Double) -> Double {
        guard let previous = estimate else {
            estimate = measurement
            errorCovariance = measurementNoise
            return measurement
        }
        let predictedCovariance = errorCovariance + processNoise
        let gain = predictedCovariance / (predictedCovariance + measurementNoise)
        let next = previous + gain * (measurement - previous)
        errorCovariance = (1 - gain) * predictedCovariance
        estimate = next
        return next
    }

    mutating func reset() {
        estimate = nil
        errorCovariance = 1.0
    }
}

/// Log-distance path-loss model: RSSI = P₁ₘ − 10·n·log₁₀(d).
enum DistanceEstimator {
    /// Typical RSSI at 1 m for a phone-class BLE transmitter.
    static let defaultMeasuredPower: Double = -59
    /// 2.0 = free space; 2.5–3.5 indoors with walls and people.
    static let defaultPathLossExponent: Double = 2.5

    /// Advertised TX power is defined at 0 m; ~41 dB of loss gets you to 1 m.
    static func measuredPower(fromAdvertisedTxPower tx: Int) -> Double {
        Double(tx) - 41
    }

    static func distance(rssi: Double,
                         measuredPower: Double = defaultMeasuredPower,
                         pathLossExponent n: Double = defaultPathLossExponent) -> Double {
        pow(10, (measuredPower - rssi) / (10 * n))
    }
}

enum ProximityZone: String, CaseIterable {
    case immediate = "Right here"
    case near = "Near"
    case far = "In the area"
    case distant = "Far away"

    init(distance: Double) {
        switch distance {
        case ..<0.5: self = .immediate
        case ..<2.0: self = .near
        case ..<6.0: self = .far
        default: self = .distant
        }
    }
}

enum SignalTrend: Equatable {
    case warmer, colder, steady, unknown

    var label: String {
        switch self {
        case .warmer: return "Getting warmer"
        case .colder: return "Getting colder"
        case .steady: return "Holding steady"
        case .unknown: return "Measuring…"
        }
    }

    var symbol: String {
        switch self {
        case .warmer: return "flame.fill"
        case .colder: return "snowflake"
        case .steady: return "equal.circle"
        case .unknown: return "ellipsis.circle"
        }
    }
}

enum ProximityMath {
    /// Maps RSSI to 0…1 (−100 dBm → 0, −35 dBm → 1).
    static func strength(rssi: Double) -> Double {
        min(max((rssi + 100) / 65, 0), 1)
    }

    /// Least-squares slope (dB per second) over the samples in the window.
    static func slope(of points: [(time: TimeInterval, value: Double)]) -> Double? {
        guard points.count >= 3 else { return nil }
        let n = Double(points.count)
        let meanT = points.map(\.time).reduce(0, +) / n
        let meanV = points.map(\.value).reduce(0, +) / n
        var num = 0.0, den = 0.0
        for p in points {
            num += (p.time - meanT) * (p.value - meanV)
            den += (p.time - meanT) * (p.time - meanT)
        }
        guard den > 0 else { return nil }
        return num / den
    }

    /// Classifies the recent slope of the filtered RSSI.
    static func trend(of points: [(time: TimeInterval, value: Double)],
                      threshold: Double = 0.6) -> SignalTrend {
        guard let s = slope(of: points) else { return .unknown }
        if s > threshold { return .warmer }
        if s < -threshold { return .colder }
        return .steady
    }
}
