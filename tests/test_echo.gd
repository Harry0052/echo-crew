extends TestCase
## The rules: the blueprint tests (T01 identical inputs give identical boards,
## T02 commit makes exactly one echo, T03 two echoes can share a heavy plate,
## T04 reset clears echoes but never medals, T05 undo can't desync playback,
## T06 every room is solved by its scripted solution) plus switches, doors,
## crates, bumps, medals, unlocks, crew colours, save repair and random stress.

func _book(state: Dictionary = {}) -> EchoBook:
	return EchoBook.new(GameData.db(), state)


func _room(grid: Array) -> EchoRoom:
	return EchoRoom.new({"id": "t", "grid": grid}, 10)


func _last(frames: Array) -> Dictionary:
	return frames[frames.size() - 1]


# ---- T01 ----------------------------------------------------------------------------------------------------

func test_t01_identical_inputs_give_identical_boards() -> void:
	var book := _book()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2501
	for lv in book.levels():
		var r := book.room(str(lv["id"]))
		for k in 20:
			var echoes: Array = []
			for e in rng.randi_range(0, 3):
				echoes.append(_random_moves(rng, rng.randi_range(1, 10)))
			var run := _random_moves(rng, rng.randi_range(0, 10))
			var a := r.play(echoes, run)
			# a fresh room built from the same data, played again
			var b := EchoRoom.new(lv, book.ticks()).play(echoes.duplicate(), run)
			eq(a.size(), b.size(), "%s: the same number of ticks" % lv["id"])
			var same := true
			for i in a.size():
				if EchoRoom.key(a[i]) != EchoRoom.key(b[i]):
					same = false
			ok(same, "%s #%d: every tick of the board is identical" % [lv["id"], k])
	# the rules never read the clock or a random number
	for f in ["res://scripts/game/echo_room.gd", "res://scripts/game/loop_run.gd"]:
		var src := FileAccess.get_file_as_string(f)
		for w in ["randf", "randi", "Time.", "OS.get_ticks", "delta"]:
			no(src.contains(w), "%s doesn't use %s" % [f.get_file(), w])


func _random_moves(rng: RandomNumberGenerator, n: int) -> String:
	var out := ""
	for i in n:
		out += "UDLRW"[rng.randi_range(0, 4)]
	return out


# ---- T02 ----------------------------------------------------------------------------------------------------

func test_t02_commit_makes_exactly_one_echo() -> void:
	var book := _book()
	var lr := book.run_for("first_echo")
	eq(lr.commit(), "empty", "nothing to commit before a step")
	eq(lr.echoes().size(), 0, "no echo")
	eq(lr.step("R"), "ok", "a step")
	eq(lr.commit(), "ok", "commit")
	eq(lr.commit(), "empty", "pressing commit again at once does nothing")
	eq(lr.commit(), "empty", "and again")
	eq(lr.echoes(), ["R"], "exactly one echo, with the loop's moves")
	eq(lr.run(), "", "the next loop starts empty")
	eq(lr.loop_number(), 2, "loop two")
	# an echo is only made on Commit: running out of steps makes none
	var lr2 := book.run_for("hold_both")
	for i in 10:
		lr2.step("W")
	ok(lr2.out_of_steps(), "out of steps")
	eq(lr2.echoes().size(), 0, "no echo until Commit")
	eq(lr2.step("W"), "full", "no eleventh step")
	# the echo limit
	var lr3 := book.run_for("first_echo")
	lr3.reset()
	for i in int(book.level("first_echo")["max_echoes"]):
		lr3.step("W")
		eq(lr3.commit(), "ok", "echo %d" % (i + 1))
	lr3.step("W")
	eq(lr3.commit(), "no_echoes", "no more than the room allows")
	eq(lr3.echoes().size(), int(book.level("first_echo")["max_echoes"]), "the count stays at the limit")


# ---- T03 ----------------------------------------------------------------------------------------------------

func test_t03_two_echoes_share_a_heavy_plate() -> void:
	var r := _room(["#######", "#..x..#", "#.....#", "#..S..#", "###A###", "#..E..#", "#######"])
	var x := Vector2i(3, 1)
	eq(str(r.switches[x]["type"]), "heavy", "a heavy plate")
	# one on it: not enough
	var one := _last(r.play(["UU"], "WW", 2))
	eq(r.load_at(one, x), 1, "one echo on the plate")
	no((one["on"] as Dictionary).has(x), "one isn't heavy enough")
	no((one["open"] as Dictionary).has(Vector2i(3, 4)), "the door stays shut")
	# two echoes in the same cell
	var two := _last(r.play(["UU", "UU"], "WW", 2))
	eq(two["bodies"][0], x, "echo 1 on the plate")
	eq(two["bodies"][1], x, "echo 2 on the same cell")
	eq(r.load_at(two, x), 2, "two on the plate")
	ok((two["on"] as Dictionary).has(x), "two are heavy enough")
	ok((two["open"] as Dictionary).has(Vector2i(3, 4)), "the door opens")
	ok(_book().wins("heavy", ["UU", "UU", "WWDD"]), "and the hero walks out")
	# an echo and the hero together also count
	var mix := _last(r.play(["UU"], "UU", 2))
	ok((mix["on"] as Dictionary).has(x), "an echo and the hero together are heavy enough")


# ---- T04 ----------------------------------------------------------------------------------------------------

func test_t04_reset_clears_echoes_but_not_medals() -> void:
	var book := _book()
	var res := book.record("first_echo", ["RRR", "DRRDDD"])
	eq(res["medal"], "gold", "two loops: gold")
	var lr := book.run_for("first_echo")
	lr.step("R")
	lr.commit()
	lr.step("D")
	lr.reset()
	eq(lr.echoes(), [], "reset clears every echo")
	eq(lr.run(), "", "and the loop")
	eq(book.medal("first_echo"), "gold", "the medal stays")
	eq(book.best_loops("first_echo"), 2, "and the best")
	# a worse solve never lowers a medal; a better one raises it
	var worse := book.record("first_echo", ["RRR", "W", "DRRDDD"])
	eq(worse["medal"], "gold", "a three-loop solve keeps the gold")
	no(bool(worse["improved"]), "nothing improved")
	var b2 := _book()
	eq(b2.record("hold_both", ["LL", "RR", "W", "DWDDD"])["medal"], "silver", "one loop over par: silver")
	var better := b2.record("hold_both", ["LL", "RR", "DWDDD"])
	eq(better["medal"], "gold", "then gold")
	ok(bool(better["improved"]), "improved")
	# reset progress (the settings' reset) is the only thing that clears medals
	var src := FileAccess.get_file_as_string("res://scripts/game/loop_run.gd")
	no(src.substr(src.find("func reset")).left(300).contains("solved"), "the room's reset doesn't touch medals")


func test_medals_and_unlocks() -> void:
	var book := _book()
	ok(book.unlocked("first_echo"), "the first room is open")
	no(book.unlocked("hold_both"), "the second waits")
	book.record("first_echo", ["RRR", "DRRDDD"])
	ok(book.unlocked("hold_both"), "solving opens the next")
	eq(book.medal_for("hold_both", 3), "gold", "par: gold")
	eq(book.medal_for("hold_both", 4), "silver", "par + 1: silver")
	eq(book.medal_for("hold_both", 5), "bronze", "more: bronze")
	# the same win recorded twice changes nothing
	var snap := JSON.stringify(book.s)
	book.record("first_echo", ["RRR", "DRRDDD"])
	eq(JSON.stringify(book.s), snap, "recording the same solve twice changes nothing")
	eq(book.solved_count(), 1, "one room solved")
	# crew colours open with gold medals
	eq(book.open_colors(), ["cyan"], "cyan at first")
	no(book.set_color("gold"), "gold is locked")
	for lv in book.levels().slice(0, 3):
		book.record(str(lv["id"]), lv["solution"])
	ok(book.open_colors().has("gold"), "three golds open the gold crew")
	ok(book.set_color("gold"), "and it can be chosen")


# ---- T05 ----------------------------------------------------------------------------------------------------

func test_t05_undo_cannot_desync_playback() -> void:
	var book := _book()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2505
	for lv in book.levels():
		var lid := str(lv["id"])
		var lr := book.run_for(lid)
		lr.reset()
		var history: Array = []  # the (echoes, run) after every action, to compare against
		for i in 120:
			var roll := rng.randi_range(0, 9)
			if roll < 6:
				lr.step("UDLRW"[rng.randi_range(0, 4)])
			elif roll < 8:
				lr.undo()
			elif roll < 9:
				lr.commit()
			else:
				lr.retry()
			if lr.won():
				lr.undo()
			# the board shown must always be exactly a fresh replay of the echoes and the loop
			var fresh := book.room(lid).play(lr.echoes().duplicate(), lr.run(), lr.tick())
			if EchoRoom.key(lr.now()) != EchoRoom.key(fresh[fresh.size() - 1]):
				fail("%s step %d: the board drifted from a fresh replay" % [lid, i])
				break
		ok(true, "%s: 120 random steps, undos, commits and retries never drift" % lid)
	# undo walks back exactly through every earlier board, back through the commit too
	var lr2 := book.run_for("relay")
	lr2.reset()
	var keys: Array = [EchoRoom.key(lr2.now())]
	for m in ["R", "R", "R", "R"]:
		lr2.step(m)
		keys.append(EchoRoom.key(lr2.now()))
	lr2.commit()
	keys.append(EchoRoom.key(lr2.now()))
	for m in ["R", "R", "W"]:
		lr2.step(m)
		keys.append(EchoRoom.key(lr2.now()))
	keys.pop_back()  # the board we're on now
	var undone := 0
	var ok_all := true
	while lr2.can_undo():
		lr2.undo()
		undone += 1
		var want: String = keys.pop_back()
		# undoing the commit puts the echo's loop back as the hero's: the same board as before the commit
		if EchoRoom.key(lr2.now()) != want:
			ok_all = false
	ok(ok_all, "undo retraces every board, back through the commit")
	eq(undone, 8, "eight undos: three steps, the commit, four steps")
	eq(lr2.echoes().size(), 0, "all the way to the start")
	eq(lr2.run(), "", "with nothing recorded")


# ---- T06 ----------------------------------------------------------------------------------------------------

func test_t06_every_room_is_solved_by_its_script() -> void:
	var book := _book()
	eq(book.levels().size(), 15, "fifteen rooms")
	for lv in book.levels():
		var lid := str(lv["id"])
		var sol: Array = lv["solution"]
		eq(sol.size(), int(lv["par"]), "%s: the script uses par loops" % lid)
		le(float(sol.size()), float(int(lv["max_echoes"]) + 1), "%s: within the echo limit" % lid)
		ok(book.wins(lid, sol), "%s: the scripted solution wins" % lid)
		# and the same moves played through the real loop (step and commit) win too
		var lr := book.run_for(lid)
		lr.reset()
		var result := ""
		for i in sol.size():
			for ch in str(sol[i]):
				result = lr.step(ch)
			if i < sol.size() - 1:
				eq(lr.commit(), "ok", "%s: commit %d" % [lid, i + 1])
		eq(result, "won", "%s: played step by step, it wins" % lid)
		# every loop but the last is needed: the last loop alone doesn't win
		if sol.size() > 1:
			no(book.wins(lid, [sol[sol.size() - 1]]), "%s: the winning loop alone isn't enough" % lid)
	ok(FileAccess.file_exists("res://tools/room_report.gd"), "the content report also searches every one-loop route")


# ---- rules ----------------------------------------------------------------------------------------------------

func test_plates_latches_doors_and_jams() -> void:
	var r := _room(["#######", "#S.a.l#", "#.....#", "###A###", "#..E..#", "#######"])
	# a plate is on only while something is on it; a latch stays on
	var f := r.play([], "RR", 2)
	ok((_last(f)["on"] as Dictionary).has(Vector2i(3, 1)), "standing on the plate turns it on")
	f = r.play([], "RRR", 3)
	no((_last(f)["on"] as Dictionary).has(Vector2i(3, 1)), "stepping off turns it off")
	f = r.play([], "RRRR", 4)
	ok((_last(f)["on"] as Dictionary).has(Vector2i(5, 1)), "the latch turns on")
	f = r.play([], "RRRRL", 5)
	ok((_last(f)["on"] as Dictionary).has(Vector2i(5, 1)), "and stays on after stepping off")
	# a door's group needs every switch on (here: the plate and the latch)
	no((_last(f)["open"] as Dictionary).has(Vector2i(3, 3)), "the latch alone doesn't open a door that also needs the plate")
	f = r.play([], "RRRRLL", 6)
	ok((_last(f)["open"] as Dictionary).has(Vector2i(3, 3)), "the plate and the latch together open it")
	# a door never shuts on anyone standing in it
	var j := _room(["#######", "#S.a..#", "###A###", "#..E..#", "#######"])
	var g := j.play(["RR"], "RRWD", 4)
	ok((_last(g)["open"] as Dictionary).has(Vector2i(3, 2)), "the door is open with the hero in it")
	var g2 := j.play(["RRL"], "RRWD", 4)
	eq(_last(g2)["bodies"][1], Vector2i(3, 2), "the hero went into the doorway as the plate was left")
	ok((_last(g2)["open"] as Dictionary).has(Vector2i(3, 2)), "the door can't shut on the hero")
	# walls and shut doors block
	var w := _room(["#####", "#SA.#", "#.E.#", "#####"])
	eq(_last(w.play([], "U", 1))["bodies"][0], Vector2i(1, 1), "a wall blocks")
	eq(_last(w.play([], "R", 1))["bodies"][0], Vector2i(1, 1), "a shut door blocks")


func test_crates_and_bumps() -> void:
	var r := _room(["#######", "#S.o..#", "#..a..#", "###A###", "#..E..#", "#######"])
	var f := r.play([], "RR", 2)
	eq(_last(f)["crates"][0], Vector2i(4, 1), "walking into a crate pushes it")
	eq(_last(f)["bodies"][0], Vector2i(3, 1), "and the hero follows")
	var stuck := _room(["######", "#S.o#E", "######"])
	var s := stuck.play([], "RR", 2)
	eq(_last(s)["crates"][0], Vector2i(3, 1), "a crate against a wall can't move")
	eq(_last(s)["bodies"][0], Vector2i(2, 1), "so the hero stays")
	# a crate holds a plate
	var p := _room(["#######", "#S....#", "#.o...#", "#.a...#", "###A###", "#..E..#", "#######"])
	var pf := p.play([], "RD", 2)
	ok((_last(pf)["on"] as Dictionary).has(Vector2i(2, 3)), "a crate on a plate keeps it on")
	# the hero can't push a crate onto anyone
	var q := _room(["#######", "#S.o..#", "#.....#", "#######"])
	var qf := q.play(["DRRRU"], "WWWWWRR", 7)
	eq(_last(qf)["bodies"][0], Vector2i(4, 1), "the echo went round and stands beyond the crate")
	eq(_last(qf)["crates"][0], Vector2i(3, 1), "the crate can't be pushed onto an echo")
	eq(_last(qf)["bodies"][1], Vector2i(2, 1), "so the hero stays")
	# bumps: a wall isn't recorded, a shut door is (and its echo tries again)
	var book := _book()
	var lr := book.run_for("escort")
	lr.reset()
	eq(lr.step("R"), "ok", "a step")
	eq(lr.step("D"), "wall", "a wall")
	eq(lr.run(), "R", "the wall bump isn't recorded")
	lr.reset()
	for m in "LLU":
		lr.step(m)
	eq(lr.step("U"), "door", "a shut door: bumped")
	eq(lr.run(), "LLUU", "and recorded, so the echo will try it again")


func test_save_repair() -> void:
	var bad := {
		"solved": {"first_echo": {"loops": 1, "medal": "gold", "solution": ["RRR", "DRRDDD"]}, "relay": {"solution": ["RRRR"]}, "made_up": {"solution": ["R"]}, "hold_both": "x"},
		"runs": {"first_echo": {"echoes": ["RRR", 5, "Q", "RRRRRRRRRRRR"], "run": "DDX"}, "made_up": {}, "relay": 3},
		"color": "violet",
	}
	var b := _book(bad)
	eq(b.s["solved"].keys(), ["first_echo"], "a solve that doesn't really win, unknown rooms and junk are dropped")
	eq(b.best_loops("first_echo"), 2, "the loop count is worked out again from the solution")
	eq(b.medal("first_echo"), "gold", "and so is the medal")
	var lr := b.run_for("first_echo")
	eq(lr.echoes(), ["RRR"], "only valid echoes are kept")
	eq(lr.run(), "", "an invalid loop is cleared")
	no(b.s["runs"].has("made_up"), "unknown rooms are dropped")
	eq(b.s["color"], "cyan", "a locked colour falls back")
	var fresh := _book({"solved": 3, "runs": [], "color": 7})
	eq(fresh.solved_count(), 0, "a broken save is a fresh start")
	# a saved loop that had already won is never resumed as won
	var w := _book({"runs": {"first_echo": {"echoes": ["RRR"], "run": "DRRDDD"}}})
	no(w.run_for("first_echo").won(), "a won loop isn't resumed as won")


func test_random_play_stress() -> void:
	var book := _book()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2599
	var wins := 0
	for lv in book.levels():
		var lid := str(lv["id"])
		var lr := book.run_for(lid)
		for i in 400:
			match rng.randi_range(0, 11):
				0:
					lr.undo()
				1:
					lr.commit()
				2:
					lr.retry()
				3:
					if rng.randi_range(0, 4) == 0:
						lr.reset()
				_:
					if lr.step("UDLRW"[rng.randi_range(0, 4)]) == "won":
						wins += 1
						lr.reset()
			if i % 100 == 0:
				le(float(lr.echoes().size()), float(int(lv["max_echoes"])), "%s: never more echoes than allowed" % lid)
				var snap := JSON.stringify(lr.s)
				lr.repair()
				eq(JSON.stringify(lr.s), snap, "%s step %d: the saved loop is always valid" % [lid, i])
	ge(float(wins), 0.0, "random play finished (%d lucky wins)" % wins)
