#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

app=dist/ShowAndAsk.app
version=$(jq -r '.version' package.json)

swift build --package-path apps/app -c release --arch arm64 --product ShowAndAsk
bin_dir=$(swift build --package-path apps/app -c release --arch arm64 --show-bin-path)

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/ShowAndAsk" "$app/Contents/MacOS/ShowAndAsk"
strip -x "$app/Contents/MacOS/ShowAndAsk"
for asset in AppIcon.icns Assets.car; do
  [ ! -f "apps/app/assets/$asset" ] || cp "apps/app/assets/$asset" "$app/Contents/Resources/$asset"
done

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>ShowAndAsk</string>
  <key>CFBundleDisplayName</key><string>ShowAndAsk</string>
  <key>CFBundleIdentifier</key><string>me.arianpradana.showandask</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIconName</key><string>AppIcon</string>
  <key>CFBundleExecutable</key><string>ShowAndAsk</string>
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

# macOS ties each privacy grant to the signing identity that was granted. Developer ID comes first,
# as the release builds use it: a build signed with Apple Development instead does not match a grant
# given to a Developer ID build, so macOS ignores the switch in System Settings and asks again.
# An ad hoc signature changes the code identity on every build.
ids=$(security find-identity -v -p codesigning 2>/dev/null || true)
identity=$(awk '/Developer ID Application/ { print $2; exit }' <<<"$ids")
[ -n "$identity" ] || identity=$(awk '/Apple Development/ { print $2; exit }' <<<"$ids")
codesign --force --options runtime --timestamp=none --sign "${identity:--}" "$app"
codesign --verify --strict "$app"
signature=$(codesign -dv "$app" 2>&1)
[[ $signature == *"(runtime)"* ]] || { echo "bundle: $app is signed without the hardened runtime" >&2; exit 1; }
entitlements=$(codesign -d --entitlements - --xml "$app" 2>/dev/null || true)
if [[ $entitlements == *get-task-allow* ]]; then
  echo "bundle: $app carries get-task-allow, which lets any debugger attach" >&2
  exit 1
fi
signed_with="ad hoc"
[ -z "$identity" ] || signed_with=$(awk -v id="$identity" '$2 == id { sub(/^[^"]*"/, ""); sub(/".*/, ""); print; exit }' <<<"$ids")
if [ -z "$identity" ]; then
  printf '\n!!! WARNING: no signing identity found, so this build is signed ad hoc.\n' >&2
  printf '!!! macOS will drop the Screen Recording and Accessibility grants for it.\n' >&2
  printf '!!! Install a Developer ID Application certificate in Keychain, then build again.\n\n' >&2
fi
echo "built $app (signed with $signed_with)"

if [ "${1:-}" = "--install" ]; then
  pkill -f '/Applications/ShowAndAsk.app/Contents/MacOS/ShowAndAsk' || true
  for _ in $(seq 50); do
    pgrep -f '/Applications/ShowAndAsk.app/Contents/MacOS/ShowAndAsk' >/dev/null || break
    sleep 0.1
  done
  rm -rf /Applications/ShowAndAsk.app
  ditto "$app" /Applications/ShowAndAsk.app
  open /Applications/ShowAndAsk.app
fi
