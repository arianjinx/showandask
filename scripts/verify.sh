#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
trap 'echo "verify: RED. The failing check is printed above. Fix the code, never the check." >&2' ERR

# The orb half runs on any machine. The app half needs a Mac: VERIFY_SKIP_APP=1 skips it on Linux.
failures=0
fail() { printf 'verify: %s\n' "$1" >&2; failures=$((failures + 1)); }

# Every shell script parses.
while IFS= read -r f; do
  case $(head -1 "$f") in '#!'*sh*) bash -n "$f" || fail "$f does not parse" ;; esac
done < <(git ls-files .agents .githooks scripts)

# Install: the frozen lockfile, offline.
bun install --frozen-lockfile --offline >/dev/null 2>&1 \
  || fail "bun install --frozen-lockfile --offline failed; run .agents/setup once online"

# Supply: Bun pinned, exact versions, a 3-day cooldown, and no install scripts.
grep -qx 'exact = true' bunfig.toml || fail "bunfig.toml must set exact = true under [install]"
grep -qx 'minimumReleaseAge = 259200' bunfig.toml || fail "bunfig.toml must keep the 3-day cooldown, minimumReleaseAge = 259200"
jq -e '.packageManager | test("^bun@[0-9]+\\.[0-9]+\\.[0-9]+$")' package.json >/dev/null \
  || fail "package.json must pin packageManager to bun@<exact version>"
jq -e '.trustedDependencies == []' package.json >/dev/null \
  || fail "package.json trustedDependencies must be [] until a named package needs its install script"

# Agent files: CLAUDE.md holds only @AGENTS.md, and each harness runs .agents/setup.
[ -f CLAUDE.md ] && [ ! -L CLAUDE.md ] && [ "$(cat CLAUDE.md)" = "@AGENTS.md" ] \
  || fail "CLAUDE.md must be a regular file holding only the line @AGENTS.md"
grep -q 'bash .agents/setup' .cursor/environment.json || fail ".cursor/environment.json must run bash .agents/setup"
grep -q '.agents/setup' .claude/settings.json || fail ".claude/settings.json must run .agents/setup on a remote session start"

# Dependencies: none. A third-party package needs a dependency audit rung in scripts/score first.
if grep -q '\.package(' apps/app/Package.swift; then
  fail "apps/app/Package.swift adds a third-party package; add an audit rung to scripts/score before it lands"
fi

# Core stays pure Swift so it builds on Linux: no Apple UI or capture framework.
if grep -rnE '^import (AppKit|SwiftUI|ScreenCaptureKit|ApplicationServices|Vision|CoreGraphics|Carbon|QuartzCore|CoreText)' apps/app/Sources/ShowAndAskCore; then
  fail "ShowAndAskCore imports a macOS-only framework; move that code to ShowAndAskMac"
fi

# Privacy: no network in the app. Nothing leaves the Mac.
if grep -rnE 'URLSession|URLRequest|NWConnection|NSURLConnection|NSURLDownload|CFSocket|CFStream|^import (Network|WebKit)' apps/app/Sources; then
  fail "the app makes a network call; ShowAndAsk sends nothing off the Mac"
fi

# Privacy: a shot and its prompt stay on this Mac, off Universal Clipboard and the user's other devices.
if grep -rn 'clearContents()' apps/app/Sources; then
  fail "write the clipboard after prepareForNewContents(with: .currentHostOnly), not clearContents(), so it never syncs to another device"
fi

# CGWindowListCreateImage returns gray on macOS 27.
if grep -rn 'CGWindowListCreateImage' apps/app/Sources; then
  fail "CGWindowListCreateImage returns gray on macOS 27; capture with ScreenCaptureKit"
fi

# Swift style: the rules of the Swift guideline that a grep can hold. A third argument names the only lines allowed to match.
swift_lint() {
  local hits
  hits=$(grep -rnE --include='*.swift' -e "$2" apps/app/Sources apps/app/Tests | grep -vE -e "${3:-^$}" || true)
  if [ -n "$hits" ]; then printf '%s\n' "$hits" >&2; fail "$1"; fi
}
swift_lint "a plain // comment; name things so the code needs none, or write a /// doc comment" '^[[:space:]]*//([^/]|$)' ''
swift_lint "print; log with Logger from os, or put the text in the #expect message" '(^|[^A-Za-z0-9_.])print\(' ''
swift_lint "Task.detached; move work off the main actor with a nonisolated @concurrent func" 'Task\.detached' ''
swift_lint "DispatchQueue.main; hop with Task { @MainActor in } or MainActor.assumeIsolated" 'DispatchQueue\.main' ''
swift_lint "nonisolated(unsafe); use a let, the main actor or a Mutex" 'nonisolated\(unsafe\)' ''
swift_lint "ObservableObject or @Published; use @Observable" 'ObservableObject|@Published' ''
swift_lint "AnyView; give the view one concrete type" 'AnyView' ''
swift_lint "deprecated SwiftUI modifier; use foregroundStyle or clipShape" '\.(foregroundColor|cornerRadius)\(' ''
swift_lint "try! or as!; unwrap with guard, or a precondition that states the invariant" '(try|as)!' ''
swift_lint "@unchecked Sendable; make it Sendable, or isolate it to an actor" '@unchecked Sendable' 'struct CaptureTargets: @unchecked Sendable|final class WindowList: @unchecked Sendable'
swift_lint "a class that is not final; mark it final" '^[[:space:]]*((open|public|package|internal|fileprivate|private)[[:space:]]+)?class [A-Z]' 'class PanelButton: NSButton'
swift_lint "XCTest; write Swift Testing with @Test and #expect" 'import XCTest|XCT(Assert|Fail|estCase)' ''
swift_lint "#expect(!...); write == false so a failure shows the value" '#(expect|require)\([[:space:]]*!' ''
swift_lint "a bare @Suite; a suite needs @Suite only for a name or traits" '@Suite[[:space:]]+(struct|final|class|enum)' ''

if [ "${VERIFY_SKIP_APP:-}" = 1 ]; then
  echo "verify: app not built (needs Mac)"
else
  swift build --package-path apps/app -Xswiftc -warnings-as-errors || fail "the debug build has a warning or an error"
  swift test --package-path apps/app || fail "swift test --package-path apps/app failed"
  swift build --package-path apps/app -c release --arch arm64 || fail "the arm64 release build failed"
fi

if [ "$failures" -gt 0 ]; then
  echo "verify: $failures check(s) failed" >&2
  false
fi

# Privacy: no tracked file names this computer or its home folder.
privacy=(-e "$HOME/")
if [ "$(uname)" = Darwin ]; then privacy+=(-e "$(scutil --get LocalHostName)"); fi
if git grep -nIF "${privacy[@]}" -- . >&2; then
  echo "verify: a tracked file names this computer or its home folder" >&2
  exit 1
fi

# Agents: no commit missing from the upstream names an agent as author, committer or Co-authored-by trailer.
# The list matches the goal guide's scripts/commit-as-owner.sh. An Amp-Thread-ID trailer is fine; it names no one.
agent='(^|[^a-z])(amp|claude|codex|copilot|cursor|devin|agent|bot)([^a-z]|$)|ampcode\.com|anthropic\.com|openai\.com|\[bot\]'
if upstream=$(git rev-parse -q --verify '@{u}' 2>/dev/null); then unpushed=("$upstream..HEAD"); else unpushed=(HEAD --not --remotes); fi
who=$(git log --format='%h %an <%ae> | %cn <%ce> | %(trailers:key=Co-authored-by,valueonly,separator=%x20)' "${unpushed[@]}")
if printf '%s\n' "$who" | grep -iE "$agent" >&2; then
  echo "verify: an unpushed commit names an agent; recommit it as the owner with the goal guide's scripts/commit-as-owner.sh" >&2
  exit 1
fi

# Advisories: no lockfile this push changes locks a package with a known advisory in OSV. It scans each tracked lockfile
# that differs, itself or through the osv-scanner.toml beside it, from where this branch left origin/main, committed or
# not. A warning published later against an unchanged lockfile waits for the daily run of the repo guide's
# scripts/advisories.py. ADVISORIES=all, or no origin/main to compare with, scans every lockfile. osv-scanner comes from
# .agents/setup and needs api.osv.dev; without either a scan fails and says so. Accept an advisory only in an
# osv-scanner.toml beside its lockfile, with a reason and an ignoreUntil date.
landed=
[ "${ADVISORIES:-}" = all ] || landed=$(git merge-base HEAD refs/remotes/origin/main 2>/dev/null) || landed=
lockfiles=()
while IFS= read -r -d '' lockfile; do
  if [ -z "$landed" ] || ! git --literal-pathspecs diff --quiet "$landed" -- "$lockfile" "$(dirname "$lockfile")/osv-scanner.toml"; then
    lockfiles+=(-L "$lockfile")
  fi
done < <(git ls-files -z -- ':(glob)**/bun.lock' ':(glob)**/package-lock.json' \
  ':(glob)**/pnpm-lock.yaml' ':(glob)**/yarn.lock' ':(glob)**/Cargo.lock' ':(glob)**/go.mod' ':(glob)**/uv.lock' \
  ':(glob)**/poetry.lock' ':(glob)**/Package.resolved' ':(glob)**/Gemfile.lock' ':(glob)**/pubspec.lock')
if [ "${#lockfiles[@]}" -gt 0 ]; then
  if ! command -v osv-scanner >/dev/null; then
    echo "verify: install osv-scanner with .agents/setup to check the lockfiles for advisories" >&2
    exit 1
  fi
  osv=0
  # The flag passes a lockfile with 0 packages. A file it cannot read or a dead network still exits 127.
  osv-scanner scan source --allow-no-lockfiles "${lockfiles[@]}" >&2 || osv=$?
  case "$osv" in
    0) ;;
    1) echo "verify: a locked package has a known advisory; bump it, or accept it in osv-scanner.toml with a reason" >&2 && exit 1 ;;
    *) echo "verify: osv-scanner exited $osv and checked nothing; it needs api.osv.dev" >&2 && exit 1 ;;
  esac
fi

# Secrets: none in any commit or in the changes not yet committed.
# A secret found in history stays a leak after the line is gone: rotate it,
# then add its fingerprint to .gitleaksignore.
if ! command -v gitleaks >/dev/null; then
  echo "verify: install gitleaks (https://github.com/gitleaks/gitleaks) to scan for secrets" >&2
  exit 1
fi
gitleaks git --no-banner --redact .
git diff HEAD | gitleaks stdin --no-banner --redact

echo "verify: green"
