extends Screen
## The time-loop museum: every solved room's best solution, replaying in
## miniature - all the echoes and the hero stepping together. Above them, the
## crew colours (opened by gold medals). With reduce motion on, each exhibit
## shows its last moment, still.


class Exhibit extends Control:
	var room: EchoRoom
	var frames: Array[Dictionary]
	var color: Color
	var _t: float = 0.0

	func _init(r: EchoRoom, solution: Array, c: Color) -> void:
		room = r
		color = c
		frames = r.play(solution.slice(0, solution.size() - 1), str(solution[solution.size() - 1]))
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(150, 170)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		Draw.rounded_rect(self, Rect2(Vector2.ZERO, size), Pal.SLATE_DEEP, 14.0)
		var cell := floorf(minf((size.x - 12) / room.w, (size.y - 12) / room.h))
		var origin := ((size - Vector2(room.w, room.h) * cell) * 0.5).floor()
		var n := frames.size()
		var i := n - 1
		if not App.reduced_motion():
			# one tick every 0.45 s, then a pause on the win
			var cyc := fmod(_t / 0.45, float(n + 3))
			i = mini(int(cyc), n - 1)
		var f: Dictionary = frames[i]
		EchoArt.draw_room(self, room, f, origin, cell, _t)
		var bodies: Array = f["bodies"]
		for b in range(bodies.size() - 1, -1, -1):
			var me := b == bodies.size() - 1
			EchoArt.hero(self, EchoArt.center(origin, cell, Vector2(bodies[b])), cell, color if me else Pal.ICE, -1 if me else b + 1)


class Swatch extends Button:
	var c: Dictionary
	var open: bool
	var chosen: bool

	func _init(p: Dictionary, p_open: bool, p_chosen: bool) -> void:
		c = p
		open = p_open
		chosen = p_chosen
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(56, 64)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		disabled = not open

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.SLATE_SOFT, 14.0)
		if chosen:
			Draw.rounded_outline(self, r.grow(-1), Pal.GOLD, 14.0, 3.0)
		var k := minf(size.x, size.y) * 0.9
		EchoArt.hero(self, Vector2(size.x * 0.5, size.y * 0.55), k, Color(str(c["color"])) if open else Pal.SLATE_PALE, -1)
		if not open:
			draw_set_transform(Vector2(size.x * 0.5 - 12, size.y * 0.5 - 12), 0.0, Vector2.ONE)
			KitIcon.paint(self, "lock", Pal.INK)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _enter() -> void:
	App.set_state("HOME")
	var book := Progress.book(Save.data)
	var safe := UI.safe_area(12.0, 640.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)
	var head := UI.hbox(10)
	col.add_child(head)
	var back := UI.icon_button("home", 56.0, "secondary")
	back.name = "HomeButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("home", {}))
	head.add_child(back)
	var title := UI.fit(UI.title("Museum", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var rooms := UI.icon_button("grid", 56.0, "primary")
	rooms.name = "RoomsButton"
	rooms.pressed.connect(func() -> void: App.go("rooms", {}))
	head.add_child(rooms)
	var body := UI.vbox(10)
	col.add_child(UI.scroll(body))
	body.add_child(UI.label("Crew colour", 20, Pal.GOLD, true))
	var sw := UI.hbox(6)
	sw.name = "Colours"
	body.add_child(sw)
	for c in book.colors():
		var open := book.open_colors().has(str(c["id"]))
		var s := Swatch.new(c, open, str(c["id"]) == str(book.color()["id"]))
		s.name = "Colour%sButton" % str(c["id"]).to_pascal_case()
		s.tooltip_text = str(c["name"])
		var cid := str(c["id"])
		s.pressed.connect(func() -> void:
			var b := Progress.book(Save.data)
			if b.set_color(cid):
				Save.flush()
				Audio.play("commit", -6.0)
				App.go("museum", {}, true))
		sw.add_child(s)
	var next_lock := -1
	for c in book.colors():
		if not book.open_colors().has(str(c["id"])):
			next_lock = int(c["golds"])
			break
	var gold_line := UI.label("%d gold medal%s" % [book.gold_count(), "" if book.gold_count() == 1 else "s"] + ("" if next_lock < 0 else "   ·   next colour at %d" % next_lock), 17, Pal.INK_SOFT, true)
	gold_line.name = "GoldLine"
	body.add_child(gold_line)
	body.add_child(UI.label("Exhibits", 20, Pal.GOLD, true))
	if book.solved_count() == 0:
		var none := UI.body("Solve a room and its best solution goes on show here, replaying forever.", 18, Pal.INK_SOFT)
		none.name = "EmptyMuseum"
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(none)
		return
	var grid := GridContainer.new()
	grid.name = "Exhibits"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	var color := Color(str(book.color()["color"]))
	for lv in book.levels():
		var lid := str(lv["id"])
		if not book.solved(lid):
			continue
		var box := UI.vbox(4)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ex := Exhibit.new(book.room(lid), book.s["solved"][lid]["solution"], color)
		ex.name = "ExhibitRoom%d" % (book.index_of(lid) + 1)
		box.add_child(ex)
		var l := UI.label("%d. %s - %d loop%s" % [book.index_of(lid) + 1, str(lv["name"]), book.best_loops(lid), "" if book.best_loops(lid) == 1 else "s"], 16, Pal.INK, true)
		UI.fit(l)
		box.add_child(l)
		grid.add_child(box)


func on_back() -> bool:
	App.go("home", {})
	return true
