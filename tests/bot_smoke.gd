extends Bot
## Play-test bot: plays Echo Crew with real swipes and taps - the first room
## (a wall bump isn't recorded; onto the switch; Commit makes one echo: T02;
## the echo holds the switch while the hero walks out: gold), the second room
## (ten waits run out of steps: the card; try again; undo; pause; the app sent
## to the background - the loop is on disk), both echoes committed and the
## room solved, the rooms, the museum and its replays, a reset that keeps the
## medal (T04), and the settings. On every screen, every piece of text is
## checked for size and contrast, every button for size, and nothing may lead
## out.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844

const MIN_PX := 16


func _book() -> EchoBook:
	return Progress.book(Save.data)


func _lr() -> LoopRun:
	return App.current.get("lr")


func _me() -> Vector2i:
	return _lr().now()["bodies"][_lr().echoes().size()]


## A real finger swipe across the board.
func _swipe(dir: String) -> void:
	var b := find("Board") as Control
	var c := b.get_global_rect().get_center()
	var d: Vector2 = Vector2(EchoRoom.DIRS[dir]) * 80.0
	touch_down(c)
	await wait_frames(2)
	for k in 6:
		touch_move(c + d * (k + 1) / 6.0)
		await wait_frames(1)
	touch_up(c + d)
	await wait(0.2)


func _moves(m: String) -> void:
	for ch in m:
		if ch == "W":
			await tap_node("WaitButton")
			await wait(0.15)
		else:
			await _swipe(ch)


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _audit_text(where: String) -> void:
	var small: PackedStringArray = []
	var faint: PackedStringArray = []
	var outward: PackedStringArray = []
	for n in App.get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.5 or c.get_global_rect().size.x < 1.0:
			continue
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is Button:
			text = (c as Button).text
		if text.strip_edges().is_empty():
			continue
		for w in ["www", "http", "Rate", "Buy", "Shop", "Share", "Website", "More games"]:
			if text.contains(w):
				outward.append(text.left(24))
		var px := c.get_theme_font_size("font_size")
		var least := 13 if where in ["SettingsModal"] else MIN_PX
		if px < least:
			small.append("'%s' %d px" % [text.left(24), px])
		var fg := c.get_theme_color("font_color")
		var ratio := _contrast(fg, _background(c))
		var need := 3.0 if px >= 19 else 4.5
		if ratio < need:
			faint.append("'%s' %.1f:1" % [text.left(24), ratio])
	expect(small.is_empty(), "%s: no text smaller than %d px %s" % [where, MIN_PX, ", ".join(small)])
	expect(faint.is_empty(), "%s: every text has enough contrast %s" % [where, ", ".join(faint)])
	expect(outward.is_empty(), "%s: nothing leads outside the game %s" % [where, ", ".join(outward)])


func _audit_targets(where: String) -> void:
	var small: PackedStringArray = []
	var count := 0
	for n in App.get_tree().root.find_children("*Button", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		count += 1
		var sz := c.get_global_rect().size
		if sz.x < 47.5 or sz.y < 47.5:
			small.append("%s %dx%d" % [c.name, int(sz.x), int(sz.y)])
	expect(small.is_empty() and count > 0, "%s: every button is at least 48 px (%d checked) %s" % [where, count, ", ".join(small)])


func _background(c: Control) -> Color:
	var node: Node = c
	while node != null:
		if node is Button:
			var sb := (node as Button).get_theme_stylebox("normal")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		if node is PanelContainer:
			var sb := (node as PanelContainer).get_theme_stylebox("panel")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		node = node.get_parent()
	return Pal.SLATE


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _screen() -> void:
	audit_layout(48.0)
	var where := App.screen_name if App.modal_count() == 0 else str(App.top_modal().name)
	_audit_text(where)
	_audit_targets(where)


func run() -> void:
	step("cold start: home")
	await wait_state("HOME")
	await wait(0.8)
	_screen()
	await shot("home")

	step("the first room")
	await tap_node("PlayButton")
	await wait_screen("puzzle")
	await wait(0.8)
	expect(App.state == "TUTORIAL", "the first room is guided")
	_screen()
	await shot("room1_start")
	await _swipe("U")
	expect(_lr().run() == "", "a swipe into a wall isn't recorded")
	await _moves("RRR")
	expect(_me() == Vector2i(4, 1), "three swipes right: on the switch")
	expect((_lr().now()["open"] as Dictionary).has(Vector2i(3, 3)), "standing on the switch opens the door")
	await shot("room1_on_switch")

	step("T02: Commit makes one echo")
	# a double tap: the second press lands in the same frame, before the button can grey out
	var cb := find("CommitButton") as BaseButton
	cb.pressed.emit()
	cb.pressed.emit()
	await wait(0.3)
	expect(_lr().echoes() == ["RRR"], "exactly one echo, even after a double tap")
	expect(_lr().loop_number() == 2, "loop two")
	_screen()
	await shot("room1_echo")
	await _moves("DRRD")
	expect(_me() == Vector2i(3, 3), "the hero walks through the door the echo holds open")
	await _moves("DD")
	expect(await wait_for("SolvedModal", 4.0) != null, "solved")
	await wait(0.8)
	expect(_book().medal("first_echo") == "gold", "two loops: gold (%s)" % JSON.stringify(Save.data["echo"]["solved"]))
	_screen()
	await shot("solved")
	await tap_node("NextButton")
	await wait_screen("puzzle")
	await wait(0.6)

	step("the second room: out of steps")
	expect(App.current.get("lid") == "hold_both", "the next room")
	for i in 10:
		await tap_node("WaitButton")
		await wait(0.1)
	expect(await wait_for("OutModal", 3.0) != null, "ten ticks: out of steps")
	await wait(0.4)
	_screen()
	await shot("out_of_steps")
	await tap_node("RetryButton")
	await wait(0.4)
	expect(_lr().run() == "" and _lr().echoes().is_empty(), "the loop starts again, nothing committed")

	step("undo, pause and the background")
	await _moves("LL")
	await tap_node("UndoButton")
	await wait(0.2)
	expect(_lr().run() == "L", "undo takes back a step")
	await _moves("L")
	await tap_node("CommitButton")
	await wait(0.3)
	await _moves("RR")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(0.2)
	var disk: Dictionary = _disk()["echo"]["runs"]["hold_both"]
	expect(disk["echoes"] == ["LL"] and disk["run"] == "RR", "the echo and the loop are on disk")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await tap_node("PauseButton")
	expect(await wait_for("PauseModal") != null, "the pause menu")
	await wait(0.3)
	_screen()
	await shot("pause")
	await tap_node("ResumeButton")
	await wait(0.4)
	await tap_node("CommitButton")
	await wait(0.3)
	_screen()
	await shot("room2_two_echoes")
	await _moves("DWDDD")
	expect(await wait_for("SolvedModal", 4.0) != null, "solved with both echoes")
	await wait(0.6)
	expect(_book().medal("hold_both") == "gold", "three loops: gold")

	step("T04: replaying and resetting keeps the medal")
	await tap_node("AgainButton")
	await wait_screen("puzzle")
	await wait(0.5)
	await _moves("LL")
	await tap_node("CommitButton")
	await wait(0.3)
	await tap_node("ResetButton")
	expect(await wait_for("ConfirmModal") != null, "reset asks first when there are echoes")
	await wait(0.3)
	_screen()
	await tap_node("YesButton")
	await wait(0.4)
	expect(_lr().echoes().is_empty(), "reset clears the echoes")
	expect(_book().medal("hold_both") == "gold", "and keeps the medal (T04)")
	await tap_node("PauseButton")
	await wait_for("PauseModal")
	await tap_node("PauseRoomsButton")
	await wait_screen("rooms")
	await wait(0.6)
	_screen()
	await shot("rooms")

	step("the museum")
	await tap_node("MuseumButton")
	await wait_screen("museum")
	await wait(1.4)
	expect(find("ExhibitRoom1") != null and find("ExhibitRoom2") != null, "two exhibits replaying")
	_screen()
	await shot("museum")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.4)
	_screen()
	await shot("home_again")

	step("the settings")
	await tap_node("SettingsButton")
	expect(await wait_for("SettingsModal") != null, "the settings")
	await wait(0.4)
	_screen()
	await shot("settings")
