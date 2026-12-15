#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

usage() {
  cat <<'EOF'
usage: scripts/drive.sh render <dir> | menus | alert
Builds scripts/drive/main.swift with the app's own shell files and draws its views offscreen, never on screen:
  render  the menu bar glyph, onboarding steps, every Settings pane, the permission rows, the Screen Recording
          card, the hint bar, the helper panel, the thumbnail card and the annotate toolbar, in light and dark
  menus   the menu text for each state: ready, Screen Recording missing, macOS keys still on, fallback keys
  alert   the Reset to Defaults… confirmation text
EOF
}
case ${1:-} in render | menus | alert) ;; *) usage >&2 && exit 2 ;; esac

out=.build/drive
mkdir -p "$out"
shell=()
for f in $(find apps/app/Sources/ShowAndAsk -name '*.swift'); do [ "$(basename "$f")" = main.swift ] || shell+=("$f"); done
if [ ! -x "$out/drive" ] || [ -n "$(find apps/app/Sources scripts/drive -name '*.swift' -newer "$out/drive")" ]; then
  swiftc -O -parse-as-library -module-name ShowAndAskCore -emit-library -static -emit-module \
    -emit-module-path "$out" -o "$out/libShowAndAskCore.a" $(find apps/app/Sources/ShowAndAskCore -name '*.swift')
  swiftc -O -parse-as-library -module-name ShowAndAskMac -emit-library -static -emit-module -I "$out" \
    -emit-module-path "$out" -o "$out/libShowAndAskMac.a" $(find apps/app/Sources/ShowAndAskMac -name '*.swift')
  swiftc -O -default-isolation MainActor -I "$out" -L "$out" -lShowAndAskCore -lShowAndAskMac \
    scripts/drive/main.swift "${shell[@]}" -o "$out/drive"
fi
"$out/drive" "$@"
