extends Screen
## A room. Swipe on the board (or tap a square next to the hero) to step;
## WAIT stands still for a tick. The echoes step with you, each replaying its
## loop; faint trails show where they will go. The timeline under the board
## shows every loop's ten ticks. COMMIT turns this loop into an echo and starts
## the next; UNDO takes back a step (or the last commit). After ten steps
## without reaching the exit, a card offers to commit or try the loop again.
## Reaching the exit gives the medal for the number of loops used.

var book: EchoBook
var lid: String = ""
var lv: Dictionary
var room: EchoRoom
var lr: LoopRun
var board: Board
var timeline: Timeline
var anim: float = 1.0
var prev: Dictionary = {}
var shake: float = 0.0
var _t: float = 0.0
var _status: Label
var _info: Label
var _steps: Label
var _undo: KitButton
var _wait: KitButton
var _commit: KitButton
var _leaving: bool = false
var _done: bool = false
var _coach: Coach
var _coach_wait: float = 0.0
var _say_until: float = 0.0


## The board: draws the room and the crew, and turns swipes and taps into steps.
class Board extends Control:
	var screen: Variant
	var _down: bool = false
	var _from: Vector2

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 260)
		clip_contents = true

	## The outer wall ring is only shown as a thin rim (the board clips it), so the cells can be bigger.
	func geometry() -> Array:
		var r: EchoRoom = screen.room
		var cell := floorf(minf(size.x / (r.w - 2 + 0.7), size.y / (r.h - 2 + 0.7)))
		var origin := ((size - Vector2(r.w, r.h) * cell) * 0.5).floor()
		return [origin, cell]

	func cell_at(local: Vector2) -> Vector2i:
		var g := geometry()
		var p: Vector2 = (local - g[0]) / float(g[1])
		return Vector2i(floori(p.x), floori(p.y))

	func cell_center(p: Vector2i) -> Vector2:
		var g := geometry()
		return get_global_rect().position + EchoArt.center(g[0], g[1], Vector2(p))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var at := (event as InputEventMouseButton).position
			if (event as InputEventMouseButton).pressed:
				_down = true
				_from = at
			elif _down:
				_down = false
				var d := at - _from
				var g := geometry()
				if d.length() >= maxf(18.0, float(g[1]) * 0.3):
					screen.swipe(d)
				else:
					screen.tap_cell(cell_at(at))
			accept_event()
		elif event is InputEventMouseMotion and _down:
			var d := (event as InputEventMouseMotion).position - _from
			var g := geometry()
			# a long drag counts as soon as it's clearly a swipe, so swiping again and again is quick
			if d.length() >= float(g[1]) * 0.9:
				_down = false
				screen.swipe(d)
			accept_event()

	func _draw() -> void:
		screen.draw_board(self)


## The timeline: one row per loop (the echoes, then this loop), ten ticks each.
class Timeline extends Control:
	var screen: Variant

	func _init(p: Variant) -> void:
		screen = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		screen.draw_timeline(self)


func _enter() -> void:
	book = Progress.book(Save.data)
	lid = str(screen_args.get("level", ""))
	if book.level(lid).is_empty() or not book.unlocked(lid):
		lid = str(book.levels()[0]["id"])
	lv = book.level(lid)
	room = book.room(lid)
	lr = book.run_for(lid)
	Save.flush()
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) and book.index_of(lid) == 0 else "PLAYING")
	Audio.play_music("theme")
	var safe := UI.safe_area(12.0, 640.0)
	add_child(safe)
	var col := UI.vbox(8)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var pause := UI.icon_button("pause", 56.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: App.pause())
	top.add_child(pause)
	var title := UI.fit(UI.title("%d. %s" % [book.index_of(lid) + 1, str(lv["name"])], 24, Pal.INK))
	title.name = "RoomTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var reset := UI.icon_button("trash", 56.0, "secondary")
	reset.name = "ResetButton"
	reset.pressed.connect(restart_room)
	top.add_child(reset)
	_info = UI.label("", 17, Pal.INK_SOFT, true)
	_info.name = "LoopInfo"
	col.add_child(_info)
	_status = UI.body(str(lv["hint"]), 17, Pal.ICE)
	_status.name = "StatusLine"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 44
	col.add_child(_status)
	board = Board.new(self)
	board.name = "Board"
	col.add_child(board)
	timeline = Timeline.new(self)
	timeline.name = "Timeline"
	timeline.custom_minimum_size = Vector2(0, 10 + 20 * (int(lv["max_echoes"]) + 1))
	col.add_child(timeline)
	_steps = UI.label("", 17, Pal.INK_SOFT, true)
	_steps.name = "StepsLeft"
	col.add_child(_steps)
	var bar := UI.hbox(8)
	col.add_child(bar)
	_undo = UI.icon_button("undo", 64.0, "secondary")
	_undo.name = "UndoButton"
	_undo.tooltip_text = "Undo"
	_undo.pressed.connect(do_undo)
	bar.add_child(_undo)
	_wait = UI.button("Wait", "secondary")
	_wait.name = "WaitButton"
	_wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wait.custom_minimum_size.y = 64
	_wait.pressed.connect(func() -> void: act("W"))
	bar.add_child(_wait)
	_commit = UI.button("Commit", "primary")
	_commit.name = "CommitButton"
	_commit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_commit.custom_minimum_size.y = 64
	_commit.pressed.connect(do_commit)
	bar.add_child(_commit)
	_coach = Coach.new()
	_coach.max_width = 260.0
	_coach.font_size = 18.0
	_coach.bubble_color = Pal.ICE
	_coach.text_color = Pal.INK_DARK
	add_child(_coach)
	prev = lr.now()
	_refresh()


# ---- input -------------------------------------------------------------------------------------------------

func swipe(d: Vector2) -> void:
	if absf(d.x) > absf(d.y):
		act("R" if d.x > 0 else "L")
	else:
		act("D" if d.y > 0 else "U")


func tap_cell(c: Vector2i) -> void:
	var me: Vector2i = lr.now()["bodies"][lr.echoes().size()]
	var d := c - me
	if absi(d.x) + absi(d.y) != 1:
		return
	act("R" if d.x > 0 else ("L" if d.x < 0 else ("D" if d.y > 0 else "U")))


func act(a: String) -> void:
	if _busy():
		return
	var before := lr.now()
	var r := lr.step(a)
	match r:
		"wall":
			shake = 1.0
			Audio.play("boop", -8.0)
			_say("A wall - try another way.")
			return
		"full":
			_out_of_steps()
			return
		"done":
			return
	prev = before
	anim = 0.0
	if r == "won":
		# record the solve before anything is saved: saving repairs a won loop (trims it), which would cut the winning move
		Audio.play("step", -6.0)
		_solved()
		return
	Save.flush()
	match r:
		"door":
			Audio.play("bump", -4.0)
			_say("Bump! The door is shut. Your echo will try that again next loop.")
		"crate":
			Audio.play("bump", -4.0)
			_say("The crate won't budge.")
		_:
			Audio.play("step" if a != "W" else "tick", -8.0)
			App.haptic(8)
	_sound_switches(before, lr.now())
	if lr.out_of_steps():
		_refresh()
		await get_tree().create_timer(0.35).timeout
		if is_inside_tree() and lr.out_of_steps() and App.modal_count() == 0:
			_out_of_steps()
		return
	_refresh()


func _busy() -> bool:
	return _done or _leaving or App.modal_count() > 0 or App.is_paused()


func _sound_switches(a: Dictionary, b: Dictionary) -> void:
	var opened := false
	var closed := false
	for d in room.doors:
		var was: bool = (a["open"] as Dictionary).has(d)
		var now: bool = (b["open"] as Dictionary).has(d)
		opened = opened or (now and not was)
		closed = closed or (was and not now)
	if opened:
		Audio.play("door_open", -4.0)
	elif closed:
		Audio.play("door_shut", -8.0)


func do_undo() -> void:
	if _busy():
		return
	var before := lr.now()
	if lr.undo():
		prev = before
		anim = 0.0
		Audio.play("back", -6.0)
		Save.flush()
		_say(str(lv["hint"]))
	_refresh()


func do_commit() -> void:
	if _busy():
		return
	var r := lr.commit()
	match r:
		"empty":
			Audio.play("boop", -8.0)
			_say("Take a step first: your moves become the echo.")
		"no_echoes":
			Audio.play("boop", -8.0)
			_say("No echoes left in this room. Undo, or reset the room.")
		"ok":
			Audio.play("commit")
			App.haptic(20)
			prev = lr.now()
			anim = 1.0
			Save.flush()
			_say("Echo %d is ready. It will walk your last loop." % lr.echoes().size())
	_refresh()


func _out_of_steps() -> void:
	if App.modal_count() > 0 or _done:
		return
	var m := KitModal.new("Out of steps", true, 360.0)
	m.name = "OutModal"
	var can := lr.echoes_left() > 0
	var l := UI.body("Ten ticks are up. Make this loop an echo and go again with it beside you?" if can else "No echoes left. Undo some steps, or reset the room and try another plan.", 18, Pal.INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(l)
	if can:
		m.add_button("Commit as echo %d" % (lr.echoes().size() + 1), "primary", "as_echo", Callable(), "plus")
	m.add_button("Try this loop again", "secondary" if can else "primary", "retry", Callable(), "undo")
	m.add_button("Undo a step", "ghost", "undo_step", Callable(), "undo")
	Audio.play("out", -4.0)
	App.push_modal(m)
	var res: String = await m.closed
	if not is_inside_tree():
		return
	match res:
		"as_echo":
			do_commit()
		"retry":
			var before := lr.now()
			lr.retry()
			prev = before
			anim = 0.0
			Save.flush()
			_say("Same echoes, fresh loop.")
			_refresh()
		"undo_step":
			do_undo()


func restart_room() -> void:
	if _done or _leaving:
		return
	if lr.echoes().is_empty() and lr.run() == "":
		return
	var go := func() -> void:
		var before := lr.now()
		lr.reset()
		prev = before
		anim = 0.0
		Save.flush()
		Audio.play("swish", -4.0)
		_say(str(lv["hint"]))
		_refresh()
	if lr.echoes().is_empty():
		go.call()
		return
	var yes: bool = await App.confirm("Reset the room?", "Every echo goes. Medals you've earned stay.", "Reset", "Keep playing")
	if yes and is_inside_tree():
		go.call()


# ---- solving -----------------------------------------------------------------------------------------------

func _solved() -> void:
	_done = true
	var sol: Array = lr.echoes().duplicate()
	sol.append(lr.run())
	var res := book.record(lid, sol)
	if App.state == "TUTORIAL":
		Save.data["tutorial_complete"] = true
	Save.flush()
	App.set_state("RESULTS")
	_refresh()
	await get_tree().create_timer(0.15 if App.reduced_motion() else 0.6).timeout
	if not is_inside_tree():
		return
	Audio.play("solved")
	var loops := sol.size()
	var m := KitModal.new("Solved!", false, 370.0)
	m.name = "SolvedModal"
	var pic := MedalPic.new(book.medal_for(lid, loops))
	pic.name = "MedalPic"
	m.add(pic)
	var par := int(lv["par"])
	var line := "%d loop%s. " % [loops, "" if loops == 1 else "s"]
	match book.medal_for(lid, loops):
		"gold":
			line += "Gold medal!"
		"silver":
			line += "Silver medal. Gold is %d loop%s." % [par, "" if par == 1 else "s"]
		_:
			line += "Bronze medal. Gold is %d loop%s." % [par, "" if par == 1 else "s"]
	var l := UI.body(line, 19, Pal.INK)
	l.name = "SolvedLine"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.add(l)
	if not bool(res["first"]) and str(res["medal"]) != book.medal_for(lid, loops):
		var kept := UI.body("Your best is still %d loops (%s)." % [int(res["best"]), str(res["medal"])], 17, Pal.INK_SOFT)
		kept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(kept)
	for c in res["colors"]:
		for cc in book.colors():
			if str(cc["id"]) == str(c):
				m.add(UI.label("New crew colour: %s!" % str(cc["name"]), 18, Pal.GOLD, true))
	var next := book.next_id(lid)
	if next != "":
		m.add_button("Next room", "primary", "next", Callable(), "play")
	m.add_button("Play it again", "secondary", "again", Callable(), "undo")
	m.add_button("Rooms", "ghost", "rooms", Callable(), "grid")
	App.push_modal(m)
	var choice: String = await m.closed
	if not is_inside_tree():
		return
	_leaving = true
	match choice:
		"next":
			App.go("puzzle", {"level": next}, true)
		"again":
			App.go("puzzle", {"level": lid}, true)
		_:
			App.go("rooms", {})


class MedalPic extends Control:
	var kind: String

	func _init(k: String) -> void:
		kind = k
		custom_minimum_size = Vector2(160, 130)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		EchoArt.medal(self, Vector2(size.x * 0.5, size.y * 0.62), 40.0, kind)


func leave_to_rooms() -> void:
	if _leaving:
		return
	_leaving = true
	Save.flush()
	App.go("rooms", {})


func on_back() -> bool:
	App.pause()
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if Save != null and lr != null:
			Save.flush()


# ---- view --------------------------------------------------------------------------------------------------

func _say(text: String) -> void:
	_status.text = text
	_say_until = _t + 4.0


func _refresh() -> void:
	if _info == null:
		return
	var left := lr.echoes_left()
	_info.text = "Loop %d   ·   echoes %d of %d   ·   gold in %d" % [lr.loop_number(), lr.echoes().size(), int(lv["max_echoes"]), int(lv["par"])]
	var n := lr.steps_left()
	_steps.text = "%d step%s left in this loop" % [n, "" if n == 1 else "s"] if not lr.won() else "Out!"
	_undo.disabled = not lr.can_undo() or _done
	_wait.disabled = _done or lr.out_of_steps()
	_commit.disabled = _done or lr.run() == "" or left <= 0
	board.queue_redraw()
	timeline.queue_redraw()
	_update_coach()


func _process(delta: float) -> void:
	_t += delta
	var secs := float(GameData.db()["tuning"]["step_secs"])
	if anim < 1.0:
		anim = 1.0 if App.reduced_motion() else minf(1.0, anim + delta / secs)
	shake = maxf(0.0, shake - delta * 5.0)
	if _say_until > 0.0 and _t > _say_until:
		_say_until = 0.0
		_status.text = str(lv["hint"])
	_coach_wait -= delta
	if _coach_wait <= 0.0:
		_coach_wait = 0.3
		_update_coach()
	board.queue_redraw()


func _update_coach() -> void:
	if _coach == null or not is_inside_tree():
		return
	if App.state != "TUTORIAL" or _done or App.modal_count() > 0 or board.size.y < 10.0:
		_coach.hide_hint()
		return
	var me: Vector2i = lr.now()["bodies"][lr.echoes().size()]
	var plate := Vector2i(-1, -1)
	for p in room.switches:
		plate = p
	_coach.gap = 70.0
	if lr.echoes().is_empty():
		if me != plate:
			_coach.path_to = board.cell_center(plate)
			_coach.show_hint("Swipe to walk onto the switch", board.cell_center(me), "path", "below")
		else:
			_coach.gap = 40.0
			_coach.show_hint("Now COMMIT: this loop becomes an echo", _commit.get_global_rect().get_center(), "tap", "above")
	elif lr.run().length() < 3:
		_coach.path_to = board.cell_center(room.exit)
		_coach.show_hint("Your echo holds the switch. Head for the exit!", board.cell_center(me), "path", "below")
	else:
		_coach.hide_hint()


func draw_board(ci: Control) -> void:
	if room == null:
		return
	var g := ci.call("geometry") as Array
	var origin: Vector2 = g[0] + Vector2(sin(_t * 60.0) * 5.0 * shake, 0)
	var cell: float = g[1]
	var cur := lr.now()
	var k := anim
	if k < 1.0:
		k = 1.0 - pow(1.0 - k, 2.0)
	# crates and bodies slide from the last frame to this one
	var crates: Array = []
	var pc: Array = prev.get("crates", cur["crates"])
	for i in (cur["crates"] as Array).size():
		var a: Vector2 = Vector2(pc[i]) if i < pc.size() else Vector2(cur["crates"][i])
		crates.append(a.lerp(Vector2(cur["crates"][i]), k))
	EchoArt.draw_room(ci, room, cur, origin, cell, _t, false)
	for c in crates:
		EchoArt.crate(ci, EchoArt.center(origin, cell, c), cell)
	# the echoes' trails for the rest of this loop
	var pv := lr.preview()
	var me := lr.echoes().size()
	var now_t := lr.tick()
	for e in me:
		var pts := PackedVector2Array()
		for f in range(now_t, pv.size()):
			pts.append(EchoArt.center(origin, cell, Vector2(pv[f]["bodies"][e])))
		EchoArt.trail(ci, pts, Pal.ICE, cell)
	var pb: Array = prev.get("bodies", cur["bodies"])
	var color := Color(str(book.color()["color"]))
	var calm := App.reduced_motion()
	for i in range(me, -1, -1):
		var b: Vector2 = Vector2(cur["bodies"][i])
		var a: Vector2 = Vector2(pb[i]) if i < pb.size() else b
		var p := a.lerp(b, k)
		var hop := 0.0 if calm else sin(k * PI) * cell * 0.08
		var bob := 0.0 if calm else sin(_t * 2.4 + i) * cell * 0.015
		EchoArt.hero(ci, EchoArt.center(origin, cell, p), cell, color if i == me else Pal.ICE, -1 if i == me else i + 1, hop + bob)


func draw_timeline(ci: Control) -> void:
	if lr == null:
		return
	var rows := lr.echoes().size() + 1
	var w := ci.size.x
	var lab := 44.0
	var cw := (w - lab) / float(room.ticks)
	var rh := 20.0
	var y0 := 4.0
	var cur := lr.tick()
	# the tick we're on
	var cx := lab + cw * minf(cur, room.ticks - 0.001)
	Draw.rounded_rect(ci, Rect2(cx + 1, y0 - 2, cw - 2, rh * rows + 4), Draw.alpha(Pal.GOLD, 0.25), 6.0)
	for r in rows:
		var y := y0 + r * rh
		var moves := str(lr.echoes()[r]) if r < rows - 1 else lr.run()
		var mine := r == rows - 1
		if UI.font_bold != null:
			Draw.text(ci, UI.font_bold, Vector2(lab * 0.5, y + rh * 0.5), ("E%d" % (r + 1)) if not mine else "You", 14, Pal.INK_SOFT if not mine else Pal.INK)
		for t in room.ticks:
			var c := Rect2(lab + t * cw + 2, y + 2, cw - 4, rh - 4)
			Draw.rounded_rect(ci, c, Pal.SLATE_SOFT if t < moves.length() else Draw.alpha(Pal.SLATE_SOFT, 0.45), 4.0)
			if t < moves.length():
				_glyph(ci, c.get_center(), moves[t], Pal.ICE if not mine else Color(str(book.color()["color"])), rh * 0.3)


func _glyph(ci: CanvasItem, c: Vector2, a: String, col: Color, s: float) -> void:
	if a == "W":
		ci.draw_circle(c, s * 0.35, col)
		return
	var d: Vector2 = Vector2(EchoRoom.DIRS[a])
	var side := Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([c + d * s, c - d * s * 0.6 + side * s * 0.8, c - d * s * 0.6 - side * s * 0.8]), col)
