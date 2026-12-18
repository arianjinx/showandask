# Goal: a screenshot-to-prompt app that keeps every rule of its PRD and never slows the person down

ShowAndAsk climbs a ladder with pstack's poteto-mode Hillclimb. Each rung has a number measured by `scripts/score` against `docs/PRD.md`. A rung counts only when `scripts/verify.sh` passes on the same commit.

| Rung | Name | Law | Score | Baseline | Frontier |
|---|---|---|---|---|---|
| R0 | Gate | All three | `scripts/verify.sh` passes: zero warnings, tests, an arm64 release build, Core stays pure, no network, and no secret, home path or agent identity leaks | yes | yes |
| R1 | PRD | Never wrong | Acceptance rules of the PRD that a passing test holds, higher is better. `scripts/score --all` lists the missing ones | 0/23 | 23/23 |
| R2 | Speed | Never slow | Hotkey to overlay p95 under 100 ms and ⏎ to clipboard p95 under 150 ms, from the signposts | not measured | both under budget |
| R4 | Floor | Never slow | `--device`: physical footprint in MB of the installed, running app; it passes under 20 MB | 14.0 MB at 3945c2e, fresh after install | under 20 MB, the floor every menu bar app holds |
| R3 | Hands on | A person | The owner runs `docs/qa-checklist.md` on his Mac and every row passes | not run | every row |

Every rung serves one of three laws: the code is never wrong, never leaks, and is never slow. The gate holds the leak law. ShowAndAsk sends nothing off the Mac. Framework, language, architecture and infrastructure are free choices made for those laws.

Climb in order: a rung above an unmet one does not count. R3 moves only on the owner's word, so agents stop at R4.

## Measuring

- `scripts/score` measures R0 and R1. `scripts/score --device` adds R4 from the app in /Applications, so run `bun run install:app` first to measure this commit.
- Keep a change only when its rung went up and no other rung went down.
- Never edit `scripts/score` to raise a number.

## Sources of truth

1. `docs/PRD.md`, with the owner's later changes in the commit history.
2. `docs/DEVIATIONS.md` for each intended difference from the PRD, with the reason.
3. Apple's documentation for ScreenCaptureKit, Accessibility, Vision, NSPasteboard and NSPanel.

## Out of scope

- Notarization, Sparkle and a DMG (M7) until the owner has a Developer ID.
- The tray, recent shots and other P1 rows of the PRD, until every P0 rung is at its frontier.
- `Signature.swift`, unless the owner changes the standard it holds.

## Direction for the maker's menu bar apps

This app is one of the maker's menu bar apps, which share a signature, a brand and a Swift guideline. The owner set their direction on 17 December 2026:

- The next apps, in this order: a menu bar organizer, a window manager, a keep-awake app, and an audio device switcher that keeps the preferred microphone, speakers and alert-sound device selected when another device connects or takes over. Never name or hint at an app any of them was inspired by.
- Agents study a closed app with REA (morluto/rea) and may decompile it to learn how a feature works. They write every line themselves, copy no code or assets, and stop when the app's licence forbids looking inside it. An open-source app is read from its source instead.
- Every app, this one included, aims at two speed bars: it beats the app it replaces, side by side on the same Mac, and it starts in under 100 ms and idles under 20 MB with 0% CPU. A benchmark run stays quick.
- Every app ships free, signed and notarized, on GitHub Releases.
