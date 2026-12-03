#!/usr/bin/env bash
# Does "Step 7.2" (choose your signing Team) without clicking through Xcode.
# Prerequisite: add your Apple ID in Xcode › Settings › Accounts first.
# Usage: bash scripts/configure-signing.sh [TEAM_ID]
set -e
cd "$(dirname "$0")/.."

TEAM="$1"
if [[ -z "$TEAM" ]]; then
  for key in IDEProvisioningTeamByIdentifier IDEProvisioningTeams; do
    TEAM=$(defaults read com.apple.dt.Xcode "$key" 2>/dev/null \
           | grep -o 'teamID = "\{0,1\}[A-Z0-9]\{10\}' | head -1 | grep -o '[A-Z0-9]\{10\}$' || true)
    [[ -n "$TEAM" ]] && break
  done
fi

if [[ -z "$TEAM" ]]; then
  echo "❌ No signing team found."
  echo "   1. Open Xcode › Settings… › Accounts, click +, choose Apple Account, sign in."
  echo "   2. Run this script again."
  exit 1
fi

USERPART=$(whoami | tr -cd 'a-zA-Z0-9' | tr 'A-Z' 'a-z')
BUNDLE="com.${USERPART:-me}.bleproximity"

# Remove any previous team line, then add the team under CODE_SIGN_STYLE.
perl -0pi -e 's/\n    DEVELOPMENT_TEAM: \S+//g; s/(\n    CODE_SIGN_STYLE: Automatic)/$1\n    DEVELOPMENT_TEAM: '"$TEAM"'/' project.yml
perl -pi -e 's/PRODUCT_BUNDLE_IDENTIFIER: com\.[A-Za-z0-9.-]+\.bleproximity/PRODUCT_BUNDLE_IDENTIFIER: '"$BUNDLE"'/' project.yml

echo "✅ Team:      $TEAM"
echo "✅ Bundle ID: $BUNDLE"

if pgrep -x Xcode >/dev/null; then
  echo "Closing Xcode so the project can be regenerated…"
  osascript -e 'tell application "Xcode" to quit' || true
  sleep 3
fi

xcodegen
open BLEProximity.xcodeproj
echo "✅ Signing configured. In Xcode, pick your iPad at the top and press ▶."
