class_name EchoRoom
extends RefCounted
## One puzzle room and its rules (GridTurnEngine + SwitchOccupancy +
## DoorCondition). Pure and deterministic: the same echoes and the same moves
## always give the same board (T01), because every board is computed from
## scratch by replaying the actions from tick 0.
##
## The grid, one character per cell:
##   #  wall            .  floor          S  start         E  exit
##   a b c   plate        (on while anything stands on it)          - groups A B C
##   x y z   heavy plate  (on while TWO things stand on it)          - groups A B C
##   l m n   latch        (on for the rest of the loop once pressed) - groups A B C
##   A B C   door         (open while every switch of its group is on;
##                          it can't shut on someone standing in it)
##   o       crate        (pushed one cell by anyone walking into it)
##
## Each tick the echoes act first, oldest first, then the player. Actions are
## U D L R (move one cell) or W (wait). Crew members may share a cell (they're
## echoes of the same hero); walls, shut doors and crates that can't move
## block. A crate moves if the cell beyond it is free floor with nobody on it.
## The room is won the tick the player stands on the exit.

const DIRS := {"U": Vector2i(0, -1), "D": Vector2i(0, 1), "L": Vector2i(-1, 0), "R": Vector2i(1, 0)}
const GROUPS := ["A", "B", "C"]

var id: String
var w: int
var h: int
var ticks: int
var walls: Dictionary = {}       # Vector2i -> true
var start: Vector2i
var exit: Vector2i
var switches: Dictionary = {}    # Vector2i -> {"type": "plate"|"heavy"|"latch", "group": "A"}
var doors: Dictionary = {}       # Vector2i -> "A"
var crates0: Array[Vector2i] = []


func _init(level: Dictionary, p_ticks: int = 10) -> void:
	id = str(level.get("id", ""))
	ticks = p_ticks
	var rows: Array = level["grid"]
	h = rows.size()
	w = 0
	for r in rows:
		w = maxi(w, str(r).length())
	for y in h:
		var row := str(rows[y])
		for x in w:
			var ch := row[x] if x < row.length() else "#"
			var p := Vector2i(x, y)
			match ch:
				"#":
					walls[p] = true
				"S":
					start = p
				"E":
					exit = p
				"a", "b", "c":
					switches[p] = {"type": "plate", "group": GROUPS["abc".find(ch)]}
				"x", "y", "z":
					switches[p] = {"type": "heavy", "group": GROUPS["xyz".find(ch)]}
				"l", "m", "n":
					switches[p] = {"type": "latch", "group": GROUPS["lmn".find(ch)]}
				"A", "B", "C":
					doors[p] = ch
				"o":
					crates0.append(p)


func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h


func is_wall(p: Vector2i) -> bool:
	return not inside(p) or walls.has(p)


## Plays the room. `echoes` are the committed runs (oldest first); `run` is the
## player's moves this loop. Returns one frame per tick, starting with the
## frame before anyone moves:
##   {"bodies": [Vector2i] (echoes in order, then the player), "crates": [Vector2i],
##    "on": {switch pos: true}, "open": {door pos: true}, "latched": {pos: true},
##    "won": bool, "moved": [bool] (did each body move this tick), "pushed": [crate index]}
## Stops early on the tick the player reaches the exit.
func play(echoes: Array, run: String, length: int = -1) -> Array[Dictionary]:
	var n := ticks if length < 0 else length
	var bodies: Array[Vector2i] = []
	for e in echoes:
		bodies.append(start)
	bodies.append(start)
	var crates: Array[Vector2i] = crates0.duplicate()
	var latched := {}
	var frame := _settle(bodies, crates, latched, {})
	frame["won"] = false
	frame["moved"] = []
	frame["pushed"] = []
	var frames: Array[Dictionary] = [frame]
	for t in n:
		var open: Dictionary = frame["open"]
		var moved: Array = []
		var pushed: Array = []
		for i in bodies.size():
			var act := "W"
			if i < echoes.size():
				var e := str(echoes[i])
				act = e[t] if t < e.length() else "W"
			else:
				act = run[t] if t < run.length() else "W"
			var ok := false
			if DIRS.has(act):
				var to: Vector2i = bodies[i] + DIRS[act]
				if not _blocked(to, open):
					var ci := crates.find(to)
					if ci < 0:
						ok = true
					else:
						var beyond: Vector2i = to + DIRS[act]
						if not _blocked(beyond, open) and not crates.has(beyond) and not bodies.has(beyond):
							crates[ci] = beyond
							pushed.append(ci)
							ok = true
				if ok:
					bodies[i] = to
			moved.append(ok)
		frame = _settle(bodies, crates, latched, open)
		frame["moved"] = moved
		frame["pushed"] = pushed
		frame["won"] = bodies[bodies.size() - 1] == exit
		frames.append(frame)
		if bool(frame["won"]):
			break
	return frames


func _blocked(p: Vector2i, open: Dictionary) -> bool:
	return is_wall(p) or (doors.has(p) and not open.has(p))


## Which switches are on and which doors are open after everyone has moved.
func _settle(bodies: Array[Vector2i], crates: Array[Vector2i], latched: Dictionary, was_open: Dictionary) -> Dictionary:
	var on := {}
	for p in switches:
		var count := crates.count(p)
		for b in bodies:
			if b == p:
				count += 1
		var sw: Dictionary = switches[p]
		match str(sw["type"]):
			"plate":
				if count >= 1:
					on[p] = true
			"heavy":
				if count >= 2:
					on[p] = true
			"latch":
				if count >= 1:
					latched[p] = true
				if latched.has(p):
					on[p] = true
	var open := {}
	for d in doors:
		if group_on(str(doors[d]), on):
			open[d] = true
		elif was_open.has(d) and (bodies.has(d) or crates.has(d)):
			open[d] = true  # a door never shuts on anyone standing in it
	return {"bodies": bodies.duplicate(), "crates": crates.duplicate(), "on": on, "open": open, "latched": latched.duplicate()}


## A door's group is on when every one of its switches is on.
func group_on(g: String, on: Dictionary) -> bool:
	var any := false
	for p in switches:
		if str(switches[p]["group"]) == g:
			any = true
			if not on.has(p):
				return false
	return any


## How many things a heavy plate (or any switch) has on it in a frame.
func load_at(frame: Dictionary, p: Vector2i) -> int:
	var n := (frame["crates"] as Array).count(p)
	for b in frame["bodies"]:
		if b == p:
			n += 1
	return n


## A stable text form of a frame, for comparing boards (T01, T05).
static func key(frame: Dictionary) -> String:
	var on: Array = (frame["on"] as Dictionary).keys()
	on.sort()
	var open: Array = (frame["open"] as Dictionary).keys()
	open.sort()
	return "%s|%s|%s|%s|%s" % [str(frame["bodies"]), str(frame["crates"]), str(on), str(open), str(frame["won"])]
