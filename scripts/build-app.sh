#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="release"
INSTALL_TO_APPS=false

for arg in "$@"; do
    case "${arg}" in
        release|debug)
            CONFIG="${arg}"
            ;;
        --install)
            INSTALL_TO_APPS=true
            ;;
        -h|--help)
            echo "Usage: ./scripts/build-app.sh [release|debug] [--install]"
            exit 0
            ;;
        *)
            echo "Unknown option: ${arg}" >&2
            echo "Usage: ./scripts/build-app.sh [release|debug] [--install]" >&2
            exit 1
            ;;
    esac
done

APP_NAME="NotchMonitor"
APP_BUNDLE="${ROOT_DIR}/dist/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

cd "${ROOT_DIR}"

echo "Building ${APP_NAME} (${CONFIG})..."
EXTRA_FLAGS=(${=SWIFT_BUILD_FLAGS:-})
swift build -c "${CONFIG}" "${EXTRA_FLAGS[@]}" --product "${APP_NAME}"

BIN_PATH="$(swift build -c "${CONFIG}" "${EXTRA_FLAGS[@]}" --show-bin-path)/${APP_NAME}"
if [[ ! -x "${BIN_PATH}" ]]; then
    echo "Error: executable not found at ${BIN_PATH}" >&2
    exit 1
fi

rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"
cp "${BIN_PATH}" "${MACOS_DIR}/${APP_NAME}"

echo "Generating AppIcon.icns..."
ICON_TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/notchmonitor-icon.XXXXXX")"
trap 'rm -rf "${ICON_TMP_DIR}"' EXIT
ICONSET_DIR="${ICON_TMP_DIR}/AppIcon.iconset"
swift "${ROOT_DIR}/scripts/generate-icon.swift" "${ICONSET_DIR}"
iconutil -c icns "${ICONSET_DIR}" -o "${RESOURCES_DIR}/AppIcon.icns"

cat > "${CONTENTS_DIR}/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>ja</string>
    <key>CFBundleExecutable</key>
    <string>NotchMonitor</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.notch-monitor</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>NotchMonitor</string>
    <key>CFBundleDisplayName</key>
    <string>Notch Monitor</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "Ad-hoc signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "${APP_BUNDLE}"
echo "Built ${APP_BUNDLE}"

if [[ "${INSTALL_TO_APPS}" == true ]]; then
    TARGET_APP="/Applications/${APP_NAME}.app"
    echo "Installing to ${TARGET_APP}..."
    rm -rf "${TARGET_APP}"
    cp -R "${APP_BUNDLE}" "${TARGET_APP}"
    echo "Installed ${TARGET_APP}"
    if pgrep -x "${APP_NAME}" >/dev/null 2>&1; then
        echo "Note: ${APP_NAME} is currently running. Quit the existing instance and reopen ${TARGET_APP} to apply the update."
    fi
fi
