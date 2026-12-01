# Echo Crew

**[Play it in your browser](https://harry0052.github.io/echo-crew/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original time-loop puzzle game for phones, built with **Godot 4.7** and
GDScript.

Each room is a small grid with switches, doors and crates. You have ten
ticks to reach the exit. Usually you can't do it alone: the switch that
opens the door is somewhere else. So you **commit** a loop. Those ten ticks
become an **echo**, a see-through copy of you, and the next loop starts from
the beginning with your echo replaying every step beside you, tick for tick.
Echoes hold switches, push crates and walk through doors, while you go
through the door you couldn't open alone. With three echoes, four of you
walk in step.

Everything is deterministic: the same moves always give the same board, and
faint trails show exactly where each echo will go. There are fifteen rooms in
three wings (First Echoes, Weights, Clockwork) with plates, heavy plates that
need two of you, latches that stay on, and crates. Solve a room in its par
number of loops for a gold medal. Gold medals open crew colours, and the
museum replays your best solutions.

Portrait only, and fully offline. There are no accounts, ads, analytics,
purchases or links.

| Echo Crew | Your last loop helps you | Three of you in step | Plan every tick | Solve it for gold | Fifteen rooms | A museum of your loops | Echoes try again |
|---|---|---|---|---|---|---|---|
| ![](store/screenshots/01_echo_crew.png) | ![](store/screenshots/02_your_last_loop_helps_you.png) | ![](store/screenshots/03_three_of_you_in_step.png) | ![](store/screenshots/04_plan_every_tick.png) | ![](store/screenshots/05_solve_it_for_gold.png) | ![](store/screenshots/06_fifteen_rooms.png) | ![](store/screenshots/07_a_museum_of_your_loops.png) | ![](store/screenshots/08_echoes_try_again.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:**
  - Automated tests of the rules:
    - identical moves always give identical boards (T01);
    - Commit makes exactly one echo, even pressed twice in one frame (T02);
    - two echoes can stand on one heavy plate and open its door (T03);
    - resetting a room clears its echoes but never a medal (T04);
    - undo, through commits too, never puts the echoes out of step (T05);
    - every room is solved by its scripted solution (T06);
    - plates, latches, door groups, doors that can't shut on anyone, crates, bumps, medals, unlocks, crew colours, save repair, random stress.
  - A content report that replays every room's solution and searches every one-loop route to prove that rooms needing echoes can't be solved alone.
  - An automated play-through with real swipes and taps, at four portrait screen sizes, with larger text and on a simulated notched phone. It covers:
    - the first room, with a wall bump, Commit (double-tapped) and the solve;
    - running out of steps and trying again;
    - undo, pause, and the app sent to the background;
    - two echoes and a solve;
    - a reset that keeps the medal;
    - the rooms, the museum and the settings.

    On every screen it checks that no text is smaller than 16 px, that all text has enough contrast, that every button is at least 48 px, and that nothing leads outside the game.
  - A 20-minute random-input soak.
  - A debug Android build.

  Numbers and raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:**
  - Play by real people on a physical phone.
  - How the sound actually sounds.

  See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Move.**
  - Swipe on the board to step one square, or tap a square next to the hero.
  - **Wait** stands still for a tick.
  - Each loop has ten ticks; the timeline under the board shows every loop's moves.
- **Switches and doors.** A door opens while every switch of its colour and shape is on (circle, triangle or square).
  - A **plate** is on while anyone, or a crate, stands on it.
  - A **heavy plate** (two dots) needs two of you.
  - A **latch** (with a hook) stays on for the rest of the loop once pressed.
  - A door never shuts on anyone standing in it.
- **Crates.** Walk into a crate to push it one square. A crate can hold a plate.
- **Commit.**
  - Your loop becomes an echo, and the next loop starts.
  - Echoes act first each tick, oldest first; then you.
  - Bumping a shut door uses the tick, and your echo will try that move again, when the door may be open.
- **Undo** takes back a step, or, at the start of a loop, the last commit. **Reset** (the bin) clears every echo, and asks first.
- **Out of steps?** Commit the loop as an echo, try it again, or undo.
- **Medals.**
  - Gold at the room's par number of loops, silver one over, bronze beyond.
  - A better solve raises a medal; nothing ever lowers one.
  - Gold medals open crew colours (in the museum).
- **Settings:**
  - music and sound volumes;
  - vibration;
  - reduce motion (no hops, slides or replays);
  - larger text;
  - reset progress.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. The automated
play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/echo-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`.
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, the rooms, a puzzle room, the museum
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the room rules (grid, switches, doors, crates), the loop being recorded (echoes, undo, commit), progress and medals
scripts/ui/             screens and the drawings (tiles, switches, doors, the crew)
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   rooms.json (the fifteen rooms with their scripted solutions, wings, crew colours, tuning)
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (room report, audio, icons, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

`scripts/game/` holds every rule with no nodes. Every board is a fresh replay
of the echoes and the current loop from tick 0, so the screens, tests,
content report and bots all see exactly the same game.

## Making rooms

- Rooms are drawn as text in `data/rooms.json` (the legend is at the top of the file).
- Each room has a scripted `solution` whose number of loops is its `par`.
- After a change, check every room again:

```bash
godot --headless --path . --script res://tools/room_report.gd
```

- Sound is rendered by `tools/make_audio.py`, and icons by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, rooms, code, art and audio in this repository are original to
this project. See [LICENSE.md](LICENSE.md) for terms and third-party notices:
the Godot Engine, and the Outfit and Space Grotesk fonts under the SIL Open
Font License. The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
