extends TestCase
## Boots the real main scene headless and walks the whole flow: BOOT -> HOME
## -> PLAY (the first room, guided: TUTORIAL) -> a wall bump (not recorded) ->
## onto the switch -> Commit (one echo, even pressed twice: T02) -> out
## through the door the echo holds -> the solved card (gold, saved) -> the
## next room -> out of steps -> try again -> an echo committed and the app
## closed and reopened (the room is exactly as it was) -> pause -> reset (asks
## first; the medal stays: T04) -> the rooms -> the museum -> settings ->
## reset progress.

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func _modal(n: String) -> bool:
	return await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == n)


func _lr() -> LoopRun:
	return App.current.get("lr")


func _moves(m: String) -> void:
	for ch in m:
		App.current.call("act", ch)
		await tree.process_frame


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("puzzle"), "the first room straight away")
	eq(str(App.current.get("lid")), "first_echo", "room 1")
	eq(App.state, "TUTORIAL", "the first room is guided")

	# ---- a wall bump isn't recorded; onto the switch
	await _moves("U")
	eq(_lr().run(), "", "a wall bump isn't recorded")
	await _moves("RRR")
	eq(_lr().run(), "RRR", "three steps")
	eq(_disk()["echo"]["runs"]["first_echo"]["run"], "RRR", "every step is saved at once")
	# ---- T02: Commit pressed twice makes one echo
	var cb := _button("CommitButton")
	cb.pressed.emit()
	cb.pressed.emit()
	await tree.process_frame
	eq(_lr().echoes(), ["RRR"], "one echo")
	eq(_lr().loop_number(), 2, "loop two")
	ok(_button("CommitButton").disabled, "commit waits for a step")
	# ---- out through the door the echo holds
	await _moves("DRRDDD")
	ok(await _modal("SolvedModal"), "solved")
	eq(App.state, "RESULTS", "RESULTS")
	var bk := Progress.book(Save.data)
	eq(bk.medal("first_echo"), "gold", "two loops: gold")
	eq(_disk()["echo"]["solved"]["first_echo"]["medal"], "gold", "saved")
	ok(bool(Save.data["tutorial_complete"]), "the guide is done")
	ok(bk.unlocked("hold_both"), "room 2 opens")
	ok(await _press("NextButton"), "Next room")
	ok(await _wait(func() -> bool: return App.screen_name == "puzzle" and not App.transitioning and str(App.current.get("lid")) == "hold_both"), "room 2")
	eq(App.state, "PLAYING", "playing")

	# ---- out of steps, try again
	await _moves("WWWWWWWWWW")
	ok(await _modal("OutModal"), "ten ticks: out of steps")
	ok(await _press("RetryButton"), "try this loop again")
	await _wait(func() -> bool: return App.modal_count() == 0)
	eq(_lr().run(), "", "a fresh loop")
	eq(_lr().echoes(), [], "nothing was committed")
	await _moves("LL")
	ok(await _press("CommitButton"), "commit")
	await _moves("RR")
	var before := EchoRoom.key(_lr().now())

	# ---- closed and reopened: the room is exactly as it was
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("rooms"), "the rooms")
	ok(await _press("Room2Button"), "room 2")
	ok(await _on("puzzle"), "the puzzle")
	eq(_lr().echoes(), ["LL"], "the echo is back")
	eq(_lr().run(), "RR", "and the loop")
	eq(EchoRoom.key(_lr().now()), before, "the very same board")

	# ---- pause
	App.pause()
	eq(App.state, "PAUSED", "paused")
	ok(tree.paused, "the scene tree is frozen")
	App.resume()
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "resumed")

	# ---- reset asks first, and keeps the medal (T04)
	App.current.call("restart_room")
	ok(await _modal("ConfirmModal"), "reset asks first when there are echoes")
	ok(await _press("YesButton"), "yes")
	await _wait(func() -> bool: return App.modal_count() == 0)
	eq(_lr().echoes(), [], "the echoes are gone")
	eq(Progress.book(Save.data).medal("first_echo"), "gold", "the medal stays")

	# ---- solve it, then the rooms and the museum
	await _moves("LL")
	await _press("CommitButton")
	await _moves("RR")
	await _press("CommitButton")
	await _moves("DWDDD")
	ok(await _modal("SolvedModal"), "room 2 solved")
	eq(Progress.book(Save.data).medal("hold_both"), "gold", "gold")
	ok(await _press("RoomsButton"), "to the rooms")
	ok(await _on("rooms"), "the rooms")
	ok((tree.root.find_children("RoomCount", "Label", true, false)[0] as Label).text.begins_with("2 of 15"), "two of fifteen rooms")
	ok(await _press("MuseumButton"), "the museum")
	ok(await _on("museum"), "the museum")
	eq(tree.root.find_children("ExhibitRoom*", "", true, false).size(), 2, "two exhibits")

	# ---- settings
	App.go("home", {})
	ok(await _on("home"), "home")
	ok(await _press("SettingsButton"), "the gear")
	ok(await _modal("SettingsModal"), "the settings")

	# ---- reset progress
	Save.reset_progress()
	var b2 := Progress.book(Save.data)
	eq(b2.solved_count(), 0, "no rooms after a reset")
	eq((b2.s["runs"] as Dictionary).size(), 0, "no loops in progress")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
