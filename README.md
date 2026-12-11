# SudokuMind

A Sudoku game in Godot 4.6 for Wacom pen displays, iPhone (touch), Mac (mouse and keyboard) and the web.

## Play

| Device | Select a cell | Enter a digit | Erase | Other |
|---|---|---|---|---|
| Touch | tap | tap a key | Erase key | tap a level name to change level |
| Pen | tap | tap a key | pen eraser end on a cell (Mac app only; browsers do not report it), lower button (set to Right Click in the Wacom driver) on a cell, or Erase key | hovering shows a ring on the cell |
| Mouse | click | click a key | right-click a cell | hover ring |
| Keyboard | arrows (start from the centre) | 1-9 | 0, Backspace, Delete | N notes, Z undo (also Cmd/Ctrl+Z), Escape clears selection and lock |

Two entry orders; only one is active at a time.

- **Cell first:** press a cell to select it (press it again to deselect), then press a digit key. The digit goes into the selected cell.
- **Digit first:** with no cell selected, press a digit key to lock it (press it again to unlock), then press cells. Each press puts the locked digit in that cell.

**Notes** switches digit entry between a real digit and a pencil mark. A placed digit removes that mark from its peers. A digit placed nine times is dimmed on the keypad. Entries that clash with a peer are drawn red. **Undo** steps back through every change of this puzzle (the undo history is not saved).

**Changing level:** tapping a level name starts a new puzzle. If the current puzzle has any entries or pencil marks, the first tap only arms it: the name and a `New game?` readout turn purple. Tap the name again within 3 seconds to confirm; otherwise it lapses. The game is saved on every change and when the app loses focus; the clock pauses while the app is not in focus.

| Level | Givens (target) |
|---|---|
| Easy | 40 |
| Medium | 34 |
| Hard | 29 |
| Expert | 24 |

Difficulty is the number of givens, nothing more. Every puzzle has exactly one solution and is point-symmetric. A puzzle lands on the target, or a clue or two above it when nothing more can be removed. Expert is the exception: 24 is the floor, and most Expert puzzles end at 26.

## Map

```
project.godot      project settings
main.tscn          the one scene: Main with TopBar, Board, Keypad
icon.svg           the one mark every platform icon is made from
export_presets.cfg Web, macOS and iOS export targets
core/              rules and state; knows nothing of ui/
  puzzle.gd        Puzzle: generate, solve, count solutions, peers, conflicts (pure static functions)
  game.gd          Game: one session: givens, grid, notes, undo, clock, save/load
ui/                everything drawn or touched
  style.gd         Style: palettes (dark/light), fonts, drawing helpers
  main.gd          Main: owns the Game and selection, layout, keyboard, clock, routing
  top_bar.gd       view: level picker and clock
  board.gd         view: the 9x9 grid, cell pointer input, hover
  keypad.gd        view: digit keys and Undo / Erase / Notes
tests/test.gd      headless checks
tools/notices.gd   prints the engine's licence notices
tools/dtp.sh       release lane
```

## How it fits together

`core/` knows nothing of `ui/`, and `puzzle.gd` knows nothing of `game.gd`. Views know `Main`, `Game` (read-only), `Style` and `Puzzle`'s read-only queries and level table, never each other. Views never change the Game.

```
view signal -> Main -> Game -> `changed` -> Main.refresh() -> every view redraws
```

A view emits a signal (`cell_pressed`, `key_pressed`, `level_chosen`). Main interprets it using the selection, the locked digit and the notes mode, and calls the Game. The Game changes, saves and emits `changed`; Main redraws everything. All layout is computed in `Main._layout()` from one cell size.

## Extend

- **New level:** add an entry to `Puzzle.LEVELS` (`core/puzzle.gd`). The top bar, generator and tests read it from there. The top bar fits about five short names at phone width; more need a smaller font in `ui/top_bar.gd`.
- **New colour or theme:** add a role to `_DARK` and `_LIGHT` in `ui/style.gd` and ask for it with `Style.color(&"role")`. A third theme is a third dictionary and a branch in `Style.color()`.
- **New key:** append an id to `_IDS` in `ui/keypad.gd` (and extend `key_rects()` if it is not one of the three action keys), then add its case to `Main._key_pressed()` in `ui/main.gd`. A keyboard shortcut is a case in `Main._unhandled_key_input()`.
- **New input method (for example handwriting on the board):** recognise it in `Board._gui_input()` (`ui/board.gd`), emit a new signal such as `digit_drawn(index, digit)`, connect it in `Main._ready()` and have the handler call `Main._apply()`.
- **New view:** add a child Control to `main.tscn` with its own script holding a `main` reference. In `ui/main.gd`: add it to the list in `_ready()` that hands out `main`, connect its signal there, give it a rectangle in `_layout()` and add it to the list in `refresh()`.
- **Rule variant:** jigsaw is the box index (third entry per cell) in `Puzzle._build()` plus the bold lines in `Board._draw()`; peers, conflicts, solver and generator follow from the unit table. Diagonals need a fourth unit per cell, so first generalise the stride of 3 in `_units`, `_toggle()`, `_fill()` and `_search()` and the 27 masks.

## Run and test

```
G=/Applications/Godot.app/Contents/MacOS/Godot
$G --path .                                   # play (opens a window)
$G --headless --path . --import               # after adding scripts or assets
$G --headless --path . -s tests/test.gd       # tests; exit code 0 if all pass
$G --headless --path . -s tools/notices.gd > COPYRIGHT.txt   # engine licence notices, at release
```

## Release

`tools/dtp.sh`, from a clean `main`. Bump `config/version` in `project.godot` first (every release is a minor: `x.y.0`); the tag is that version.

1. Runs the tests.
2. Exports the `Web` and `macOS` presets from `export_presets.cfg` into `build/` (ignored by git and, through `.gdignore`, by Godot).
3. Writes Godot's licence notices to `COPYRIGHT.txt` and ships them with both builds.
4. Thins the Mac app to Apple Silicon and signs it with the Developer ID certificate. It is not notarized: it is installed on this Mac, not distributed.
5. Publishes the web build to https://seancheren.com/sudoku/: uploads beside the live folder, checks it on the host, swaps, keeps one previous copy, then checks that the site serves the bytes just built.
6. Installs the Mac app in `/Applications`, tags, and pushes `main` with the tag.

The web build is a single-threaded PWA, so it needs no special headers and can be added to an iPhone Home Screen. For a native iPhone build, export the `iOS` preset (it writes an Xcode project) and build that for the device:

```
$G --headless --path . --export-release iOS <dir>/SudokuMind.ipa
xcodebuild -project <dir>/SudokuMind.xcodeproj -scheme SudokuMind -configuration Release \
  -destination 'generic/platform=iOS' CODE_SIGN_IDENTITY="Apple Development" build
xcrun devicectl device install app --device <name> <DerivedData>/Build/Products/Release-iphoneos/SudokuMind.app
```

Exports need Godot's export templates for the editor's exact version (Web, macOS, iOS) in `~/Library/Application Support/Godot/export_templates/`.
