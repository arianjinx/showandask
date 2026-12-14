# ShowAndAsk PRD v1: build spec for coding agents

Dec 12, 2026 · @Arian Pradana

ShowAndAsk is a macOS menu bar app that takes over ⌘⇧4 and turns a screenshot into a ready-to-paste AI prompt: capture with window and element snapping, annotate in place, type the ask, press ⏎, paste once. The MVP ships the whole loop in one overlay, built in Swift 6 (AppKit overlay, SwiftUI elsewhere) and distributed directly, notarized, outside the Mac App Store. Step one is a one-day paste-format spike, because it decides the default clipboard format.

## 1. How to read this doc

- Sections 2 to 11 say what to build. Sections 12 to 15 say how to build it. Section 15 is a block to paste into the repo as AGENTS.md or CLAUDE.md.
- Every requirement has an ID (for example CAP-3). Tickets in section 14 cite these IDs, and so should commits and PRs.
- Anything marked **Assumption** was decided here to keep the spec complete. Change it freely; it is not a confirmed decision.
- Source designs: [ShowAndAsk Figma file](https://www.figma.com/design/9JXfclyIT2dIWfNi1IzfLj), screens S1 to S8. Source research: [ShowAndAsk feasibility doc](https://claude.ai/artifact/2w3XYZCg5Qpt6EzdUYo4HX).
- Priorities: P0 ships in the MVP, P1 is the next release, P2 is designed for but not built.

## 2. Problem

People who work with AI chats and coding agents explain screen problems all day: a misaligned button, a broken state, a layout to copy. Today that takes four tools: the macOS screenshot, an annotation app or the chat's own markup, a separate typed message, and a drag or paste. The image and the words arrive separately, so the agent often misreads which part of the picture the words refer to.

Annotation features inside AI tools live in the app layer of each tool and differ everywhere. ShowAndAsk works one layer down, at the system level, so the same fast flow feeds any chat, IDE agent panel or ticket.

## 3. Users

- **Primary: the AI-heavy builder.** A developer, designer or PM on a Mac who pastes screenshots into ChatGPT, Claude, Cursor or a coding agent many times a day. Keyboard-first, notices a crop that is two pixels off. Arian is the first user.
- **Secondary: the bug reporter.** QA, support or a PM who batches several shots into one report for a person or an agent.

### User stories

1. As a builder, I want ⌘⇧4 to open ShowAndAsk so that I keep my muscle memory and stop using the system tool.
2. As a builder, I want hover to outline the exact window, card or button under my cursor so that one click gives a clean, evenly padded crop.
3. As a perfectionist, I want drag edges to snap to element edges, with a loupe and 1 px nudges, so that crops are pixel-exact.
4. As a builder, I want to drop numbered markers that create matching numbered prompt lines so that the agent knows which words go with which spot.
5. As a builder, I want one ⏎ to put the image and the prompt on the clipboard so that a single paste explains everything.
6. As a builder, I want the prompt burned into the image so that it survives chats that drop the text part of a paste.
7. As a builder, I want to drag the result into any chat, IDE or Finder so that I have a backup when paste fails.
8. As a bug reporter, I want to batch several shots into one tall image with one combined prompt so that one paste explains a whole flow (P1).
9. As a new user, I want setup to feel like one step so that permissions and key takeover don't put me off.

## 4. Goals

1. **Fast:** the overlay appears in under 100 ms and a simple annotated shot reaches a chat in about 3 seconds.
2. **Articulate:** one paste carries the picture, the marks and the ask, tied together by marker numbers.
3. **Zero migration cost:** the macOS screenshot keys and modifiers keep working the way people already know.
4. **Precise:** one-click crops land exactly on real element bounds, with even padding one key away; drag crops snap to edges at device-pixel accuracy.

## 5. Non-goals (v1)

- **Screen recording, GIF or scrolling capture.** Different pipeline, not needed for the core loop.
- **A screenshot library or history manager.** The menu shows a few recent shots only; no browsing, tagging or search.
- **Calling AI models or sending to chats directly.** ShowAndAsk stops at the clipboard and drag. No API keys, no network calls in the core loop.
- **Cloud sharing links or accounts.** Nothing leaves the Mac.
- **Mac App Store and Windows or Linux.** Accessibility is incompatible with the App Sandbox, and cross-platform is not on the v1 roadmap.
- **OCR text and on-device prompt drafting.** Planned as P2, gated to macOS 27.

## 6. Success metrics and speed budgets

### Speed budgets (P0, measured with os\_signpost in release builds)

- **Hotkey to overlay visible:** p95 under 100 ms with the app warm, on the developer's Mac.
- **Hover highlight:** follows the cursor every frame at 120 Hz on ProMotion; at least 95% of frames on time during a 10 s hover sweep.
- **Hover never blocks on Accessibility:** the highlight uses cached frames; a cache miss shows the window or Vision candidate first, then refines.
- **⏎ to clipboard ready:** p95 under 150 ms (PNG is a lazy pasteboard promise).
- **Overlay dismiss:** under 16 ms after ⏎ or Esc.
- **Idle footprint (Assumption):** under 80 MB memory and near 0% CPU while waiting in the menu bar.
- **Cold launch to menu bar icon (Assumption):** under 1 s.

### Product metrics

- **Leading, paste coverage:** with the default clipboard format, both image and prompt arrive intact in at least 6 of the 8 targets in the paste matrix (section 10).
- **Leading, snap accuracy (Assumption):** in a fixed test set of 40 targets across Chrome, Safari, Slack, VS Code, Figma and a native app, at least 90% are captured correctly with one click.
- **Lagging, adoption:** Arian uses ShowAndAsk for at least 90% of screenshots two weeks after turning on key takeover (local counter, no telemetry).
- **Lagging, speed in real use:** median capture-to-paste time of 3 s or less for a single shot with a prompt (local timing log).
- **Lagging, stability:** zero crashes and zero lost shots over two weeks of daily use.

## 7. Core flow

Everything happens in one overlay above the current app. The capture never moves into a separate editor window.

1. **Press the usual keys:** ⌘⇧4. Each display is captured once and frozen; the screen dims and the cursor becomes a crosshair.
2. **Point, click or drag:** hover outlines the window or element under the cursor; click takes it tight, P adds padding; drag draws a region whose edges snap; Space toggles window mode.
3. **Mark it up:** the toolbar docks above the selection. Arrow, box, highlight, numbered marker, text, redact.
4. **Say what you want:** the prompt field docks below. Each marker adds a matching numbered line.
5. **Copy:** ⏎ writes the image (prompt burned in) and the prompt as text to the clipboard. The overlay closes at once.
6. **Paste into your AI:** ⌘V, or drag the floating thumbnail that stays bottom-left for 6 s.

Batch branch (P1): ⌥⏎ parks the shot in the tray instead of copying; ⌘⇧4 again for the next shot; ⌘⏎ in the tray copies all shots as one image with one combined prompt. Esc at any step cancels and keeps nothing.

## 8. Feature specs by screen

### 8.1 Menu bar (Figma S2) — P0

- **MENU-1:** a template icon in the menu bar. It turns the accent color while capture is active and shows a count badge when shots wait in the tray (P1).
- **MENU-2:** the dropdown lists, each with its shortcut shown: Capture area, Capture window or element, Capture full screen, Repeat last area (P1), Tray (P1), Copy tray as one image (P1), Recent shots (P1), Settings… (⌘,), Quit ShowAndAsk (⌘Q). A header shows the app name and a status word (Ready, or the missing permission).
- **MENU-3 (P1):** the Recent row shows the last 3 shots as thumbnails; click copies again, drag drops the file.

Acceptance criteria:

- [ ] Choosing Capture area from the menu opens the same overlay as the hotkey.
- [ ] Every item's shortcut text matches the active shortcut set, including after the user records a new one.
- [ ] When Screen Recording or Accessibility is missing, the header says which, and clicking it opens the right System Settings pane.
- [ ] The app has no Dock icon (LSUIElement).

### 8.2 Capture overlay: hover snapping (Figma S3) — P0

- **CAP-1:** on hotkey, capture every display once with ScreenCaptureKit at full backing scale, and show one borderless overlay panel per display on top of everything, on all Spaces, including over full-screen apps. Panels are created at launch and kept hidden so showing them is instant.
- **CAP-2:** the frozen image is the overlay's content. All hover, snapping and annotation work on that frozen frame; nothing re-captures while the overlay is open.
- **CAP-3:** candidates come from three sources, merged into one list: windows (from the shareable-content window list, cached and refreshed on window changes), UI elements (Accessibility frames of the window under the cursor, prefetched when the overlay opens), and Vision rectangle detection on the frozen image where Accessibility gives nothing.
- **CAP-4:** hover outlines the smallest candidate that contains the cursor and is at least 24 × 24 pt (Assumption). A label above shows the element name and size in points; a breadcrumb below shows the hierarchy (for example Browser window › Page › Checkout card).
- **CAP-5:** ↑ selects the parent candidate, ↓ goes back to the child, Tab cycles candidates that overlap at the cursor.
- **CAP-6:** click (or ⏎) takes the highlighted candidate tight, with no padding. P adds padding on every side (default 16 pt, set in Settings), clamped to the display, until the overlay closes; P again takes it away. Each capture starts tight. Holding ⌥ flips the current choice for one click, and the outline previews it.
- **CAP-7:** Space toggles window mode, where only whole windows are candidates, as in the macOS tool. Hold ⌘ to outline the whole window under the cursor; ⌘-click takes it. ⌘ held from the hotkey does not count until it is released once.
- **CAP-8:** a hint bar near the bottom lists, in element mode: ⏎ Take element, ⌘ click Whole window, drag Draw area, ↑↓ Parent / child, P Add padding (No padding once it is on), esc Cancel.
- **CAP-9:** for Electron apps, set the AXManualAccessibility attribute on the target app before reading its tree. For Chrome, accept a shallow tree and rely on Vision for the rest.
- **CAP-10:** ⌘⇧3 (full screen) skips hover and goes straight to annotate with the whole display under the cursor selected.

Acceptance criteria:

- [ ] Given the app is warm, when ⌘⇧4 is pressed, then the dimmed frozen overlay is visible on every display within the 100 ms p95 budget.
- [ ] Given Accessibility is granted, when hovering a button inside a card inside a window, then the button is outlined; ↑ outlines the card; ↑ again outlines the window.
- [ ] Given Accessibility is not granted, hover still outlines windows and Vision rectangles, and the hint bar shows a one-line notice that element snapping needs Accessibility.
- [ ] Clicking a highlighted card produces a crop equal to its frame.
- [ ] After P, or with ⌥ held, clicking it produces a crop exactly 16 pt larger than its frame on each side, unless clamped by the display edge.
- [ ] The highlight never lags behind the cursor while an Accessibility lookup is in flight.
- [ ] Content that macOS hides from capture (protected video, secure fields) shows as macOS returns it; ShowAndAsk does not crash or hang.

### 8.3 Capture: drag selection (Figma S4) — P0

- **SEL-1:** dragging draws a selection. Each edge snaps to nearby candidate edges and to equal-padding positions around the candidate inside, within 6 pt (Assumption). Pink guide lines and distance labels in px show why it snapped, plus an Equal padding label when all four sides match.
- **SEL-2:** hold ⌘ to turn snapping off. ⇧ locks a square. ⌥ draws from the center. Hold Space to move the whole selection. These match the macOS tool.
- **SEL-3:** a loupe near the cursor magnifies the frozen pixels and shows x, y coordinates. A size label shows width × height.
- **SEL-4:** after release, the selection has 4 corner handles. Arrow keys nudge the active edge by 1 pt, ⇧+arrow by 10 pt. All selection edges round to the device pixel grid.
- **SEL-5:** a selection is limited to one display in v1 (cross-display stitching is P2).

Acceptance criteria:

- [ ] Dragging near a card edge snaps to it and shows a pink guide with the distance; holding ⌘ releases the snap.
- [ ] On a 2x display, the exported image width in pixels is exactly selection width in points × 2.
- [ ] A drag smaller than 4 × 4 pt counts as a click and takes the hovered candidate (Assumption).
- [ ] Dragging past the display edge clamps to it.

### 8.4 Annotate in place (Figma S5) — P0

- **ANN-1:** after a capture, the selection stays frozen in place. The toolbar docks above it and the prompt panel below. If there is no room, either flips to the other side or moves inside the selection's display bounds.
- **ANN-2:** tools, one key each: A arrow (default), R box, H highlight, N numbered marker, T text, B redact. C cycles color through red, yellow, blue, green. ⌘Z undoes, ⇧⌘Z redoes. Tool keys work only while the prompt is not focused.
- **ANN-3:** click selects an annotation; drag moves it; its handles resize it; Delete removes it.
- **ANN-4:** redact pixelates the area. The pixels are destroyed in every export, never only covered by a layer that could be removed. The mosaic keeps only the area's mean color, so text under it cannot be rebuilt from block averages.
- **ANN-5:** dropping a marker places the next number (1, 2, 3…), appends a prompt line starting with that number and a full stop, and moves the text cursor to that line. Deleting a marker renumbers later markers and their matching line prefixes.
- **ANN-6:** the selection handles still work in annotate mode; resizing re-crops from the frozen frame and keeps annotations at their screen positions. Drag the size label, or hold Space and drag inside, to move the selection; marks stay on their pixels, and one move is one undo step.
- **ANN-7:** a size label beside the selection shows width × height in points and the scale (for example 520 × 360 · @2x).

Acceptance criteria:

- [ ] Pressing R then dragging draws a box in the current color; C changes the color of new annotations, and of the selected one if any.
- [ ] Typing A while the prompt is focused types the letter A and does not change tools.
- [ ] Placing 3 markers gives prompt lines 1., 2., 3.; deleting marker 2 leaves markers 1 and 2 and lines 1. and 2., with the old line 3 text now on line 2.
- [ ] A redacted area in the exported PNG has no recoverable original pixels (test compares against the source region).
- [ ] Rearranging the pixels under a redaction leaves the exported PNG unchanged.
- [ ] 50 undo steps are kept (Assumption).

### 8.5 Prompt panel (Figma S5) — P0

- **PRM-1:** a dark panel docked under the selection, labelled Prompt for your AI, with a multi-line text field, and buttons: Drag out, Cancel (esc), Add to tray (⌥⏎, P1), Copy (⏎).
- **PRM-2:** Tab moves focus between the prompt and the canvas tools. Placing a marker focuses the prompt.
- **PRM-3:** ⏎ copies and closes, even while typing. ⇧⏎ inserts a new line.
- **PRM-4:** the panel grows with the text up to 8 lines, then scrolls (Assumption).

Acceptance criteria:

- [ ] ⏎ in the prompt runs Copy; ⇧⏎ adds a line.
- [ ] Drag out starts a file drag of the current render without closing until the drop completes.
- [ ] An empty prompt is allowed; the copy then has no caption bar and no text item.

### 8.6 Output: copy, caption and thumbnail (Figma S6) — P0

- **OUT-1:** on ⏎, flatten the crop and annotations into one image at the export scale (default 2x), add the caption bar if enabled and the prompt is not empty, and write the clipboard as section 10 specifies. Close the overlay immediately; finish encoding lazily.
- **OUT-2: caption bar.** A dark bar under the image, full image width, with a small PROMPT label and each prompt line. Lines that start with a marker number show a filled circle in that marker's color with the number, matching the marker on the image. Text wraps; the bar grows to fit.
- **OUT-3:** a floating thumbnail appears bottom-left of the active display for 6 s. Hover pauses the timer, a swipe or drag left dismisses it, dragging it into any app drops the PNG file, clicking it (or E while hovering it) reopens the shot for editing.
- **OUT-4 (P1):** holding ⌃ when the capture starts saves a PNG to \~/Pictures/ShowAndAsk instead of copying. A setting saves a file on every copy (off by default). The ⌃ is held with the capture key itself (⌃⇧⌘4), which ShowAndAsk registers beside each capture key unless another action owns it. A second file in the same second gets a number (`… at 18.30.05 2.png`); a saved file is never overwritten and never swept.
- **OUT-5:** Esc in any phase closes the overlay and writes nothing.

Acceptance criteria:

- [ ] After ⏎, the overlay is gone within 16 ms, and ⌘V in TextEdit pastes the image, in a plain-text field pastes the prompt.
- [ ] With caption on, the pasted image shows the prompt lines with marker numbers in matching colors.
- [ ] With caption off, the image has no bar, and the prompt still goes on the clipboard as text if Also copy the prompt as text is on.
- [ ] Dragging the thumbnail into Finder creates a PNG file named ShowAndAsk YYYY-MM-DD at HH.MM.SS.png (Assumption).
- [ ] Reopening from the thumbnail restores annotations and prompt as editable objects, not a flattened image.

### 8.7 Tray (Figma S7) — P1

- **TRAY-1:** ⌥⏎ parks the shot (image, annotations, prompt) in the tray instead of copying. The menu bar icon shows the count.
- **TRAY-2:** ⌘⇧5 opens the tray panel from anywhere: a floating panel with one row per shot (thumbnail, Shot N label, first prompt line). Drag rows to reorder, Delete removes, double-click reopens for editing.
- **TRAY-3:** Copy all as one (⌘⏎) stitches shots into one tall image, each labelled Shot 1, 2, 3, and joins prompts in order, each block headed Shot N. Drag all drags the stitched file. Clear empties the tray after confirmation.
- **TRAY-4:** the tray survives closing the panel but not quitting the app (Assumption).

Acceptance criteria:

- [ ] Three parked shots copy as one image with three labelled sections and a prompt with three Shot headings in tray order.
- [ ] Reordering rows changes both the stitch order and the prompt order.

### 8.8 First launch, permissions and key takeover (Figma S1) — P0

- **ONB-1:** first launch shows one window: Use your screenshot keys for ShowAndAsk? It lists the four mappings (⌘⇧4 area, ⌘⇧4 then Space window or element, ⌘⇧3 full screen, ⌘⇧5 tray) and two buttons: Use my screenshot keys (primary) and Not now, use ⌘⇧2.
- **ONB-2:** choosing takeover opens System Settings at Keyboard › Keyboard Shortcuts › Screenshots with a short pointer to the boxes to untick. ShowAndAsk polls the system shortcut state and confirms as soon as the keys are free (target: whole step about 10 s).
- **ONB-3:** after the keys step, request Screen Recording, then Accessibility, each with one sentence on why. Accessibility is optional: without it, element snapping falls back to windows and Vision.
- **ONB-4:** Not now registers the fallback set (section 9) and leaves the system tool untouched.
- **ONB-5:** a line says the user can switch back anytime in Settings › Shortcuts.

Acceptance criteria:

- [ ] With the system screenshot shortcuts still on, ShowAndAsk does not claim ⌘⇧3/4/5 and shows the takeover step as unfinished in Settings.
- [ ] After the user unticks the boxes, ShowAndAsk detects it within 2 s and registers the keys without a relaunch.
- [ ] Denying Screen Recording leaves the app running, with the menu header pointing to the fix; capture shows an explanation instead of a black overlay.
- [ ] Turning takeover off in Settings unregisters ⌘⇧3/4/5, registers the fallback set and tells the user they can re-enable the system shortcuts, with a button that opens the pane.

### 8.9 Settings (Figma S8) — P0

- **SET-1:** a SwiftUI settings window with sections General, Shortcuts, Capture & snapping, Output.
- **SET-2: Shortcuts.** A Use macOS screenshot keys switch that flips the whole set between takeover and fallback. Each action has a recorder: click, press a new combo, saved. Conflicts with another ShowAndAsk action are rejected with a message.
- **SET-3: Output.** Burn the prompt into the image (on), Also copy the prompt as text (on), Save a PNG file too (off, P1), Export scale 1x or 2x (2x).
- **SET-4: Capture & snapping.** Snap padding around elements (16 pt, stepper 0 to 64), Edge snapping on or off (on).
- **SET-5: General.** Launch at login (on, Assumption), Check for updates automatically (on).

Acceptance criteria:

- [ ] Every setting persists across relaunch.
- [ ] Changing padding to 24 pt changes the next padded one-click crop (P) to 24 pt per side.
- [ ] Recording a new shortcut updates the menu labels and hint bars immediately.

## 9. Keyboard shortcut map

### Global, takeover set (default after onboarding)

- **⌘⇧4:** capture area with hover snapping.
- **⌘⇧4 then Space:** window or element mode.
- **⌘⇧3:** capture full screen, then annotate.
- **⌘⇧5:** open tray (P1).
- **⌥⌘⇧4:** repeat last area (P1).

### Global, fallback set (Assumption beyond ⌘⇧2, which the design names)

- **⌘⇧2:** capture area. Space switches to window or element mode.
- **⌥⌘⇧2:** capture full screen.
- **⌃⌘⇧2:** open tray (P1).

### In capture (S3, S4)

- **Click or ⏎:** take highlighted element tight.
- **P:** padding on or off until the overlay closes.
- **⌥-click:** the other padding choice, for one click.
- **Drag:** draw area. ⇧ square, ⌥ from center, hold Space to move, hold ⌘ for no snapping.
- **↑ / ↓:** parent / child element. **Tab:** next overlapping candidate.
- **Arrows / ⇧+arrows:** nudge active edge 1 pt / 10 pt.
- **Space (before drag):** toggle window mode.
- **⌃ held at start (P1):** save a file instead of copying.
- **esc:** cancel.

### In annotate (S5)

- **A R H N T B:** arrow, box, highlight, marker, text, redact. **C:** next color.
- **⌘Z / ⇧⌘Z:** undo / redo. **Delete:** remove selected annotation.
- **Tab:** focus prompt or tools.
- **⏎:** copy and close. **⇧⏎:** new line in prompt. **⌥⏎:** add to tray (P1). **esc:** cancel.

### Tray (P1)

- **⌘⏎:** copy all as one. **Delete:** remove row. **Double-click:** reopen.

## 10. Clipboard and drag-out formats

### Clipboard on Copy (P0, default until the spike decides)

One pasteboard item with these types, in this order:

1. **public.png:** the rendered image, provided lazily through a data provider. If the app is about to quit or loses the pasteboard before a reader asks, it writes the data eagerly.
2. **public.utf8-plain-text:** the prompt text exactly as typed (only if non-empty and Also copy the prompt as text is on).
3. **public.file-url:** a temp PNG in the app's caches folder, for apps that only accept files. Temp files older than 24 h are deleted at launch, before each new shot, and every hour while the app runs (Assumption).

The item is written for this Mac only (`currentHostOnly`), so a shot and its prompt never sync to the user's other devices through Universal Clipboard.

The spike (ticket T0) tests alternatives: separate items for image and text, an HTML type that embeds the image and the text, and a two-step paste. The winner becomes the default and this section is updated.

### Two-step paste (P1)

An option that posts ⌘V for the image, swaps the clipboard to the text, and posts ⌘V again into the front app. It needs Accessibility (event posting) and is off by default unless the spike shows it is needed.

### Drag-out (P0)

Thumbnail, Drag out button and tray rows drag a PNG file URL plus image data, so browsers, Slack, Cursor, VS Code and Finder all accept it.

### Paste matrix to record in the spike

For each target, record whether the image arrived, whether the text arrived, and their order: ChatGPT Mac app, chatgpt.com in Safari, Claude Mac app, claude.ai in Chrome, Cursor agent panel, VS Code chat panel, Slack Mac app, Gemini in Chrome.

## 11. Edge cases

- **Multiple displays:** capture all displays on hotkey; each has its own overlay; selections stay on one display; mixed 1x and 2x displays export at each display's own scale.
- **Spaces, full-screen apps, Stage Manager:** the overlay joins all Spaces and shows above full-screen apps; window candidates come from the window list, not Stage Manager thumbnails.
- **Notch and menu bar:** the overlay covers the menu bar and notch area; capture includes the menu bar when selected.
- **Hotkey pressed while the overlay is open:** ignored, except ⌘⇧3 switches to full screen.
- **Permission revoked while running:** the next capture detects it, shows the reason and a button to System Settings; no crash.
- **Accessibility slow or hung target app:** each lookup has a 50 ms timeout (Assumption); on timeout use window and Vision candidates.
- **Protected content:** DRM video or secure input fields capture as macOS returns them (often black); no special handling.
- **Huge selections:** a full 6K display at 2x is allowed; the caption bar scales its font with image width so it stays readable (Assumption: 1.4% of image width, minimum 13 pt, so 26 px at 2x).
- **Long prompts:** the caption wraps fully; no truncation in the image.
- **More than 9 markers:** numbers continue (10, 11…); the marker circle widens to fit.
- **Light and dark mode:** overlay chrome follows the system; the caption bar is always dark for contrast.
- **Clipboard managers:** if another app reads the clipboard immediately, the lazy PNG is encoded then; budgets still apply to closing the overlay, not to the reader.
- **App quit during annotate:** the shot is discarded, as with Esc.
- **System screenshot keys still enabled with takeover on:** ShowAndAsk warns in the menu header and Settings instead of fighting the system.

## 12. Technical architecture

### Stack (from the feasibility research)

- **Language and tools:** Swift 6.4 with strict concurrency, Xcode 27. Deployment target macOS 26; macOS 27-only features behind availability checks.
- **App shell:** SwiftUI MenuBarExtra, settings and onboarding, Observation for state.
- **Overlay and annotation:** AppKit NSPanel per display at screen-saver level, Core Animation layers (frozen image as layer contents, CAShapeLayer for outlines and annotations), Core Text for labels and the caption.
- **Capture:** ScreenCaptureKit (SCScreenshotManager), one frozen capture per display on hotkey, sized in pixels not points. CGWindowListCreateImage returns gray on macOS 27, so it must not be used.
- **Snapping:** Accessibility API (element at position, AXFrame, parents) plus Vision rectangle detection, merged into one candidate list.
- **Hotkeys:** Carbon RegisterEventHotKey behind a small wrapper (needs no permission).
- **Output:** NSPasteboard with a lazy PNG data provider, NSDraggingSource for drag-out.
- **Distribution:** Developer ID signing, hardened runtime, notarization, Sparkle 2 for updates. No App Sandbox (Accessibility needs it off).

### Performance design

- Create overlay panels and layers at launch; show and hide them, never create on hotkey.
- Keep the window list cached and refreshed on window change notifications.
- On overlay open, prefetch Accessibility frames for the window under the cursor on a background task, depth-limited (Assumption: depth 12, at most 2,000 elements), and run Vision on the frozen image in parallel.
- Hover hit-testing runs on an in-memory spatial index of candidate rects on the main thread, under 1 ms per frame.
- Render the final image off the main thread; the pasteboard gets a promise immediately.
- Instrument every budget in section 6 with os\_signpost intervals, and show them in a debug-only timing HUD.

### Permissions

- **Screen & System Audio Recording:** required. Requested in onboarding; checked before every capture.
- **Accessibility:** optional but recommended; enables element snapping and two-step paste.
- **Keyboard shortcuts:** not a permission, but takeover needs the user to untick the system screenshot shortcuts.

### Privacy

- No network calls except Sparkle update checks. No analytics. Metrics in section 6 are local only, written to a log file the user can open from Settings (Assumption).

## 13. Roadmap

### Phase 0: paste spike (1 day)

Build PasteLab, run the paste matrix, decide the default clipboard format and whether two-step paste is a setting or the default. Output: docs/paste-matrix.md.

### Phase 1: MVP (P0)

Menu bar app, hotkeys with takeover onboarding, frozen capture, window and element snapping, drag with edge snapping and loupe, annotation tools, prompt with marker linking, caption bar, copy, drag-out, thumbnail, settings, signed and notarized build with Sparkle.

### Phase 2: batch and power use (P1)

Tray and Copy all as one, Recent shots in the menu, Repeat last area, ⌃ to save a file, two-step paste, AI-size export that caps the long edge for lighter pastes.

### Phase 3: bleeding edge (P2)

On-device Foundation Models (macOS 27) to draft the prompt or name markers from the screenshot, Vision OCR with an include on-screen text option, cross-display selections, an optional Rust core via UniFFI if a Windows version is ever planned, and a GPUI annotation-canvas experiment.

## 14. Build plan for coding agents

### Where agents can and can't build

Cloud coding agents usually run on Linux, where AppKit, ScreenCaptureKit and Accessibility don't exist. So the code is split: pure logic lives in ShowAndAskCore, a Swift package with no Apple UI imports that builds and tests on Linux. Everything else builds and tests on macOS CI. Overlay feel, permissions and the paste matrix need manual checks on a real Mac.

### Repo layout

```
showandask/
  AGENTS.md                 agent brief (section 15)
  project.yml               XcodeGen spec; never hand-edit the .xcodeproj
  App/                      macOS app target (SwiftUI shell, AppKit overlay)
    ShowAndAskApp.swift       MenuBarExtra, app lifecycle
    Overlay/                OverlayPanel, CaptureController, AnnotateController
    Onboarding/             first launch, permission and takeover flow
    Settings/               SwiftUI settings views
    Thumbnail/ Tray/        floating panels
  Packages/
    ShowAndAskCore/           pure Swift, builds on Linux
      Geometry/             Rect, Edge, pixel-grid rounding
      Snap/                 SnapEngine, CandidateIndex, hierarchy navigation
      Annotation/           Annotation model, UndoStack, MarkerNumbering
      Prompt/               PromptComposer (markers to lines, tray joining)
      Shortcuts/            ShortcutSet, conflict rules
      Settings/             SettingsModel (Codable)
    ShowAndAskMac/            macOS-only modules
      Capture/              ScreenCaptureKit frozen capture, window list
      Accessibility/        AX tree prefetch, Electron flag, timeouts
      Vision/               rectangle detection to candidates
      Render/               flatten, redact, caption bar, stitching
      Output/               pasteboard writer, drag source, file saver
      Hotkeys/              Carbon wrapper, system shortcut state reader
      Telemetry/            os_signpost helpers, timing HUD
  Tools/PasteLab/           spike app for Phase 0
  Tests/Fixtures/           frozen screenshots and candidate JSON for tests
  docs/                     paste-matrix.md, qa-checklist.md, decisions.md
  .github/workflows/ci.yml  Linux job for ShowAndAskCore, macOS job for all
```

### Milestones and tickets

Each ticket is small enough for one agent session and ends in a verifiable check. Do them in order inside a milestone.

**M0: spike**

- **T0.1** Create PasteLab: a tiny macOS app with buttons that write each clipboard variant from section 10 using a fixture image and prompt. Done when every variant writes without errors.
- **T0.2** Add the two-step paste variant behind an Accessibility check. Done when it pastes image then text into TextEdit.
- **T0.3** Manual: run the paste matrix and fill docs/paste-matrix.md. Done when all 8 targets have a result for each variant and a recommended default is written in docs/decisions.md.

**M1: skeleton**

- **T1.1** Repo, XcodeGen project, ShowAndAskCore package, CI with a Linux job (swift test on ShowAndAskCore) and a macOS job (build and test all). Done when both jobs pass on an empty test.
- **T1.2** Menu bar app with the menu from MENU-2 (disabled items allowed), no Dock icon. Done when it launches to the menu bar.
- **T1.3** Hotkey wrapper and fallback shortcut set. Done when ⌘⇧2 logs a capture request and a unit test covers ShortcutSet conflicts.
- **T1.4** Permission checks for Screen Recording and Accessibility with the menu header states. Done when revoking either updates the header on the next menu open.

**M2: capture and window snapping**

- **T2.1** Frozen capture per display at backing scale. Done when a debug command saves each display's PNG at the correct pixel size.
- **T2.2** Pre-created overlay panels showing the frozen image, dimmed. Done when the hotkey-to-visible signpost p95 is under 100 ms over 50 runs.
- **T2.3** Window candidates and hover outline with label and size. Done when hovering outlines windows and Esc closes.
- **T2.4** Click to take with padding; ⌥-click tight; render crop; write PNG to clipboard. Done when pasting into TextEdit shows the exact crop, and a Core test checks padding and clamping math.

**M3: element snapping and precision**

- **T3.1** SnapEngine and CandidateIndex in Core: smallest-containing pick, minimum size, parent/child, Tab cycling. Done when fixture-based tests pass on Linux.
- **T3.2** Accessibility prefetch with depth and time limits, Electron flag. Done when hovering elements in Safari, Slack and a native app outlines them, and lookups never block the main thread (verified with signposts).
- **T3.3** Vision rectangles merged into candidates. Done when a Chrome page with a shallow tree still outlines cards.
- **T3.4** Drag selection with edge snapping, guides, distance labels and ⌘ to disable. Done when Core tests cover snap thresholds and equal padding.
- **T3.5** Loupe, size label, handles, arrow nudges, pixel-grid rounding. Done when a 2x export is exactly 2× the point size.

**M4: annotate**

- **T4.1** Annotation model, UndoStack and MarkerNumbering in Core. Done when renumbering and undo tests pass on Linux.
- **T4.2** Toolbar and tools A R H N T with C colors, select, move, resize, delete. Done when each tool draws and undo works.
- **T4.3** Redact tool with destructive pixelation in Render. Done when a test proves no original pixels remain in the region.
- **T4.4** Toolbar and panel docking with flip rules. Done when a selection at the top or bottom edge keeps both on screen.

**M5: prompt and output**

- **T5.1** Prompt panel, Tab focus rules, ⏎ and ⇧⏎. Done when typing tool letters in the prompt never switches tools.
- **T5.2** PromptComposer: marker lines in Core. Done when placing and deleting markers keeps lines in sync in tests.
- **T5.3** Caption bar render with matching marker colors. Done when a snapshot test matches the reference image.
- **T5.4** Pasteboard writer with the format chosen in M0, lazy PNG, eager write on quit. Done when the ⏎-to-ready p95 is under 150 ms and the paste matrix default still passes.
- **T5.5** Floating thumbnail: 6 s timer, hover pause, swipe dismiss, file drag, click to reopen editable. Done when the drag drops a file in Finder and reopening restores objects.

**M6: onboarding and settings**

- **T6.1** System shortcut state reader for the screenshot shortcuts. Done when it correctly reports on and off after toggling them in System Settings (manual check).
- **T6.2** First-launch window, deep link to the Screenshots shortcuts pane, polling and confirmation. Done when the whole flow takes under 15 s for a first-time tester.
- **T6.3** Settings window with all P0 settings and shortcut recorders. Done when every setting persists and changes take effect without relaunch.

**M7: release**

- **T7.1** Hardened runtime, Developer ID signing, notarization script, DMG. Done when a fresh Mac opens the app without a Gatekeeper warning.
- **T7.2** Sparkle 2 with a signed appcast. Done when version 0.1.1 updates a running 0.1.0.
- **T7.3** docs/qa-checklist.md run end to end on two Macs (one with two displays). Done when every acceptance criterion in section 8 is ticked.

**M8 (Phase 2):** tray, recent shots, repeat last area, ⌃ save file, two-step paste setting, AI-size export. Write tickets from section 8.7 and section 13 in the same style.

### Test strategy

- **Unit (Linux and macOS):** Swift Testing in ShowAndAskCore for geometry, snapping, numbering, prompt composition, shortcut conflicts and settings coding. Target over 85% line coverage in Core (Assumption).
- **Fixtures:** recorded candidate trees (JSON) and frozen screenshots from real apps, so snapping is tested without live Accessibility.
- **Render snapshots (macOS):** compare caption bar, redaction and stitching renders to reference PNGs with a small tolerance.
- **Performance (macOS):** XCTest performance tests and signpost checks for each budget in section 6; CI fails if a budget regresses by more than 20%.
- **Manual QA on a real Mac:** overlay feel, permissions, takeover onboarding, multi-display, and the paste matrix, tracked in docs/qa-checklist.md.

### Definition of done for any ticket

- Builds with zero warnings under Swift 6 strict concurrency.
- Tests added or updated and passing in CI.
- Cites the requirement IDs it covers.
- No new network calls, no analytics, no sandbox entitlement.
- Docs updated if behavior or a decision changed.

## 15. Agent brief (paste as AGENTS.md or CLAUDE.md)

```markdown
# ShowAndAsk — agent brief

ShowAndAsk is a macOS menu bar app: hotkey (⌘⇧4 after takeover) → frozen capture →
window/element snapping → annotate in place → prompt → ⏎ copies image + prompt.
The PRD (ShowAndAsk PRD v1) is the source of truth. Cite requirement IDs (CAP-3, OUT-2…)
in commits and PRs.

## Stack
- Swift 6.4, strict concurrency, Xcode 27, deployment target macOS 26.
- AppKit NSPanel + Core Animation for the overlay; SwiftUI for menu, settings, onboarding.
- ScreenCaptureKit only. Never use CGWindowListCreateImage (gray on macOS 27).
- Accessibility + Vision for snapping. Carbon RegisterEventHotKey for hotkeys.
- Direct distribution: Developer ID, hardened runtime, notarized, Sparkle 2. No App Sandbox.

## Layout
- Packages/ShowAndAskCore: pure Swift, no AppKit/SwiftUI/ScreenCaptureKit imports.
  Must build and test on Linux: `swift test --package-path Packages/ShowAndAskCore`.
- Packages/ShowAndAskMac: macOS-only modules (Capture, Accessibility, Vision, Render,
  Output, Hotkeys, Telemetry).
- App/: the app target. project.yml is the XcodeGen spec; regenerate, never hand-edit
  the .xcodeproj.

## Rules
- Put any logic that can be pure into ShowAndAskCore and test it there.
- Speed budgets are requirements: hotkey→overlay p95 < 100 ms, ⏎→clipboard p95 < 150 ms,
  hover at 120 Hz. Wrap each in os_signpost. Never create windows or capture on hover.
- Never block the main thread on Accessibility; use cached frames and timeouts.
- Redaction must destroy pixels in every export.
- No network calls except Sparkle; no analytics; no new dependencies without a note
  in docs/decisions.md.
- Never commit certificates, notarization credentials or Sparkle private keys.
- If you are on Linux, change and test Core only, and say which macOS checks remain.
- Anything you can't verify (overlay feel, permissions, paste results) goes into
  docs/qa-checklist.md for a human to run.

## Done means
Zero warnings, tests pass in CI, requirement IDs cited, docs updated.
```

## 16. Open questions

- **Product or personal tool (Arian, non-blocking):** is ShowAndAsk for your own use first, or a product to sell? This sets pricing, licensing and whether the adoption metrics should be about other users.
- **Apple Developer account (Arian, blocking for M7):** notarization and Developer ID signing need a paid Apple Developer membership. Do you have one, and which team should sign?
- **Bundle ID and final name (decided):** the app is ShowAndAsk, with the bundle ID `me.arianpradana.showandask`. It was called Snapnote until the name turned out to be taken by other apps and a pending US trademark.
- **Minimum macOS (Arian, non-blocking):** macOS 26 is the assumed floor. Raise it to 27 only if you want the on-device model features in v1.
- **Fallback shortcut set (Arian, non-blocking):** the design names ⌘⇧2; the full set in section 9 is an assumption.
- **Default clipboard format (engineering, blocking for T5.4):** answered by the M0 spike.

## 17. Sources

- [ShowAndAsk Figma file](https://www.figma.com/design/9JXfclyIT2dIWfNi1IzfLj): screens S1 to S8, flow and UX notes.
- [ShowAndAsk feasibility doc](https://claude.ai/artifact/2w3XYZCg5Qpt6EzdUYo4HX): stack choice, API notes and risks, with its own linked sources.
- [ScreenCaptureKit SCScreenshotManager (Apple)](https://developer.apple.com/documentation/screencapturekit/scscreenshotmanager)
- [CGWindowListCreateImage gray on macOS 27 (Apple forums)](https://developer.apple.com/forums/thread/849969)
- [Accessibility vs App Sandbox (Apple forums)](https://developer.apple.com/forums/thread/780626)
- [Electron AXManualAccessibility (GitHub)](https://github.com/electron/electron/pull/26183)
- [Pasting files on the web (web.dev)](https://web.dev/articles/clipboard/paste-files)
