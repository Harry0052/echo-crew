extends Screen
## The rooms, wing by wing. Each card shows the room's number, name and the
## medal earned; the next room opens when the one before it is solved. The
## museum replays your best solutions.


class RoomCard extends Button:
	var book: EchoBook
	var lid: String

	func _init(b: EchoBook, p_lid: String) -> void:
		book = b
		lid = p_lid
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(100, 112)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var open := book.unlocked(lid)
		var r := Rect2(Vector2.ZERO, size)
		var med := book.medal(lid)
		Draw.rounded_rect(self, r, Pal.SLATE_SOFT if open else Pal.SLATE_DEEP, 16.0)
		if open and not book.solved(lid):
			Draw.rounded_outline(self, r.grow(-1), Pal.CYAN, 16.0, 2.5)
		var f := UI.font_display
		if f == null:
			return
		Draw.text(self, f, Vector2(size.x * 0.5, 30), str(book.index_of(lid) + 1), 28, Pal.INK if open else Pal.INK_SOFT)
		if med != "":
			EchoArt.medal(self, Vector2(size.x * 0.5, size.y - 26), 12.0, med)
		elif not open:
			draw_set_transform(Vector2(size.x * 0.5 - 12, size.y - 38), 0.0, Vector2.ONE)
			KitIcon.paint(self, "lock", Pal.INK_SOFT)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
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
	var title := UI.fit(UI.title("Rooms", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var museum := UI.icon_button("star", 56.0, "secondary")
	museum.name = "MuseumButton"
	museum.tooltip_text = "Museum"
	museum.pressed.connect(func() -> void: App.go("museum", {}))
	head.add_child(museum)
	var count := UI.label("%d of %d rooms   ·   %d gold" % [book.solved_count(), book.levels().size(), book.gold_count()], 18, Pal.INK_SOFT, true)
	count.name = "RoomCount"
	col.add_child(count)
	var body := UI.vbox(12)
	col.add_child(UI.scroll(body))
	var first_open := ""
	for wing in GameData.db()["wings"]:
		body.add_child(UI.label(str(wing["name"]), 22, Pal.GOLD, true))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		body.add_child(grid)
		for lv in book.levels():
			if str(lv["wing"]) != str(wing["id"]):
				continue
			var lid := str(lv["id"])
			var box := UI.vbox(4)
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var card := RoomCard.new(book, lid)
			card.name = "Room%dButton" % (book.index_of(lid) + 1)
			card.disabled = not book.unlocked(lid)
			card.pressed.connect(func() -> void: App.go("puzzle", {"level": lid}))
			box.add_child(card)
			var name_l := UI.label(str(lv["name"]) if book.unlocked(lid) else "Locked", 16, Pal.INK if book.unlocked(lid) else Pal.INK_SOFT, true)
			UI.fit(name_l)
			box.add_child(name_l)
			grid.add_child(box)
			if first_open == "" and book.unlocked(lid) and not book.solved(lid):
				first_open = lid
	var go := UI.button("Play room %d" % (book.index_of(first_open) + 1) if first_open != "" else "Play again", "primary", "play")
	go.name = "PlayNextButton"
	go.custom_minimum_size.y = 64
	var target := first_open if first_open != "" else str(book.levels()[0]["id"])
	go.pressed.connect(func() -> void: App.go("puzzle", {"level": target}))
	col.add_child(go)


func on_back() -> bool:
	App.go("home", {})
	return true
