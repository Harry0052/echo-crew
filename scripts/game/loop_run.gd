class_name LoopRun
extends RefCounted
## The puzzle in progress (ActionRecorder + GhostPlayback + LoopCommit): the
## echoes committed so far and the moves of the loop being recorded now.
## Everything on the board is replayed from these two from tick 0 every time,
## so undo can never put the echoes out of step (T05).
##
##  - step(): records one move. A move into a wall isn't recorded; bumping a
##    shut door or a stuck crate is (its echo will try again later).
##  - commit(): this loop's moves become a new echo and the next loop starts.
##    It needs at least one move and a free echo slot, so pressing it twice
##    makes exactly one echo (T02).
##  - undo(): takes back the last move; at the start of a loop it takes back
##    the last commit, so the echo becomes your loop again.
##  - retry(): starts this loop over (echoes stay). reset(): clears every echo
##    and the loop; medals already earned are kept elsewhere (T04).
## `s` is the saved {"level", "echoes", "run"} dictionary, edited in place.

var room: EchoRoom
var max_echoes: int
var s: Dictionary
var events: Array[Dictionary] = []
var _frames: Array[Dictionary] = []
var _dirty: bool = true


func _init(p_room: EchoRoom, p_max: int, state: Dictionary) -> void:
	room = p_room
	max_echoes = p_max
	s = state
	repair()


func echoes() -> Array:
	return s["echoes"]


func run() -> String:
	return str(s["run"])


func loop_number() -> int:
	return echoes().size() + 1


func echoes_left() -> int:
	return max_echoes - echoes().size()


func tick() -> int:
	return run().length()


func steps_left() -> int:
	return room.ticks - tick()


## Every frame of this loop so far (frame 0 is before anyone moves).
func frames() -> Array[Dictionary]:
	if _dirty:
		_frames = room.play(echoes(), run(), tick())
		_dirty = false
	return _frames


func now() -> Dictionary:
	var f := frames()
	return f[f.size() - 1]


func won() -> bool:
	return bool(now()["won"])


## True when the loop has used every step without reaching the exit.
func out_of_steps() -> bool:
	return tick() >= room.ticks and not won()


## Where the echoes will go for the rest of this loop if the player waits (the trails on the board).
func preview() -> Array[Dictionary]:
	return room.play(echoes(), run(), room.ticks)


## Records one move. Returns "ok", "won", "wall", "door", "crate", "full" or "done".
## A move into a wall isn't recorded (walls never move). A move into a shut
## door or a crate that can't budge is recorded as a bump: it uses the tick,
## and the echo it becomes will try that move again - by then the door may be
## open. ("door" and "crate" mean the move was recorded but bumped.)
func step(act: String) -> String:
	if won():
		return "done"
	if tick() >= room.ticks:
		return "full"
	if act != "W" and not EchoRoom.DIRS.has(act):
		return "wall"
	var me := echoes().size()
	var before: Vector2i = now()["bodies"][me]
	if act != "W" and room.is_wall(before + EchoRoom.DIRS[act]):
		events.append({"type": "blocked", "why": "wall"})
		return "wall"
	var trial := room.play(echoes(), run() + act, tick() + 1)
	var after: Dictionary = trial[trial.size() - 1]
	s["run"] = run() + act
	_frames = trial
	_dirty = false
	if bool(after["won"]):
		events.append({"type": "won", "loops": loop_number()})
		return "won"
	if act != "W" and after["bodies"][me] == before:
		var to: Vector2i = before + EchoRoom.DIRS[act]
		var why := "door" if room.doors.has(to) else "crate"
		events.append({"type": "bumped", "why": why})
		return why
	events.append({"type": "step", "act": act})
	return "ok"


## Locks this loop's moves in as a new echo. Returns "ok", "empty", "no_echoes" or "done".
func commit() -> String:
	if won():
		return "done"
	if run() == "":
		return "empty"
	if echoes_left() <= 0:
		return "no_echoes"
	echoes().append(run())
	s["run"] = ""
	_dirty = true
	events.append({"type": "commit", "echoes": echoes().size()})
	return "ok"


func can_undo() -> bool:
	return run() != "" or not echoes().is_empty()


## Takes back the last move (or, at the start of a loop, the last commit).
func undo() -> bool:
	if run() != "":
		s["run"] = run().substr(0, run().length() - 1)
	elif not echoes().is_empty():
		s["run"] = str(echoes().pop_back())
	else:
		return false
	_dirty = true
	events.append({"type": "undo"})
	return true


## Starts this loop over; the echoes stay.
func retry() -> void:
	s["run"] = ""
	_dirty = true


## Clears every echo and the loop (medals are kept by the level book).
func reset() -> void:
	echoes().clear()
	s["run"] = ""
	_dirty = true
	events.append({"type": "reset"})


## Makes a loaded run valid, in place: known moves only, at most one loop of each, at most max echoes.
func repair() -> void:
	if typeof(s.get("echoes")) != TYPE_ARRAY:
		s["echoes"] = []
	var clean: Array = []
	for e in s["echoes"]:
		if typeof(e) == TYPE_STRING and _valid(str(e)) and str(e) != "" and clean.size() < max_echoes:
			clean.append(str(e))
	(s["echoes"] as Array).assign(clean)
	var r := str(s.get("run", "")) if typeof(s.get("run")) == TYPE_STRING else ""
	s["run"] = r if _valid(r) else ""
	# a saved loop that already won (or replays into a wall) is trimmed back to where it was still playing
	var f := room.play(echoes(), run(), tick())
	if f.size() - 1 < tick():
		s["run"] = run().substr(0, f.size() - 1)
	if bool(f[f.size() - 1]["won"]) and run() != "":
		s["run"] = run().substr(0, run().length() - 1)  # a won loop is finished: it's never resumed as won
	_dirty = true


func _valid(m: String) -> bool:
	if m.length() > room.ticks:
		return false
	for ch in m:
		if not "UDLRW".contains(ch):
			return false
	return true
