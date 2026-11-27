extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "Reach the exit. Swipe on the board to step one square (or tap a square next to you); WAIT stands still for a tick. Every loop is ten ticks long.\n\nDoors open while every switch of their colour and shape is on. A plate is on while anyone (or a crate) stands on it. A heavy plate, with two dots, needs two of you. A latch stays on for the rest of the loop once it's pressed.\n\nCan't do it alone? Tap COMMIT: the loop you just made becomes an echo, and the next loop starts from the beginning with your echo replaying every step beside you, ticking along with you. Echoes can hold switches, push crates and walk through doors for you. The faint trails show where they'll go.\n\nBumping a shut door uses the tick, and your echo will try that move again - by then the door may be open.\n\nUndo takes back a step (or, at the start of a loop, the last commit). Reset clears every echo. Solve a room in its par number of loops for gold; medals are never taken away. Gold medals open new crew colours, and the museum replays your best solutions."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Outfit-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/SpaceGrotesk-Variable.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 500), UI.weight(body, 600), UI.weight(display, 700), 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"rooms": load("res://scenes/rooms.tscn"),
			"puzzle": load("res://scenes/puzzle.tscn"),
			"museum": load("res://scenes/museum.tscn"),
		},
		"first": "home",
		"bg": Pal.SLATE,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"version": "Echo Crew %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Echo Crew\nGame design, rooms, code, art and sound are original to this project.\n\nFonts: Outfit and Space Grotesk, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


## The pause menu: play on, start the room over (asks first if it has echoes), settings, or the rooms.
static func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	if App.current != null and App.current.has_method("restart_room"):
		m.add_action("Restart room", "secondary", func() -> void:
			m.close("restart")
			App.resume()
			App.current.call("restart_room"), "undo", "PauseRestart")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Rooms", "ghost", func() -> void:
		m.close("rooms")
		App.resume()
		if App.current != null and App.current.has_method("leave_to_rooms"):
			App.current.call("leave_to_rooms")
		else:
			App.go("rooms", {}), "grid", "PauseRooms")
	return m
