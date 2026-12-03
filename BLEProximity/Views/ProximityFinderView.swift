import Charts
import UIKit
import SwiftUI

struct ProximityFinderView: View {
    @EnvironmentObject private var scanner: BluetoothScanner
    @StateObject private var clicker = ProximityClicker()
    let deviceID: UUID

    private var device: DiscoveredDevice? { scanner.devices[deviceID] }

    var body: some View {
        Group {
            if let device {
                TimelineView(.periodic(from: .now, by: 0.5)) { context in
                    content(for: device, now: context.date)
                }
            } else {
                ContentUnavailableView("Device lost",
                                       systemImage: "antenna.radiowaves.left.and.right.slash",
                                       description: Text("It hasn't advertised recently. Keep moving around, or pick another device."))
            }
        }
        .navigationTitle(device?.displayName ?? "Finder")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Toggle(isOn: $clicker.isEnabled) {
                    Label("Sound", systemImage: clicker.isEnabled ? "speaker.wave.3.fill" : "speaker.slash")
                }
                .toggleStyle(.button)
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            clicker.isEnabled = false
        }
        .onChange(of: device?.filteredRSSI) { _, _ in
            clicker.strength = isStale(device, now: Date()) ? 0 : (device?.strength ?? 0)
        }
    }

    private func isStale(_ device: DiscoveredDevice?, now: Date) -> Bool {
        guard let device else { return true }
        return now.timeIntervalSince(device.lastSeen) > 5
    }

    @ViewBuilder
    private func content(for device: DiscoveredDevice, now: Date) -> some View {
        let stale = isStale(device, now: now)
        let trend = stale ? SignalTrend.unknown : device.trend(now: now)

        ScrollView {
            VStack(spacing: 28) {
                ProximityGauge(strength: stale ? 0 : device.strength,
                               rssi: device.filteredRSSI,
                               stale: stale)
                    .frame(maxWidth: 420, maxHeight: 420)
                    .padding(.top)

                HStack(spacing: 16) {
                    StatTile(title: "Estimated distance",
                             value: String(format: "%.1f m", device.estimatedDistance),
                             subtitle: device.zone.rawValue)
                    StatTile(title: "Trend",
                             value: trend.label,
                             systemImage: trend.symbol,
                             tint: trend == .warmer ? .red : trend == .colder ? .blue : .secondary)
                    StatTile(title: "Last heard",
                             value: lastHeard(device, now: now),
                             subtitle: stale ? "Signal lost" : "Live",
                             tint: stale ? .orange : .green)
                }

                SignalHistoryChart(samples: device.samples, now: now)
                    .frame(height: 220)

                CalibrationCard(device: device)

                DeviceDetails(device: device)
            }
            .padding()
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
    }

    private func lastHeard(_ device: DiscoveredDevice, now: Date) -> String {
        let s = max(0, now.timeIntervalSince(device.lastSeen))
        return s < 1 ? "Just now" : String(format: "%.0f s ago", s)
    }
}

// MARK: - Gauge

struct ProximityGauge: View {
    let strength: Double
    let rssi: Double
    let stale: Bool

    var body: some View {
        ZStack {
            ForEach(1...4, id: \.self) { ring in
                Circle()
                    .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
                    .scaleEffect(CGFloat(ring) / 4)
            }
            Circle()
                .fill(
                    RadialGradient(colors: [Color.signal(strength), Color.signal(strength).opacity(0.15)],
                                   center: .center, startRadius: 0, endRadius: 220)
                )
                .scaleEffect(0.15 + 0.85 * strength)
                .animation(.easeOut(duration: 0.35), value: strength)
            VStack(spacing: 4) {
                Text(stale ? "--" : "\(Int(rssi.rounded()))")
                    .font(.system(size: 72, weight: .bold, design: .rounded).monospacedDigit())
                Text("dBm")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Text(stale ? "Waiting for signal" : "\(Int(strength * 100))% strength")
                    .font(.headline)
                    .padding(.top, 4)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .combine)
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var subtitle: String? = nil
    var systemImage: String? = nil
    var tint: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage).foregroundStyle(tint) }
                Text(value).font(.title3.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            if let subtitle {
                Text(subtitle).font(.caption).foregroundStyle(tint == .primary ? .secondary : tint)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Chart

struct SignalHistoryChart: View {
    let samples: [SignalSample]
    let now: Date
    var window: TimeInterval = 60

    var body: some View {
        let start = now.addingTimeInterval(-window)
        let recent = samples.filter { $0.time >= start }

        VStack(alignment: .leading) {
            Text("Last \(Int(window)) seconds").font(.headline)
            Chart {
                ForEach(recent, id: \.time) { s in
                    PointMark(x: .value("Time", s.time), y: .value("Raw", s.raw))
                        .symbolSize(8)
                        .foregroundStyle(.gray.opacity(0.4))
                }
                ForEach(recent, id: \.time) { s in
                    LineMark(x: .value("Time", s.time), y: .value("Smoothed", s.filtered))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(.tint)
                        .lineStyle(StrokeStyle(lineWidth: 3))
                }
            }
            .chartXScale(domain: start...now)
            .chartYScale(domain: -105...(-25))
            .chartYAxisLabel("dBm")
        }
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Calibration & details

struct CalibrationCard: View {
    @EnvironmentObject private var scanner: BluetoothScanner
    let device: DiscoveredDevice

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Distance calibration").font(.headline)
            Text("Distance is an estimate. For a better one, hold the iPad 1 m (about 3 ft) from the device, wait a few seconds for the reading to settle, then tap Calibrate.")
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack {
                Button("Calibrate at 1 m") { scanner.calibrate(device.id) }
                    .buttonStyle(.borderedProminent)
                if device.calibratedMeasuredPower != nil {
                    Button("Reset", role: .destructive) { scanner.resetCalibration(device.id) }
                        .buttonStyle(.bordered)
                }
                Spacer()
                Text(String(format: "Reference: %.0f dBm @ 1 m", device.measuredPower))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct DeviceDetails: View {
    let device: DiscoveredDevice

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Advertisement").font(.headline)
            row("Identifier", device.id.uuidString)
            row("Manufacturer", device.advertisement.companyName
                ?? device.advertisement.companyID.map { String(format: "0x%04X", $0) } ?? "–")
            row("TX power", device.advertisement.txPowerLevel.map { "\($0) dBm" } ?? "Not advertised")
            row("Connectable", device.advertisement.isConnectable.map { $0 ? "Yes" : "No" } ?? "–")
            row("Services", device.advertisement.serviceUUIDs.isEmpty
                ? "–" : device.advertisement.serviceUUIDs.map(\.uuidString).joined(separator: ", "))
            row("First seen", device.firstSeen.formatted(date: .omitted, time: .standard))
            Text("The identifier is assigned by iOS for this app only. Many phones also rotate their Bluetooth address every few minutes, so the same phone can reappear as a new entry.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14))
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(.secondary).frame(width: 120, alignment: .leading)
            Text(value).textSelection(.enabled).font(.callout.monospaced())
        }
        .font(.callout)
    }
}
