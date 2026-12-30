# Handoff — Guardia desktop

Read this first if you are picking up the work in a new session. Last updated: 2026-12-30. **The rework in five stages is done** ([design](superpowers/specs/2026-12-30-guardia-rework-design.md), approved by the user): 1, the black island with search; 2, the 2D room with sticky notes; 3, chess from the island; 4, the transcript from the island; 5, tidying up. How it was before (the 3D room) is in [HISTORY.md](HISTORY.md) and under the git tag `kamar-3d`.

## What the user wants

A Mac desktop that isn't monotonous: a room drawn as "a comic printed on old paper" on the wall ([`DESIGN.md`](../DESIGN.md), which belongs to the user and is binding: never overwrite it), and black, Apple-like tools above it ([`DESIGN-UI.md`](DESIGN-UI.md)). Only what is useful, easy to understand, simple. The user writes in Indonesian; reply in Indonesian. Once a direction is agreed they want execution, in stages, with polished art ("jangan nanggung"). If tokens run low, update this file so another account can continue.

Machine: MacBook Air M1, **no notch**, 8 GB RAM, macOS 26.3, normally Dark mode. VS Code, Spotify, Chrome. Product record: [`PRODUCT.md`](../PRODUCT.md).

## What is installed and running now

`./install.sh` installs it and `./uninstall.sh` reverts everything from `~/.guardia/backup`.

| Piece | Where | Notes |
|---|---|---|
| Guardia.app (Swift) | `guardia-app/`, installed to `~/Applications/Guardia.app`, bundle id and LaunchAgent `id.guardia.app`, URL scheme `guardia://` | One process, no web page |
| The room | `wallpaper/room.html` + `src/room.js` → `scripts/render-room.mjs` → `guardia-app/Resources/room/{pagi,siang,sore,malam}.jpg`, `room.json` | Drawn once; `Wallpaper.swift` shows it and prints GitHub, CPU, RAM and ping on it (`Room/`) |
| The board | `guardia-app/Sources/Board/` | Stickies, written on the desktop itself; files in `~/.guardia/notes` |
| Maestro and Maestra | `pet/` → `scripts/render-assets.mjs` → `Resources/{pet,maestra}`; `Pet.swift`, `Household.swift`, `Balloon.swift` | On the room's floor, behind windows |
| Island | `Sources/Island/` (SwiftUI in a non-activating panel), `Sources/Search/` (the index), `Launcher.swift`, `Projects.swift`, `Alarms.swift`, `FocusGuard.swift` | ⌘Space: search, eight tiles, lists, Catatan |
| Other apps | `Sources/Remote/`, `Island/ChessPage.swift`, `Island/TranscriptPage.swift` | Chess and the transcript, started and driven over a local socket |
| Icons | `icons/`, `scripts/app-icons.sh`, `AppIcons.swift`, `FolderIcons.swift` | The folder drawing is the only thing that still opens a web view, for a moment |
| Themes | `dotfiles/vscode/guardia-theme`, `dotfiles/ghostty`, `dotfiles/chrome/guardia-hitam` | Guardia Hitam; the one for Chrome is loaded by the user; Spotify is as it comes |
| Still | `dotfiles/wallpaper/kamar-2d.jpg` | The system picture (lock screen, Mission Control) |

Everything is coloured from **`design/tokens.json`** by `node scripts/build-themes.mjs`.

## The rework, stage 1: the black island and search (2026-12-30)
- The user's ask: a 2D wallpaper with only what is useful (notes, GitHub, ping, RAM, CPU, cats), the island and VS Code black and Apple-like, Live Transcript and chess-sf controlled from the island, sticky notes with sections, and search for files and apps in place of ⌘Space. Stages: 1 island + search + themes (this), 2 wallpaper and stickies, 3 chess, 4 transcript, 5 tidy up. Each is installed, then waits for feedback.
- **Search.** `SearchIndex` keeps names only, one shard per folder, so an FSEvents event reads one folder again. `Match` scores bytes: whole name 100, beginning 80, word start 60, initials 58, inside 36, letters in order 18 (apps and commands only); then recency, depth, use (`~/.guardia/usage.json`, half-life two weeks), and 24 for apps so they lead when equal. 60 000 names take 6 ms (`test.sh`). Left out: hidden, `Library`, `node_modules` and the like, caches, and `build/dist/out/target/vendor/bin/obj` only beside a project file.
- Desktop, Documents and Downloads are opened first on a queue each, because `opendir` waits for the answer to the permission prompt. Until one is open the index holds it (`SearchIndex.hold`), so no change elsewhere can walk into it and stop the main queue. A refused folder is tried again every two minutes; waiting and refused folders are named in the results and in `status.json`.
- Everything inside `~/Music` and `~/Movies/TV` is left out: reading it asks for "Apple Music and your media library".
- **⌘Space.** An app's hot key loses silently to macOS's own, so `Hotkey.takenBySystem` asks `CopySymbolicHotKeys` first. `scripts/spotlight-key.sh` edits entry 64 of `com.apple.symbolichotkeys` and applies it live with `activateSettings -u`; the old entry is kept in `~/.guardia/backup/spotlight-key.plist`. `guardia://keys` makes a running Guardia look again.
- **The island.** One `@Observable IslandState`; `IslandController.refresh()` writes only what changed. The panel shows a crop of a stage of fixed size, so it can grow at once and shrink 0.6 s later without the content moving. The text field and the notes' text view are AppKit's and lie over the SwiftUI view at fixed places. Keys go through `IslandKeys.action` (pure, tested); there is no main menu, so ⌘A ⌘C ⌘V ⌘X ⌘Z are passed on by hand.
- **Dragging out.** The session starts from the host view with a source the controller keeps (`IslandDrag`), because the row is gone once the island folds. Losing the keyboard is ignored while dragging. Dropped on nothing, the list comes back.
- Tiles *Alarm* and *Spotify* make room for *Transkrip* and *Catur* where those apps are registered; alarms are then the last row of *Timer & alarm*.
- **A snapshot must own everything it can write.** On 2026-12-30 `--snapshot` emptied the user's real `notes.txt` (54 bytes, not recoverable): closing the made-up notes page saved it. It now gets a `Notes(file:)` and a `Shelf(file:)` of its own, and emptying the notes keeps the last text in `~/.guardia/notes-sebelumnya.txt`. Give any new store a file of its own there too.
- Measured 2026-12-30 with VS Code in full screen, over 50 s: Guardia 0.5% of a core and 28 MB, WebKit 1.7% and 332 MB, borders 0.3% and 189 MB. Before the change (another moment, so only roughly comparable): 1.3% and 26 MB, 1.6% and 331 MB, 0.1% and 171 MB.
- `guardia://island/close` and `guardia://island/notes` open and close pages for a screenshot; close what you opened, the user may be typing.
- Pictures of every state without movement: `GUARDIA_SNAPSHOT=island … --snapshot <dir>` (files shown are made up, except the Koding folder lists).

## The rework, stage 2: the 2D room and the stickies (2026-12-30)
- **One drawing, printed twice the same way.** The four pictures are graded by `wallpaper/src/grade.js` in a browser; what the app draws on top goes through the same formula in `Room/Grade.swift`, per pixel, at its place in the room. `Tests/grade.json` (written by `render-room.mjs`) holds patches of both: they differ by 0.6–0.8 of 255 on average, 6 at most. Change one, change the other, run the tests.
- `room.json` is the only place that says where things are (`GEOMETRY`, 1440 × 900, y down) and how each mood is lit. Moods start at 05, 10, 15 and 18; `guardia://kamar/malam` pins one, `guardia://kamar` lets go.
- **One kind of sticky.** The first version had sections and "quick notes" in a row of their own, as designed; the user tried it and asked for one kind the same day. The first line is the title, a sticky of one line is a small piece of paper. `board.json` files with the old `quick` field are read as they are.
- `Stickies` (pure Foundation, tested): one text file each, order and colours in `board.json`, removed ones in `dibuang` (the last 50). A damaged or missing `board.json` is rebuilt from the files. An empty sticky goes without a trace at the end of writing, but one that had words is put in the bin first. `notes.txt` was read once and stays.
- **No codes on screen.** In the files pens are still `{kuning tebal}…{/}`; both editors hold them as an attribute (`.noteTags`) and translate on the way in and out (`NoteStyle.open/save`). Boxes, rings and lines are drawn from the layout (TextKit 1, `NoteText.swift`), so reading and writing look the same.
- **The board's window** is one above Finder's icons and never sets `ignoresMouseEvents`: the window server then sends clicks on transparent pixels to what is below. Checked live with `NSWindow.windowNumber(at:)`: a sticky goes to Guardia, bare cork and the wall to Finder. It becomes key only while writing and goes out and in again to give the keyboard back.
- **Windows and full screen.** A window first ordered in while a full-screen Space is showing stays bound to it for good. `Spaces.onDesktop` waits for an ordinary desktop before the board and the cats are first put up. Checked by installing during full screen.
- **AppKit owns a view's layer.** Setting `isGeometryFlipped` on it by hand works off screen and is undone in a real window: the GitHub sheet, dials and ping came out mirrored top to bottom on the first install, while every `--snapshot` was right. Use a view with `isFlipped`.
- **Variable font.** `NSFont` weights do nothing for Shantell Sans; `Ink.font` sets the `wght` axis. Boxes use a small AppleSymbols letter, or lines with a box get taller than the others.
- **The cats** stand on the floor (811) at 0.72 and 0.68, their sheets tinted per step of light on a background queue. They leave for the front (`.floating`) only for an alarm, and Maestro for focus mode. They no longer climb windows or react to weather. Both were switched off in the user's settings from the time they walked in front of windows; they were switched on again with this stage.
- RAM: the figure is Activity Monitor's *Memory Used*, the needle is macOS's own pressure (`kern.memorystatus_level`, kept inside the band of the pressure level). Ping is an unprivileged ICMP socket, no `/sbin/ping`.
- Nothing is measured, drawn or animated while windows cover the room (occlusion), checked with `sample`.
- Measured with the desktop in view and nobody typing: 1.8% of a core; covered by a full-screen app: about 0 to 1%. 69 MB, and WebKit's 332 MB are gone. Writing or using the island costs more while it lasts.
- No more location or Bluetooth permission; the stored place is deleted at launch. `~/.guardia/photos` was left alone.
- Pictures without a screen: `GUARDIA_SNAPSHOT=room` writes each mood, a full and an empty board, and the board while writing. It uses a notes folder of its own.
- Not tried by the agent, which doesn't move the cursor: dragging a sticky, ×, the right-click menu, petting on the wall. The user has written stickies live.

### After the user had lived with it (same day)
- **At most six stickies** (`Stickies.limit`), in two columns; a dashed *+ sticky baru* marks the next place and goes when the board is full. Boards that already held more keep them (shown up to twelve, then counted).
- **What hangs beside them** (`Board/Decor.swift`, places in `BoardLayout`): three photos (`Photos.swift`; the first three filled frames of the old 3D shelves moved here by themselves), the alarms with the running timer by the time it ends (`AppDelegate.alarmRows`), and the month (`Month.swift`). A replaced or removed photo copy goes to the Trash. Offered but not made: the cover of the song that plays.
- **The window's light falls on everything.** It used to be painted on the wall before the board and the widgets. Now each mood has `sun` (panes and two colours) in `room.json`, `room.js` lays it over the finished drawing and `Grade.sunlit/sun` over whatever the app prints, so it runs across stickies, needles and cats without a seam. Panes bend where the wall meets the floor. The base light of *siang* and *sore* is a little below white, or paper in the sun burns out.
- The lamp is gone (asked for); at night the light comes from little bulbs under the ceiling (`GEOMETRY.glow`, wide steps) and the moon through the same window. Plants: what grows starts inside the pot, some leaves over the rim. The bed was drawn with its curve the wrong way round, which let the floor show through and made it look like a food bowl.
- `tests`: patches that an edge of the light runs through are left out of the comparison.

## The rework, stage 3: chess from the island (2026-12-30)
Plan and the messages: [2026-12-30-chess.md](superpowers/plans/2026-12-30-chess.md). The other side is `src/chess_sf/app/remote.py` in the chess app's own repository.
- **How they find each other.** The chess app writes `~/.guardia/remotes/catur.json` (how to start it, where its socket is) each time it starts; `python -m chess_sf.app.remote` only registers. `RemoteApp` watches that folder, so one started from a terminal is connected as well and nothing polls. Registered: the tile *Catur* takes the place of *Spotify*.
- **`RemoteApp` knows nothing of chess** and is meant for stage 4 too: `missing, off, starting, on, stopping, failed`. Every command is answered with the state, so 3 s of silence is a fault. `stop` asks, then SIGTERM after 6 s, SIGKILL after 8 (a hung app can't hear); `off` is only said once the process is gone, or a restart would find the old one. A process that ends well without a socket is an older copy that said "already running".
- **The chess app sends data, the island makes the sentences** (`ChessText`, all tested), except the reason for a move, translated from the forms in its `reasons.py`: a new form there shows in English here until it is added.
- Any open page of the island sends `hold`: the board isn't read while the island may cover it. While connected its menu bar icon is hidden; it returns when Guardia goes away.
- **Permission.** A child started with `Process` counts as Guardia for Screen Recording (tested with a throwaway app), so macOS asks for Guardia, once. The child has its own process group and outlives a restart of Guardia, which then finds it again.
- Tried with the real app in a home of its own without a theme (nothing is captured then): start 2 s, every command, restart, stop. A socket path may have 104 characters at most, so such a home has to be a short path.
- Not tried by the agent: a real board, because the user's own copy was running and two processes must never capture the screen at once; the macOS question, which only the user can answer; clicks and Esc on the page.
- `test.sh` has a third program, *Remote*; it plays the other app itself (`Remote --serve`), in the ways it can go wrong.
- **It waits like the transcript (asked 2026-12-31).** Started by the island, the chess app reads nothing until *Mulai* is pressed, which also closes the island (it may cover the board), or ⌃⌥Z. Its Stockfish process exists only while live (`Analyzer.keep/rest`), or as long as "Analyze once" needs it. The folded island shows chess only while it reads.
- **Its page starts the app.** Opening the chess page starts it (`RemoteApp.wake`, only from `off`: what failed, or was switched off on that page, waits for a press). After ten minutes in `looking` or `off` it is switched off (`Remote.patience`, `ChessState.isIdle`), not while the island is open, while its own window shows, or while a theme or the permission is missing. The transcript isn't treated so: idle it does nothing. That it is not for rated games is said while it starts.

## The rework, stage 4: the transcript from the island (2026-12-30)
- The other side is `Remote.swift` in the transcript app's own repository, with its own tests. Same rules as chess; `Remote<State>` and `RemoteCard` hold what both have in common, `TranscriptText` the sentences.
- **Started with `open`, not as a child**: a child would record with Guardia's permissions. Its entry says `detached`, so a process that ends well is no sign of anything; after a stop a restart waits 0.3 s, or `open` finds the old one.
- **What is said is told only while its page is open** (`hold`), is never written to `status.json` or a log, and the clock runs in Guardia from the moment the app gives, so recording costs no messages.
- The folded island: two things at most, in the order recording, timer, chess, song; the first left of the time, the second right of it, as in the approved picture. A song beside something else shows only its cover. With the pointer on it a recording comes first, then the timer, then the song.
- **Installed 2026-12-30** (build 54, built by the user on the Mac mini, then its `./install.sh` here). It registered and connected by itself; its page says the Mac mini is reachable and nothing is missing. A new version always takes both steps: the certificate and key are only on the Mac mini. No real recording has been made from the island yet.
- Tried with the real app compiled here (sound from files, a home of its own, no Mac mini): start, switches, record, mark, stop, end. SwiftPM of these Command Line Tools is broken; LTCore, the app and the tests were compiled with `swiftc`, two spots changed for the older SDK. On this Mac 111 tests pass; `macOSHearsThreeLanguages` failed here before the change too and one test is too much for this compiler.
- **First real recordings, 2026-12-30, two complaints.** (1) No translation of an English video: the app leaves out English and Indonesian unless `translateAll` is on, and that sat unseen in the menu. Picking a language in *Terjemahkan ke* now turns it on; the row says ", sebagian" when it is off. (2) No text over a full-screen video: when any app leaves full screen, macOS takes windows that are ordered out at that moment off every other full-screen Space, and ordering them in again (or setting `collectionBehavior` again) does not bring them back. The strip was ordered out after every pause. Fixed in the transcript app's `Captions.swift`: its windows stay and only turn transparent (build 55, installed 2026-12-31). The same goes for any Guardia window that should show over full screen: never order it out (the island never is).
- **An app opened by hand stayed "off"**: it writes its file in `remotes` a moment before its socket listens, and Guardia tried only once. `RemoteApp.seek` now tries for five seconds after every change of that folder.

## The rework, stage 5: tidying up (2026-12-30)
- `scripts/retired.sh` takes away what earlier versions installed (SketchyBar, JankyBorders, the Spotify theme) and puts back a config that was there before; `install.sh` and `uninstall.sh` both run it. It ran on this Mac. The packages `borders sketchybar spicetify-cli` are still there; removing them is up to the user.
- **`spicetify restore` can break Spotify**: an update of Spotify takes the theme away by itself, and Spicetify's copy is then of the older version. That was the case here (Spotify 1.3.14, copy of 1.3.4), so Spotify was not touched. The script only restores when `Resources/Apps/xpui` is there, unpacked.
- Chrome used a colour the user had picked (dark, orange `#FF8000`); the paper theme was not loaded any more. The same day the user asked for black: `dotfiles/chrome/guardia-hitam`, made by `build-themes.mjs`. Only the user can load it (`chrome://extensions`, *Load unpacked*).
- Tried in a Chrome with a throwaway profile: `open -g -n -a "Google Chrome" --args --user-data-dir=… --remote-debugging-port=… --enable-unsafe-extension-debugging --use-mock-keychain`, then `Extensions.loadUnpacked`; it stays after a restart, also with Developer mode off. Giving the new tab a colour turns its shortcuts white, so it has none. The white search field there is Google's, with every theme.
- README and `uninstall.sh` advised `brew bundle cleanup --force`. That removes every package that is *not* in the Brewfile, so all of the user's others. Never bring it back.
- Both scripts were run in a made-up home with fake `brew`, `launchctl`, `defaults` and so on: install over an old version, install again, uninstall. On this Mac itself only `retired.sh` was run in this stage; Guardia was put in place by hand (see below).

## Pointers (2026-12-30)
- The user asked for pointers of their own, tried three sets on a page and took **Maestro** (`cursor/cursors.js` → `scripts/render-cursors.mjs` → `Resources/cursor`). `Pointer.swift` puts them in place at every start and after waking; the row *Kursor Maestro* and `guardia://kursor/on|off` switch them; quitting Guardia and `uninstall.sh` (`--restore-pointer`) take them away. `status.json` → `pointer` counts how many of the eight are ours.
- The ink line vanished on black screens (the user saw it), so a thin light line runs outside it.
- macOS's arrow and beam are copied to `~/.guardia/kursor-asli.plist` before the first change. The prints of our own drawings are kept with them, written *before* anything changes, so ours can never be saved as macOS's. Tested live: off gives back every pixel.
- Two Guardias were found running after an install (one not started by launchd, origin unknown); the old one took every `guardia://`. A starting Guardia now ends the others.
- **It works on macOS 26.3** with `CGSRegisterCursorWithImages` (private): images at 1, 2, 5 and 10 times, frames under each other. It lasts until logout, so Guardia has to do it at each start. The arrow is `com.apple.coregraphics.ArrowS` (reading `Arrow` gives `ArrowS`), 28 × 40, hot spot 5,5; the text beam `IBeamS`; the hand `com.apple.cursor.13`, open 12, closed 11, arrow with busy 4.
- **Taking it away takes two steps.** `CoreCursorUnregisterAll` brings back the `com.apple.cursor.N` ones but *not* the arrow and the beam; the first test left the user with an orange arrow until it was put back. Their originals are raw pixels in SkyLight's `Resources/CursorAsset` (a dylib; table `_cursors`, id 100 = arrow, 101 = beam; per image a header of 32 bytes, then BGRA premultiplied).
- A lone raised toe reads as a rude gesture; the link pointer is a leaning paw with three claws for that reason.

## Tools and gotchas

- Reinstall Guardia while the user is on an ordinary desktop if you can (see the full-screen Space note in round 12).
- **swiftc is broken** by a stale CLT `module.modulemap`. `guardia-app/build.sh` works around it with a VFS overlay. Reinstall the app with: `launchctl bootout gui/$UID/id.guardia.app`, then copy `build/app/Guardia.app` to `~/Applications`, then `launchctl bootstrap gui/$UID ~/Library/LaunchAgents/id.guardia.app.plist`. Copying while the agent runs fails, because launchd relaunches Guardia mid-copy.
- `screencapture` works for this agent. The user's windows are private: picture only Guardia's own with `screencapture -x -o -l <window id>` (ids from CGWindowList; they can be taken while a full-screen app is in front too).
- Native surfaces without a screen: `GUARDIA_SNAPSHOT=island|room Guardia --snapshot <dir>` (both without it).
- `guardia-app/test.sh` builds and runs three programs side by side (search; board, notes, grade; remote) and only when something changed. `build.sh` compiles on four cores, about 40 s.
- Performance target: nothing while covered, a few per cent of one core with the desktop in view.
- zsh does not word-split unquoted variables, so build argument lists as arrays (or use `${=var}`).

## Next steps

1. One real recording from the island, and a real chess board (macOS asks for Screen Recording once); neither was tried by the agent.
2. Before anything is pushed: the repository is public, and the design and history name two private repositories.
3. Open from before: whether the Claude session file format changes; more sites for focus mode (`FocusGuard.sites`).
