extends Screen
## Home: the title over a wobbly little tower (a washing machine on rubber
## ducks, of course), one big PLAY button for the pack you're on, the
## collection and postcards, and the settings.


class Wobble extends Control:
	var objs: Array
	var _t: float = 0.0

	func _init(p: Array) -> void:
		objs = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 220)

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var s := minf(size.y / 330.0, size.x / 300.0)
		var base := Vector2(size.x * 0.5, size.y - 20)
		draw_rect(Rect2(base + Vector2(-110, 0) * s, Vector2(220, 18) * s), Pal.STEEL)
		var calm := App.reduced_motion()
		var y := 0.0
		for i in objs.size():
			var o: Dictionary = objs[i]
			var h := Shapes.bottom(o, Transform2D()) - Shapes.top(o, Transform2D())
			var sway := 0.0 if calm else sin(_t * 2.2 + i * 0.9) * 0.04 * (i + 1)
			var c := base + Vector2(sway * 120.0, -(y + h * 0.5)) * s
			ObjectArt.draw(self, o, c, s, sway)
			y += h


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
	var badge := UI.badge("Best %d cm" % book.top_height(), Pal.WHITE, Pal.INK, 17)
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
	logo.add_child(UI.snug(UI.fit(UI.title("TOWER", 62.0 / UI.text_scale, Pal.STEEL)), 0.8))
	logo.add_child(UI.snug(UI.fit(UI.title("TOSS", 62.0 / UI.text_scale, Pal.CORAL_DEEP)), 0.8))
	var k: Array = book.packs()[0]["objects"]
	var find := func(id: String) -> Dictionary:
		for o in k:
			if str(o["id"]) == id:
				return o
		return {}
	col.add_child(Wobble.new([find.call("duck"), find.call("pan"), find.call("duck"), find.call("washer"), find.call("mug")]))
	# the newest open pack
	var latest := str(book.packs()[0]["id"])
	for p in book.packs():
		if book.unlocked(str(p["id"])):
			latest = str(p["id"])
	var play := UI.button("PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 80
	play.pressed.connect(func() -> void: App.go("tower", {"pack": latest}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)
	var row := UI.hbox(10)
	col.add_child(row)
	var coll := UI.button("Collection", "secondary", "grid")
	coll.name = "CollectionButton"
	coll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coll.custom_minimum_size.y = 64
	coll.pressed.connect(func() -> void: App.go("collection", {}))
	row.add_child(coll)
	var post := UI.button("Postcards", "secondary", "star")
	post.name = "PostcardsButton"
	post.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	post.custom_minimum_size.y = 64
	post.pressed.connect(func() -> void: App.go("postcards", {}))
	row.add_child(post)


func on_back() -> bool:
	return false
