#!/usr/bin/env bash
set -euo pipefail

# Build Usage-control.app and package a clean macOS .dmg + SHA-256 checksum
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${1:-4.2.0}"
DIST_DIR="${SCRIPT_DIR}/dist"
STAGE_DIR="$(mktemp -d)"
DMG_PATH="${DIST_DIR}/UsageControl-v${VERSION}-macos.dmg"

trap 'rm -rf "${STAGE_DIR}"' EXIT

mkdir -p "${DIST_DIR}"

echo "1/3 Compilation de UsageControlBubble.app (v${VERSION})..."
"${SCRIPT_DIR}/install.sh"

echo "2/3 Préparation de l'image disque..."
cp -R "${SCRIPT_DIR}/bubble/UsageControlBubble.app" "${STAGE_DIR}/Usage-control.app"
ln -s /Applications "${STAGE_DIR}/Applications"

rm -f "${DMG_PATH}"
hdiutil create \
  -volname "Usage-control v${VERSION}" \
  -srcfolder "${STAGE_DIR}" \
  -ov -format UDZO \
  "${DMG_PATH}" >/dev/null

echo "3/3 Empreinte SHA-256 :"
SHA256="$(shasum -a 256 "${DMG_PATH}" | awk '{print $1}')"
echo "${SHA256}  $(basename "${DMG_PATH}")" > "${DMG_PATH}.sha256"
echo "DMG: ${DMG_PATH}"
echo "SHA256: ${SHA256}"
