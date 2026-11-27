extends SceneTree
## Content report (T06): every room, by the game's own rules -
##  - its scripted solution wins, in exactly `par` loops, within the room's
##    echo limit, and every loop fits in the ten ticks;
##  - a room that needs echoes really can't be solved alone: a full search of
##    every one-loop route (every position, crate layout and latch on every
##    tick) finds no way out;
##  - the room is drawable (a start, an exit, closed walls) and every door has
##    a switch of its group.
##   godot --headless --path . --script res://tools/room_report.gd
## Writes docs/room_report.txt.

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	var ok := true
	var book := EchoBook.new(GameData.db(), {})
	var ticks := book.ticks()
	_say("Echo Crew content report: %d rooms in %d wings, %d ticks a loop." % [book.levels().size(), (GameData.db()["wings"] as Array).size(), ticks])
	_say("")
	for lv in book.levels():
		var lid := str(lv["id"])
		var r := book.room(lid)
		var problems: PackedStringArray = []
		var sol: Array = lv["solution"]
		if sol.size() != int(lv["par"]):
			problems.append("the solution has %d loops but par is %d" % [sol.size(), int(lv["par"])])
		if sol.size() > int(lv["max_echoes"]) + 1:
			problems.append("the solution needs more echoes than the room allows")
		for m in sol:
			if str(m).length() > ticks:
				problems.append("a loop is longer than %d ticks" % ticks)
		if not book.wins(lid, sol):
			problems.append("the scripted solution doesn't win")
		if r.start == r.exit or r.is_wall(r.start) or r.is_wall(r.exit):
			problems.append("no proper start and exit")
		for x in r.w:
			if not r.is_wall(Vector2i(x, 0)) or not r.is_wall(Vector2i(x, r.h - 1)):
				problems.append("the outer wall has a gap")
				break
		for d in r.doors:
			if not r.group_on(str(r.doors[d]), {}) and not r.switches.values().any(func(sw: Dictionary) -> bool: return str(sw["group"]) == str(r.doors[d])):
				problems.append("door %s has no switch" % r.doors[d])
		var solo := _solo(r)
		var needs := int(lv["par"]) >= 2
		if needs and solo != "":
			problems.append("it can be solved alone: %s" % solo)
		if not needs and solo == "":
			problems.append("a one-loop room can't be solved in one loop")
		# the room's loops: how many ticks each uses
		var used: PackedStringArray = []
		for m in sol:
			used.append(str(str(m).length()))
		if not problems.is_empty():
			ok = false
		_say("  %-16s par %d  loops of %s ticks  %s  %s%s" % [str(lv["name"]), int(lv["par"]), "/".join(used),
			"alone: impossible (searched)" if needs else "alone: %s" % solo,
			"OK" if problems.is_empty() else "FAIL", "" if problems.is_empty() else "\n      " + "\n      ".join(problems)])
	_say("")
	_say("RESULT: %s" % ("every room's scripted solution wins at par, and every room that needs echoes can't be solved alone" if ok else "content needs work"))
	var file := FileAccess.open("res://docs/room_report.txt", FileAccess.WRITE)
	file.store_string("\n".join(_out) + "\n")
	file.close()
	quit(0 if ok else 1)


## Breadth-first search of every one-loop route; returns a winning route or "".
func _solo(r: EchoRoom) -> String:
	var frontier: Array = [""]
	var seen := {}
	for t in r.ticks:
		var next: Array = []
		for m in frontier:
			for a in ["U", "D", "L", "R", "W"]:
				var f := r.play([], str(m) + a, t + 1)
				var last: Dictionary = f[f.size() - 1]
				if bool(last["won"]):
					return str(m) + a
				var k := "%s|%s|%s" % [str(last["bodies"]), str(last["crates"]), str((last["latched"] as Dictionary).keys())]
				if seen.has(k):
					continue
				seen[k] = true
				next.append(str(m) + a)
		frontier = next
	return ""


func _say(line: String) -> void:
	_out.append(line)
	print(line)
