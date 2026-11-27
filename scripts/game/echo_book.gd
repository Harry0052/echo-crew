class_name EchoBook
extends RefCounted
## The player's progress (LevelSave): for every solved room, the fewest loops
## and the medal (gold at the room's par, silver one loop over, bronze
## otherwise) and the best solution, which the museum replays; the loop in
## progress in each room; the crew colour. Rooms open one after another; crew
## colours open with gold medals. A better solve improves a medal, a worse one
## never lowers it, and reset never touches them (T04).
## `s` is the "echo" dictionary in the save, edited in place.

const MEDALS := ["bronze", "silver", "gold"]

var db: Dictionary
var s: Dictionary
var events: Array[Dictionary] = []


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	s = state
	repair()


func levels() -> Array:
	return db["levels"]


func ticks() -> int:
	return int(db["tuning"]["ticks"])


func level(lid: String) -> Dictionary:
	for l in levels():
		if str(l["id"]) == lid:
			return l
	return {}


func index_of(lid: String) -> int:
	for i in levels().size():
		if str(levels()[i]["id"]) == lid:
			return i
	return -1


func next_id(lid: String) -> String:
	var i := index_of(lid)
	return str(levels()[i + 1]["id"]) if i >= 0 and i + 1 < levels().size() else ""


func room(lid: String) -> EchoRoom:
	return EchoRoom.new(level(lid), ticks())


## The loop in progress in a room (kept between visits and restarts).
func run_for(lid: String) -> LoopRun:
	var runs: Dictionary = s["runs"]
	if typeof(runs.get(lid)) != TYPE_DICTIONARY:
		runs[lid] = {}
	return LoopRun.new(room(lid), int(level(lid)["max_echoes"]), runs[lid])


# ---- progress ------------------------------------------------------------------------------------

func solved(lid: String) -> bool:
	return (s["solved"] as Dictionary).has(lid)


func medal(lid: String) -> String:
	return str(s["solved"][lid]["medal"]) if solved(lid) else ""


func best_loops(lid: String) -> int:
	return int(s["solved"][lid]["loops"]) if solved(lid) else 0


func solved_count() -> int:
	return (s["solved"] as Dictionary).size()


func gold_count() -> int:
	var n := 0
	for lid in s["solved"]:
		if str(s["solved"][lid]["medal"]) == "gold":
			n += 1
	return n


func unlocked(lid: String) -> bool:
	var i := index_of(lid)
	return i == 0 or (i > 0 and solved(str(levels()[i - 1]["id"])))


## The medal for solving a room in `loops` loops.
func medal_for(lid: String, loops: int) -> String:
	var par := int(level(lid)["par"])
	if loops <= par:
		return "gold"
	if loops == par + 1:
		return "silver"
	return "bronze"


## Records a solve. Returns {"medal", "best", "improved", "first", "colors"}.
## The same win recorded twice changes nothing the second time.
func record(lid: String, solution: Array) -> Dictionary:
	var loops := solution.size()
	var m := medal_for(lid, loops)
	var first := not solved(lid)
	var before_colors := open_colors()
	var improved := first or loops < best_loops(lid)
	if improved:
		s["solved"][lid] = {"loops": loops, "medal": m, "solution": solution.duplicate()}
		events.append({"type": "solved", "level": lid, "medal": m})
	var now := open_colors()
	var colors: Array = []
	for c in now:
		if not before_colors.has(c):
			colors.append(c)
	# the room starts fresh next time
	(s["runs"] as Dictionary).erase(lid)
	return {"medal": medal(lid), "best": best_loops(lid), "improved": improved and not first, "first": first, "colors": colors}


# ---- crew colours --------------------------------------------------------------------------------

func colors() -> Array:
	return db["colors"]


func open_colors() -> Array:
	return colors().filter(func(c: Dictionary) -> bool: return gold_count() >= int(c["golds"])).map(func(c: Dictionary) -> String: return str(c["id"]))


func color() -> Dictionary:
	for c in colors():
		if str(c["id"]) == str(s["color"]):
			return c
	return colors()[0]


func set_color(cid: String) -> bool:
	if not open_colors().has(cid):
		return false
	s["color"] = cid
	return true


# ---- repair --------------------------------------------------------------------------------------

func repair() -> void:
	for key in ["solved", "runs"]:
		if typeof(s.get(key)) != TYPE_DICTIONARY:
			s[key] = {}
	for lid in (s["solved"] as Dictionary).keys():
		var e: Variant = s["solved"][lid]
		var lv := level(str(lid))
		if lv.is_empty() or typeof(e) != TYPE_DICTIONARY or not (typeof(e.get("solution")) == TYPE_ARRAY):
			s["solved"].erase(lid)
			continue
		# a solve is kept only if its solution really wins: the medal is worked out again from it
		var sol: Array = (e["solution"] as Array).filter(func(x: Variant) -> bool: return typeof(x) == TYPE_STRING)
		if sol.is_empty() or sol.size() > int(lv["max_echoes"]) + 1 or not wins(str(lid), sol):
			s["solved"].erase(lid)
			continue
		(e as Dictionary).clear()
		e["loops"] = sol.size()
		e["medal"] = medal_for(str(lid), sol.size())
		e["solution"] = sol
	for lid in (s["runs"] as Dictionary).keys():
		if level(str(lid)).is_empty() or typeof(s["runs"][lid]) != TYPE_DICTIONARY:
			s["runs"].erase(lid)
		else:
			run_for(str(lid))  # repairs it in place
	if typeof(s.get("color")) != TYPE_STRING or not open_colors().has(str(s["color"])):
		s["color"] = str(colors()[0]["id"])


## Does this list of loops (echoes then the winning run) solve the room?
func wins(lid: String, solution: Array) -> bool:
	if solution.is_empty():
		return false
	var r := room(lid)
	var echoes := solution.slice(0, solution.size() - 1)
	var f := r.play(echoes, str(solution[solution.size() - 1]))
	return bool(f[f.size() - 1]["won"])
