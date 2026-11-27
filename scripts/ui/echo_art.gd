class_name EchoArt
extends RefCounted
## Soft sci-fi tiles, drawn in code. Every switch and door carries its
## group's shape as well as its colour (circle A, triangle B, square C), a
## heavy plate shows two dots and how many are on it, a latch shows a hook.
## The hero is a small round robot with a visor; echoes are the same robot,
## see-through, with their number on them.


static func cell_rect(origin: Vector2, cell: float, p: Vector2i) -> Rect2:
	return Rect2(origin + Vector2(p) * cell, Vector2(cell, cell))


static func center(origin: Vector2, cell: float, p: Vector2) -> Vector2:
	return origin + (p + Vector2(0.5, 0.5)) * cell


## The room without the crew: floor, walls, exit, switches, doors and (unless the
## caller slides them itself) crates.
static func draw_room(ci: CanvasItem, room: EchoRoom, frame: Dictionary, origin: Vector2, cell: float, t: float, with_crates: bool = true) -> void:
	var on: Dictionary = frame.get("on", {})
	var open: Dictionary = frame.get("open", {})
	for y in room.h:
		for x in room.w:
			var p := Vector2i(x, y)
			var r := cell_rect(origin, cell, p)
			if room.is_wall(p):
				continue
			ci.draw_rect(r, Pal.FLOOR)
			ci.draw_rect(r.grow(-cell * 0.04), Pal.FLOOR.lightened(0.03), false, 1.0)
	# walls: raised blocks with a lit top edge
	for y in room.h:
		for x in room.w:
			var p := Vector2i(x, y)
			if not room.is_wall(p):
				continue
			var r := cell_rect(origin, cell, p)
			ci.draw_rect(r, Pal.WALL)
			if not room.is_wall(p + Vector2i(0, 1)) and y + 1 < room.h:
				ci.draw_rect(Rect2(r.position.x, r.end.y - cell * 0.18, r.size.x, cell * 0.18), Pal.SLATE_DEEP)
			if y > 0 and not room.is_wall(p - Vector2i(0, 1)):
				ci.draw_rect(Rect2(r.position, Vector2(r.size.x, cell * 0.12)), Pal.WALL_TOP)
	_exit(ci, cell_rect(origin, cell, room.exit), t)
	_start_pad(ci, cell_rect(origin, cell, room.start))
	for p in room.switches:
		var sw: Dictionary = room.switches[p]
		var load := room.load_at(frame, p) if frame.has("bodies") else 0
		switch(ci, cell_rect(origin, cell, p), str(sw["type"]), str(sw["group"]), on.has(p), load)
	for p in room.doors:
		door(ci, cell_rect(origin, cell, p), str(room.doors[p]), open.has(p))
	if with_crates:
		for c in frame.get("crates", room.crates0):
			crate(ci, center(origin, cell, Vector2(c)), cell)


static func _start_pad(ci: CanvasItem, r: Rect2) -> void:
	var c := r.get_center()
	Draw.ring(ci, c, r.size.x * 0.34, Draw.alpha(Pal.CYAN, 0.35), 2.0)


static func _exit(ci: CanvasItem, r: Rect2, t: float) -> void:
	var c := r.get_center()
	var k := r.size.x
	Draw.glow(ci, c, k * 0.6, Draw.alpha(Pal.CYAN, 0.35), 20)
	Draw.ring(ci, c, k * 0.36, Pal.CYAN, k * 0.08)
	Draw.ring(ci, c, k * 0.22, Draw.alpha(Pal.ICE, 0.8), k * 0.05)
	# an upward chevron: "out"
	var pts := PackedVector2Array([c + Vector2(-k * 0.12, k * 0.05), c + Vector2(0, -k * 0.08), c + Vector2(k * 0.12, k * 0.05)])
	ci.draw_polyline(pts, Pal.ICE, k * 0.06, true)


## A group's shape, centred at c.
static func shape(ci: CanvasItem, c: Vector2, size: float, group: String, col: Color, filled: bool) -> void:
	match str(Pal.GROUP_SHAPE.get(group, "circle")):
		"triangle":
			var pts := PackedVector2Array([c + Vector2(0, -size), c + Vector2(size * 0.95, size * 0.7), c + Vector2(-size * 0.95, size * 0.7)])
			if filled:
				ci.draw_colored_polygon(pts, col)
			else:
				pts.append(pts[0])
				ci.draw_polyline(pts, col, maxf(2.0, size * 0.22), true)
		"square":
			var r := Rect2(c - Vector2(size, size) * 0.8, Vector2(size, size) * 1.6)
			if filled:
				ci.draw_rect(r, col)
			else:
				ci.draw_rect(r, col, false, maxf(2.0, size * 0.22))
		_:
			if filled:
				ci.draw_circle(c, size, col)
			else:
				Draw.ring(ci, c, size, col, maxf(2.0, size * 0.22))


static func switch(ci: CanvasItem, r: Rect2, type: String, group: String, is_on: bool, load: int) -> void:
	var c := r.get_center()
	var k := r.size.x
	var col: Color = Pal.GROUP_COLOR.get(group, Pal.GOLD)
	if is_on:
		Draw.glow(ci, c, k * 0.62, Draw.alpha(col, 0.45), 18)
	# the plate itself
	var plate := Rect2(r.position + Vector2(k, k) * 0.1, Vector2(k, k) * 0.8)
	Draw.rounded_rect(ci, plate, col.darkened(0.55) if not is_on else col.darkened(0.15), k * 0.16)
	Draw.rounded_rect(ci, plate.grow(-k * 0.06), col.darkened(0.35) if not is_on else col, k * 0.12)
	shape(ci, c, k * 0.16, group, Pal.SLATE_DEEP if is_on else col.lightened(0.2), is_on)
	match type:
		"heavy":
			# two dots: how many it needs, filled for how many are on it
			for i in 2:
				var d := c + Vector2((i - 0.5) * k * 0.34, k * 0.27)
				if i < load:
					ci.draw_circle(d, k * 0.065, Pal.ICE)
				else:
					Draw.ring(ci, d, k * 0.065, Pal.ICE, 2.0)
		"latch":
			# a hook in the corner: it stays on once pressed
			var h := c + Vector2(k * 0.24, -k * 0.24)
			Draw.arc(ci, h, k * 0.08, PI * 0.0, PI * 1.2, Pal.ICE, 2.5)
			ci.draw_line(h + Vector2(k * 0.08, 0), h + Vector2(k * 0.08, k * 0.12), Pal.ICE, 2.5, true)


static func door(ci: CanvasItem, r: Rect2, group: String, is_open: bool) -> void:
	var k := r.size.x
	var col: Color = Pal.GROUP_COLOR.get(group, Pal.GOLD)
	if is_open:
		# open: only the frame and a faint shape on the floor
		ci.draw_rect(Rect2(r.position, Vector2(k * 0.1, k)), col.darkened(0.3))
		ci.draw_rect(Rect2(r.position + Vector2(k * 0.9, 0), Vector2(k * 0.1, k)), col.darkened(0.3))
		shape(ci, r.get_center(), k * 0.14, group, Draw.alpha(col, 0.55), false)
		return
	ci.draw_rect(r, Pal.SLATE_DEEP)
	for i in 4:
		var x := r.position.x + k * (0.14 + i * 0.24)
		ci.draw_rect(Rect2(x, r.position.y + k * 0.06, k * 0.12, k * 0.88), col)
	var c := r.get_center()
	Draw.rounded_rect(ci, Rect2(c - Vector2(k, k) * 0.22, Vector2(k, k) * 0.44), Pal.SLATE_DEEP, k * 0.08)
	shape(ci, c, k * 0.13, group, col, true)


static func crate(ci: CanvasItem, c: Vector2, k: float) -> void:
	var r := Rect2(c - Vector2(k, k) * 0.38, Vector2(k, k) * 0.76)
	Draw.rounded_rect(ci, r.grow(2), Pal.CRATE_DEEP, k * 0.1)
	Draw.rounded_rect(ci, r, Pal.CRATE, k * 0.08)
	ci.draw_line(r.position + Vector2(k * 0.1, k * 0.1), r.end - Vector2(k * 0.1, k * 0.1), Pal.CRATE_DEEP, maxf(2.0, k * 0.06), true)
	ci.draw_line(Vector2(r.end.x - k * 0.1, r.position.y + k * 0.1), Vector2(r.position.x + k * 0.1, r.end.y - k * 0.1), Pal.CRATE_DEEP, maxf(2.0, k * 0.06), true)


## The hero (number < 0) or an echo (its number from 1), centred at c.
static func hero(ci: CanvasItem, c: Vector2, k: float, col: Color, number: int, bob: float = 0.0) -> void:
	var echo := number >= 1
	var a := 0.55 if echo else 1.0
	var body := c + Vector2(0, -bob)
	Draw.ellipse(ci, c + Vector2(0, k * 0.3), Vector2(k * 0.26, k * 0.07), Color(0, 0, 0, 0.25 * a), 16)
	ci.draw_circle(body, k * 0.3, Draw.alpha(col.darkened(0.35), a))
	ci.draw_circle(body + Vector2(0, -k * 0.02), k * 0.26, Draw.alpha(col, a))
	# visor
	var v := Rect2(body + Vector2(-k * 0.17, -k * 0.13), Vector2(k * 0.34, k * 0.14))
	Draw.rounded_rect(ci, v, Draw.alpha(Pal.SLATE_DEEP, a), k * 0.07)
	ci.draw_circle(v.get_center() + Vector2(-k * 0.07, 0), k * 0.035, Draw.alpha(Pal.ICE, a))
	ci.draw_circle(v.get_center() + Vector2(k * 0.07, 0), k * 0.035, Draw.alpha(Pal.ICE, a))
	# antenna
	ci.draw_line(body + Vector2(0, -k * 0.28), body + Vector2(0, -k * 0.4), Draw.alpha(col.darkened(0.35), a), maxf(2.0, k * 0.04), true)
	ci.draw_circle(body + Vector2(0, -k * 0.42), k * 0.05, Draw.alpha(Pal.GOLD if not echo else Pal.ICE, a))
	if echo:
		# an echo's number on its chest
		var b := body + Vector2(0, k * 0.1)
		ci.draw_circle(b, k * 0.11, Draw.alpha(Pal.SLATE_DEEP, 0.85))
		if UI.font_display != null:
			Draw.text(ci, UI.font_display, b, str(number), int(k * 0.17), Pal.ICE)


## A faint trail through the cells an echo will visit.
static func trail(ci: CanvasItem, pts: PackedVector2Array, col: Color, k: float) -> void:
	if pts.size() < 2:
		return
	for i in pts.size() - 1:
		if pts[i] != pts[i + 1]:
			Draw.dashed_line(ci, pts[i], pts[i + 1], Draw.alpha(col, 0.45), maxf(2.0, k * 0.05), k * 0.12, k * 0.1)
	for p in pts:
		ci.draw_circle(p, maxf(2.0, k * 0.045), Draw.alpha(col, 0.5))


## A medal: a ribbon and a disc with a star.
static func medal(ci: CanvasItem, c: Vector2, r: float, kind: String) -> void:
	var col: Color = Pal.MEDAL.get(kind, Pal.INK_SOFT)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.7, -r * 1.7), c + Vector2(-r * 0.15, -r * 1.7), c + Vector2(r * 0.25, -r * 0.6), c + Vector2(-r * 0.3, -r * 0.6)]), Pal.CYAN_DEEP)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.7, -r * 1.7), c + Vector2(r * 0.15, -r * 1.7), c + Vector2(-r * 0.25, -r * 0.6), c + Vector2(r * 0.3, -r * 0.6)]), Pal.CYAN)
	ci.draw_circle(c, r, col.darkened(0.25))
	ci.draw_circle(c, r * 0.82, col)
	Draw.star(ci, c, r * 0.5, col.darkened(0.35))
