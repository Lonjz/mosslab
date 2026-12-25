#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

swift build -c release
bin=$(swift build -c release --show-bin-path)
app=dist/mosslab.app

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources"
cp "$bin/MosslabApp" "$app/Contents/MacOS/mosslab"
cp "$bin/mosslab" "$app/Contents/Helpers/mosslab"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"

codesign --force --sign - --identifier dev.mosslab.cli "$app/Contents/Helpers/mosslab"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
echo "Built $app"
