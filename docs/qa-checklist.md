# QA checklist

Checks only a person on a real Mac can run. Tick each one with the date and the Mac.

- [ ] First launch shows the onboarding window with the four mappings and both buttons. ONB-1
- [ ] Not now registers ⌘⇧2, and ⌘⇧2 opens the overlay. ONB-4
- [ ] Unticking the system screenshot shortcuts is detected within 2 s and ⌘⇧4 opens Snapnote without a relaunch. ONB-2
- [ ] Denying Screen Recording keeps the app running, the menu header names the fix, and capture shows an explanation. ONB-3
- [ ] ⌘⇧4 shows the dimmed frozen overlay on every display, with no visible delay. CAP-1
- [ ] Hover outlines windows; with Accessibility, buttons inside cards; ↑ goes to the parent. CAP-4, CAP-5
- [ ] Space toggles window mode. CAP-7
- [ ] Dragging near a card edge snaps with a pink guide; holding ⌘ releases it. SEL-1
- [ ] The loupe and the size label follow the drag. SEL-3
- [ ] Each tool draws: A R H N T B; C changes color; ⌘Z undoes. ANN-2
- [ ] Three markers give prompt lines 1. 2. 3.; deleting marker 2 renumbers. ANN-5
- [ ] ⏎ closes the overlay at once; ⌘V in TextEdit pastes the image; in a plain-text field, the prompt. OUT-1
- [ ] The thumbnail shows for 6 s, pauses on hover, drags a PNG into Finder, and click reopens the shot with its marks. OUT-3
- [ ] Settings persist across a relaunch, and padding 24 gives a 24 pt crop. SET-1, SET-4
- [ ] The app has no Dock icon. MENU-2
- [ ] The paste matrix in `docs/paste-matrix.md` is filled in.
