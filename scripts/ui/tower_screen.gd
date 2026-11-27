extends Screen
## A tower. Pick one of the two objects offered, pull back from it on the pad
## and let go. While the tower settles, nothing new can be thrown (T02); then
## the turn is scored. Two slips in one throw is a collapse, three slips in
## all end the tower - or tap Done when you're happy with it. The height that
## counts is only ever the settled height (T05); a record is photographed as a
## postcard. Casual mode (in the settings) allows one little nudge per throw.

var book: RecordBook
var pid: String = ""
var pack: Dictionary
var run: TowerRun
var choice: int = 0
var run_id: int = 0
var ended: bool = false
var _arena: Arena
var _height: Label
var _score: Label
var _slips: Slips
var _hint: Label
var _cards: Array = []
var _done: KitButton
var _nudges: HBoxContainer
var _leaving: bool = false
var _coach: Coach
var _coach_wait: float = 0.0


class Card extends Button:
	var o: Dictionary
	var chosen: bool = false

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(120, 76)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.WHITE if not disabled else Pal.PAPER, 14.0)
		if chosen:
			Draw.rounded_outline(self, r.grow(-1), Pal.STEEL, 14.0, 3.0)
		if o.is_empty():
			return
		# fit the whole drawing (handles too) into the square on the left
		var ext := ObjectArt.extent(o)
		var k := minf(1.0, minf(size.y * 0.8 / maxf(ext.size.x, 1.0), size.y * 0.72 / maxf(ext.size.y, 1.0)))
		ObjectArt.draw(self, o, Vector2(size.y * 0.55, size.y * 0.5) - ext.get_center() * k, k)
		if UI.font_bold != null:
			var room := size.x - size.y * 1.1
			var nm := str(o["name"])
			var fs := ObjectArt.fit_size(UI.font_bold, nm, room, 16)
			var words := nm.split(" ")
			if fs < 15 and words.size() > 1:
				# a long name goes on two lines rather than shrinking or being cut off
				var half := words.size() / 2
				var l1 := " ".join(words.slice(0, half))
				var l2 := " ".join(words.slice(half))
				var longest := l1 if UI.font_bold.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > UI.font_bold.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x else l2
				fs = ObjectArt.fit_size(UI.font_bold, longest, room, 16)
				draw_string(UI.font_bold, Vector2(size.y * 1.05, size.y * 0.5 - 4), l1, HORIZONTAL_ALIGNMENT_LEFT, room, fs, Pal.INK)
				draw_string(UI.font_bold, Vector2(size.y * 1.05, size.y * 0.5 + fs + 0.0), l2, HORIZONTAL_ALIGNMENT_LEFT, room, fs, Pal.INK)
			else:
				draw_string(UI.font_bold, Vector2(size.y * 1.05, size.y * 0.5 + 6), nm, HORIZONTAL_ALIGNMENT_LEFT, room, fs, Pal.INK)


class Slips extends Control:
	var n: int = 0
	var most: int = 3

	func _init() -> void:
		custom_minimum_size = Vector2(76, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in most:
			var c := Vector2(12 + i * 24, size.y * 0.5)
			if i < n:
				draw_circle(c, 9.0, Pal.CORAL_DEEP)
				draw_line(c - Vector2(5, 5), c + Vector2(5, 5), Pal.WHITE, 2.5, true)
				draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), Pal.WHITE, 2.5, true)
			else:
				Draw.ring(self, c, 8.0, Pal.STEEL_SOFT, 2.5)


func _enter() -> void:
	book = Progress.book(Save.data)
	pid = str(screen_args.get("pack", ""))
	if book.pack(pid).is_empty() or not book.unlocked(pid):
		pid = str(book.packs()[0]["id"])
	pack = book.pack(pid)
	run_id = int(book.s["towers"]) + 1
	var seed_v := int(screen_args.get("seed", run_id * 7919 + book.index_of(pid) * 104729))
	run = TowerRun.new(GameData.db(), pack, seed_v)
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) else "PLAYING")
	Audio.play_music("theme")
	var safe := UI.safe_area(10.0, 640.0)
	add_child(safe)
	var col := UI.vbox(6)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var pause := UI.icon_button("pause", 56.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: App.pause())
	top.add_child(pause)
	var mid := UI.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(mid)
	_height = UI.label("0 cm", 28, Pal.INK, true)
	_height.name = "HeightLabel"
	mid.add_child(_height)
	var bestl := UI.label("%s   ·   best %d cm" % [str(pack["name"]), book.best_height(pid)], 16, Pal.INK_SOFT, true)
	UI.fit(bestl)
	mid.add_child(bestl)
	var right := UI.vbox(2)
	right.custom_minimum_size.x = 84
	top.add_child(right)
	_score = UI.label("0", 22, Pal.INK, true)
	_score.name = "ScoreLabel"
	right.add_child(_score)
	_slips = Slips.new()
	_slips.name = "SlipDots"
	_slips.most = int(GameData.db()["tuning"]["slips"])
	right.add_child(_slips)
	_arena = Arena.new()
	_arena.name = "Arena"
	_arena.setup(GameData.db(), book.background())
	col.add_child(_arena)
	_arena.settled.connect(_on_settled)
	_hint = UI.body("Pick a thing, then pull back from it and let go.", 17, Pal.INK)
	_hint.name = "HintLine"
	_hint.custom_minimum_size.y = 46
	col.add_child(_hint)
	_nudges = UI.hbox(8)
	_nudges.name = "Nudges"
	_nudges.visible = false
	col.add_child(_nudges)
	for d in [-1, 1]:
		var nb := UI.button("Nudge left" if d < 0 else "Nudge right", "secondary", "")
		nb.name = "NudgeLeftButton" if d < 0 else "NudgeRightButton"
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.custom_minimum_size.y = 56
		var dir: int = d
		nb.pressed.connect(func() -> void:
			if _arena.nudge(dir):
				Audio.play("nudge", -6.0)
				_nudges.visible = false)
		_nudges.add_child(nb)
	var bar := UI.hbox(8)
	col.add_child(bar)
	for i in 2:
		var c := Card.new()
		c.name = "Offer%dButton" % (i + 1)
		var idx := i
		c.pressed.connect(func() -> void: pick(idx))
		bar.add_child(c)
		_cards.append(c)
	_done = UI.icon_button("check", 64.0, "primary")
	_done.name = "DoneButton"
	_done.tooltip_text = "That's my tower"
	_done.pressed.connect(finish)
	bar.add_child(_done)
	_coach = Coach.new()
	_coach.max_width = 240.0
	_coach.bubble_color = Pal.WHITE
	_coach.text_color = Pal.INK
	add_child(_coach)
	call_deferred("_first")


func _first() -> void:
	pick(0)


## Puts offer `i` on the pad (only between throws: T02).
func pick(i: int) -> void:
	if ended or _leaving or _arena.state == "settling":
		return
	choice = i
	if _arena.spawn(run.offers[i]):
		Audio.play("tap", -8.0)
	_refresh()


func _on_settled(res: Dictionary) -> void:
	var r := run.judge(res["stood"], res["tops"], int(res["dropped"]), str(res["thrown"]), float(res["landed_x"]))
	_nudges.visible = false
	if int(r["dropped"]) > 0:
		Audio.play("slip")
		App.haptic(30)
	if bool(r["collapse"]):
		_say("Collapse! Two things slid off at once.")
	elif bool(r["over"]):
		_say("Three slips - that's the tower.")
	elif int(r["dropped"]) > 0:
		_say("Slip! %d of %d slips used." % [run.slips, int(GameData.db()["tuning"]["slips"])])
	elif bool(r["precise"]):
		_say("Bullseye! +%d" % int(r["points"]))
		Audio.play("land")
	elif float(r["gain"]) > 0.0:
		_say("+%d cm  (+%d)" % [int(round(float(r["gain"]))), int(r["points"])])
		Audio.play("land", -4.0)
	else:
		_say("It stays! +%d" % int(r["points"]))
		Audio.play("land", -6.0)
	if bool(r["new_kind"]):
		Audio.play("new", -6.0)
	if run.over:
		_end()
		return
	choice = 0
	pick(0)


func _process(_delta: float) -> void:
	_coach_wait -= _delta
	if _coach_wait <= 0.0:
		_coach_wait = 0.3
		_update_coach()
	if _arena.state == "settling":
		_height.text = "%d cm" % int(floor(run.height))
		if bool(Save.setting("casual", false)) and _arena.nudge_left > 0 and not _nudges.visible:
			_nudges.visible = true
	_refresh()


func _refresh() -> void:
	_height.text = "%d cm" % int(floor(run.height))
	_score.text = str(run.score)
	_slips.n = run.slips
	_slips.queue_redraw()
	var between := _arena.state == "aim" and not ended
	for i in _cards.size():
		var c: Card = _cards[i]
		c.o = run.offers[i] if i < run.offers.size() else {}
		c.chosen = i == choice
		c.disabled = not between
		c.queue_redraw()
	_done.disabled = not between or run.turn == 0


func _say(t: String) -> void:
	_hint.text = t


func _update_coach() -> void:
	if App.state != "TUTORIAL" or ended or _arena.state != "aim" or _arena.aiming or _arena.size.y < 10.0 or run.turn > 0:
		_coach.hide_hint()
		return
	var z := _arena.zoom_k()
	var pad := _arena.get_global_rect().position + (_arena.pad_pos() - _arena.cam.position) * z + _arena.size * 0.5
	_coach.gap = 60.0
	_coach.path_to = pad + Vector2(-60, 90)
	_coach.show_hint("Pull back from it, then let go", pad, "path", "above")


func finish() -> void:
	if ended or _arena.state != "aim" or run.turn == 0:
		return
	run.finish()
	_end()


func _end() -> void:
	if ended:
		return
	ended = true
	_arena.state = "over"
	var res := book.record(pid, run, run_id, run.used)
	if App.state == "TUTORIAL":
		Save.data["tutorial_complete"] = true
	# a record gets its postcard
	var photo: Texture2D = null
	if bool(res["new_height"]) and DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var img := _arena.capture()
		if img != null and not img.is_empty():
			DirAccess.make_dir_recursive_absolute("user://postcards")
			var path := "user://postcards/%s.png" % pid
			if img.save_png(path) == OK:
				book.set_photo(pid, path)
			photo = ImageTexture.create_from_image(img)
	Save.flush()
	App.set_state("RESULTS")
	Audio.play("record" if bool(res["new_height"]) else "end")
	await get_tree().create_timer(0.2 if App.reduced_motion() else 0.6).timeout
	if not is_inside_tree():
		return
	var title := "New record!" if bool(res["new_height"]) else ("Tower down!" if run.reason != "finished" else "Nice tower!")
	var m := KitModal.new(title, false, 370.0)
	m.name = "ResultModal"
	if photo != null:
		var frame := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Pal.WHITE
		sb.set_content_margin_all(8)
		sb.set_corner_radius_all(6)
		frame.add_theme_stylebox_override("panel", sb)
		var tr := TextureRect.new()
		tr.name = "Postcard"
		tr.texture = photo
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(240, 220)
		frame.add_child(tr)
		m.add(frame)
	var why := "Stable height %d cm." % int(floor(run.height))
	match run.reason:
		"collapse":
			why += " Two things slid off in one throw."
		"slips":
			why += " Three slips used."
	var l := UI.body(why, 18, Pal.INK)
	l.name = "ResultLine"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.add(l)
	m.add(UI.label("Score %d   ·   %d kind%s stayed on" % [run.score, run.used.size(), "" if run.used.size() == 1 else "s"], 17, Pal.INK_SOFT, true))
	for p in res["opened"]:
		m.add(UI.label("New pack: %s!" % str(book.pack(str(p))["name"]), 18, Pal.CORAL_DEEP, true))
	for b in res["backgrounds"]:
		for bg in book.backgrounds():
			if str(bg["id"]) == str(b):
				m.add(UI.label("New sky: %s!" % str(bg["name"]), 18, Pal.STEEL, true))
	m.add_button("Build again", "primary", "again", Callable(), "undo")
	m.add_button("Collection", "secondary", "collection", Callable(), "grid")
	m.add_button("Home", "ghost", "home", Callable(), "home")
	App.push_modal(m)
	var choice_s: String = await m.closed
	if not is_inside_tree():
		return
	_leaving = true
	_arena.clear()
	match choice_s:
		"again":
			App.go("tower", {"pack": pid}, true)
		"collection":
			App.go("collection", {})
		_:
			App.go("home", {})


## Starts over (asks first once there's a tower worth keeping). Frees every object (T04).
func restart_tower() -> void:
	if _leaving or ended:
		return
	if run.turn >= 2:
		var yes: bool = await App.confirm("Start over?", "This tower won't count.", "Start over", "Keep building")
		if not yes or not is_inside_tree():
			return
	_leaving = true
	_arena.clear()
	App.go("tower", {"pack": pid}, true)


func leave_to_home() -> void:
	if _leaving:
		return
	_leaving = true
	_arena.clear()
	App.go("home", {})


func on_back() -> bool:
	App.pause()
	return true
