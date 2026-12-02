#!/bin/sh
# Builds Queue.app into ./build and installs it to ~/Applications.
set -e
cd "$(dirname "$0")"
APP=build/Queue.app

rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/AppIcon.iconset

swiftc -O main.swift -o "$APP/Contents/MacOS/Queue"
cp Info.plist "$APP/Contents/"
cp index.html "$APP/Contents/Resources/"

swift icon.swift build/icon.png
for s in 16 32 128 256 512; do
  sips -z $s $s build/icon.png --out build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
  sips -z $((s * 2)) $((s * 2)) build/icon.png --out build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

codesign --force --deep -s - "$APP"

mkdir -p ~/Applications
rm -rf ~/Applications/Queue.app
cp -R "$APP" ~/Applications/
echo "Installed ~/Applications/Queue.app"
