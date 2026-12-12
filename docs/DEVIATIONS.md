# Deviations from the PRD

Each row is an intended difference from `docs/PRD.md`, with the reason.

- **SwiftPM, not XcodeGen.** The app is a SwiftPM package in `apps/app` with `scripts/bundle.sh`, the maker's standard for macOS menu-bar apps. There is no `project.yml` and no `.xcodeproj`. Core still builds on Linux as its own target.
- **One package, three targets.** `SnapnoteCore`, `SnapnoteMac` and `Snapnote` are targets of one package instead of two packages under `Packages/`. The Core purity rule is a gate check instead of a package boundary.
- **An AppKit status item, not a SwiftUI MenuBarExtra.** `Signature.swift` builds the menu's end and keeps the icon's place, and it works on `NSStatusItem`. Settings and onboarding are still SwiftUI.
- **No Sparkle, no notarization yet.** The standard allows no third-party package, and there is no Developer ID yet (PRD open question). The build is signed with the Mac's Apple Development identity for the owner's own Mac. SET-5's Check for updates is left out: the app makes no network calls, so the switch would do nothing.
- **No CI workflow.** The pre-push hook runs the gate, as in the maker's other native apps.
