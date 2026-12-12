#!/bin/sh
# build/Marasco.app oluşturur.
set -e
cd "$(dirname "$0")/.."
swift build -c release
bin=$(swift build -c release --show-bin-path)
app=build/Marasco.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources"
cp "$bin/marasco-app" "$app/Contents/MacOS/Marasco"
# Komut satırı aracı ayrı klasörde: macOS'ta "Marasco" ve "marasco" aynı dosya sayılır.
cp "$bin/marasco" "$bin/marasco-launcher" "$app/Contents/Helpers/"
cp Resources/Marasco.icns LICENSE "$app/Contents/Resources/"
cp -R Resources/*.lproj "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Marasco</string>
<key>CFBundleIdentifier</key><string>marasco.app</string>
<key>CFBundleName</key><string>Marasco</string>
<key>CFBundleIconFile</key><string>Marasco</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleShortVersionString</key><string>0.3.0</string>
<key>CFBundleVersion</key><string>3</string>
<key>NSHumanReadableCopyright</key><string>© 2026 Yiğit Efe Avcı</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --sign - "$app/Contents/Helpers/marasco" "$app/Contents/Helpers/marasco-launcher"
codesign --force --sign - "$app"
echo "Hazır: $app"
