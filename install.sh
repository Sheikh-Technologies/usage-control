#!/usr/bin/env bash
set -euo pipefail

# Usage-control — Standalone macOS builder & installer (open-source, local-first)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="UsageControlBubble.app"
OUT_APP="${SCRIPT_DIR}/bubble/${APP_NAME}"

mkdir -p "${OUT_APP}/Contents/MacOS" "${OUT_APP}/Contents/Resources"

echo "1/3 Compilation native SwiftUI..."
swiftc -O \
  -framework Cocoa \
  -framework SwiftUI \
  -framework ApplicationServices \
  "${SCRIPT_DIR}/bubble/UsageControlBubble.swift" \
  -o "${OUT_APP}/Contents/MacOS/UsageControlBubble"

echo "2/3 Empaquetage autonome (usage_control.py + icône Sheikh Technologies dans Contents/Resources/)..."
cp "${SCRIPT_DIR}/usage_control.py" "${OUT_APP}/Contents/Resources/usage_control.py"
if [ -f "${SCRIPT_DIR}/assets/AppIcon.icns" ]; then
  cp "${SCRIPT_DIR}/assets/AppIcon.icns" "${OUT_APP}/Contents/Resources/AppIcon.icns"
fi

cat > "${OUT_APP}/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>UsageControlBubble</string>
  <key>CFBundleIdentifier</key><string>dev.sheikhtechnologies.usage-control</string>
  <key>CFBundleName</key><string>Usage-control</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleVersion</key><string>4.2.0</string>
  <key>CFBundleShortVersionString</key><string>4.2.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

echo "3/3 Prêt : ${OUT_APP}"
echo "Pour installer dans /Applications : cp -R \"${OUT_APP}\" /Applications/Usage-control.app"
echo "Pour lancer maintenant : open \"${OUT_APP}\""
