#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

app=dist/Snapnote.app
version=$(jq -r '.version' package.json)

swift build --package-path apps/app -c release --arch arm64 --product Snapnote
bin_dir=$(swift build --package-path apps/app -c release --arch arm64 --show-bin-path)

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/Snapnote" "$app/Contents/MacOS/Snapnote"
strip -x "$app/Contents/MacOS/Snapnote"
for asset in AppIcon.icns Assets.car; do
  [ ! -f "apps/app/assets/$asset" ] || cp "apps/app/assets/$asset" "$app/Contents/Resources/$asset"
done

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Snapnote</string>
  <key>CFBundleDisplayName</key><string>Snapnote</string>
  <key>CFBundleIdentifier</key><string>me.arianpradana.snapnote</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIconName</key><string>AppIcon</string>
  <key>CFBundleExecutable</key><string>Snapnote</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSUIElement</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>NSHumanReadableCopyright</key><string>© 2026 Arian Pradana · arianpradana.me</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# A stable signing identity keeps the Screen Recording and Accessibility grants across rebuilds.
# Ad-hoc signing changes the code identity on every build, so macOS would ask again each time.
identity=$(security find-identity -v -p codesigning 2>/dev/null | awk '/Apple Development|Developer ID Application/ { print $2; exit }')
codesign --force --options runtime --timestamp=none --sign "${identity:--}" "$app"
codesign --verify --strict "$app"
signed_with="ad hoc"
[ -n "$identity" ] && signed_with="a development identity"
if [ -z "$identity" ]; then
  printf '\n!!! WARNING: no signing identity found, so this build is signed ad hoc.\n' >&2
  printf '!!! macOS will drop the Screen Recording and Accessibility grants for it.\n' >&2
  printf '!!! Install an Apple Development certificate in Keychain, then build again.\n\n' >&2
fi
echo "built $app (signed with $signed_with)"

if [ "${1:-}" = "--install" ]; then
  pkill -f '/Applications/Snapnote.app/Contents/MacOS/Snapnote' || true
  for _ in $(seq 50); do
    pgrep -f '/Applications/Snapnote.app/Contents/MacOS/Snapnote' >/dev/null || break
    sleep 0.1
  done
  rm -rf /Applications/Snapnote.app
  ditto "$app" /Applications/Snapnote.app
  open /Applications/Snapnote.app
fi
