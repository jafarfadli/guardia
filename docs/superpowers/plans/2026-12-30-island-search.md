# Stage 1: the dark island, search, ⌘Space, dark themes — implementation plan

> Executed inline in the session that wrote it (superpowers:executing-plans); code is in the commits, not repeated here.

**Goal:** the island becomes black, native SwiftUI, and finds apps, files, folders and commands from ⌘Space; VS Code and Ghostty get the black theme.

**Architecture:** `SearchIndex` (pure Swift, no AppKit) holds names in memory, one shard per folder, kept fresh by FSEvents. `Launcher` keeps the commands and merges them with the index. `IslandController` keeps its public API (AppDelegate, FocusGuard use it) but draws through SwiftUI from one `@Observable IslandState`; keys go through one pure function.

**Tech stack:** Swift 6.2 (CLT, VFS overlay in build.sh), SwiftUI on macOS 26, FSEvents, Carbon hot keys, Node for the themes.

**Spec:** `docs/superpowers/specs/2026-12-30-guardia-rework-design.md` §3, §4, §6.

## Constraints

- Texts in Indonesian. SF font, SF Symbols. Colour only for meaning: red recording/stop, green on, orange timer/warning, blue selection.
- No new permission besides Desktop, Documents, Downloads (asked once each, never on the main thread).
- Results under 30 ms per keystroke. About 1% CPU at idle: the view changes only when something shown changes.
- Kept: stepping behind a window that covers the top centre, the top edge, over full-screen apps, Laci.
- Everything reversible by `uninstall.sh`, the Spotlight shortcut included.
- Stage 2 replaces notes and wallpaper: here the notes page only changes its look, and ⌘N adds a line to the notes.

## Files

| File | Holds |
|---|---|
| `Sources/Search/Match.swift` | folding, `Match.score(query, name, folder)` |
| `Sources/Search/SearchIndex.swift` | shards, skip rules, scan, `find(_:limit:)` |
| `Sources/Search/IndexWatcher.swift` | FSEvents, roots off the main thread, refused folders |
| `Sources/Search/AppList.swift` | installed apps and their other names |
| `Sources/Search/Usage.swift` | what was opened how often and when (`~/.guardia/usage.json`) |
| `Sources/Search/FileActions.swift` | open, open with (menu), copy path, Finder, Laci |
| `Sources/Island/IslandState.swift` | everything the views show |
| `Sources/Island/IslandKeys.swift` | key → action, pure |
| `Sources/Island/IslandController.swift` | panel, levels, edge, ticking, opening, closing |
| `Sources/Island/IslandHost.swift` | the AppKit view round SwiftUI: hover, drops, the file drag |
| `Sources/Island/{UI,Pill,Home,Results,NotesPage,Ring}.swift` | the views |
| `Tests/*.swift`, `test.sh` | tests of the pure files, compiled into one small program |
| `scripts/spotlight-key.sh` | swap / restore the Spotlight shortcut |
| Deleted | `Sources/Island.swift` |

## Tasks

- [x] **1. Match.** Tests first: prefix beats word start beats inside beats letters in order; every word must match; a later word may match the folder ("laporan ta" → `TA/Laporan bab 3.docx`); accents and case don't matter; initials find apps ("vsc"); no match → nil.
- [x] **2. SearchIndex.** Tests on a temporary tree: skips `node_modules`, hidden names, caches, `build` beside a `package.json` but not a lone `build`; packages (`.app`) are one entry and not entered; a rescan of one folder sees added, renamed, removed files and whole subfolders; 60 000 synthetic names searched in < 30 ms.
- [x] **3. Usage.** Tests: one use lifts a result over an equal one; halves every two weeks; survives a reload; a broken file starts empty.
- [x] **4. IslandKeys.** Tests: ↵, ⌘↵, ⌘C (copies text when some is selected, the path otherwise), ⌘L, ⌘R, ⌘N, Esc one step back, arrows in rows and in tiles; nothing taken while an input method is composing.
- [x] **5. App list, watcher, actions; Launcher merges.** `guardia://search/<text>` opens with a text; `guardia://status` gets `search: {files, apps, refused, ms}`.
- [x] **6. The views and the controller,** same public API; `Island.swift` goes. `--snapshot` draws every state; compared by eye with the mock-ups.
- [x] **7. ⌘Space.** Guardia takes ⌘Space when Spotlight does not hold it (read from SkyLight), ⌃Space otherwise, and says so. `spotlight-key.sh swap|restore` with a backup; install.sh and uninstall.sh call it.
- [x] **8. Themes.** `ui.black` in tokens.json → VS Code *Guardia Hitam* and Ghostty; contrast check passes; the old Kertas extension is removed.
- [x] **9. Install and measure** (off a full-screen Space): status, screenshots, CPU and memory before/after; README, HANDOFF, `docs/DESIGN-UI.md`; commit.
