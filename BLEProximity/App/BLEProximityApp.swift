import SwiftUI

@main
struct BLEProximityApp: App {
    @StateObject private var scanner = BluetoothScanner()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(scanner)
                .onAppear { scanner.startScanning() }
        }
        .onChange(of: scenePhase) { _, phase in
            // Duplicate-advertisement scanning only works in the foreground.
            switch phase {
            case .active: scanner.startScanning()
            case .background: scanner.stopScanning()
            default: break
            }
        }
    }
}
