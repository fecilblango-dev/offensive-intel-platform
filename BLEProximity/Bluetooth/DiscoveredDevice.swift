import CoreBluetooth
import Foundation

struct AdvertisementInfo: Equatable {
    var localName: String?
    var manufacturerData: Data?
    var serviceUUIDs: [CBUUID] = []
    var txPowerLevel: Int?
    var isConnectable: Bool?

    init(localName: String? = nil, manufacturerData: Data? = nil,
         serviceUUIDs: [CBUUID] = [], txPowerLevel: Int? = nil, isConnectable: Bool? = nil) {
        self.localName = localName
        self.manufacturerData = manufacturerData
        self.serviceUUIDs = serviceUUIDs
        self.txPowerLevel = txPowerLevel
        self.isConnectable = isConnectable
    }

    init(_ ad: [String: Any]) {
        localName = ad[CBAdvertisementDataLocalNameKey] as? String
        manufacturerData = ad[CBAdvertisementDataManufacturerDataKey] as? Data
        serviceUUIDs = (ad[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
        txPowerLevel = (ad[CBAdvertisementDataTxPowerLevelKey] as? NSNumber)?.intValue
        isConnectable = (ad[CBAdvertisementDataIsConnectable] as? NSNumber)?.boolValue
    }

    /// Bluetooth SIG company identifier (first two bytes, little-endian).
    var companyID: UInt16? {
        guard let d = manufacturerData, d.count >= 2 else { return nil }
        let i = d.startIndex
        return UInt16(d[i]) | (UInt16(d[i + 1]) << 8)
    }

    var companyName: String? {
        companyID.flatMap { CompanyIdentifiers.name(for: $0) }
    }

    /// Scan responses arrive separately from the main advertisement, so later
    /// packets often lack fields an earlier one had. Keep the richest view.
    func merged(with newer: AdvertisementInfo) -> AdvertisementInfo {
        AdvertisementInfo(
            localName: newer.localName ?? localName,
            manufacturerData: newer.manufacturerData ?? manufacturerData,
            serviceUUIDs: newer.serviceUUIDs.isEmpty ? serviceUUIDs : newer.serviceUUIDs,
            txPowerLevel: newer.txPowerLevel ?? txPowerLevel,
            isConnectable: newer.isConnectable ?? isConnectable
        )
    }
}

enum CompanyIdentifiers {
    private static let known: [UInt16: String] = [
        0x004C: "Apple",
        0x0006: "Microsoft",
        0x0075: "Samsung",
        0x00E0: "Google",
        0x0059: "Nordic Semiconductor",
        0x0087: "Garmin",
        0x009E: "Bose",
        0x012D: "Sony",
    ]

    static func name(for id: UInt16) -> String? { known[id] }
}

struct SignalSample {
    let time: Date
    let raw: Int
    let filtered: Double
}

struct DiscoveredDevice: Identifiable {
    static let maxSamples = 900          // ~ several minutes at typical rates
    static let trendWindow: TimeInterval = 3

    let id: UUID
    private(set) var peripheralName: String?
    private(set) var advertisement: AdvertisementInfo
    private(set) var lastRSSI: Int
    private(set) var filteredRSSI: Double
    private(set) var firstSeen: Date
    private(set) var lastSeen: Date
    private(set) var samples: [SignalSample] = []
    /// RSSI the user measured with the device held 1 m away.
    var calibratedMeasuredPower: Double?
    private var filter = RSSIKalmanFilter()

    init(id: UUID, name: String?, advertisement: AdvertisementInfo, rssi: Int, at date: Date) {
        self.id = id
        self.peripheralName = name
        self.advertisement = advertisement
        self.lastRSSI = rssi
        self.filteredRSSI = Double(rssi)
        self.firstSeen = date
        self.lastSeen = date
        record(name: name, advertisement: advertisement, rssi: rssi, at: date)
    }

    mutating func record(name: String?, advertisement newAd: AdvertisementInfo, rssi: Int, at date: Date) {
        if let name { peripheralName = name }
        advertisement = advertisement.merged(with: newAd)
        lastRSSI = rssi
        filteredRSSI = filter.update(Double(rssi))
        lastSeen = date
        samples.append(SignalSample(time: date, raw: rssi, filtered: filteredRSSI))
        if samples.count > Self.maxSamples {
            samples.removeFirst(samples.count - Self.maxSamples)
        }
    }

    mutating func calibrateAtOneMeter() {
        calibratedMeasuredPower = filteredRSSI
    }

    var displayName: String {
        if let n = peripheralName ?? advertisement.localName, !n.isEmpty { return n }
        if let company = advertisement.companyName { return "\(company) device" }
        return "Unnamed device"
    }

    var hasName: Bool { (peripheralName ?? advertisement.localName)?.isEmpty == false }

    var measuredPower: Double {
        if let calibratedMeasuredPower { return calibratedMeasuredPower }
        if let tx = advertisement.txPowerLevel { return DistanceEstimator.measuredPower(fromAdvertisedTxPower: tx) }
        return DistanceEstimator.defaultMeasuredPower
    }

    var estimatedDistance: Double {
        DistanceEstimator.distance(rssi: filteredRSSI, measuredPower: measuredPower)
    }

    var zone: ProximityZone { ProximityZone(distance: estimatedDistance) }

    var strength: Double { ProximityMath.strength(rssi: filteredRSSI) }

    func trend(now: Date = Date()) -> SignalTrend {
        let cutoff = now.addingTimeInterval(-Self.trendWindow)
        let points = samples
            .filter { $0.time >= cutoff }
            .map { (time: $0.time.timeIntervalSince(cutoff), value: $0.filtered) }
        return ProximityMath.trend(of: points)
    }
}
