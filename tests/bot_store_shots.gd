extends Bot
## Captures the store-listing screenshots at full device resolution (portrait).
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (Helpers here must not be named _start or _finish: those belong to Bot.)

const SIZE := Vector2i(1290, 2796)


func _book() -> EchoBook:
	return Progress.book(Save.data)


## Opens a room with these echoes and these moves already made.
func _stage(lid: String, echoes: Array, run: String) -> void:
	var b := _book()
	b.s["runs"][lid] = {"echoes": echoes.duplicate(), "run": run}
	Save.flush()
	App.go("puzzle", {"level": lid}, true)
	await wait_screen("puzzle")
	await wait(1.0)


func _solve(lid: String) -> void:
	var lv := _book().level(lid)
	_book().record(lid, lv["solution"])


## Solves every room before this one (rooms open in order).
func _open_up_to(lid: String) -> void:
	var b := _book()
	for lv in b.levels():
		if str(lv["id"]) == lid:
			break
		if not b.solved(str(lv["id"])):
			b.record(str(lv["id"]), lv["solution"])
	Save.flush()


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_echo_crew", SIZE)
	Save.data["tutorial_complete"] = true
	# your last loop holds the switch
	_open_up_to("hold_both")
	await _stage("hold_both", ["LL"], "RR")
	await shot_hires("02_your_last_loop_helps_you", SIZE)
	_open_up_to("relay")
	await _stage("relay", ["RRRR", "RRWWDDLL"], "RRWWDDW")
	await shot_hires("04_plan_every_tick", SIZE)
	# solved: the medal
	_open_up_to("two_crates")
	await _stage("two_crates", ["RD"], "LDRDDDD")
	App.current.call("act", "D")
	expect(await wait_for("SolvedModal", 5.0) != null, "solved")
	await wait(1.0)
	await shot_hires("05_solve_it_for_gold", SIZE)
	_open_up_to("crowd")
	await _stage("crowd", ["LLWRRRR", "LL"], "DWDD")
	await shot_hires("03_three_of_you_in_step", SIZE)
	App.go("rooms", {})
	await wait_screen("rooms")
	await wait(1.0)
	await shot_hires("06_fifteen_rooms", SIZE)
	App.go("museum", {})
	await wait_screen("museum")
	await wait(2.0)
	await shot_hires("07_a_museum_of_your_loops", SIZE)
	_open_up_to("escort")
	await _stage("escort", ["LLUUU"], "ULWW")
	await shot_hires("08_echoes_try_again", SIZE)
