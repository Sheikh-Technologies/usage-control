#!/usr/bin/env bash
set -euo pipefail

# Usage-control — Standalone macOS builder & installer (open-source, local-first)
# Options:
#   --install    Copy compiled app to /Applications/Usage-control.app
#   --autostart  Install and enable a macOS LaunchAgent (RunAtLoad + KeepAlive)
#   --launch     Open the app immediately after build/install

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="UsageControlBubble.app"
OUT_APP="${SCRIPT_DIR}/bubble/${APP_NAME}"
INSTALL_APP="/Applications/Usage-control.app"
LAUNCH_AGENT_LABEL="dev.sheikhtechnologies.usage-control"
LAUNCH_AGENT_PLIST="${HOME}/Library/LaunchAgents/${LAUNCH_AGENT_LABEL}.plist"

DO_INSTALL=false
DO_AUTOSTART=false
DO_LAUNCH=false

for arg in "$@"; do
  case "$arg" in
    --install) DO_INSTALL=true ;;
    --autostart) DO_AUTOSTART=true; DO_INSTALL=true ;;
    --launch) DO_LAUNCH=true ;;
    *) echo "Option inconnue : $arg (supportées : --install, --autostart, --launch)" >&2; exit 2 ;;
  esac
done

mkdir -p "${OUT_APP}/Contents/MacOS" "${OUT_APP}/Contents/Resources"

echo "1/3 Compilation native SwiftUI..."
swiftc -O \
  -framework Cocoa \
  -framework SwiftUI \
  -framework ApplicationServices \
  "${SCRIPT_DIR}/bubble/UsageControlBubble.swift" \
  -o "${OUT_APP}/Contents/MacOS/UsageControlBubble"

echo "2/3 Empaquetage autonome (usage_control.py + logo Sheikh Technologies dans Contents/Resources/)..."
cp "${SCRIPT_DIR}/usage_control.py" "${OUT_APP}/Contents/Resources/usage_control.py"
if [ -f "${SCRIPT_DIR}/assets/AppIcon.icns" ]; then
  cp "${SCRIPT_DIR}/assets/AppIcon.icns" "${OUT_APP}/Contents/Resources/AppIcon.icns"
fi
if [ -f "${SCRIPT_DIR}/assets/MenuBarIcon@2x.png" ]; then
  cp "${SCRIPT_DIR}/assets/MenuBarIcon@2x.png" "${OUT_APP}/Contents/Resources/MenuBarIcon@2x.png"
fi
if [ -d "${SCRIPT_DIR}/skills" ]; then
  mkdir -p "${OUT_APP}/Contents/Resources/skills"
  cp "${SCRIPT_DIR}/skills/"*.md "${OUT_APP}/Contents/Resources/skills/"
fi
if [ -d "${SCRIPT_DIR}/assets/providers" ]; then
  mkdir -p "${OUT_APP}/Contents/Resources/providers"
  cp "${SCRIPT_DIR}/assets/providers/"*.png "${OUT_APP}/Contents/Resources/providers/"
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
  <key>CFBundleVersion</key><string>4.5.0</string>
  <key>CFBundleShortVersionString</key><string>4.5.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

echo "3/3 Prêt : ${OUT_APP}"

if [ "${DO_INSTALL}" = true ]; then
  launchctl bootout "gui/$(id -u)/${LAUNCH_AGENT_LABEL}" 2>/dev/null || true
  pkill -x UsageControlBubble 2>/dev/null || true
  sleep 0.3
  rm -rf "${INSTALL_APP}"
  ditto "${OUT_APP}" "${INSTALL_APP}"
  codesign --force --deep --sign - --identifier dev.sheikhtechnologies.usage-control "${INSTALL_APP}" 2>/dev/null || true
  xattr -dr com.apple.quarantine "${INSTALL_APP}" 2>/dev/null || true
  echo "Installé dans : ${INSTALL_APP}"
fi

if [ "${DO_AUTOSTART}" = true ]; then
  mkdir -p "${HOME}/Library/LaunchAgents"
  cat > "${LAUNCH_AGENT_PLIST}" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LAUNCH_AGENT_LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>${INSTALL_APP}/Contents/MacOS/UsageControlBubble</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>ProcessType</key>
  <string>Interactive</string>
</dict>
</plist>
PLIST
  chmod 644 "${LAUNCH_AGENT_PLIST}"
  launchctl bootout "gui/$(id -u)/${LAUNCH_AGENT_LABEL}" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "${LAUNCH_AGENT_PLIST}"
  echo "Démarrage automatique activé : ${LAUNCH_AGENT_PLIST}"
elif [ "${DO_LAUNCH}" = true ]; then
  if [ "${DO_INSTALL}" = true ]; then
    open "${INSTALL_APP}"
  else
    open "${OUT_APP}"
  fi
else
  echo "Pour installer dans /Applications + démarrage auto : ./install.sh --autostart"
  echo "Pour lancer maintenant : open \"${OUT_APP}\""
fi
