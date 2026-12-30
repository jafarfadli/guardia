# Handoff — Guardia desktop

Read this first if you are picking up the work in a new session. Last updated: 2026-12-30. **A rework in five stages is under way** ([design](superpowers/specs/2026-12-30-guardia-rework-design.md), approved by the user): the black island with search shipped first, see *The rework, stage 1* near the end. The 3D room is still the wallpaper until stage 2; the last version with everything as it was is the git tag `kamar-3d`.

## What the user wants

A non-monotonous Mac desktop built as **one lived-in room drawn as "a comic printed on old paper"**. The art direction is [`DESIGN.md`](../DESIGN.md). It belongs to the user and is binding, so never overwrite it. The user writes in Indonesian; reply in Indonesian. Once a direction is agreed they want execution, done in stages, and they want the art ambitious and polished ("jangan nanggung"). If tokens run low, update this file so another account can continue.

Machine: MacBook Air M1, **no notch**, 8 GB RAM, macOS 26.3, normally Dark mode. VS Code, Spotify, Chrome. Product record: [`PRODUCT.md`](../PRODUCT.md). Original plan: [`docs/PLAN.md`](PLAN.md).

## What is installed and running now

`./install.sh` installed it and `./uninstall.sh` reverts everything from `~/.guardia/backup`.

| Piece | Where | Notes |
|---|---|---|
| Guardia.app (Swift) | `guardia-app/`, installed to `~/Applications/Guardia.app`, bundle id and LaunchAgent `id.guardia.app`, URL scheme `guardia://` | Hosts the wallpaper (WKWebView at desktop level), the **island**, and the **pet Maestro** |
| Wallpaper | `blender/` renders `wallpaper/frames/` (42 clear + 6 overcast WebP frames, `masks/`, `frames.json`); `wallpaper/src/` shows them | The web layer picks the frame for the sun's phase and the weather, lays live overlays on top (calendar with Javanese pasaran, clock hands, now-playing sleeve, and the widgets in `widgets.js`), bakes the WebGL print grade, runs CSS dust clipped to the sun beam and CSS rain clipped to the window |
| Maestro | `pet/cat.js`, `pet/poses.js` → `guardia-app/Resources/pet/` | Chibi, one merged silhouette with a single outer ink contour. Each animation is one sheet; `Pet.swift` picks frames with `contentsRect` |
| Island | `guardia-app/Sources/Island/` (SwiftUI in a non-activating panel), `Sources/Search/` (the index), `Launcher.swift`, `Projects.swift`, `Alarms.swift`, `FocusGuard.swift`, `Notes.swift` | Look: [`DESIGN-UI.md`](DESIGN-UI.md). ⌘Space: search, eight tiles, lists, Catatan. Also rings alarms and shows focus-mode visits |
| Room widgets | `guardia-app/Sources/Widgets.swift`, `Batteries.swift`, `Weather.swift` → `wallpaper/src/widgets.js` | Notes on the chalkboard, GitHub streak card, the internet (ping) on the iMac, battery dials, toy traffic light for the Mac's load, real weather in the window |
| JankyBorders | `dotfiles/borders/bordersrc` | Ink outlines |
| Themes | `dotfiles/vscode/guardia-theme` and `dotfiles/ghostty` (Guardia Hitam), `dotfiles/spicetify`, `dotfiles/chrome` | Chrome needs a manual "Load unpacked" |
| Stills | `dotfiles/wallpaper/kamar-sore.jpg` (system wallpaper, lock screen), Chrome NTP image | Taken from the graded 16:30 frame |
| macOS | menu bar auto-hide, applied live through System Events; accent orange | |

Everything is generated from **`design/tokens.json`** (the shared material list) by `node scripts/build-themes.mjs`.

## Revision round 2 (done)

The user's feedback, and what was chosen:

1. "Background details are messy, layering isn't realistic, flat vibe; worst on the bookshelf and the text." → The room was **rebuilt in Blender**: an offline Eevee toon render with Freestyle ink, 42 frames across the day.
2. "The cat's legs look broken off the body; make it cute and smooth." → si Oren was **redrawn as a 2D chibi**:
   - big round head, chubby body, short legs;
   - every part's outline is stroked wide first and all fills go on after, so only the outer contour stays inked and the leg joints have no lines;
   - animations: walk 12, idle 16, tap 6, purr 12, sleep 12, dangle 8, stretch 10 frames.

### Blender pipeline

- Blender 5.2.3 is installed (`/Applications/Blender.app`, CLI `blender`). Always run headless with `--factory-startup`.
- Coordinates: x right, y into the room (back wall at y = 5.2), z up. The room is 5.4 × 5.2 × 2.75 m. The window sits on the left wall (x = 0) at y 2.45–4.0 and z 0.9–2.32; the wall is 0.2 m thick. A second, out-of-frame window is cut into the right wall for the cool morning light.
- Camera: at (3.7, −0.6, 1.5), rotation (90°, 0, 17°), horizontal FOV 72°, shift_y −0.056. Resolution 2880 × 1800, 24 TAA samples.
- Files:
  - `blender/kamar/core.py`: tokens loader, the `KamarToon` node group, `material()` (cached by name), and mesh helpers. KamarToon posterises absolute light into 5 levels, so night is truly dark and the lamp and sun are truly bright. It keeps the light's hue, adds object-space hatching in shade, and outputs emission.
  - `room.py`: shell, plank floor, painted walls, window, and the outside (skyline, houses, trees; their windows light up at night).
  - `props.py`: all furniture and items, plus `OVERLAYS` (world quads for the calendar, clock and sleeve).
  - `lights.py`: phase → sun, window fill, east fill, desk lamp, string lights.
  - `blender/build.py`: one test render. `blender/render.py`: the full day.
- Lighting decisions:
  - The window fill is a SUN light with light linking, so only the `Props` collection casts its shadows. The blocker collection must not be empty.
  - The afternoon sun path is art-directed so the patch lands on the rug and the cat bed.
  - The desk lamp spot sits just outside the shade mouth, because inside the mouth the shade blocks it. The halo point light is disabled because it banded into rings.
- Printed things (cork board, poster, calendar, clock face, screen, photo, rug, sleeve) are drawn in `blender/textures.js` and exported to `blender/textures/` by `node scripts/render-assets.mjs`.
- `blender/kamar.blend` is saved by `render.py --save` and can be opened directly in Blender.

## Revision round 3 (in progress, 2026-10-26)

The user's feedback on the background, and what was found and changed:

1. **"The lines are very blurry."** There were three causes:
   - The Freestyle **NOISE thickness modifier** ('breathe') made every stroke 2–3× wider.
   - The **alpha fade** modifier made those wide strokes translucent, so each outline became a soft brown band about 10 px wide.
   - At 24 TAA samples, soft-shadow and AO noise turned every toon step edge into grain.

   Fixes in `blender/build.py`:
   - remove both modifiers;
   - fade far lines with an opaque **colour** modifier (ink → #4A362B) instead;
   - turn off contour and external contour (they retrace the silhouette);
   - set `filter_size` to 1.0, TAA to 64 samples, shadow rays/steps to 3/12, fast-GI rays to 4;
   - export WebP with `-q 90 -sharp_yuv`.

   In the grade, `inkSkip` drops from 0.3 to 0.12.
2. **"Light and shadow aren't realistic; show light coming in through the window."**
   - `KamarToon` (core.py) now mixes the 5 hard steps with a linear ramp of the same levels. The `softness` Value node is set to 0.8, so planes get falloff instead of one flat tone.
   - Hatching fades with camera distance, because far away it aliased into grain.
   - New rig in `lights.py`:
     - `WindowSky` and `EastSky` replace the old directional fills. Each is an area-light panel 0.32 m outside its window, tilted 30° down with a 110° spread, so the opening shapes the light and the ceiling stays unlit.
     - The sun has a `volume_factor` (`CAL['shaft']`) and scatters in `RoomAir`, a Principled Volume box in NoInk with noise-modulated density `CAL['air']`. This makes the **visible beam** through the window, striped by the frame.
     - `SunBounce` is a warm, shadowless disc where the beam lands.
     - The desk lamp has a softer cone that glows in the air, plus `LampSpill`.
   - Calibration lives in `CAL` in build.py.
3. **"Poster and calendar text is crammed against the edges."**
   - Added `fit()` to `wallpaper/src/printed.js`.
   - The poster title is now two lines, "LAGU / SORE", and every line keeps a margin of about 15% or more on each side. Textures are regenerated with `node scripts/render-assets.mjs`.
   - The live calendar (`wallpaper/src/overlays.js`) fits each line to about 60–72% of the page width.

Test tooling used: scratch scripts render several phases or crops in one Blender session, and Pillow builds contact sheets (`python3 -I`). Full-resolution frames take 60–90 s each.

Status: done. All 42 frames were re-rendered (about 55 min at 60–90 s per frame), and the app was reinstalled with them.

## Revision round 4 (done, 2026-10-26)

The user asked: remove the top bar (clock, weather, battery, and the left items); make the folded island show the time and battery; and turn the island into a search for shortcuts. Decisions they made: open the search **by clicking the island only** (no hotkey); in focus mode si Oren **visits the tab, waits 5 s with a "biarin" button, then closes it**; guarded sites are **Instagram, TikTok, YouTube, X**; Claude Code **asks for a project first**.

- SketchyBar is retired:
  - `dotfiles/sketchybar/`, `bar/`, and its Brewfile and theme-generator entries are gone;
  - install.sh stops the service and removes the old `~/.config/sketchybar` link if it still points into this repo;
  - the macOS menu bar stays auto-hidden.
- `Island.swift`:
  - `IslandPanel` can take the keyboard only while the search is open; it is non-activating, so the app you were in stays active.
  - Modes: status (folded), music, timer, toast, search, ring, visit.
  - ⌘↵ is caught with a local key monitor.
  - When the search closes, the panel is ordered out and back in, which hands the keyboard back.
- `Launcher.swift`:
  - The command rows, with fuzzy matching (word start, then substring, then letters in order).
  - Plain-Indonesian parsing: `10m`, `1j30`, `timer 25 masak`, `alarm 7.30 bangun`, `fokus 50`. A unit must end its word, or "10 masak" would read as 10 m + "asak".
  - Spotify search opens `spotify:search:` in the app. Favourites are saved from a pasted link, and their names come from Spotify's public oEmbed.
- `Projects.swift`:
  - Recent VS Code folders come from `lastKnownMenubarData` in `~/Library/Application Support/Code/User/globalStorage/storage.json`. The old `history.recentlyOpenedPathsList` key is no longer in `state.vscdb`.
  - `claude(in:)` drives Ghostty 1.3's AppleScript: `new window with configuration`, using `initial working directory` and `initial input "claude\n"`. If Ghostty isn't running, it waits for the first window and types `cd … && claude` instead, to avoid opening a second window.
- `Alarms.swift`:
  - Alarms persist in UserDefaults and fire with a `Timer` at the date.
  - On wake, an alarm missed by under 10 minutes still rings; an older one shows a "terlewat" toast. An app cannot wake a sleeping Mac.
  - `Ringer` plays the Glass sound every 2.2 s, for 60 s at most.
- `FocusGuard.swift`:
  - Polls Chrome's front tab every 1.5 s, only while focus mode is on **and** Chrome is frontmost, so it never launches Chrome.
  - Chrome bounds are in top-left global coordinates. Tab x is estimated from the window width and tab count (80 pt left inset, 100 pt right, at most 240 pt per tab), and the cat's feet go at the tab's lower edge.
  - Before closing, it checks that the same tab is still in front.
  - "biarin", or dragging the cat off the tab, allows that site for 10 minutes.
- `Pet.swift` gains these states:
  - `dash`: the walk cycle at 340 pt/s and 2.4× speed;
  - `leap`: a smoothstep arc with a 70 pt lift, ticking at 40 Hz;
  - `perch`: the `perch` sheet;
  - `swipe`: the `swipe` sheet, then `drop()` into the existing fall physics.
  
  New sprites in `pet/poses.js`: `leap` (6 frames), `perch` (12 frames, with an inked "!" burst), and `swipe` (6 frames, with arcs and a hit star).
- `Kamar --snapshot <dir>` now also writes every island mode: `status*`, `search*` (several queries), `ring`, `visit`, `music-open*`, plus `pet.png`.
- Wallpaper fix: canvas text never triggers a font load, so main.js now calls `document.fonts.load` for Shantell Sans and Alfa Slab One before the first render. Without it, the calendar and sleeve fell back to a serif.
- Permissions the user will see once each: Automation for Ghostty and for Google Chrome (Spotify was already granted).
- Known trade-off: when a window covers the top centre (a maximised app), the folded island steps behind it, so the time is hidden there; the macOS menu bar (auto-hidden, with its own clock) is still a hover away. Offer "always in front" if the user wants it.

## Revision round 5 (done, 2026-10-26 night)

The user asked:
1. rename Kamar → Guardia and si Oren → Maestro;
2. the cat only on normal desktops, not over full-screen apps;
3. fix the menu toggles (cat, wallpaper);
4. VS Code works like Claude Code (pick a folder) and covers every folder in `~/Koding`;
5. Timer and Alarm become separate menus with one consistent input each (Timer → minutes, Alarm → clock time, Mode fokus → minutes), with no "timer atau alarm" row;
6. the wallpaper and cat were "frozen solid".

- **Rename.**
  - The app is now `Guardia.app` (bundle id, LaunchAgent and URL scheme `guardia`), and the source folder is `guardia-app/`.
  - The state folder is `~/.guardia`, the WKWebView scheme `guardia://app/…`, and the JS API `window.guardia` / `window.__guardia`.
  - The VS Code theme publisher is now `guardia` (`guardia.kertas-theme`), and the borders blacklist is `Guardia`.
  - `install.sh` migrates an old install:
    - moves `~/.kamar` → `~/.guardia`;
    - imports the `id.kamar.app` defaults into `id.guardia.app` (this keeps `previousDesktopPictures` for uninstall, plus alarms and favourites);
    - takes down the old agent and app, and swaps the VS Code extension.
  - `uninstall.sh` handles both names.
  - Deliberately unchanged:
    - the Blender module `blender/kamar/` ("kamar" = the room) and its node names;
    - the Chrome image `images/kamar.png`;
    - the tiny "kamar.js" on the monitor texture (changing it means a full re-render).
  - DESIGN.md was not touched.
  - Automation permissions are per bundle id, so macOS asks again for Spotify, Ghostty and Chrome under Guardia.
- **Frozen cat:**
  - Cause: `PetController.stop()` invalidated the loop timer but kept `interval`, and `schedule()` skips when the interval is unchanged. After a menu off/on the timer was never recreated.
  - Fix: `start()`/`stop()` reset properly and are idempotent, plus a 3 s watchdog that restarts the loop if it hasn't ticked for 2 s.
- **Frozen wallpaper:**
  - Cause: the page's WebContent process had died (seen: original process gone hours later, probably memory pressure while the desktop was covered), and nothing reloaded it.
  - Fixes:
    - a `WKNavigationDelegate` reloads on `webViewWebContentProcessDidTerminate` and on failed loads;
    - every 60 s and on wake, `verify()` asks `window.__guardia.ready` and reloads a page that doesn't answer;
    - `stop()` now closes the windows (`isReleasedWhenClosed = false`), and observers are added once;
    - `NSAppSleepDisabled` is set in Info.plist, so App Nap can't throttle the loops.
- **Status from a terminal:**
  - `open -g guardia://status` writes `~/.guardia/status.json` with the pet's state, last tick, x and active-space flag; the wallpaper's running state, window count and last page answer; plus the island, focus, timer and alarms.
  - `guardia://pet/on|off|come`, `guardia://wallpaper/on|off|check` and `guardia://island/on|off` drive the same paths as the menu. A test that toggles the pet and wallpaper off and on twice came back alive (pet ticking, page `ready`).
- **Maestro** no longer has `.fullScreenAuxiliary`, so he stays off full-screen spaces. `canReach` requires `panel.isOnActiveSpace`, so a focus-mode visit to full-screen Chrome falls back to the island countdown. The island keeps `.fullScreenAuxiliary`, so that countdown and its "biarin" button still show over full-screen Chrome.
- **Launcher lists** (`Launcher.List`):
  - The lists are `root`, `claude`, `code`, `timer`, `alarm` and `focus`. Each has a breadcrumb, placeholder and footer.
  - The island draws the placeholder itself, because the NSTextField cell kept stale placeholders when the list changed.
  - Long lists scroll, 7 rows visible, with an n/total count.
  - Root, empty: live rows (song, running timer), then Claude Code ›, VS Code ›, Putar Spotify, Timer ›, Alarm ›, Mode fokus ›.
  - Typing at the root still finds projects, Spotify searches, and "timer 10" / "alarm 7.30" / "fokus 50".
  - `Projects.all()`: every folder in `~/Koding`, recent VS Code ones first, the rest by name.
  - Letters-in-order fuzzy matching now only checks titles.

## Revision round 6 (done, 2026-10-27)

1. **Maestro still showed over full-screen apps.** A `.nonactivatingPanel` with `.canJoinAllSpaces` shows on full-screen Spaces whatever its collection behaviour says. Now `PetController.checkFullScreen()` orders the panel out whenever the frontmost app has a layer-0 window exactly the size of the screen (CG top-left coordinates). It runs:
   - on Space changes and app activation (again 0.3 s later, once the window list settles);
   - every second from the pet loop.

   Verified against VS Code in full screen (its window is 1440×900 at 0,0, plus a 32 pt strip above the screen). Status reports `hiddenForFullScreen`.
2. **Switching "Wallpaper hidup" off no longer reverts to the old system picture.** The cause: `--set-wallpaper` only changes the current Space, so other Spaces still had old pictures. Now the off state freezes the room instead:
   - `WallpaperController.setLive(false)` takes `takeSnapshot` of each page and shows it in the same desktop-level window (an `NSImageView`, on every Space), then drops the WKWebView.
   - The still is saved to `~/.guardia/still-<display>.png` and is used at launch when live is off; the fallback is the raw frame `f1530.webp`.
   - The same still also becomes the system desktop picture (`desktop-<time>.png`; a new name each time, because macOS caches by path).
   - `start(live:)` replaces start/stop: the room window is always there.
3. **Focus mode closes the tab instantly** (round 9 brought back a quick leap onto the tab; see below). `FocusGuard` polls every 1 s while Chrome is frontmost and closes a guarded front tab the moment it sees one. Maestro calls `swipeHere()` (an in-place paw swipe) and the island shows a toast. The visit removed:
   - from the pet: `dash`, `leap`, `perch`, `investigate`;
   - from the island: the countdown mode and "biarin";
   - from the sprites: `leap` and `perch`.
4. **Answered: "why does the background sometimes look striped?"** The cause was in the print grade (`grade.js`):
   - the paper mottling noise was stretched about 2.6× horizontally;
   - the "blue fibres" were 20 × 2.5 px horizontal streaks;
   - the film grain used 1.5 px cells, which beat into a fine grid.

   Now the mottling is isotropic (`fbm(px * 0.016)`), the blue fibres are gone, and the grain uses whole 2 px cells. Intentional lines remain: window-frame stripes in the afternoon beam, hatching in deep shade, and the floor planks.
5. **Answered: custom folder and app icons.** Possible for folders and third-party apps (`NSWorkspace.setIcon`), but not for Apple's system apps (sealed system volume), and app updates may reset them. Offered to draw a set in the room's ink style; waiting for the user's list.

## Revision round 7 (done, 2026-10-27): app icons and the Dock

The user wanted their everyday apps' icons in the room's style. They chose style **A · Kartu cetak** from a 3-style sample: a paper squircle card with a stepped shadow and inked rim, the emblem redrawn in ink with one muted brand colour. They also asked for all the suggested extras and for the Dock to be grouped.

- `icons/glyphs.js` holds the primitives: squircle card (macOS grid, 824 px card on 1024), `shaded`, `rim`, `hatching`, `circle`, `arc`.
- `icons/emblems.js` has one function per app and the `ICONS` registry (id, name, path with `*` for versioned apps, Dock group, draw).
  - 29 apps:
    - sosial: WhatsApp, LINE, Telegram, Discord;
    - kerja: Chrome, VS Code, Claude, Ghostty, GitHub Desktop, Word, Excel, PowerPoint, Figma, Unity Hub, the Unity Editor, Blender, CapCut, Zoom, Jump Desktop, Tailscale, MATLAB, Arduino IDE, LTspice, Logisim-evolution;
    - hiburan: Spotify, Roblox, Roblox Studio, Steam, VLC.
  - Plus Guardia's own icon (Maestro's face), which ships in the bundle as `guardia-app/Resources/AppIcon.icns` (`CFBundleIconFile`).
- Pages and scripts:
  - `icons/sheet.html` previews every icon and hands them to `scripts/render-icons.mjs`.
  - `render-icons.mjs` writes 1024 PNGs and `manifest.json` (installed apps only, with `repo`) to `~/.guardia/icons`, and builds `AppIcon.icns` with iconutil.
- **Applying needs the user's terminal.**
  - `Guardia --set-icons <manifest>` and `--restore-icons` use `NSWorkspace.setIcon`.
  - macOS App Management blocks this from any process not allowed in Privacy & Security → App Management. A test from this agent's session failed ("gagal vlc"); the user may have seen a "Code was prevented from modifying apps" notice from that test.
  - `scripts/app-icons.sh apply|restore` splits the manifest by owner. The user's apps run without sudo; root-owned apps (App Store, Tailscale, Zoom, LTspice) run with sudo, so updaters never meet root-owned files inside user-owned bundles. On failure it opens the App Management pane.
  - Successful ids are recorded as `applied-*.json` beside the manifest. `AppIcons.missing()` only watches those, so a fresh install with no icons applied yet doesn't nag.
- **Reminders:** 20 s after launch and every 6 h, Guardia toasts if an update undid icons. The island search has "Pasang ulang ikon app", which opens Ghostty in the repo running `./scripts/app-icons.sh apply` via `Projects.terminal(in:run:)`, the generalised Claude launcher.
- **Dock** (`scripts/dock.py apply|restore`):
  - The order is system apps (kept in place), sosial, kerja, hiburan, then other apps, with small spacers between.
  - Telegram, Spotify and Roblox were added.
  - The original `persistent-apps` is backed up once to `~/.guardia/backup/dock-persistent-apps.plist`.
  - Applied on the user's Mac (2026-10-27): the Dock is grouped and all 29 icons are on. The first run (before App Management was allowed for Ghostty) only got 7. `guardia://icons/apply` opens the installer in Ghostty.
- `Projects.terminal`: Ghostty launched by AppleScript may open with no window, so the script now creates one with `new window with configuration` in that case. That was the first failed run.
- **Folders:** `icons/folders.js` draws a manila paper folder.
  - The 10 home folders get an ink stamp: desktop, documents, downloads, pictures, movies, music, public, applications, terminal (for `bin`) and `</>` (for Koding).
  - Every other folder in `~/Koding`, `~/Desktop` and `~` gets a coloured sticker with its initials (an all-caps acronym wins: "All About FRS" → FRS). The colour comes from a hash of the name.
  - `render-icons.mjs` writes `~/.guardia/icons/folders.json`. Folders need no sudo and no App Management, so they were applied from the agent session: 34 folders.
  - `app-icons.sh` adds `Icon\r` to the global git ignore (`~/.config/git/ignore`, written as `Icon\r\r\n`, because git strips one CR).
- **New folders get their icon by themselves** (`FolderIcons.swift`).
  - Guardia watches the parents in `~/.guardia/icons/folder-watch.json` (Koding, Desktop, home; written by render-icons.mjs) with `DispatchSource` directory watchers.
  - After 1.5 s of quiet it lists any folder whose path isn't in `folders.json`, so a rename counts as new. Hidden folders, packages, symlinks and the stamped home folders are skipped.
  - The sticker is drawn by the bundled `icons/folder.html` + `folders.js` in a short-lived WKWebView in an off-screen window, released 20 s after use. The result is put on with `setIcon` and appended to `folders.json`; entries whose path is gone are pruned.
  - Tested: a new folder in Koding got its icon in about 4 s, and renaming it re-stickered it.
  - **Gotcha:** the first touch of `~/Desktop` raises a privacy prompt and *blocks the calling thread until it is answered*. Doing it on the main thread froze Guardia (island and pet) once.
    - All folder file work now runs off the main thread.
    - Each parent is attached on its own, so the Desktop waiting doesn't hold up Koding or home.
    - Refused parents are retried every minute.
  - `guardia://status` shows `folders.watching` and `folders.refused`.
- Guardia's own bundle icon was put in a grey frame by macOS 26 (old-style .icns), so install.sh also sets it as a custom icon (`~/.guardia/icons/self.json`).

## Revision round 9 (done, 2026-10-27): Maestro pounces in focus mode

The user asked that Maestro still leap onto the tab being closed, but shut it straight away (a very short delay). Round 6's instant close stays as the fallback.

- `FocusGuard.check()` now also asks Chrome for the front window's bounds, the active tab index and the tab count. `feet(on:)` estimates the tab's bottom centre: tabs share the strip between 80 pt on the left (traffic lights) and 100 pt on the right, up to 240 pt each, and the strip's bottom is 38 pt below the window's top.
- `PetController.pounce(on:hit:)`:
  - Leaps there along an eased arc. It takes 0.28 s plus the distance / 4000, and at most 0.6 s.
  - Then plays the swipe; the hit (the AppleScript close and the island toast) fires on swipe frame 4.
  - He then falls back to the floor.
  - The whole visit is about a second.
- It returns false when he can't be seen doing it, and the tab is closed at once with `swipeHere()`. That happens when he is off, put away for a full-screen app, on another Space, being dragged or falling, or when the spot is off his screen.
- The close can't be lost:
  - `landHit()` runs it when a drag, `stop()` or a full-screen hide interrupts the pounce;
  - FocusGuard also closes after 2 s;
  - a once-flag makes sure it closes only once.
- The `leap` pose is back in `pet/poses.js` (6 frames) and in the sprites.
- Tested: in focus mode, opening youtube.com in Chrome put Maestro on the tab within about half a second. The tab closed and he fell back to the floor.

## Revision round 10 (done, 2026-10-27): widgets in the room, the ink, the plants

The user chose widgets drawn **as things in the room** (not WidgetKit, which needs full Xcode and which macOS 26 fades on the desktop). Their picks: notes written in the island and chalked on a **chalkboard**; a **dial panel** for batteries plus a **toy traffic light** for the Mac's load; GitHub streak from **GitHub only**; weather at **the Mac's own location**; VS Code → **Folder baru**; Claude **Remote Control** sessions as name + red/green.

### Why the ink looked "nanggung" (root cause, verified with test renders)
- Freestyle treats **every mesh as an occluder, including the volumetric air box** (`RoomAir`). The camera (y = −0.6) stood 5 cm outside that box, so its front face hid nearly all ink; only a strip on the right (bookshelf, poster, guitar) kept lines. The rug and the floor/wall corners also sat just outside the box.
- Fix: the air is now a **Volume object** whose grid comes from a geometry-nodes *Volume Cube* (`lights.air_setup`). Freestyle ignores volumes. A Volume object filled by *Mesh to Volume* from a hidden box did **not** work: the hidden box is not evaluated at render time, so the air came out empty and the beam vanished.
- Freestyle also let lines through faces many metres across: the houses outside showed through the floor and the window wall. The floor, back wall and ceiling get a SIMPLE subdivision (level 2). The window wall is now built as a quad mesh with an opening (`room.wall_with_window`), because subdividing the old boolean-cut n-gon tore lines across the window.
- The floor sits 2 mm low, so objects standing on it keep inked bottom edges; the walls run down past it (a gap at their foot let the sky through, visible in the masks).
- Ink is rendered as **its own pass** (`freestyle_settings.as_render_pass`) and laid over the finished image by the compositor (`build.ink_over`, Blender 5 `scene.compositing_node_group`), so the beam's haze never veils it. Two linesets: `outline` (silhouette, border) weight 1.0 and `inner` (crease, material boundary) weight 0.62. Distance thinning is gentle inside the room (1.1 → 0.8); only the street outside fades.
- `crease_angle` is 142°: a 2-segment bevel turns a 90° edge in joints of 157.5°/135°/157.5°, so only the middle joint is inked (one line per bevelled edge). At 134° no bevelled edge was inked at all.

### Assets
- The "pale box behind the monstera" was the **ghost of an old poster** (DESIGN.md asks for those) and the two "floating boxes" were its tape scraps; without ink it read as a box. Removed; the **chalkboard** took the spot (`props.chalkboard`, slate texture `textures.js slate()`).
- Sill plants rebuilt (`props.sill_plants`): echeveria rosette (three rings), snake plant (banded blades), pothos vines trailing over the sill with heart leaves. The string-of-pearls spheres and stem-less basil leaves are gone.
- Monstera rebuilt with deep cuts (`leaf_mesh(slits=True)`), ten leaves, two greens.
- Cork board enlarged (1.16 × 0.66 m); the "besok" note became the blank **GitHub card** (`CORK['card']` in props.py must match `CARD` in textures.js).
- **Battery panel** above the desk's right end (`props.battery_panel`, `textures.js gauges()`), wired to the outlet with a cable; brass bezels.
- **Toy traffic light** on top of the bookshelf (`props.signal`), dark lenses; the lit one is printed live.

### Masks and overcast frames
- `blender/masks.py` renders, once for every frame (the camera never moves): each widget surface (`props.MASKED`) where nothing stands in front of it (all other objects are holdouts), the window's sky (`sky`) and the sky plus the street (`outside`). Output: `wallpaper/frames/masks/*.png` (white, alpha = mask, cropped) and `frames.json` `masks` + `overlays`. `render.py` keeps `masks` when it rewrites frames.json.
- `render.py` also renders **6 overcast frames** (`o0550` … `o1780`, `lights.overcast`): no sun, cool light from the east window, grey sky, a quarter of the dust. The page uses them on cloudy/rain/storm/fog days between phases 0.45 and 1.8.
- Full render (48 frames) ≈ 1 hour at scale 1.0 (≈ 75 s a frame).

### The page (`wallpaper/src/widgets.js`, `main.js`)
- Each widget draws flat in its own space, is **warped in true perspective** onto its quad (a 6×6 grid of affine triangles from a square-to-quad homography), and is clipped by its mask before it is laid into the scene: ink with `multiply` (GitHub card, dials), self-lit things with `source-over` (monitor, lit lens plus a `screen` glow), chalk with `source-over` in a colour scaled by how lit the slate came out (sampled from the render), so it dims at night. (Colour-dodge per channel turned the chalk pink at night.)
- Weather: clouds (partly), stars (clear night), fog haze and drops on the glass in the window masks; falling rain is a small canvas over the window (`widgets.js Rain`, ~24 fps while it rains, still on battery; WebKit stops it while the desktop is covered); storms flash the room now and then (CSS `#flash`).
  - A CSS layer of rain tiles under a CSS mask never showed in WebKit's desktop window, with a `guardia://` mask URL or a data: URL alike (Chrome showed it). Don't go back to it.
  - Rain and drops are dark blue-grey by day: white streaks vanished against the pale overcast sky.
- `window.guardia.setWidgets({notes, github, sessions, batteries, load, weather})`, `setLocation(lat, lon)`. Widget drawings are memoised. `demo=1` and `weather=…` URL parameters for previews; `Guardia --snapshot` uses them (`GUARDIA_SNAPSHOT_TIME`, `GUARDIA_SNAPSHOT_WEATHER`).

### The app
- `Widgets` gathers the sources and sends what changed (deduplicated by JSON) after 0.3 s; a reloaded page gets the whole set.
- **Gotcha:** WKWebView's navigation `didFinish` can arrive before the page's module script has run, so anything sent then (`window.guardia && …`) was silently dropped; the widgets never arrived, and the now-playing sleeve could miss a song at start. The page now posts `ready` through `window.webkit.messageHandlers.guardia` once `window.guardia` exists, and `WallpaperController.sendState` answers with the battery state, the song, the widgets and the location (didFinish still sends too). `WeakMessages` keeps the content controller from retaining the wallpaper.
- A failed render leaves `error` and `keys` (the widgets the page holds) in `window.__guardia`, so `guardia://status` shows them; `rain` says whether rain is falling.

### The striped wallpaper (round 6's "kadang bergaris", root cause)
- The film grain's `hash()` in `grade.js` multiplied its input by ~450 before `fract()`, and the grain's time offset grew with the page's age (`performance.now()`). After about ten minutes the inputs were so large that float32 ran out of precision: one row of grain took a single value (emulated in numpy), so the grain became regular vertical stripes, 6 px apart at 2×. A freshly loaded page (every snapshot and preview) looked clean, which is why it was only "sometimes".
- Fix: Dave Hoskins' `hash12` (it scales the input down first), the grain time wrapped (`mod 97` in the shader, `% 600` s in JS). Checked on the live window (`screencapture -l <wallpaper window id>`): the stripes are gone. Round 6's 2-px grain cells stay.
- `ClaudeSessions`: polls `~/.claude/sessions/<pid>.json` every 3 s; a session counts when it has `bridgeSessionId` (Remote Control on) and its pid is alive; `status == "busy"` → green. **This is Claude Code's internal bookkeeping**, not a documented format (seen in v2.1.310).
- `GitHubStreak`: `gh api graphql` contribution calendar every 30 min (and after wake). Streak counts back from today; today with no contribution yet does not break it. Last 15 weeks for the stamps. No `gh` → the card says "gh belum login".
- `SystemLoad`: CPU (host_statistics, smoothed over ~25 s), `kern.memorystatus_vm_pressure_level`, thermal state → green / amber / red; a change must hold 10 s.
- `Batteries`: Mac (IOPowerSources), HID accessories (IOKit `AppleDeviceManagementHIDEventService` BatteryPercent), AirPods (system_profiler every 3 min), iPhone/iPad through the private **MobileDevice** framework (dlopen; `AMDeviceNotificationSubscribeWithOptions` with network devices, read-only, never pairs). The phone shows over Wi-Fi only after "Show this iPhone when on Wi-Fi" in Finder. Four fixed dials: MAC, IPHONE, AIRPODS, then iPad or an accessory.
- `Weather`: CoreLocation (macOS reports `.authorizedAlways` for when-in-use), last place saved in UserDefaults, Jakarta otherwise; Open-Meteo every 20 min with the position rounded to 0.1°. `guardia://weather/<kind>` overrides until the next report.
- Island: the folded status lost the battery (shown only when ≤20% and unplugged); a **Catatan** page (NSTextView on ruled paper, Esc closes, saved to `~/.guardia/notes.txt`); VS Code list starts with **Folder baru** (creates `~/Koding/<name>`, opens VS Code; ⌘↵ Claude Code).
- Info.plist gained location and Bluetooth usage strings.

## Revision round 11 (done, 2026-10-27): the work corner

The user found the room too full and the widgets too small to read. Measured on a 1440 × 900 screen, the old view (a 5.4 × 5.2 m room seen with a 72° lens from about 6 m) put the monitor's text at about 5 pt, the dials' at about 5 pt and the chalk at about 12 pt. Decisions: **"Pojok kerja"** (a close view of the work wall), keep the **now-playing record** and the **tear-off calendar with pasaran**, and replace the bookshelf with a **photo shelf the user fills from the island**. Then, mid-build: photos are **not pixel art** (an exception to DESIGN.md's "people in pictures are pixel art", the user's call), and the shelf carries **decorations too**, not only photos.

### The room
- `core.py`: `ROOM_W, ROOM_D, ROOM_H = 4.0, 3.8, 2.7` (a kos-sized room). The window moved back on the left wall (`WIN y 1.55–3.0`). New shared constants: `EAST` (the morning window's cut in the right wall, also the EastSky light) and `CAMERA` (`loc (2.2, -1.15, 1.45)`, yaw 5°, fov 62°, shift_y -0.065). `build.camera()` reads it.
- `props.py` was rewritten from "the room's contents" down:
  - Back wall, left to right: the monstera in the corner (kept below the board; saturated greens, because a muted green read as dry paper in the afternoon beam), the **chalkboard** (slate 1.61 × 0.81 m), the **tear-off calendar** (0.4 × 0.6 m), and the **photo shelves** (three floating shelves, `FRAMES`, `SHELF_Z`).
  - Under the board: the desk (`DESK`), a bigger **monitor** (screen 0.62 × 0.39 m), the desk lamp, and the **battery panel** on the wall at the desk's right end (face 0.804 × 0.324 m), wired to the outlet.
  - Under the shelves: a **record cabinet** with the turntable and the **now-playing sleeve** on a stand. The **toy traffic light** stands on the top shelf.
  - Floor: the rug and Maestro's bed with a yarn ball. The chair is pulled out and turned aside (parented to an empty, `chair-rig`) so it leaves the desk in sight.
  - Gone: cork board, poster, guitar, bookshelf, string lights, pendant lamp, wall clock, record crate, floor clutter, bin, switch. Their textures (cork, poster, clock, photo) were removed from `textures.js` and `blender/textures/`.
- `LB()` builds a small box standing on its own centre, so it can be turned in place. The old code turned `B()` boxes, whose origin is the world origin, so the desk's paper sheet flew off toward the monstera.
- The cardigan's sleeve tube is now `cardigan-sleeve`; it used to share the name `sleeve` with the record sleeve.
- On screen (1440 × 900): board ≈ 385 × 200 pt (notes at ≈ 19 pt), monitor ≈ 165 × 105 pt (names at ≈ 14 pt), dials ≈ 200 × 85 pt, calendar ≈ 100 × 170 pt, photos ≈ 60–80 pt. Everything readable sits left of x ≈ 1300 pt, clear of the desktop icons' column.
- A frame takes about 2 minutes at scale 1.0 now (was 75 s): the full render is about 1.5 hours.

### The page
- `chalkBoard(notes, light, github)`: the notes on the left two thirds; past a chalk line, GitHub's **last 13 weeks as green squares**, standing up (a row per week, oldest on top; a column per day, Sunday first), month names by the row where a month starts, Sen/Rab/Jum over their columns, today ringed in chalk. The user dropped the streak number for this. Levels are GitHub's own (`contributionLevel` 0–4 from GraphQL), drawn in GitHub's dark-theme greens (brighter = more, which reads on a dark board), scaled by the board's light like the chalk. The cork board's GitHub card is gone.
- Why the board missed the user's 21–22 October commits: they went to a **private** repo, and GitHub's calendar (GraphQL as well as the public graph) leaves private contributions out unless "Include private contributions on my profile" is on. The owner sees them on github.com when signed in, which is why the user saw them there. Told the user; nothing to fix in Guardia.
- `photo(slot, img, aspect)`: each frame's picture, cover-fitted to the frame's proportions (taken from its quad), laid with multiply on the paper. Without a photo, one of five flat drawings (Maestro, the sea, flowers, hills, the city), with no people, so DESIGN.md's pixel-art rule for people is not touched.
- `sessionsScreen` (620 × 390, up to four names at 54 px) and `gauges` (804 × 324 mm, numbers at 50) were resized for the new surfaces.

### The app
- `Photos.swift`: five slots, `~/.guardia/photos/frameN-<time>.jpg` plus `photos.json` (the original file names). `Photos.print` turns the picture upright (ImageIO thumbnail with transform), at most 640 px, 15% less colour and 10% toward cream, JPEG 0.84 (≈ 90 KB). The page gets `photos` as data: URLs (`null` = the drawing).
- Island: **Rak foto** in the menu, a list of the five frames (↵ opens an NSOpenPanel, ⌘↵ restores the drawing). Dropping an image file on the island puts it in the first empty frame, or in the frame under the pointer while that list is open (`IslandView.performDragOperation`).

### Maestro over full-screen Chrome; the board without its line (same day)
- The user saw Maestro over full-screen Chrome standing in mid-air: `visibleFrame` keeps the Dock's room even in a full-screen Space, where the Dock is hidden. And he was there at all because `fullScreenInFront` wanted a window *exactly* the screen's size, which Chrome's full-screen window is not (VS Code's is).
- Over Chrome he stays (he guards it in focus mode; the user asked for him to land at the bottom, not to vanish), and `noDock` puts his floor on the screen's bottom edge, so he falls to it. Over any other full-screen app he is still put away (round 6).
- The first fix (a window that *covers* the screen) did not work. The user still saw him in mid-air. Read live while Chrome was in full screen, Chrome splits itself into toolbar windows (0,0 1440×41 and 0,41 1440×47) plus a page window below them (0,88 1440×812), so none of its windows covers the screen. `visibleFrame` was (0, 79, 1440, 821) there: the Dock's room is still reserved.
- Now `PetController.fullScreen(on:)` first asks the window server which Space the screen shows. It uses SkyLight's `SLSCopyManagedDisplaySpaces`, loaded with dlopen and only read, as yabai and Hammerspoon do. `type` 4 is a full-screen Space, and its owner `pid` plus its `TileLayoutManager.TileSpaces` pids (Split View) give the apps in it. Only on an ordinary desktop does it fall back to the old check, a window as big as the screen. `noDock` is set only for a full-screen Space with Chrome in it.
- `guardia://status` shows `noDock` and `fullScreen`: `space <bundle ids>`, `window <bundle id>`, or `-`. Verified live: the Chrome Space gave `space com.google.Chrome`, `noDock: true`, y −3.6, which is the bottom edge (it was 73.4). The VS Code Space gave `space com.microsoft.VSCode` and Maestro was put away.
- The chalk line between the notes and GitHub's squares is gone (the user's call).

### Reaching the island when it is covered (same day)
- The quiet island steps behind a window covering the top centre (a maximised or full-screen app), so it never hides a centred window title. The user found it hard to reach. Two ways in now:
  - **⌃Space** (`Hotkey.swift`, a Carbon `RegisterEventHotKey`: no Accessibility or Input Monitoring) toggles the search from anywhere, full-screen apps included. ⌃Space was free here: Spotlight is ⌘Space and the input-source shortcut on ⌃Space is off. `guardia://status` reports `hotkey: true` when it registered.
  - **The top edge:** the island's 10 Hz tick reads `NSEvent.mouseLocation`; the pointer against the top edge within 180 pt of the middle brings the island forward (`revealUntil`), and it stays while the pointer is on it.
- The status menu shows "Cari… ⌃Space".

## Revision round 12 (done, 2026-10-28): Maestra, and the cats react to the Mac

The user asked for more interactions and a second cat. They agreed to every idea offered, named her **Maestra** (instead of the suggested "Tinta"), and chose a tuxedo coat, living on the desktop with Maestro.

### Art (`pet/cat.js`, `pet/poses.js`, `scripts/render-assets.mjs`)
- One set of poses, two coats: `COATS.maestro` (orange tabby) and `COATS.maestra` (tuxedo: charcoal fur, white where he is cream (belly, socks, muzzle), a blaze between the eyes, no stripes). A white bib on her chest was removed at the user's request: her white should match his cream.
- Dark eyes and ink lines vanish on black fur. So Maestra's eyes get a yellow-green iris with a tall pupil, and her lids, closed eyes and whiskers use light `line`/`whisker` colours.
- New eye modes: `wide` and `squint`. New mouth: `tongue`.
- Twelve new animations:
  - `watch` (Claude works), `meow`, `loaf` (rain), `startle` (thunder);
  - `bob` (music, with notes), `flop` (low battery, with an empty battery), `hot` (heat lines, sweat);
  - `stalk` (laser), `bite`;
  - `beg` and `eat` (an enamel bowl with a blue rim);
  - `groom`.
- `render-assets.mjs` renders `?coat=maestro` into `Resources/pet` and `?coat=maestra` into `Resources/maestra`. Maestro's old sheets came out byte-identical.

### The app
- `PetController(cat:)` takes a `Cat` profile: sprites, scale (Maestra 0.52, Maestro 0.56) and `lazy`. Lazy means she:
  - sleeps after 60 s instead of 120;
  - naps 90–240 s through typing (`napping`);
  - walks about half as much;
  - plays no bongo;
  - tolerates 12 s of petting (he 7);
  - leaves Claude to him.
- **Mood** (`PetController.Mood`: rain, music, lowBattery, hot, claude) only changes the *resting* animation. The first that holds wins: flop > hot > loaf > bob > watch > idle. Rain, a low battery or heat also stop ordinary walks.
- **Events:**
  - `startle()`: a hop through `lift`/`liftV` on top of the ground.
  - `handBack(name)`: meow plus a balloon.
  - `alert(dismiss:)` / `alertEnd()`: run to the middle, meow until a click on either cat or the island dismisses the ring. This replaces `pet.celebrate()` in `AppDelegate.ring`.
  - `plugged()`: a stretch.
- **Mealtime:** checked every 30 s.
  - It triggers in hour 12 or 19, with the user active (any input in the last 60 s), once per meal per day. The key is `meal.<name>` in Guardia's defaults.
  - The cat walks to the middle and begs for at most 25 minutes, with a balloon "lapar…" every minute.
  - A click feeds (`eat`, then `purr`). While begging or alerting, the whole panel takes the click.
- **Cursor:**
  - Petting is the cursor moving over the body rect with no button down. 80 pt of stroking gives a purr; too long gives a `bite`, then `runAway()`.
  - The laser game, as revised the same day: the user found it hit-and-miss, and Maestra never played.
    - The old rule needed the cursor inside a band from 30 pt *below* the Dock's top to 150 pt above it, so the Dock itself didn't count. All 1.2 s of samples had to be in the band. The cat had to be idle or walking (not tapping, purring or napping). The cooldown was 8 s, and she ignored half the triggers at random with a 20 s cooldown.
    - Now the strip runs from the screen's bottom edge, the Dock included, to 160 pt above the floor line, within 800 pt of the cat. Only the latest run of samples inside the strip counts, at most 1.5 s.
    - `PetController.wiggles`: ≥ 3 x-reversals and ≥ 200 pt of travel. Tested against sample paths: deliberate wiggles pass; jitter, a pass along the Dock and back once, and a dive to the Dock don't.
    - Idle, tapping, purring, an ordinary walk and a nap may all turn into play. A cat more than 420 pt away runs over first.
    - The cat stalks 0.55 s (her 0.9 s), then leaps 0.42 s and lands with the paw (cell x 150) on the cursor (`leap(face:)` keeps the facing). It is ready again 2.5 s after the stalk began, so a steady wiggle gets pounce after pounce.
    - While the cursor is in the strip near a cat, the tick runs at 20 Hz (`laserNear`), and a resting cat turns to face a moving cursor.
    - Petting only counts slow strokes (< 500 pt/s), so a wiggle over the body is the laser.
    - `guardia://pet/try/laser` wiggles a pretend cursor (`dot`) in front of each cat for 2.6 s through the same code. Live: both stalked, he pounced, she followed, and he pounced again.
- **Perch:**
  - `decide()` sometimes (6%) leaps onto the front window of the frontmost app. It must be at least 320×200, with its top below the screen top minus the cat's height.
  - While perched, `groundOrigin()`/`bounds` come from the window's top edge.
  - Every 0.5 s (and on Space or app changes) `checkPerch()` re-reads the window with `.optionIncludingWindow`. He gets down when the window moved, closed or left the screen, or when a layer-0 window of another app sits over his seat (`.optionOnScreenAboveWindow`). JankyBorders' `borders` windows and Guardia's own are ignored.
- **`Balloon.swift`:** a native comic balloon. It uses `Ink.paperShape`, the island's paper and ink, Shantell Sans at 13 pt, and a tail to the top of the head (cell point (125, 34), mirrored). It follows the cat in `place()`.
- **`Household.swift`:**
  - It routes the mood and events to both cats. Every 4 s, both visible and free, with a 90 s quiet after each game, it may start a game:
    - chase: 7%, not in rain, heat or on low battery;
    - groom: 6%, or 13% when chasing is off;
    - swat Maestra's napping tail: 12%. She startles, then chases him.
  - When both are really asleep, she lies down by his side (back to back).
  - When both perch close on one window, the newcomer swats the other off.
- **Wiring:**
  - `ClaudeSessions` now reads every session (`Record`). `onWork(busy, done)` reports a session that was busy for ≥ 30 s and then stopped; the monitor still lists only Remote Control sessions.
  - The wallpaper page posts `thunder` with each storm flash. Lightning only flashes when not on low power, and `WallpaperController.onThunder` is debounced to 3 s.
  - Music, weather (`showWeather`, also used by `guardia://weather/<kind>`), power and load set the mood.
- **Menu and routes:**
  - The menu gets *Panggil Maestra* and a *Maestra* toggle (pref `maestra`), and the island search gets *Panggil Maestra*.
  - Routes: `guardia://maestra/on|off|come`, and `guardia://pet/try/<thunder|claude|meal|feed|chase|groom|swat|plug|climb>`.
  - `guardia://status` adds `maestra`, plus `household` (last game, mood).
- `Guardia --snapshot` writes `pet.png` and `maestra.png` (one frame of each of the 21 animations) and `balloon0-2.png`.

### Verified live (status and window list)
- Thunder: startle, then back to `loaf` (it was raining).
- `try/claude`: Maestro `meow`, balloon "meong! DESKTOP: giliranmu". Its window sat exactly over his head (x 944 = 880 + 125 × 0.56 − 6).
- `try/meal`: both walked to the middle begging. `try/feed`: `eat` with "nyam nyam", then rest; `meal.*` stored.
- Not verified on screen, because the agent can't move the user's cursor and the user was mostly in full-screen Spaces: petting, perching, and the pair games' looks. They are driven by the same state machine; `guardia://pet/try/…` shows each. (The laser was verified later with `try/laser`, see above.)

### App icons heal themselves; the cats' windows and full-screen Spaces (same day)
- **Chrome showed a folder.** Chrome updated itself to 156 and replaced its bundle. That removed `Icon\r` but left the custom-icon flag in `com.apple.FinderInfo` (bytes 8–9 = `04 00`), so macOS drew a generic folder, not even Chrome's own icon. A Dock tile of a running app keeps the icon it had at launch, so the app has to be reopened.
- `AppIcons.heal()` puts the icon back on lost apps the user owns, once nothing in the bundle has changed for 20 s, and touches the bundle for the Dock. `IconWatch` watches the folders the icon apps live in (an update swaps the bundle there), waits 25 s after the last change, and also checks every 5 min. The island says which app got its icon back. System-owned apps still get the 6-hourly toast pointing at `app-icons.sh`.
- Guardia launched by launchd may only change other apps if it is on in **App Management**; otherwise `setIcon` just returns false, and the write probe gives `Operation not permitted`. Status: `appIcons` with `lost`, `lastFixed`, `refused`, `why`.
- **Signing.** Ad-hoc signing made every build a new app to TCC, so permissions (App Management, and the Desktop folder, which had been refused) were lost on each rebuild. `scripts/signing-cert.sh` makes a self-signed code-signing certificate "Guardia" in the login keychain (untrusted, which codesign accepts). `build.sh` signs with it when present, so the designated requirement is `identifier "id.guardia.app" and certificate leaf = H"…"`.
- Verified live: VLC with `Icon\r` removed was healed by Guardia after a restart, and again by the folder watcher after a change in /Applications, without a restart.
- **Cats missing on the desktop.** A cat panel first ordered in while a full-screen Space is current stays bound to that Space (`canJoinAllSpaces` notwithstanding). Ordering it out and in again did not help; only a new window did. Guardia had been reinstalled while the user was in VS Code full screen. `start()` now leaves the panel hidden and lets `checkFullScreen()` put it up only off such a Space. Not tested: starting while Chrome is in full screen, where the cats are shown at once.

## The room gone blank (2026-11-01)
- Symptom: flat brown behind the windows, rain still falling, status saying `ready: true` with no error. Only the `#view` canvas was empty; the window and the page were alive.
- Cause: when WebKit's GPU process dies, the page's WebGL context is lost for good. Nothing throws, so the minute's repaint does nothing, and `verify()` is satisfied by `ready: true`. Nothing in the page listened for the loss. Why the process died that time is not known; the running page was gone once Guardia was reinstalled.
- Fix (`wallpaper/src/main.js`): `relight()` reloads the page 5 s after `webglcontextlost`, and `render()` checks `isContextLost()` as well. A fresh page gets a new context, and the host resends the song, widgets and place on "ready".
- Proof, real WebKit off screen with the bundle's files: killing only that test's GPU process (found as the one new `com.apple.WebKit.GPU` pid) left the old page at one flat colour (59,44,34) after 12 s, still `ready: true`, context lost; the new page was blank at 2 s and whole again at 12 s after one reload.
- `WEBGL_lose_context` does not show this in WebKit: the canvas keeps its last picture (in headless Chrome it does go blank). `guardia://wallpaper/lose` uses it, so it only exercises the reload. To see the blank, kill a GPU process.

## Styled notes (2026-11-06)
- The user asked for font size, colour and style on the board. Chosen with them: colours, sizes and styles (not doodles or deadlines), set by buttons in the island with codes that can also be typed.
- One code for everything, kept in the plain text: `{kuning tebal}teks{/}`. Words: colours `putih kuning pink biru hijau`, sizes `besar kecil`, styles `tebal garis lingkar kotak coret cetak` (`cetak` = Alfa Slab One). A code replaces the tags before it; without `{/}` it lasts to the end of the line; braces with any unknown word stay text. JS `noteRuns` and Swift `NoteStyle.marks` read the same rule: keep them in step.
- Board (`widgets.js`): `layNotes` measures each word in its own font and wraps; a ringed or boxed run gets padding; underline, strike, ring and box are drawn once per run per line. The chalk colours were pushed until each reads at 16:30, 12:00 and 21:00 (the warm grade washed the first pale blue and green into cream).
- Island (`NoteStyle.swift`): `paint` gives the page the codes' look (codes small and faint; on paper each chalk is drawn in a darker ink); `apply` puts codes in or changes the one already there, as one undo step, and keeps the words selected. A button is lit for the tags at the caret. The page grew to 372 pt.
- `Guardia --snapshot`'s `island-notes.png` shows only the first line of the page; it did before this change too (checked with the colouring taken out). The live page is the one to look at.

## No menu bar item; fewer rows (2026-11-13)
- The user wants everything from the island. The status item, its menu (also the island's right-click menu) and `catIcon` are gone; a right click on the island opens the search. The menu's switches are rows in the search (`AppDelegate.switches()` through `Launcher.switches`): Maestro, Maestra, Wallpaper hidup, Keluar dari Guardia. The island's own on/off switch was not moved (it could not be turned back on from the island); `guardia://island/on` and ⌃Space still bring it back.
- Removed because the user didn't find them useful: *Panggil Maestro/Maestra* (`comeHere`, `guardia://pet/come`, `maestra/come`) and *Istirahat 5 menit* (row, menu item, `guardia://rest`), the same as a timer. The "istirahat 5 menit" offer when a focus session ends went too, and with it `FocusTimer.Kind.rest`.

## Laci, a drawer for files in transit (2026-11-13)
- The user's ask: drop files on the island, take them out on another desktop. Chosen with them: a file leaves Laci once dragged out; everything dropped on the island goes to Laci (the old "photo dropped on the island goes in a frame" is gone; Rak foto is filled from its list).
- `Shelf.swift` keeps bookmarks (not copies) in `~/.guardia/laci.json`; files gone meanwhile drop out when read. The island: a drag entering it sets `IslandView.dropping`, which makes the content `.drop` (340×96, a dashed box); `performDragOperation` adds the files and toasts. The folded status shows a drawer and the count (`shelfWidth`). The *Laci* list (`Launcher.List.shelf`) has rows with `Command.files`, drawn with the files' own icons; a press on such a row waits for mouseUp (opens the file) or a drag of 4 pt (a dragging session of the files, `.copy` to other apps only); `endedAt` with an operation takes them out of Laci. The island's own drag can't drop back in (`draggingSource` check).
- `--snapshot` uses a throwaway Laci in the temp folder with three repo files (`island-search-shelf.png`, `island-drop.png`, `island-status-shelf.png`, `island-toast-shelf.png`). Dropping and dragging out were not tried live by the agent (it doesn't move the user's cursor).

## The iMac, the hoodie, the internet on the screen (2026-11-14)
- The user: the yellow cloth on the chair read as nothing, and wanted the computer to be an iMac showing the internet connection (ping). Chosen with them: a 24-inch iMac in colour (blue), a hoodie.
- `props.imac()` replaces the beige monitor: a 0.64 m panel (white bezel face via `faces_material`, blue back), a pale blue chin, a bent sheet stand (`place`d box) and foot. The screen quad is 0.604 × 0.338 m; `textures.js screen()` is 604 × 338 to match. The blue was deepened (#3F72B0 / chin #7FA9D8) after the golden light washed the first one grey.
- The cardigan became a hoodie (`props.hoodie`, a draped body, kangaroo pocket, hood, cords, sleeves), but the user still found it odd, so the chair got a **seat cushion** instead (`props.seat_cushion`): a subdivided box puffed in the middle and pulled in by a button, red-and-cream gingham (`cushion_material`, a smaller check than the curtains'), two ties to the back posts. Nothing hangs off the chair now, and the monstera behind it shows whole.
- `render.py --region x0,y0,x1,y1` renders only that part of each frame (a little wider, since a border render's edge comes out different) and pastes it into the frame already there with ImageMagick. For the cushion: 0.2,0.48,0.9,1.0, wide enough for the hoodie's shadow in the sun patch on the rug, which moves through the day. Checked against a full render: a seam of 6 px over 24 levels at most, the size of the WebP loss. Find the region by diffing one full test render against the old frame.
- The screen: `NetPing` (Widgets.swift) runs `/sbin/ping -c 1 -t 2 1.1.1.1` every 15 s on a utility queue and keeps 20 results; it sends `net` {host, history} once a minute, or at once when the line goes down or comes back (each widget change redraws the room). `widgets.js netScreen` (604 × 338): the latest in big figures in green/amber/red (80/200 ms), twenty bars (sqrt scale to 300 ms, a red × for no answer), and a word. The Claude sessions no longer go to the room; `ClaudeSessions.onWork` still drives the cats.

## The rework, stage 1: the black island and search (2026-12-30)
- The user's ask: a 2D wallpaper with only what is useful (notes, GitHub, ping, RAM, CPU, cats), the island and VS Code black and Apple-like, Live Transcript and chess-sf controlled from the island, sticky notes with sections, and search for files and apps in place of ⌘Space. Stages: 1 island + search + themes (this), 2 wallpaper and stickies, 3 chess, 4 transcript, 5 tidy up. Each is installed, then waits for feedback.
- **Search.** `SearchIndex` keeps names only, one shard per folder, so an FSEvents event reads one folder again. `Match` scores bytes: whole name 100, beginning 80, word start 60, initials 58, inside 36, letters in order 18 (apps and commands only); then recency, depth, use (`~/.guardia/usage.json`, half-life two weeks), and 24 for apps so they lead when equal. 60 000 names take 6 ms (`test.sh`). Left out: hidden, `Library`, `node_modules` and the like, caches, and `build/dist/out/target/vendor/bin/obj` only beside a project file.
- Desktop, Documents and Downloads are opened first on a queue each, because `opendir` waits for the answer to the permission prompt. Until one is open the index holds it (`SearchIndex.hold`), so no change elsewhere can walk into it and stop the main queue. A refused folder is tried again every two minutes; waiting and refused folders are named in the results and in `status.json`.
- Everything inside `~/Music` and `~/Movies/TV` is left out: reading it asks for "Apple Music and your media library".
- **⌘Space.** An app's hot key loses silently to macOS's own, so `Hotkey.takenBySystem` asks `CopySymbolicHotKeys` first. `scripts/spotlight-key.sh` edits entry 64 of `com.apple.symbolichotkeys` and applies it live with `activateSettings -u`; the old entry is kept in `~/.guardia/backup/spotlight-key.plist`. `guardia://keys` makes a running Guardia look again.
- **The island.** One `@Observable IslandState`; `IslandController.refresh()` writes only what changed. The panel shows a crop of a stage of fixed size, so it can grow at once and shrink 0.6 s later without the content moving. The text field and the notes' text view are AppKit's and lie over the SwiftUI view at fixed places. Keys go through `IslandKeys.action` (pure, tested); there is no main menu, so ⌘A ⌘C ⌘V ⌘X ⌘Z are passed on by hand.
- **Dragging out.** The session starts from the host view with a source the controller keeps (`IslandDrag`), because the row is gone once the island folds. Losing the keyboard is ignored while dragging. Dropped on nothing, the list comes back.
- Tiles *Alarm* and *Spotify* hold the places meant for *Transkrip* and *Catur* (stages 3 and 4). ⌘N adds a line to `notes.txt` until the stickies exist (stage 2).
- **A snapshot must own everything it can write.** On 2026-12-30 `--snapshot` emptied the user's real `notes.txt` (54 bytes, not recoverable): closing the made-up notes page saved it. It now gets a `Notes(file:)` and a `Shelf(file:)` of its own, and emptying the notes keeps the last text in `~/.guardia/notes-sebelumnya.txt`. Give any new store a file of its own there too.
- Measured 2026-12-30 with VS Code in full screen, over 50 s: Guardia 0.5% of a core and 28 MB, WebKit 1.7% and 332 MB, borders 0.3% and 189 MB. Before the change (another moment, so only roughly comparable): 1.3% and 26 MB, 1.6% and 331 MB, 0.1% and 171 MB.
- `guardia://island/close` and `guardia://island/notes` open and close pages for a screenshot; close what you opened, the user may be typing.
- Pictures of every state without movement: `GUARDIA_SNAPSHOT_ISLAND=1 … --snapshot <dir>` (files shown are made up, except the Koding folder lists).

## Tools and gotchas

- Reinstall Guardia while the user is on an ordinary desktop if you can (see the full-screen Space note in round 12).
- **swiftc is broken** by a stale CLT `module.modulemap`. `guardia-app/build.sh` works around it with a VFS overlay. Reinstall the app with: `launchctl bootout gui/$UID/id.guardia.app`, then copy `build/app/Guardia.app` to `~/Applications`, then `launchctl bootstrap gui/$UID ~/Library/LaunchAgents/id.guardia.app.plist`. Copying while the agent runs fails, because launchd relaunches Guardia mid-copy.
- `screencapture -x` works for this agent as of 2026-10-28 (the note below it predates that). Other ways to verify:
  - wallpaper: `node scripts/preview.mjs --times 16:30,21:00` (headless Chrome renders in `build/preview/`);
  - native surfaces: `Guardia --snapshot <dir>` writes the island states, `pet.png` (one frame from each animation, through the real sprite layer), and the wallpaper as WebKit renders it;
  - window placement: CGWindowList, using a small Swift script compiled with the same overlay flags.
- Homebrew 7 needs `brew trust --formula felixkratz/formulae/borders`.
- Spicetify: re-run `spicetify backup apply` after Spotify updates. **Don't** run `spicetify config a b` to query values, because it sets them.
- Performance target: about 1% CPU at idle. Last measured 2026-10-26 with the user active: Kamar about 1.0%, WebKit about 0.5%. What keeps it there:
  - CSS dust and no animated grain;
  - the pet ticks at 20 Hz when moving, 10 Hz when awake, and 4 Hz asleep;
  - the pet only sends `ignoresMouseEvents` to the window server when the value changes;
  - the island's paper is cached.
- zsh does not word-split unquoted variables, so build argument lists as arrays (or use `${=var}`).

## Next steps

1. Wait for the user's feedback on stage 1 (search, ⌘Space, the tiles, the black themes). Only they can try dragging a file from the island into a full-screen Chrome, and how the opening feels.
2. Then stage 2: the 2D wallpaper with stickies (sections and quick notes), GitHub, ping, CPU, RAM and the cats, with its own plan from the [design](superpowers/specs/2026-12-30-guardia-rework-design.md). `notes.txt` becomes the first sticky.
3. Then chess (3), transcript (4) and tidying up (5: JankyBorders, the Spotify and Chrome themes).
4. Open from before: the iPhone dial needs Finder's Wi-Fi option; whether the Claude session file format changes; more sites for focus mode (`FocusGuard.sites`).
