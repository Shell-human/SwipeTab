#!/bin/bash
set -euo pipefail

echo "=== Starting Build for SwipeTab ==="

DEPLOYMENT_TARGET="${DEPLOYMENT_TARGET:-14.0}"

# 1. Clean and create build directory structure
rm -rf build
mkdir -p build/SwipeTab.app/Contents/MacOS
mkdir -p build/SwipeTab.app/Contents/Resources

# 2. Compile the Swift files (Apple Silicon arm64, Swift 6, Release optimized)
echo "Compiling Swift source files for arm64 (deployment target: macOS ${DEPLOYMENT_TARGET})..."
swiftc \
    -O \
    -whole-module-optimization \
    -swift-version 6 \
    -warnings-as-errors \
    -Xlinker -dead_strip \
    -target "arm64-apple-macosx${DEPLOYMENT_TARGET}" \
    -o build/SwipeTab.app/Contents/MacOS/SwipeTab \
    SwipeTab/AboutView.swift \
    SwipeTab/SwipeManager.swift \
    SwipeTab/SwipeTabApp.swift

# Strip unneeded local symbols to minimize binary footprint
strip -x build/SwipeTab.app/Contents/MacOS/SwipeTab

# 3. Copy resources (PNG assets mapped to standard macOS bundle naming)
echo "Copying asset resources..."
cp SwipeTab/Assets.xcassets/StatusIcon.imageset/StatusIcon_22x22.png build/SwipeTab.app/Contents/Resources/StatusIcon.png
cp SwipeTab/Assets.xcassets/StatusIcon.imageset/StatusIcon_44x44.png build/SwipeTab.app/Contents/Resources/StatusIcon@2x.png

cp SwipeTab/Assets.xcassets/StatusIcon-Warning.imageset/StatusIcon-Warning_22x22.png build/SwipeTab.app/Contents/Resources/StatusIcon-Warning.png
cp SwipeTab/Assets.xcassets/StatusIcon-Warning.imageset/StatusIcon-Warning_44x44.png build/SwipeTab.app/Contents/Resources/StatusIcon-Warning@2x.png

echo "Copying localization resources..."
mkdir -p build/SwipeTab.app/Contents/Resources/en.lproj
cp SwipeTab/en.lproj/Localizable.strings build/SwipeTab.app/Contents/Resources/en.lproj/

mkdir -p build/SwipeTab.app/Contents/Resources/zh-Hans.lproj
cp SwipeTab/zh-Hans.lproj/Localizable.strings build/SwipeTab.app/Contents/Resources/zh-Hans.lproj/

# 4. Generate AppIcon.icns
echo "Generating AppIcon.icns..."
mkdir -p build/AppIcon.iconset
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_16x16.png build/AppIcon.iconset/icon_16x16.png
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_32x32.png build/AppIcon.iconset/icon_16x16@2x.png
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_32x32.png build/AppIcon.iconset/icon_32x32.png
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_64x64.png build/AppIcon.iconset/icon_32x32@2x.png
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_128x128.png build/AppIcon.iconset/icon_128x128.png
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_256x256.png build/AppIcon.iconset/icon_128x128@2x.png
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_256x256.png build/AppIcon.iconset/icon_256x256.png
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_512x512.png build/AppIcon.iconset/icon_256x256@2x.png
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_512x512.png build/AppIcon.iconset/icon_512x512.png
cp SwipeTab/Assets.xcassets/AppIcon.appiconset/AppIcon_1024x1024.png build/AppIcon.iconset/icon_512x512@2x.png

iconutil -c icns build/AppIcon.iconset -o build/SwipeTab.app/Contents/Resources/AppIcon.icns
rm -rf build/AppIcon.iconset

# 5. Create Info.plist
echo "Writing Info.plist..."
cat << EOF > build/SwipeTab.app/Contents/Info.plist
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleDisplayName</key>
	<string>SwipeTab</string>
	<key>CFBundleExecutable</key>
	<string>SwipeTab</string>
	<key>CFBundleIdentifier</key>
	<string>shellhuman.SwipeTab</string>
	<key>CFBundleName</key>
	<string>SwipeTab</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>2.1</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>LSMinimumSystemVersion</key>
	<string>${DEPLOYMENT_TARGET}</string>
	<key>LSUIElement</key>
	<true/>
	<key>LSApplicationCategoryType</key>
	<string>public.app-category.productivity</string>
	<key>NSHumanReadableCopyright</key>
	<string>Copyright © 2020 ris58h, 2026 Shell-human. All rights reserved.</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon.icns</string>
</dict>
</plist>
EOF

# 6. Strip extended attributes (e.g. cloud-storage/Finder detritus) and codesign the App Bundle
echo "Signing the App Bundle..."
xattr -cr build/SwipeTab.app
if [ -n "${DEVELOPER_ID:-}" ]; then
    echo "Using Developer ID: $DEVELOPER_ID"
    codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" --entitlements SwipeTab/SwipeTab.entitlements build/SwipeTab.app
else
    echo "No DEVELOPER_ID provided, falling back to ad-hoc signing..."
    codesign --force --sign - --entitlements SwipeTab/SwipeTab.entitlements build/SwipeTab.app
fi

# 7. Package for Distribution (ZIP and DMG)
echo "Packaging App for distribution..."
# Use ditto (--norsrc avoids AppleDouble ._* clutter) without nesting build/
ditto -c -k --norsrc --keepParent build/SwipeTab.app build/SwipeTab.zip

# Create DMG Disk Image (prefer modern diskutil image on macOS 27+, fallback to hdiutil)
mkdir -p build/dmg_temp
cp -R build/SwipeTab.app build/dmg_temp/
ln -s /Applications build/dmg_temp/Applications
if diskutil image --help >/dev/null 2>&1; then
    diskutil image create from --format UDZO --volname "SwipeTab" build/dmg_temp build/SwipeTab.dmg > /dev/null
else
    hdiutil create -volname "SwipeTab" -srcfolder build/dmg_temp -ov -format UDZO build/SwipeTab.dmg > /dev/null
fi
rm -rf build/dmg_temp

# 8. Notarize DMG (Optional)
if [ -n "${APPLE_ID:-}" ] && [ -n "${TEAM_ID:-}" ] && [ -n "${APP_PASSWORD:-}" ]; then
    echo "Submitting DMG for notarization..."
    xcrun notarytool submit build/SwipeTab.dmg --apple-id "$APPLE_ID" --team-id "$TEAM_ID" --password "$APP_PASSWORD" --wait
    echo "Stapling notarization ticket to DMG..."
    xcrun stapler staple build/SwipeTab.dmg
else
    echo "Skipping notarization (APPLE_ID, TEAM_ID, or APP_PASSWORD not set)."
fi

# 9. Post-build verification
echo "Verifying build artifacts..."
FAIL=0

# Check required resources exist in bundle
for f in StatusIcon.png StatusIcon@2x.png StatusIcon-Warning.png StatusIcon-Warning@2x.png AppIcon.icns en.lproj/Localizable.strings zh-Hans.lproj/Localizable.strings; do
    if [ ! -f "build/SwipeTab.app/Contents/Resources/$f" ]; then
        echo "  MISSING: Resources/$f"
        FAIL=1
    fi
done
if [ ! -f "build/SwipeTab.app/Contents/Info.plist" ]; then
    echo "  MISSING: Info.plist"
    FAIL=1
fi

# Verify codesign
if ! codesign --verify --strict build/SwipeTab.app 2>/dev/null; then
    echo "  FAIL: codesign verification failed"
    FAIL=1
fi

# Verify Apple Silicon binary architecture
ARCHS=$(lipo -info build/SwipeTab.app/Contents/MacOS/SwipeTab 2>/dev/null)
if ! echo "$ARCHS" | grep -q "arm64"; then
    echo "  FAIL: not an arm64 binary ($ARCHS)"
    FAIL=1
fi

if [ $FAIL -ne 0 ]; then
    echo "=== Build verification FAILED ==="
    exit 1
fi
echo "  All checks passed."

echo "=== Build & Packaging Completed Successfully! ==="
echo "App Bundle:     $(pwd)/build/SwipeTab.app"
echo "ZIP Archive:    $(pwd)/build/SwipeTab.zip"
echo "DMG Installer:  $(pwd)/build/SwipeTab.dmg"
echo "DMG SHA-256:    $(shasum -a 256 build/SwipeTab.dmg | awk '{print $1}')"
