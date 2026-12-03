import CoreBluetooth
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var scanner: BluetoothScanner
    @State private var selection: UUID?
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            DeviceListView(selection: $selection)
                .navigationSplitViewColumnWidth(min: 320, ideal: 380)
        } detail: {
            if let selection {
                ProximityFinderView(deviceID: selection)
                    .id(selection)
            } else {
                ContentUnavailableView(
                    "Pick a device to track",
                    systemImage: "dot.radiowaves.left.and.right",
                    description: Text("Choose a device from the list, then walk around. The signal gets stronger as you get closer.")
                )
            }
        }
        .safeAreaInset(edge: .top) {
            BluetoothStateBanner(state: scanner.state)
        }
        .onChange(of: selection) { old, new in
            if let old { scanner.unpin(old) }
            if let new { scanner.pin(new) }
        }
    }
}

struct BluetoothStateBanner: View {
    let state: CBManagerState

    var body: some View {
        if let message {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.callout.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(10)
                .background(.orange.opacity(0.9))
                .foregroundStyle(.white)
        }
    }

    private var message: String? {
        switch state {
        case .poweredOn, .unknown, .resetting: return nil
        case .poweredOff: return "Bluetooth is off. Turn it on in Control Center or Settings."
        case .unauthorized: return "Bluetooth access denied. Allow it in Settings › Privacy & Security › Bluetooth."
        case .unsupported: return "This device doesn't support Bluetooth Low Energy."
        @unknown default: return nil
        }
    }
}
