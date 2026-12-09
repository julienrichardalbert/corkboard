#!/bin/bash
# Builds Corkboard.app with Apple's Command Line Tools (no Xcode needed).
#   ./build.sh            build and open the app
#   ./build.sh install    build and copy it into /Applications
set -euo pipefail
cd "$(dirname "$0")"

if ! xcode-select -p >/dev/null 2>&1; then
    echo "Apple's Command Line Tools aren't installed yet."
    echo "A window will pop up to install them; when it finishes, run ./build.sh again."
    xcode-select --install || true
    exit 1
fi

APP="build/Corkboard.app"
ARCH="$(uname -m)"
SDK="$(xcrun --sdk macosx --show-sdk-path)"

echo "Building Corkboard for $ARCH..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

xcrun swiftc -O -parse-as-library \
    -target "$ARCH-apple-macos14.0" \
    -sdk "$SDK" \
    Corkboard/*.swift \
    -o "$APP/Contents/MacOS/Corkboard"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Corkboard</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>com.jra.Corkboard</string>
    <key>CFBundleName</key><string>Corkboard</string>
    <key>CFBundleDisplayName</key><string>Corkboard</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

cp Icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
touch "$APP"   # nudge Finder/Dock to pick up a changed icon

/usr/bin/codesign --force --sign - "$APP" >/dev/null
echo "Built $APP"

if [[ "${1:-}" == "install" ]]; then
    rm -rf /Applications/Corkboard.app
    cp -R "$APP" /Applications/
    echo "Installed to /Applications/Corkboard.app"
    open /Applications/Corkboard.app
else
    open "$APP"
fi
