extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "Build the tallest tower you can on the pedestal.\n\nEach throw, pick one of the two things offered. Put your finger on it, pull back - the dotted arc shows where it will fly - and let go. The harder you pull, the further it goes.\n\nWait for the tower to settle: only then does the next thing appear, and only the settled height counts. Something that slides off the pedestal is a slip. Two slips from one throw is a collapse, and three slips in all end the tower. Tap the tick when you're happy with your tower.\n\nPoints come from every new centimetre, a bonus the first time each kind of thing stays on, and a bullseye bonus for landing near the middle. Every record is saved as a postcard.\n\nHeavy things squash, round things roll, and soap and sleds are very slippery. Casual mode (below) gives you one small nudge after each throw. New object packs open at 150 cm and 300 cm."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Nunito-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/Fredoka-Variable.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 700), UI.weight(body, 800), UI.weight(display, 600), 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"tower": load("res://scenes/tower.tscn"),
			"collection": load("res://scenes/collection.tscn"),
			"postcards": load("res://scenes/postcards.tscn"),
		},
		"first": "home",
		"bg": Pal.CLOUD,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"extra_toggles": [{"label": "Casual mode (one nudge a throw)", "key": "casual", "icon": "hand"}],
		"version": "Tower Toss %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Tower Toss\nGame design, objects, code, art and sound are original to this project.\n\nFonts: Nunito and Fredoka, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


## The pause menu: physics is frozen. Play on, start over (asks first), settings, or home.
static func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	m.add(UI.label("The tower is frozen.", 17, Pal.INK_SOFT, true))
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	if App.current != null and App.current.has_method("restart_tower"):
		m.add_action("Start over", "secondary", func() -> void:
			m.close("restart")
			App.resume()
			App.current.call("restart_tower"), "undo", "PauseRestart")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Home", "ghost", func() -> void:
		m.close("home")
		App.resume()
		if App.current != null and App.current.has_method("leave_to_home"):
			App.current.call("leave_to_home")
		else:
			App.go("home", {}), "home", "PauseHome")
	return m
