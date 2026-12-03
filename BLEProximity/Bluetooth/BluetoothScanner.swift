import Combine
import CoreBluetooth
import Foundation

/// Passive BLE scanner. Listens to advertisements only; it never connects to
/// or interacts with the devices it sees.
final class BluetoothScanner: NSObject, ObservableObject {
    @Published private(set) var state: CBManagerState = .unknown
    @Published private(set) var devices: [UUID: DiscoveredDevice] = [:]
    @Published private(set) var isScanning = false

    /// Devices not heard from in this long are dropped (unless pinned).
    var staleInterval: TimeInterval = 45
    /// Devices that are never pruned, e.g. the one being tracked.
    private(set) var pinned: Set<UUID> = []

    private var central: CBCentralManager!
    private var store: [UUID: DiscoveredDevice] = [:]
    private var dirty = false
    private var wantsScan = false
    private var publishTimer: Timer?

    override init() {
        super.init()
        // queue: nil → delegate callbacks on the main queue.
        central = CBCentralManager(delegate: self, queue: nil,
                                   options: [CBCentralManagerOptionShowPowerAlertKey: true])
    }

    func startScanning() {
        wantsScan = true
        guard central.state == .poweredOn else { return }
        // Allow duplicates so we get a fresh RSSI on every advertisement
        // (only honoured while the app is in the foreground).
        central.scanForPeripherals(withServices: nil,
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        isScanning = true
        startPublishing()
    }

    func stopScanning() {
        wantsScan = false
        if central.state == .poweredOn { central.stopScan() }
        isScanning = false
        publishTimer?.invalidate()
        publishTimer = nil
        publish()
    }

    func clearUnpinned() {
        store = store.filter { pinned.contains($0.key) }
        dirty = true
        publish()
    }

    func pin(_ id: UUID) { pinned.insert(id) }
    func unpin(_ id: UUID) { pinned.remove(id) }

    func calibrate(_ id: UUID) {
        store[id]?.calibrateAtOneMeter()
        dirty = true
        publish()
    }

    func resetCalibration(_ id: UUID) {
        store[id]?.calibratedMeasuredPower = nil
        dirty = true
        publish()
    }

    // Advertisements can arrive hundreds of times per second in a busy room;
    // batch them into ~8 UI updates per second.
    private func startPublishing() {
        guard publishTimer == nil else { return }
        let timer = Timer(timeInterval: 0.125, repeats: true) { [weak self] _ in
            self?.prune()
            self?.publish()
        }
        // .common so updates keep flowing while the user scrolls the list.
        RunLoop.main.add(timer, forMode: .common)
        publishTimer = timer
    }

    private func prune() {
        let cutoff = Date().addingTimeInterval(-staleInterval)
        let before = store.count
        store = store.filter { pinned.contains($0.key) || $0.value.lastSeen >= cutoff }
        if store.count != before { dirty = true }
    }

    private func publish() {
        guard dirty else { return }
        devices = store
        dirty = false
    }
}

extension BluetoothScanner: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        state = central.state
        if central.state == .poweredOn {
            if wantsScan { startScanning() }
        } else {
            isScanning = false
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        let rssi = RSSI.intValue
        // 127 means "RSSI not available".
        guard rssi < 0, rssi > -120 else { return }

        let id = peripheral.identifier
        let ad = AdvertisementInfo(advertisementData)
        let now = Date()
        if store[id] != nil {
            store[id]?.record(name: peripheral.name, advertisement: ad, rssi: rssi, at: now)
        } else {
            store[id] = DiscoveredDevice(id: id, name: peripheral.name, advertisement: ad, rssi: rssi, at: now)
        }
        dirty = true
    }
}
