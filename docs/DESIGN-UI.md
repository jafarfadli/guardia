# DESIGN-UI: everything above the wall

`DESIGN.md` is for the wall: the room, the notes on it, the cats. This is for what floats above windows (the island and its pages) and for the tools dressed to match (VS Code, Ghostty). The two never mix: no ink outlines, paper or hand lettering here, no black glass there.

## Principles

1. **It belongs to macOS.** San Francisco, SF Symbols, native menus, native text fields, system behaviour for every key that has one.
2. **One place, one list.** Everything is reached from the island by opening it and typing. A page asks for one thing.
3. **Nothing to memorise.** The keys that work right now are written in the bottom line. Whatever a key does, a click or a right click does too.
4. **One step back.** Esc and the round button at the left go back exactly one step; from the first page they close.
5. **Quiet.** Folded, the island shows the time and at most two things that are going on. It redraws only when something it shows has changed.

## Colour

| Use | Value |
|---|---|
| Folded island | `#000000` |
| Open island | `#0E0E0F` |
| Edge | white 16%, 0.75 pt |
| Tile, card / pointed at or chosen | white 8% / 13% |
| Text, second line, placeholder | white 96% / 62% / 48% |

Colour is a signal, never decoration: **red** stops or records, **green** is on, **orange** counts down or warns, **blue** is the caret, the chosen tile and a place to drop.
Files, folders and apps keep their own icons; those are the only pictures.

## Type

San Francisco. Field 20, page title 16, row and tile 13–13.5 semibold, second line 12, keys 12. Digits that change are monospaced.

## Shape and measure

- Open island 640 wide, corner 28 (continuous), 8 below the top edge. Folded 28 high, 4 below it; the strip above it still counts as the island, so a pointer pushed against the top edge hits it.
- Field 60 high, row 50, icon 32, bottom line 42, tile 78, at most seven rows before the list scrolls.
- Gaps of 8 between tiles, 12 at the sides.
- Pages of other apps: heading 58, first card 74, buttons 44, rows 54, corner 16. A row is `fill`, what can be pressed on it is lighter; a switch flips from its whole row.
- The first card says what matters now and has the one button that helps. While the app can't work, that card is the whole page. The button that leads on is white with black words; there is at most one on a page.

## Movement

One spring (response 0.36, damping 0.84) for the island's shape; pages cross-fade in 0.2 s. With *Reduce motion* on, a 0.15 s fade. Nothing else moves, except the bell while an alarm rings.

## Words

Indonesian, sentence case, no full stop on labels. A button says what it does (*Buka di VS Code*, *Matikan*), an empty page says what to do.

## Where it lives

`guardia-app/Sources/Island/UI.swift` (values), `IslandState.swift` (measures), `design/tokens.json` → `ui.black` (VS Code and Ghostty).
Check every state with `GUARDIA_SNAPSHOT=island build/app/Guardia.app/Contents/MacOS/Guardia --snapshot <dir>`.
