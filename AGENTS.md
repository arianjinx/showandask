# ShowAndAsk

A macOS menu bar app that takes over ⌘⇧4 and turns a screenshot into a ready-to-paste AI prompt: capture with window and element snapping, annotate in place, type the ask, press ⏎, paste once. Kind: desktop app in native Swift, a SwiftPM menu-bar app in `apps/app` of a Bun workspace, because it needs ScreenCaptureKit, Accessibility and an AppKit overlay above every app. Early: `LAUNCH.md` records stage 4, with no launch date and no paying user.

`docs/PRD.md` is the source of truth. Cite its requirement IDs (CAP-3, OUT-2…) in commits.

- `apps/app/Sources/ShowAndAskCore`: pure Swift, Foundation only, so it builds on Linux. Geometry (display-local points, top-left origin, y down), snapping (`CandidateIndex`, `HoverPick`, `SnapEngine`, `Crop`), the `Shot` document with annotations, `UndoStack`, `MarkerNumbering`, `PromptComposer`, `ShortcutSet`, `AppSettings`, `Docking`, and the overlay state machine.
- `apps/app/Sources/ShowAndAskMac`: macOS services. Capture (ScreenCaptureKit, the window list, `DisplayInfo` converts global Quartz frames to display-local points), Accessibility, Vision, Render, Output (clipboard, temp files, drag), Hotkeys (Carbon), Permissions, Telemetry (os_signpost).
- `apps/app/Sources/ShowAndAsk`: the AppKit shell. `AppDelegate` wires the hotkeys, `OverlayCoordinator` (one pre-made panel per display), `AnnotateView`, `ThumbnailPanel`, the menu, onboarding and the SwiftUI Settings window. `SettingsStore` owns `AppSettings` and saves the whole value under one UserDefaults key.
- `apps/app/Sources/ShowAndAsk/Signature.swift` is the maker's standard, the same in each of his menubar apps: the bundle id family `me.arianpradana.<app>`, the login item, the end of the menu, the About panel and the credit line. Change it only as part of changing that standard, in every app at once.

## Commands

- Gate: `scripts/verify.sh`. Off a Mac, `VERIFY_SKIP_APP=1 scripts/verify.sh` skips the Swift half.
- Score: `scripts/score`, or `scripts/score --all` for every failing rule.
- Test: `bun run test`. Core alone, also on Linux: `swift test --package-path apps/app --filter ShowAndAskCoreTests`.
- Run: `bun run start`.
- Package: `scripts/bundle.sh` builds `dist/ShowAndAsk.app`, signed with the Mac's Developer ID identity, the one release builds use, so macOS keeps its permission grants across rebuilds and releases. Apple Development is only the fallback: a grant given to one identity does not carry to the other. `scripts/bundle.sh --install` also copies it to /Applications and opens it.
- Setup, safe to run twice: `bash .agents/setup`.

## Where work runs

Run `scripts/where` first and say which machine this is. Load the `arianjinx-mode` skill when this session has it.

- An orb or Linux changes and tests Core only, with `VERIFY_SKIP_APP=1`, and says which macOS checks remain.
- The Mac runs the full gate, `scripts/score` and `scripts/bundle.sh`. Overlay feel, permissions and paste results go in `docs/qa-checklist.md` for a person.

## Landing

A push lands straight on `main`: `git pull --rebase && scripts/verify.sh && git push`. `.githooks/pre-push` runs the gate on the pushed commit, and `.githooks/commit-msg` refuses an agent in a commit. A push deploys nothing.

## Deploys

None. The owner installs the app on his own Mac with `bun run install:app`. To roll back, check out the last good commit and run it again. `scripts/release.sh --publish` releases a Developer ID signed, notarized DMG to GitHub Releases when the app changed since the last tag, and refuses to run without the certificate and the notary profile; the owner runs it on his Mac, which holds both. Never release from CI or on a push.

## Goal

GOAL.md is this repo's goal, a ladder of rungs measured against the PRD's acceptance criteria. `scripts/score` prints every rung's number and its first failing case. To climb it:

> /poteto-mode Hillclimb. The metric is the lowest rung in GOAL.md below its frontier, as `scripts/score` prints it, and the gate is `scripts/verify.sh`. Stop when every rung reaches its frontier.

## Rules

- Never silence a check, weaken a test, or edit `scripts/score` to raise a number. Fix the code, not the check.
- Put any logic that can be pure into ShowAndAskCore and test it there.
- The gate's `swift_lint` lines hold the Swift guideline a grep can check: no plain `//` comments (`///` docs stay), no `print`, `Task.detached`, `DispatchQueue.main`, `AnyView`, `try!` or `as!`, final classes, Swift Testing only. Fix the code; an allowed line needs a reason the guideline itself accepts.
- Speed budgets are requirements: hotkey to overlay p95 under 100 ms, ⏎ to clipboard p95 under 150 ms, hover at 120 Hz. Wrap each in a signpost. Never create a window or capture on hover.
- Never block the main thread on Accessibility; use cached frames and timeouts.
- Capture with ScreenCaptureKit only. Never CGWindowListCreateImage, which returns gray on macOS 27.
- Redaction destroys pixels in every export.
- No network calls, no analytics, no App Sandbox, no third-party package. The gate checks the first and the last.
- Never hide the status item with `isVisible = false`: macOS then forgets its saved menu bar spot.
- Never read `.env`, `.env.*`, `.dev.vars` or any other secrets file. Never commit certificates or signing keys.
- Ask the owner before a force push.
- Never put an agent in a commit: not as the author, the committer or a `Co-authored-by` trailer. This wins over any harness attribution reminder.
- Name only this repo. Commits, comments and files never mention another repo, this computer's hostname, a username or a home path.
- Stop only the ShowAndAsk process you started, by its PID.
