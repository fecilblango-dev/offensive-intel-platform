# Step-by-step setup: BLE Proximity on your iPad

**Network:** nothing to set up. The app has no server, cloud account, router
settings or Wi-Fi requirement. The iPad's own Bluetooth radio listens directly
to nearby devices. You only need internet on the Mac to download the tools
once (Xcode, Homebrew and XcodeGen).

## What you need

| Item | Requirement | Cost |
|---|---|---|
| Mac | macOS 14 Sonoma or newer, about 15 GB free | – |
| Xcode | 15 or newer (Mac App Store) | Free |
| Homebrew + XcodeGen | command-line helpers | Free |
| iPad | iPadOS 17 or newer, Bluetooth on | – |
| Cable | USB-C or Lightning to connect the iPad to the Mac | – |
| Apple ID | your normal one works | Free (see the note on 7-day expiry in Step 7) |

---

## Step 1: Get the project onto your Mac

Choose **one** of these:

- **Zip:** download `BLEProximity.zip` from this chat, double-click it, and
  move the `BLEProximity` folder somewhere easy such as `~/Developer/`.
- **GitHub** (once the branch has been pushed):
  ```bash
  mkdir -p ~/Developer && cd ~/Developer
  git clone -b claude/ipad-bluetooth-tracking-8l14fu https://github.com/fecilblango-dev/offensive-intel-platform.git BLEProximity
  ```

## Step 2: Check which tools you already have

Open **Terminal** (⌘Space, type "Terminal") and run:

```bash
cd ~/Developer/BLEProximity
bash scripts/check-setup.sh
```

Each line shows ✅ or ❌. For each ❌ the script prints the fix. Steps 3 and 4
below are the most common fixes.

## Step 3: Install Xcode (if ❌)

1. Open the **App Store** on the Mac, search for **Xcode** and install it. It's
   large, so allow 30–60 minutes.
2. Open Xcode once, accept the license and let it install components. When
   asked which platforms to install, tick **iOS**.
3. Back in Terminal, run:
   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -license accept
   sudo xcodebuild -runFirstLaunch
   ```

## Step 4: Install Homebrew and XcodeGen (if ❌)

The script can install both for you:

```bash
bash scripts/check-setup.sh --install
```

Or install them by hand. The Homebrew installer is from https://brew.sh and
asks for your Mac password. Afterwards, follow the "Next steps" it prints to
add `brew` to your PATH.

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew install xcodegen
```

Run `bash scripts/check-setup.sh` again until everything required is ✅.

## Step 5: Generate and open the Xcode project

```bash
cd ~/Developer/BLEProximity
xcodegen
open BLEProximity.xcodeproj
```

## Step 6: Prepare the iPad

1. Plug the iPad into the Mac and unlock it. Tap **Trust** and enter the iPad
   passcode.
2. Turn on **Developer Mode**: Settings › Privacy & Security › Developer Mode
   › On. The iPad restarts; confirm when it asks. If you don't see the option
   yet, finish Step 7 first, because it appears after Xcode has tried to
   install an app once.
3. Make sure Bluetooth is on (Settings › Bluetooth).

## Step 7: Sign and run

1. In Xcode, open **Xcode › Settings › Accounts**, click **+**, choose
   **Apple ID** and sign in.
2. In the left sidebar, click the blue **BLEProximity** project, then select
   the **BLEProximity** target and the **Signing & Capabilities** tab.
3. Tick **Automatically manage signing** and choose your name under **Team**.
4. If Xcode says the bundle identifier is unavailable, change
   `com.example.bleproximity` to something unique, for example
   `com.yourname.bleproximity`.
5. At the top of the window, pick your **iPad** from the device menu next to
   the ▶ button (not a simulator, which has no Bluetooth).
6. Press **▶ Run** (⌘R).
7. The first time, the iPad may refuse to open the app as an "Untrusted
   Developer". Go to Settings › General › VPN & Device Management, tap your
   Apple ID and tap **Trust**. Then press ▶ again.
8. When the app asks for Bluetooth access, tap **Allow**.

> **Free Apple ID note:** apps signed with a free account stop opening after
> **7 days**. Plug in and press ▶ again to renew. A paid Apple Developer
> account ($99/yr) extends this to a year.

If the build fails here, copy the red error text from Xcode's Issue navigator
(⌘5) and send it to me. I'll fix it.

## Step 8: Test it

1. The **Nearby** list should fill within a few seconds.
2. Easy first target: put on Bluetooth earbuds or a watch, or open a BLE
   beacon app on another phone. Tap it in the list.
3. Tap the **speaker** button and walk away and back. The clicks should slow
   down and speed up, and the gauge should go from blue to red.
4. Optional: hold the iPad 1 m from the target, wait 5 s and tap **Calibrate
   at 1 m** for better distance estimates.
5. Optional: run the unit tests in Xcode with **⌘U**.

## Troubleshooting

| Symptom | Fix |
|---|---|
| Orange "Bluetooth access denied" banner | iPad Settings › Privacy & Security › Bluetooth › BLE Proximity › On |
| List stays empty | Bluetooth on? Not in Airplane Mode? Pull down Control Center and check |
| iPad not in Xcode's device menu | Unlock it, re-plug the cable, tap Trust; Xcode › Window › Devices and Simulators shows its status |
| "Developer Mode disabled" | Step 6.2 |
| `xcodegen: command not found` | Step 4. If Homebrew just installed, open a new Terminal window |
| Target phone keeps disappearing | Phones change their Bluetooth address every few minutes; pick the new strong entry |
