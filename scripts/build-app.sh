#!/bin/sh
# build/Mahzen.app oluşturur.
set -e
cd "$(dirname "$0")/.."
swift build -c release
bin=$(swift build -c release --show-bin-path)
app=build/Mahzen.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources"
cp "$bin/mahzen-app" "$app/Contents/MacOS/Mahzen"
# Komut satırı aracı ayrı klasörde: macOS'ta "Mahzen" ve "mahzen" aynı dosya sayılır.
cp "$bin/mahzen" "$bin/mahzen-launcher" "$app/Contents/Helpers/"
cp Resources/Mahzen.icns LICENSE "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Mahzen</string>
<key>CFBundleIdentifier</key><string>mahzen.app</string>
<key>CFBundleName</key><string>Mahzen</string>
<key>CFBundleIconFile</key><string>Mahzen</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleDevelopmentRegion</key><string>tr</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --sign - "$app/Contents/Helpers/mahzen" "$app/Contents/Helpers/mahzen-launcher"
codesign --force --sign - "$app"
echo "Hazır: $app"
