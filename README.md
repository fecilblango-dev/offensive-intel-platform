# BLE Proximity: an iPad Bluetooth "hot/cold" finder

A SwiftUI app for iPad (it also runs on iPhone) that scans for nearby
**Bluetooth Low Energy** devices and helps you walk toward one by watching
signal strength (RSSI). It's useful for finding your own misplaced phone,
earbuds, watch, tracker tag or BLE beacon.

## Features

- **Live scanner:** every nearby advertising BLE device, sorted by signal
  strength. You can search, hide unnamed devices and set a minimum signal.
- **Finder mode:** pick a device to get:
  - a large gauge that grows and shifts from blue (cold) to red (hot)
  - smoothed RSSI (a Kalman filter removes the ±10 dB jitter of raw readings)
  - an estimated distance and zone (Right here / Near / In the area / Far away)
  - a **warmer / colder** trend from the last 3 s of signal
  - **Geiger-counter clicks** that speed up as you get closer, so you don't
    need to watch the screen
  - a 60-second chart of raw and smoothed signal
  - **1 m calibration** for a better distance estimate on a specific device
- The screen stays awake while you're tracking.
- Passive only: the app listens to advertisements and never connects to or
  writes to other devices.

## Building

**New to this? Follow [SETUP.md](SETUP.md) for full step-by-step instructions and a tool checker (`scripts/check-setup.sh`).**

You need a Mac with **Xcode 15+** and a **real iPad**. The simulator has no
Bluetooth.

```bash
brew install xcodegen      # one-time
xcodegen                   # generates BLEProximity.xcodeproj from project.yml
open BLEProximity.xcodeproj
```

In Xcode, select the `BLEProximity` target, then go to **Signing &
Capabilities** and choose your Team (a free Apple ID works for running on your
own iPad). You can change the bundle ID from `com.example.bleproximity` if you
need to. Plug in the iPad and press **Run**. Allow Bluetooth access when
prompted.

Run the unit tests (the filter, distance, trend and parsing logic) with **⌘U**.

## Using it

1. Open the app. Nearby devices appear in the sidebar, strongest first.
2. Tap the device you want to find. If you don't know which one it is, turn the
   target's Bluetooth off and on and watch which entry disappears and comes
   back, or bring it close and see which one jumps to the top.
3. Turn on the **speaker** button and walk. More clicks and a redder gauge mean
   warmer.
4. Rotate slowly in place to find the direction: your body blocks the signal,
   so the reading drops when you're facing away from the target.

## What to expect (iOS Bluetooth limits)

- **BLE only.** iOS apps can't see Classic Bluetooth (BR/EDR), and they can't
  read Wi-Fi signals of other devices.
- **Distance is approximate.** RSSI depends on walls, bodies, phone cases and
  antenna orientation. Treat the meters figure as a rough guide; the trend and
  the strength are what you steer by. Expect about ±1 m up close and much worse
  far away.
- **Phones are harder targets than accessories.** Earbuds, watches, fitness
  bands, tags and beacons advertise steadily. Phones advertise intermittently
  (iPhones mostly as unnamed "Apple device" entries), and both iOS and Android
  **rotate their Bluetooth address** every few minutes, so a phone can
  reappear as a new entry. If the tracked device shows "Signal lost", look in
  the list for a new entry with a strong signal.
- **The identifier is per-app.** CoreBluetooth gives each device a random UUID
  that's only meaningful inside this app on this iPad. It is not the device's
  MAC address.
- **Foreground only.** Continuous RSSI updates only arrive while the app is
  open. Scanning pauses in the background.
- For your **own Apple devices**, Apple's *Find My* app (Precision Finding) is
  more accurate. Use this app for everything else that speaks BLE.

## Responsible use

Use this to find devices you own or are authorized to locate. Using it to
track or locate other people without their consent may be illegal where you
live (stalking and surveillance laws), and Apple's App Store rules forbid apps
built for covert tracking.

## Project layout

```
project.yml                      XcodeGen spec (iOS 17+, iPad + iPhone)
BLEProximity/
  App/BLEProximityApp.swift      entry point, pause scanning in background
  Bluetooth/BluetoothScanner.swift   CoreBluetooth central, throttled publishing
  Bluetooth/DiscoveredDevice.swift   per-device state, ad parsing, calibration
  Proximity/ProximityMath.swift  Kalman filter, path-loss distance, trend
  Audio/ProximityClicker.swift   Geiger-style audio feedback
  Views/                         SwiftUI split view, list, finder screen
BLEProximityTests/               XCTest unit tests for the math and parsing
```

### Tuning

- `RSSIKalmanFilter.processNoise` / `measurementNoise`: raise `processNoise`
  for a faster but jumpier response.
- `DistanceEstimator.defaultPathLossExponent`: use 2.0 outdoors and 2.5–3.5
  indoors.
- `ProximityMath.strength(rssi:)`: the RSSI range that maps to the 0–100%
  gauge.
