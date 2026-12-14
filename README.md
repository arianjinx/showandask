# ShowAndAsk

ShowAndAsk turns a Mac screenshot into a ready-to-paste AI prompt. Press ⌘⇧4, click the window or element you mean, mark it up, type what you want, and press ⏎. One paste puts the picture, the marks and your words into any chat, IDE agent or ticket.

ShowAndAsk runs in the menu bar. Nothing leaves your Mac.

## Install

You need macOS 26 or later and Xcode 27.

```sh
bash .agents/setup
bun run install:app
```

The app asks for two permissions. It needs Screen Recording to take the screenshot. Accessibility is optional and lets it snap to buttons and cards inside a window.

## Use

- Press ⌘⇧4, or ⌘⇧2 while macOS keeps its screenshot keys. Hover to outline a window or element, click to take it, or drag to draw an area.
- Space switches to window mode. ↑ and ↓ move between an element and its parent.
- A, R, H, N, T and B pick the arrow, box, highlight, numbered marker, text and redact tools. C changes the color.
- ⏎ copies the image and the prompt. Esc cancels and copies nothing.
- You can change the keys in Settings › Shortcuts.

## Develop

`scripts/verify.sh` is the gate. `AGENTS.md` holds the layout and the rules, and `docs/PRD.md` holds the spec.
