extends Screen
## Home: the title, three crew members walking in step across a strip of
## tiles (the hero and two echoes), one big PLAY/CONTINUE button, the museum,
## and the settings.


class Parade extends Control:
	var color: Color
	var _t: float = 0.0

	func _init(c: Color) -> void:
		color = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 180)

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var cell := minf(size.x / 7.0, 64.0)
		var y := size.y * 0.55
		var x0 := (size.x - cell * 7.0) * 0.5
		for i in 7:
			var r := Rect2(x0 + i * cell, y - cell * 0.5, cell, cell)
			draw_rect(r, Pal.FLOOR)
			draw_rect(r.grow(-cell * 0.04), Pal.FLOOR_LINE, false, 1.0)
		EchoArt.switch(self, Rect2(x0 + 5 * cell, y - cell * 0.5, cell, cell), "heavy", "A", true, 2)
		var calm := App.reduced_motion()
		var k := 0.0 if calm else fmod(_t * 0.8, 1.0)
		var hop := 0.0 if calm else absf(sin(_t * 0.8 * PI)) * cell * 0.1
		# echo 2, echo 1 and the hero, one cell apart, stepping together
		for i in 3:
			var p := Vector2(x0 + (1.5 + i * 1.5 + k) * cell, y)
			if i < 2:
				var trail := PackedVector2Array([p - Vector2(cell * 1.2, 0), p])
				EchoArt.trail(self, trail, Pal.ICE, cell)
			EchoArt.hero(self, p, cell * 1.3, color if i == 2 else Pal.ICE, -1 if i == 2 else 2 - i, hop)


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	var book := Progress.book(Save.data)
	var safe := UI.safe_area(16.0, 560.0)
	add_child(safe)
	var col := UI.vbox(12)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var badge := UI.badge("%d of %d rooms" % [book.solved_count(), book.levels().size()], Pal.SLATE_SOFT, Pal.INK, 17)
	badge.name = "ProgressBadge"
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 56.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)
	var logo := UI.vbox(0)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	logo.add_child(UI.snug(UI.fit(UI.title("ECHO", 64.0 / UI.text_scale, Pal.CYAN)), 0.8))
	logo.add_child(UI.snug(UI.fit(UI.title("CREW", 64.0 / UI.text_scale, Pal.GOLD)), 0.8))
	var tag := UI.label("Your last loop is your best teammate.", 18, Pal.INK_SOFT, true)
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tag)
	col.add_child(Parade.new(Color(str(book.color()["color"]))))
	var started := book.solved_count() > 0 or not (book.s["runs"] as Dictionary).is_empty()
	var play := UI.button("CONTINUE" if started else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 80
	play.pressed.connect(func() -> void:
		if book.solved_count() == 0:
			App.go("puzzle", {"level": str(book.levels()[0]["id"])})
		else:
			App.go("rooms", {}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)
	var museum := UI.button("Museum", "secondary", "star")
	museum.name = "MuseumButton"
	museum.custom_minimum_size.y = 64
	museum.pressed.connect(func() -> void: App.go("museum", {}))
	col.add_child(museum)


func on_back() -> bool:
	return false
