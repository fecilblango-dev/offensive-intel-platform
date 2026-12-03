import SwiftUI

struct DeviceListView: View {
    @EnvironmentObject private var scanner: BluetoothScanner
    @Binding var selection: UUID?

    @State private var searchText = ""
    @State private var namedOnly = false
    @State private var minimumRSSI: Double = -100

    private var visibleDevices: [DiscoveredDevice] {
        scanner.devices.values
            .filter { !namedOnly || $0.hasName }
            .filter { $0.filteredRSSI >= minimumRSSI || $0.id == selection }
            .filter {
                searchText.isEmpty
                    || $0.displayName.localizedCaseInsensitiveContains(searchText)
                    || ($0.advertisement.companyName ?? "").localizedCaseInsensitiveContains(searchText)
            }
            .sorted { $0.filteredRSSI > $1.filteredRSSI }
    }

    var body: some View {
        List(selection: $selection) {
            Section {
                Toggle("Named devices only", isOn: $namedOnly)
                VStack(alignment: .leading) {
                    Text("Minimum signal: \(Int(minimumRSSI)) dBm")
                        .font(.subheadline)
                    Slider(value: $minimumRSSI, in: -100...(-40), step: 5)
                }
            }

            Section("\(visibleDevices.count) nearby") {
                ForEach(visibleDevices) { device in
                    DeviceRow(device: device)
                        .tag(device.id)
                }
            }
        }
        .searchable(text: $searchText, prompt: "Name or manufacturer")
        .navigationTitle("Nearby")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    scanner.clearUnpinned()
                } label: {
                    Label("Clear", systemImage: "trash")
                }
                Button {
                    scanner.isScanning ? scanner.stopScanning() : scanner.startScanning()
                } label: {
                    Label(scanner.isScanning ? "Pause" : "Scan",
                          systemImage: scanner.isScanning ? "pause.circle" : "play.circle")
                }
            }
        }
    }
}

struct DeviceRow: View {
    let device: DiscoveredDevice

    var body: some View {
        HStack(spacing: 12) {
            SignalBars(strength: device.strength)
                .frame(width: 28, height: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(device.displayName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if let company = device.advertisement.companyName {
                        Text(company)
                    }
                    Text(String(format: "≈ %.1f m", device.estimatedDistance))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(Int(device.filteredRSSI.rounded())) dBm")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct SignalBars: View {
    let strength: Double

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<4) { i in
                    let threshold = Double(i) / 4
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(strength > threshold ? Color.signal(strength) : Color.secondary.opacity(0.25))
                        .frame(height: geo.size.height * CGFloat(i + 1) / 4)
                }
            }
        }
    }
}

extension Color {
    /// Blue (cold / far) → red (hot / close).
    static func signal(_ strength: Double) -> Color {
        let s = min(max(strength, 0), 1)
        return Color(hue: 0.62 * (1 - s), saturation: 0.85, brightness: 0.95)
    }
}
