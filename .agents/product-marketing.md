# Product Marketing Context

**Document version:** v1
**Last updated:** 2026-12-12

Source of truth for facts: `docs/PRD.md`. Every claim below comes from it. Copy may not add a number or a claim that is not here or in the PRD.

## Brief

1. **Positioning.** ShowAndAsk is a macOS menu bar app for people who explain screen problems to an AI chat or coding agent many times a day. It takes over ⌘⇧4 and turns a screenshot into a ready-to-paste AI prompt.
2. **The one promise.** One paste carries the picture, your marks and your words, tied together by marker numbers.
3. **The big idea.** The keys you already press. ⌘⇧4 stays ⌘⇧4, and what comes out is a prompt, not just a picture.
4. **Reader.** A keyboard-first builder on a Mac who notices a crop that is two pixels off and has no patience for a four-tool routine.
5. **Headline job.** Name the keys and the promise in plain words. In-app screens stay short: one promise line, then one clear action.
6. **Proof.** Facts the PRD sets and the app delivers:
   - the same ⌘⇧4, ⌘⇧3 and ⌘⇧5 keys, or ⌘⇧2 if the user keeps the macOS tool (ONB-1, ONB-4)
   - hover outlines the window or element under the cursor, and one click takes it with even padding (CAP-4, CAP-6)
   - numbered markers add matching numbered prompt lines (ANN-5)
   - ⏎ puts the image, with the prompt burned in, and the prompt as text on the clipboard (OUT-1)
   - nothing leaves the Mac: no network calls, no analytics, no accounts (section 5, section 12)
7. **The product is the hero.** Show what the keys do. No praise adjectives.

## Product Overview

**One-liner:** Press ⌘⇧4, mark it up, type your ask, paste once.
**What it does:** Capture with window and element snapping, annotate in place, type the prompt, press ⏎. The image and the prompt go to the clipboard together, or out by drag.
**Product category:** Mac screenshot tool for AI prompts.
**Product type:** Native macOS menu bar app, distributed outside the Mac App Store.
**Business model:** Not decided. The app is free and open source under MIT, as a notarized DMG on GitHub Releases.

## Target Audience

**Primary use case:** Showing an AI chat or coding agent exactly which part of the screen the words are about.
**Jobs to be done:**
- point at a button, card or window and say what is wrong with it
- send the picture and the ask in one paste
- get a pixel-exact crop without a second app

## Problems & Pain Points

**Core problem:** Today it takes four tools: the macOS screenshot, an annotation app, a typed message and a drag or paste. The image and the words arrive apart, so the agent misreads which part the words mean.
**Why alternatives fall short:** Markup inside each AI tool differs from tool to tool and lives in that one app.

## Switching Dynamics

**Push:** Four tools for one question.
**Pull:** One key, one paste, any chat.
**Habit:** ⌘⇧4 muscle memory. ShowAndAsk keeps it.
**Anxiety:** Losing the macOS screenshot tool, and granting Screen Recording. Answer: ⌘⇧2 instead, switch back anytime in Settings, and nothing leaves the Mac.

## Customer Language

**Words to use:** screenshot keys, capture, mark up, prompt, paste, window, element, area.
**Words to avoid:** praise adjectives (powerful, seamless, magic), "AI-powered" (ShowAndAsk calls no AI model).
**Glossary:**

| Term | Meaning |
|------|---------|
| Takeover | ShowAndAsk answers ⌘⇧3, ⌘⇧4 and ⌘⇧5 in place of the macOS tool |
| Fallback keys | ⌘⇧2 and its set, used while macOS keeps its keys |
| Element | A button, card or panel inside a window, found through Accessibility |
| Tray | Shots parked to copy as one image (P1, not built yet) |

## Brand Voice

Plain, short and exact. Talk like a builder showing a friend a shortcut. Say what a key does, then stop. Errors say what happened and what to do, without blame.

## Proof Points

No metrics, customers or testimonials yet. Do not invent any.

## Goals

**Conversion action:** Finish first launch with the screenshot keys taken over and Screen Recording allowed, then press ⌘⇧4.

## Learnings

| Date | Learning | Evidence | Applies to | Status |
|------|----------|----------|------------|--------|

## Changelog

- v1 (2026-12-12): Initial context, drafted from the PRD for the onboarding copy pass.
