import CoreBluetooth
import XCTest
@testable import BLEProximity

final class ProximityMathTests: XCTestCase {
    func testKalmanFilterSmoothsNoiseTowardTrueValue() {
        var filter = RSSIKalmanFilter()
        let noisy: [Double] = [-60, -70, -55, -68, -58, -66, -61, -64, -59, -65, -62, -63]
        var last = 0.0
        for value in noisy { last = filter.update(value) }
        XCTAssertEqual(last, -62.5, accuracy: 2.5)
    }

    func testKalmanFilterFollowsStepChange() {
        var filter = RSSIKalmanFilter()
        for _ in 0..<20 { _ = filter.update(-80) }
        var last = 0.0
        for _ in 0..<40 { last = filter.update(-50) }
        XCTAssertEqual(last, -50, accuracy: 2)
    }

    func testDistanceAtMeasuredPowerIsOneMeter() {
        XCTAssertEqual(DistanceEstimator.distance(rssi: -59, measuredPower: -59), 1, accuracy: 0.0001)
    }

    func testDistanceGrowsAsSignalWeakens() {
        let near = DistanceEstimator.distance(rssi: -50)
        let far = DistanceEstimator.distance(rssi: -80)
        XCTAssertLessThan(near, far)
        // 20 dB weaker with n = 2 → 10× farther.
        XCTAssertEqual(DistanceEstimator.distance(rssi: -79, measuredPower: -59, pathLossExponent: 2), 10, accuracy: 0.001)
    }

    func testZones() {
        XCTAssertEqual(ProximityZone(distance: 0.2), .immediate)
        XCTAssertEqual(ProximityZone(distance: 1.5), .near)
        XCTAssertEqual(ProximityZone(distance: 4), .far)
        XCTAssertEqual(ProximityZone(distance: 20), .distant)
    }

    func testStrengthIsClamped() {
        XCTAssertEqual(ProximityMath.strength(rssi: -120), 0)
        XCTAssertEqual(ProximityMath.strength(rssi: -20), 1)
        XCTAssertEqual(ProximityMath.strength(rssi: -67.5), 0.5, accuracy: 0.001)
    }

    func testTrendDetection() {
        let rising = (0..<10).map { (time: Double($0) * 0.3, value: -80 + Double($0) * 1.5) }
        let falling = (0..<10).map { (time: Double($0) * 0.3, value: -50 - Double($0) * 1.5) }
        let flat = (0..<10).map { (time: Double($0) * 0.3, value: -60.0) }
        XCTAssertEqual(ProximityMath.trend(of: rising), .warmer)
        XCTAssertEqual(ProximityMath.trend(of: falling), .colder)
        XCTAssertEqual(ProximityMath.trend(of: flat), .steady)
        XCTAssertEqual(ProximityMath.trend(of: Array(flat.prefix(2))), .unknown)
    }

    func testCompanyIDParsingIsLittleEndian() {
        let ad = AdvertisementInfo(manufacturerData: Data([0x4C, 0x00, 0x10, 0x05]))
        XCTAssertEqual(ad.companyID, 0x004C)
        XCTAssertEqual(ad.companyName, "Apple")
    }

    func testAdvertisementMergeKeepsEarlierFields() {
        let first = AdvertisementInfo(localName: "Headphones", txPowerLevel: 4)
        let later = AdvertisementInfo(manufacturerData: Data([0x75, 0x00]))
        let merged = first.merged(with: later)
        XCTAssertEqual(merged.localName, "Headphones")
        XCTAssertEqual(merged.txPowerLevel, 4)
        XCTAssertEqual(merged.companyName, "Samsung")
    }

    func testCalibrationOverridesMeasuredPower() {
        var device = DiscoveredDevice(id: UUID(), name: "Tag", advertisement: AdvertisementInfo(), rssi: -65, at: Date())
        XCTAssertEqual(device.measuredPower, DistanceEstimator.defaultMeasuredPower)
        device.calibrateAtOneMeter()
        XCTAssertEqual(device.measuredPower, -65)
        XCTAssertEqual(device.estimatedDistance, 1, accuracy: 0.0001)
    }
}
