#!/usr/bin/env bash
# Checks that this Mac has everything needed to build BLE Proximity.
# Usage: bash scripts/check-setup.sh
# Pass --install to install the missing command-line pieces automatically
# (Homebrew and XcodeGen). Xcode itself must come from the App Store.

INSTALL=0
[[ "$1" == "--install" ]] && INSTALL=1
ok=0; missing=0
pass() { echo "  ✅ $1"; ok=$((ok+1)); }
fail() { echo "  ❌ $1"; echo "     → $2"; missing=$((missing+1)); }

echo "BLE Proximity setup check"
echo "-------------------------"

# 1. macOS
if [[ "$(uname)" == "Darwin" ]]; then
  ver=$(sw_vers -productVersion)
  major=${ver%%.*}
  if (( major >= 14 )); then pass "macOS $ver"
  else fail "macOS $ver (too old)" "Update to macOS 14 Sonoma or newer: Apple menu › System Settings › General › Software Update"; fi
else
  echo "  ❌ This isn't a Mac. iPad apps can only be built on macOS."; exit 1
fi

# 2. Xcode
if xcode_path=$(xcode-select -p 2>/dev/null) && [[ "$xcode_path" == *Xcode*.app* ]] && xcodebuild -version >/dev/null 2>&1; then
  xv=$(xcodebuild -version | head -1 | awk '{print $2}')
  if (( ${xv%%.*} >= 15 )); then pass "Xcode $xv ($xcode_path)"
  else fail "Xcode $xv (too old)" "Update Xcode to 15 or newer from the Mac App Store"; fi
elif [[ -d /Applications/Xcode.app ]]; then
  fail "Xcode is installed but not selected" "Run: sudo xcode-select -s /Applications/Xcode.app/Contents/Developer && sudo xcodebuild -license accept"
else
  fail "Xcode not installed" "Install 'Xcode' from the Mac App Store (free, ~10 GB), open it once, accept the license"
fi

# 3. Xcode license and first-launch components
if xcodebuild -version >/dev/null 2>&1; then
  if xcodebuild -checkFirstLaunchStatus >/dev/null 2>&1; then pass "Xcode first-launch components installed"
  else fail "Xcode first-launch setup not finished" "Run: sudo xcodebuild -runFirstLaunch"; fi
fi

# 4. iOS platform support
if xcodebuild -showsdks 2>/dev/null | grep -q iphoneos; then
  pass "iOS SDK: $(xcodebuild -showsdks | grep -o 'iphoneos[0-9.]*' | tail -1)"
elif xcodebuild -version >/dev/null 2>&1; then
  fail "iOS platform not installed" "Open Xcode › Settings › Components and download iOS"
fi

# 5. Homebrew
if command -v brew >/dev/null 2>&1; then pass "Homebrew $(brew --version | head -1 | awk '{print $2}')"
elif (( INSTALL )); then
  echo "  ⏳ Installing Homebrew…"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv)"
  command -v brew >/dev/null && pass "Homebrew installed" || fail "Homebrew install failed" "See https://brew.sh"
else
  fail "Homebrew not installed" "Run this script with --install, or see https://brew.sh"
fi

# 6. XcodeGen
if command -v xcodegen >/dev/null 2>&1; then pass "XcodeGen $(xcodegen --version 2>/dev/null | awk '{print $NF}')"
elif (( INSTALL )) && command -v brew >/dev/null 2>&1; then
  echo "  ⏳ Installing XcodeGen…"
  brew install xcodegen && pass "XcodeGen installed" || fail "XcodeGen install failed" "Run: brew install xcodegen"
else
  fail "XcodeGen not installed" "Run: brew install xcodegen   (or run this script with --install)"
fi

# 7. Git (optional, for cloning from GitHub)
if git --version >/dev/null 2>&1; then pass "Git $(git --version | awk '{print $3}')"
else fail "Git not available" "Installed with Xcode; open Xcode once, or run: xcode-select --install"; fi

# 8. Signing identity / Apple ID (informational)
if security find-identity -v -p codesigning 2>/dev/null | grep -q "Apple Development"; then
  pass "Apple Development signing certificate found"
else
  echo "  ℹ️  No signing certificate yet. That's normal: Xcode creates one when you"
  echo "     add your Apple ID (Xcode › Settings › Accounts) and pick your Team."
fi

# 9. Connected iPad (informational)
if command -v xcrun >/dev/null 2>&1 && xcrun devicectl list devices 2>/dev/null | grep -qi ipad; then
  pass "iPad connected: $(xcrun devicectl list devices 2>/dev/null | grep -i ipad | head -1 | awk '{$1=$1};1')"
else
  echo "  ℹ️  No iPad detected. Plug it in with a cable, unlock it, and tap 'Trust'."
fi

echo "-------------------------"
if (( missing == 0 )); then
  echo "All required tools present. Next: run 'xcodegen' in the project folder."
else
  echo "$missing item(s) need attention (see → lines above)."
  exit 1
fi
