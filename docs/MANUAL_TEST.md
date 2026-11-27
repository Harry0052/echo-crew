# Manual test plan (physical devices)

Automated tests cover the rules, the save file and a scripted play-through.
They cannot judge feel, sound or real fingers. Run this list on real
hardware before publishing. Mark each line PASS / FAIL and note the device.

## First launch

- [ ] A fresh install starts with no network connection and reaches the home screen, in portrait.
- [ ] Nothing important sits under the notch, the camera hole or the rounded corners.
- [ ] Give the phone to three people who haven't seen the game and say nothing. Note whether each one commits an echo and solves the first room without help, and how long it takes.

## The loop (the blueprint's top risks)

- [ ] Swiping steps exactly one square, every time, even when swiping fast; a tap on a neighbouring square also steps.
- [ ] Every step feels instant (well under a tenth of a second).
- [ ] After a Commit, players understand the see-through robot is their last loop. Do the trails help?
- [ ] The timeline makes sense: which row is which, and which tick you're on.
- [ ] Bumping a shut door is understood (the line explains it), and Escort's trick is discoverable.
- [ ] Out of steps: the card's choices are clear, and nobody feels punished.
- [ ] Undo at the start of a loop brings the last echo back as your loop; this isn't confusing.
- [ ] Each room's solution feels fair once seen. Note any room people give up on.

## Rooms, medals and the museum

- [ ] Medals are understood (gold at par, shown on the room's line).
- [ ] New crew colours appear at 3, 6, 9 and 12 gold medals, and can be chosen in the museum.
- [ ] The museum replays look right and loop calmly.

## Interruptions

- [ ] Halfway through a loop, press the home button, then come back: the echoes and the loop are exactly as they were.
- [ ] Swipe the app away and open it again: the same (CONTINUE, then the room).
- [ ] Take a phone call (or set an alarm) mid-loop: nothing is stuck.
- [ ] Android back button: it pauses a room, closes dialogs, and leaves from home.

## Settings

- [ ] Music and sound volumes work separately, and stay after a restart.
- [ ] Reduce motion: steps jump instead of sliding, nobody hops, museum exhibits stand still.
- [ ] Reset progress asks to confirm, clears medals and rooms, and keeps the settings.
- [ ] There is no link, store page, share sheet, web view or ad anywhere.

## Sound

- [ ] Listen to every sound on a phone speaker and on headphones: steps are soft and quick, the bump and "out of steps" are gentle.
- [ ] The music loops without a click.

## Performance

- [ ] Smooth on a low-end Android phone (2 GB RAM), including the museum with many exhibits.
- [ ] Twenty minutes of play: the phone doesn't get warm, and memory stays flat.
