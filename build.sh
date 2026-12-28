#!/bin/sh
# Bikin "Widget Kuliah.app" di folder ini. Pakai: ./build.sh
# ./build.sh pasang : sekalian gantiin yang kepasang di ~/Applications, terus dibuka lagi.
# ./build.sh zip    : sekalian dibungkus jadi zip buat dibagiin.
set -eu
cd "$(dirname "$0")"
VERSI=0.9.1; MACOS=14.0; A="Widget Kuliah.app"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; B="$T/$A"
mkdir -p "$B/Contents/MacOS" "$B/Contents/Resources"
# Chip Apple dan Intel, dirakit barengan. Tanpa -target, hasilnya cuma kebuka di macOS seversi Mac yang ngerakit.
rakit() { swiftc -target "$1-apple-macos$MACOS" -swift-version 5 -O -wmo -Xlinker -dead_strip -Xlinker -x ${FLAGS:-} *.swift -o "$T/$1"; }
rakit arm64 & X=$!
rakit x86_64
wait $X
lipo -create "$T/arm64" "$T/x86_64" -output "$B/Contents/MacOS/WidgetKuliah"
cp web/index.html web/six.js "$B/Contents/Resources/"
cat > "$B/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>${ID:-local.widgetkuliah.app}</string>
<key>CFBundleName</key><string>Widget Kuliah</string>
<key>CFBundleExecutable</key><string>WidgetKuliah</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSI</string>
<key>LSMinimumSystemVersion</key><string>$MACOS</string>
<key>LSUIElement</key><true/>${EXTRA:-}
</dict></plist>
P
codesign --force --sign - "$B"
codesign --verify --strict "$B"
# Yang lama baru diganti setelah yang baru beres.
[ "${1:-}" = pasang ] && K="$HOME/Applications" || K=.
mkdir -p "$K"
if [ "$K" != . ]; then
  P=$(pgrep -f "$K/$A/Contents/MacOS/WidgetKuliah" || true); [ -z "$P" ] || kill $P
  n=0; while [ -n "$P" ] && kill -0 $P 2>/dev/null && [ $n -lt 50 ]; do sleep 0.1; n=$((n+1)); done
fi
rm -rf "$K/$A"; mv "$B" "$K/$A"
[ "$K" = . ] || open "$K/$A"
echo "Jadi: $K/$A"
if [ "${1:-}" = zip ]; then Z="Widget-Kuliah-$VERSI.zip"; rm -f "$Z"; ditto -c -k --norsrc --keepParent "$A" "$Z"; echo "Jadi: $Z"; fi
