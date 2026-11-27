# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never played by a person on a phone. | The blueprint's top risks are players not understanding echoes, input timing, and puzzles that can't be solved. Rooms are checked by a scripted solution each, the rules are deterministic, the first room is guided, and trails show where echoes go. But only scripted swipes have tested this. | Run `docs/MANUAL_TEST.md` with new players. |
| 2 | Par is the scripted solution's number of loops, not a proven minimum. | The content report proves rooms that need echoes can't be done alone. Whether a par-3 room could be solved with one echo was not searched exhaustively (too many echo routes). A cleverer solve simply earns gold too. | Watch for players beating par; lower it in `data/rooms.json` if they do. |
| 3 | Fifteen rooms, not the blueprint's long-term thirty. | The release set (blueprint: 8 puzzles) is exceeded; more rooms can be added to `data/rooms.json`, and the report checks each. | Add rooms after launch. |
| 4 | Audio has not been listened to by a person. | All sounds and the music are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 5 | Bundle identifier is a placeholder (`com.harry0052.echocrew`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 6 | Only a debug-signed APK was built. | Store builds need a release keystore, and iOS needs a Mac with Xcode. | Follow `docs/EXPORT.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 7 | On the smallest phones (360 x 640), the tallest rooms (nine rows) have small cells. | Swiping anywhere on the board works, so taps don't need to hit a cell; the play-through checks every button is 48 px. |
| 8 | The trails assume you wait. | If you push a crate into an echo's way, the echo's real path differs from its trail. The board itself is always exact. |
| 9 | There is no on-screen debug overlay for state transitions (blueprint G0). | Transitions are logged (`App.state_log`) and checked by the flow test instead. |
| 10 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 11 | English only. | All text is in `data/rooms.json` or the screen scripts. |

## Fixed during the build

- Saving right after the winning step trimmed the winning move before the solve was recorded, so the medal was dropped. The solve is now recorded first; the flow test checks the medal is on disk.
- Taps were ignored while a method reference was mistaken for "paused"; caught by the play-through.
