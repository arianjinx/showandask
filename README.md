<p><img src="docs/icon.png" width="96" height="96" alt="ShowAndAsk icon"></p>

# ShowAndAsk

macOS menu bar app that turns a screenshot into a ready-to-paste AI prompt. One native Swift binary.

![ShowAndAsk's menu bar icon, markup toolbar and prompt panel](docs/screenshot.png)

Press ⌘⇧4, click the window or element you mean, mark it up, type what you want, and press ⏎. One paste puts the picture, your marks and your words into any AI chat, coding agent or ticket.

ShowAndAsk calls no AI model itself. Your screenshots stay on your Mac until you paste them.

## Install

1. Download `ShowAndAsk-<version>.dmg` from the [latest release](https://github.com/arianjinx/showandask/releases/latest).
2. Open the DMG and drag ShowAndAsk onto the Applications folder.
3. Open ShowAndAsk from Applications. Its icon appears in the menu bar, and a short setup asks whether it should answer the macOS screenshot keys. It asks for each permission below only when a feature first needs it.

ShowAndAsk needs macOS 26 or later on a Mac with Apple silicon. Each release is signed and notarized by Apple, so it opens with no warning. On its first run it adds itself to System Settings › General › Login Items & Extensions, so it starts each time you log in. Turn that off with Start at Login in its menu or its Settings.

## Use

- Press ⌘⇧4, or ⌘⇧2 while macOS keeps its own screenshot keys. Hover to outline a window or element, click to take it, or drag to take an area.
- Space switches to window mode. ↑ and ↓ move between an element and the element around it.
- A, R, H, N, T and B pick the arrow, box, highlight, numbered marker, text and redact tools. C changes the colour.
- ⏎ copies the image and the prompt. Esc cancels and copies nothing.
- Add ⌃ to the capture keys to save a PNG into Pictures › ShowAndAsk without copying.

Change the keys and the output in Settings, from the menu bar icon.

## Permissions

Each permission is a list in System Settings › Privacy & Security. ShowAndAsk names the list the way your macOS does.

| Permission | When it asks | Why |
| --- | --- | --- |
| Screen & System Audio Recording | At your first capture | To capture any window, element or area on your screen. Without it, you can still mark up an image you copy. ShowAndAsk records no audio. |
| System & App Protection Override on macOS 27.3 and later (Device Control and Data Access on 27.0 to 27.2, Accessibility on 26) | Only when you press A on the capture hint, once, or Allow in its Settings. It is optional. | To snap to the buttons, cards and panels inside a window. Without it, whole windows and shapes still snap. ShowAndAsk only reads where things sit on screen. It never clicks or types for you. |

If you let ShowAndAsk answer ⌘⇧3, ⌘⇧4 and ⌘⇧5, it turns off those macOS screenshot shortcuts for you, the same as the boxes in System Settings › Keyboard › Keyboard Shortcuts › Screenshots. Turning off "Use macOS screenshot keys" in its Settings turns them back on.

ShowAndAsk makes no network connections. It keeps copied shots in `~/Library/Caches/me.arianpradana.showandask` for 24 hours, and saves PNG files in `~/Pictures/ShowAndAsk` only when you ask it to.

## Uninstall

1. If ShowAndAsk answers the macOS screenshot keys, turn off "Use macOS screenshot keys" in its Settings first, so ⌘⇧3, ⌘⇧4 and ⌘⇧5 work again. You can also turn them on in System Settings › Keyboard › Keyboard Shortcuts › Screenshots.
2. Turn off Start at Login, then choose Quit from the menu.
3. Drag ShowAndAsk from Applications to the Trash.
4. To remove its settings, its cached shots and its permissions too, run:

   ```sh
   defaults delete me.arianpradana.showandask
   rm -rf ~/Library/Caches/me.arianpradana.showandask
   tccutil reset ScreenCapture me.arianpradana.showandask
   tccutil reset Accessibility me.arianpradana.showandask
   ```

   Shots you saved stay in `~/Pictures/ShowAndAsk`.

## Build from source

You need a Mac with Apple silicon on macOS 26 or later, Xcode 27, and [Bun](https://bun.sh).

```sh
bash .agents/setup
bun run install:app
```

`bun run install:app` builds `dist/ShowAndAsk.app`, copies it to Applications and opens it. It signs the app with your Developer ID certificate, the one releases use, so macOS keeps its permissions across rebuilds and releases. Without one it falls back to your Apple Development certificate, and then macOS asks again for any permission you gave a release. Without either, run `scripts/bundle.sh` and open the app in `dist/`. `scripts/release.sh` builds the DMG for a release. [AGENTS.md](AGENTS.md) lists every command and how the code is laid out, and [GOAL.md](GOAL.md) holds the goals the project measures itself against.

## Contributing

This is a personal project. Open an issue before you send a pull request.

## License

[MIT](LICENSE), © 2026 Arian Pradana.

Made by [arianjinx](https://arianpradana.me).
