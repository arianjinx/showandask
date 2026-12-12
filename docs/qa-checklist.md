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
- [ ] Closing Settings while a shortcut field says Press a shortcut… stops recording, and ⌘⇧4 works at once. SET-2
- [ ] The app has no Dock icon. MENU-2
- [ ] A drag, on release, opens annotate at once; arrows nudge the bottom-right edges 1 pt, ⇧ 10 pt; dragging a handle makes its edges the ones arrows move. SEL-4, ANN-6
- [ ] Drag out: the overlay turns see-through, the file drops into Finder, Slack and a browser, and the overlay closes after the drop. A drag let go over nothing brings annotate back with the shot. PRM-1
- [ ] Without Accessibility, the hint bar shows the one-line notice and windows and shapes still snap. CAP-3
- [ ] The overlay keeps the key focus from the first key press: Esc, ⏎, Space, Tab and arrows all work, with the front app left active. CAP-1
- [ ] Hover keeps up at 120 Hz while Accessibility lookups run; no lag behind the cursor. CAP-4
- [ ] Only the active tool shows a bezel in the annotate toolbar; light and dark both read. ANN-2
- [ ] The menu header turns orange while a capture is open and shows the warning row when a permission or the keys are off. MENU-1
- [ ] Opening Snapnote from Finder or Spotlight while it runs shows Settings. MENU-2
- [ ] Start at login is on after the first launch of the installed app, and the app starts after a log out and in. SET-5
- [ ] The thumbnail slides out smoothly, and a swipe left dismisses it. OUT-3
- [ ] With the pointer on the thumbnail, ⌘⇧4 hides it, and E types an E in the prompt. OUT-3
- [ ] Signposts show in Instruments for hotkey to overlay, ⏎ to clipboard and dismiss, within budget in a release build. Section 5
- [ ] The paste matrix in `docs/paste-matrix.md` is filled in.
