# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack

Confirmed in the brainstorming round (2026-10-26):
- Wallpaper: one flat drawing in four times of day, made by a script (canvas 2D + WebGL grade) and shown natively; what changes on it is drawn by the app through the same grade (until 2026-12-30 it was a Blender room in a web view).
- Island and pet: one native Swift menu-bar app ("Guardia", called Kamar until revision round 5), sprites pre-rendered from the same art pipeline so runtime stays light (the Mac has 8 GB RAM).
- Menu bar: the macOS menu bar auto-hides; the island carries the time and battery (SketchyBar was retired in revision round 3).
- Windows: floating, as macOS draws them (JankyBorders' ink outlines were retired on 2026-12-30); macOS 26 native tiling instead of a tiling manager.
- App themes: VS Code + Ghostty terminal, black. Chrome and Spotify keep their own looks since 2026-12-30. Discord excluded (client mods break its ToS).
- One token file (`design/tokens.json`) is the material list; scripts generate every tool's config from it.

## Users

One person: the owner of this MacBook Air M1 (no notch, macOS 26.3, 2560×1600). Codes, studies, and listens to Spotify on it daily. Writes in Indonesian. Wants the desktop to stop feeling monotonous.

## Product Purpose

Turn the whole Mac desktop into one lived-in room drawn as a comic printed on old paper (the art direction in DESIGN.md). Success: the desktop feels warm and inhabited at a glance, changes with the time of day, and never gets in the way of work.

## Positioning

The desktop is the room, not a theme on top of macOS: widgets are objects in the room (a cork board of sticky notes, a printed GitHub sheet, dials, a ping screen), the pets live there, and the light follows the time of day.

## Operating Context

- The wallpaper is mostly covered by app windows, so the notes can be reached from the island too.
- The Dock stays at the bottom (53 px tiles); the room's floor lies just above it, where the pets live.
- No notch: the "dynamic island" is a black pill at the top centre of the screen. ⌘Space or a click opens a search (apps, files, commands, notes, timers and alarms, focus mode, and the user's own transcript and chess apps).
- macOS appearance is currently Dark; the tools are black at any time of day, only the room changes with it.

## Capabilities and Constraints

- Everything must be reversible: install by symlink, an uninstall script restores prior settings.
- Runtime budget: no web view, animation capped at low fps, nothing while covered.
- No permission-hungry features without need: typing reactions use idle-time APIs (no Input Monitoring); Spotify state comes from its distributed notifications; playback control asks Automation consent once.
- Never install from unverified sources (the ScreenKit repo in the first reference list was a malware lure and was dropped).

## Brand Commitments

DESIGN.md is binding and owned by the user: "a comic printed on old paper" — banded cel shading, hand-inked dark-brown lines (#2B1C14, never black), faded print grade, paper grain, late-afternoon sun as the default mood, pixel art only for people in pictures. It is never overwritten by tooling.

## Evidence on Hand

No user-supplied artwork; `references/` is empty. All illustration is authored in code for this project.

## Product Principles

1. The room is one coherent world of ink and paper; the tools above it (island, editor, terminal) are black and quiet. The two never mix.
2. Alive but calm: motion is slow, ambient, and tied to real signals (time, music, typing), never decorative noise.
3. Work comes first: nothing steals focus, clicks, or battery the user would notice.
4. One source of truth: change a colour once in the material list and every tool follows.
