# Goal: a screenshot-to-prompt app that keeps every rule of its PRD and never slows the person down

ShowAndAsk climbs a ladder with pstack's poteto-mode Hillclimb. Each rung has a number measured by `scripts/score` against `docs/PRD.md`. A rung counts only when `scripts/verify.sh` passes on the same commit.

| Rung | Name | Law | Score | Baseline | Frontier |
|---|---|---|---|---|---|
| R0 | Gate | All three | `scripts/verify.sh` passes: zero warnings, tests, an arm64 release build, Core stays pure, no network, and no secret, home path or agent identity leaks | yes | yes |
| R1 | PRD | Never wrong | Acceptance rules of the PRD that a passing test holds, higher is better. `scripts/score --all` lists the missing ones | 0/23 | 23/23 |
| R2 | Speed | Never slow | Hotkey to overlay p95 under 100 ms and ⏎ to clipboard p95 under 150 ms, from the signposts | not measured | both under budget |
| R3 | Hands on | A person | The owner runs `docs/qa-checklist.md` on his Mac and every row passes | not run | every row |

Every rung serves one of three laws: the code is never wrong, never leaks, and is never slow. The gate holds the leak law. ShowAndAsk sends nothing off the Mac. Framework, language, architecture and infrastructure are free choices made for those laws.

Climb in order: a rung above an unmet one does not count. R3 moves only on the owner's word, so agents stop at R2.

## Measuring

- `scripts/score` measures R0 and R1.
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
