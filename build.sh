#!/bin/bash
# Builds Duck Wallpaper.app next to this script.
set -euo pipefail
cd "$(dirname "$0")"
APP="Duck Wallpaper.app"
mkdir -p "$APP/Contents/MacOS"
rm -f "$APP/Contents/MacOS/DuckWallpaper"   # a failed build must not leave the old one behind
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.duckwallpaper</string>
<key>CFBundleName</key><string>Duck Wallpaper</string>
<key>CFBundleExecutable</key><string>DuckWallpaper</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSAppleEventsUsageDescription</key><string>The thief duck moves your desktop icons, and puts them back when you catch him. It never touches the files.</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
# Some Command Line Tools updates leave a stale duplicate modulemap behind; hide it from this build only.
SW=/Library/Developer/CommandLineTools/usr/include/swift; FLAGS=()
mkdir -p .build
if [[ -f $SW/module.modulemap && -f $SW/bridging.modulemap ]]; then
  : > .build/empty.modulemap
  echo "{\"version\":0,\"roots\":[{\"type\":\"file\",\"name\":\"$SW/module.modulemap\",\"external-contents\":\"$PWD/.build/empty.modulemap\"}]}" > .build/overlay.yaml
  FLAGS=(-vfsoverlay .build/overlay.yaml -Xcc -ivfsoverlay -Xcc .build/overlay.yaml)
fi
swiftc -O -j4 -swift-version 5 -target "$(uname -m)-apple-macosx13.0" -module-cache-path .build/cache ${FLAGS[@]+"${FLAGS[@]}"} src/*.swift -o "$APP/Contents/MacOS/DuckWallpaper"
mkdir -p "$APP/Contents/Resources"
if [[ -f assets/messi.jpg ]]; then cp assets/messi.jpg "$APP/Contents/Resources/"; fi      # optional framed photo
codesign --force -s - "$APP"
echo "Built $APP"
