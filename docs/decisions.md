# Decisions

- **Clipboard format (T0, PRD section 10).** Until the paste matrix in `docs/paste-matrix.md` is run on a real Mac, the default is the PRD's: one pasteboard item with a lazy `public.png`, `public.utf8-plain-text` when the prompt is not empty, and `public.file-url` to a temp PNG.
- **Coordinates.** ShowAndAskCore works in display-local points with a top-left origin and y down. `DisplayInfo.local` converts global Quartz frames (Accessibility, the window list) into them. AppKit views that draw the overlay are flipped, so they use the same numbers.
