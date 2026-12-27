#!/usr/bin/env bash
set -euo pipefail

# Package portable Windows 10/11 ZIP + SHA-256 checksum
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${1:-4.4.1}"
DIST_DIR="${SCRIPT_DIR}/dist"
STAGE_DIR="$(mktemp -d)"
ZIP_PATH="${DIST_DIR}/UsageControl-v${VERSION}-windows.zip"

trap 'rm -rf "${STAGE_DIR}"' EXIT

mkdir -p "${DIST_DIR}" "${STAGE_DIR}/Usage-control"

for f in usage_control.py install-windows.ps1 Usage-control.cmd index.html app.css app.js README.md LICENSE; do
  if [ -f "${SCRIPT_DIR}/${f}" ]; then
    cp "${SCRIPT_DIR}/${f}" "${STAGE_DIR}/Usage-control/${f}"
  fi
done
cp -R "${SCRIPT_DIR}/assets" "${STAGE_DIR}/Usage-control/assets"

rm -f "${ZIP_PATH}"
(cd "${STAGE_DIR}" && zip -qr "${ZIP_PATH}" "Usage-control")

SHA256="$(shasum -a 256 "${ZIP_PATH}" | awk '{print $1}')"
echo "${SHA256}  $(basename "${ZIP_PATH}")" > "${ZIP_PATH}.sha256"
echo "ZIP: ${ZIP_PATH}"
echo "SHA256: ${SHA256}"
