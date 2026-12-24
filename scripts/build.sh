#!/bin/bash
# Builds dist/NotchPeek.app. Pass --install to copy it to ~/Applications and launch it.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --arch arm64
BIN="$(swift build -c release --arch arm64 --show-bin-path)/NotchPeek"
APP="dist/NotchPeek.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/NotchPeek"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>NotchPeek</string>
<key>CFBundleIdentifier</key><string>local.notchpeek</string>
<key>CFBundleName</key><string>NotchPeek</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$(cat VERSION)</string>
<key>CFBundleVersion</key><string>$(git rev-list --count HEAD)</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
# macOS remembers the Accessibility permission by certificate, so a build signed
# without one loses it on every update.
IDENTITY="NotchPeek Signing"
security find-identity -p codesigning | grep -q "\"$IDENTITY\"" || IDENTITY="-"
codesign --force --sign "$IDENTITY" "$APP"
echo "Built $APP $(cat VERSION), signed with: ${IDENTITY/#-/ad hoc}"

if [[ "${1:-}" == "--install" ]]; then
    DEST="$HOME/Applications/NotchPeek.app"
    mkdir -p "$HOME/Applications"
    pkill -x NotchPeek 2>/dev/null && sleep 0.5 || true
    rm -rf "$DEST"
    cp -R "$APP" "$DEST"
    open "$DEST"
    echo "Installed and launched $DEST"
fi
