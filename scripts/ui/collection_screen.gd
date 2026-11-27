extends Screen
## The object collection: every pack with its best tower, and every object in
## it - how heavy and how slippery it is, and how many times it has stayed on
## a tower. Packs still closed show the height that opens them. Below, the
## skies opened by your best heights.


class ObjectCard extends Control:
	var o: Dictionary
	var open: bool
	var count: int

	func _init(p: Dictionary, p_open: bool, p_count: int) -> void:
		o = p
		open = p_open
		count = p_count
		custom_minimum_size = Vector2(100, 116)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Draw.rounded_rect(self, r, Pal.WHITE if open else Pal.PAPER, 14.0)
		var rad := Shapes.radius(o)
		ObjectArt.draw(self, o, Vector2(size.x * 0.5, size.y * 0.4), minf(1.0, minf(size.x, size.y) * 0.3 / rad))
		if not open:
			draw_rect(r, Color(1, 1, 1, 0.55))
		if UI.font_bold != null:
			Draw.text(self, UI.font_bold, Vector2(size.x * 0.5, size.y - 30), str(o["name"]), ObjectArt.fit_size(UI.font_bold, str(o["name"]), size.x - 8, 16), Pal.INK)
			var slip := "slippery" if float(o["friction"]) < 0.3 else ("bouncy" if float(o["bounce"]) >= 0.3 else ("heavy" if float(o["mass"]) >= 3.0 else "x%d" % count))
			Draw.text(self, UI.font_bold, Vector2(size.x * 0.5, size.y - 12), slip if count == 0 or slip != "x%d" % count else "stayed x%d" % count, 16, Pal.INK_SOFT)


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
	var title := UI.fit(UI.title("Collection", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var post := UI.icon_button("star", 56.0, "secondary")
	post.name = "PostcardsButton"
	post.pressed.connect(func() -> void: App.go("postcards", {}))
	head.add_child(post)
	var body := UI.vbox(12)
	col.add_child(UI.scroll(body))
	for p in book.packs():
		var pid := str(p["id"])
		var open := book.unlocked(pid)
		var row := UI.hbox(8)
		body.add_child(row)
		var name_l := UI.label(str(p["name"]), 22, Pal.STEEL_DEEP if open else Pal.INK_SOFT, true)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(name_l)
		if open:
			var go := UI.button("Build", "primary", "play")
			go.name = "Build%sButton" % pid.to_pascal_case()
			go.custom_minimum_size = Vector2(120, 52)
			go.pressed.connect(func() -> void: App.go("tower", {"pack": pid}))
			row.add_child(go)
		var line := UI.label("Best tower %d cm   ·   best score %d" % [book.best_height(pid), int(book.best(pid).get("score", 0))] if open else "Opens at %d cm in %s" % [int(p["opens_at"]), str(book.packs()[book.index_of(pid) - 1]["name"])], 16, Pal.INK_SOFT, true)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		body.add_child(line)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		body.add_child(grid)
		for o in p["objects"]:
			grid.add_child(ObjectCard.new(o, open, book.stayed(str(o["id"]))))
	body.add_child(UI.label("Skies", 22, Pal.STEEL_DEEP, true))
	var skies := UI.vbox(8)
	skies.name = "Skies"
	body.add_child(skies)
	for b in book.backgrounds():
		var bid := str(b["id"])
		var is_open := book.open_backgrounds().has(bid)
		var btn := UI.button(str(b["name"]) if is_open else "%s - opens at %d cm" % [str(b["name"]), int(b["opens_at"])], "primary" if bid == str(book.background()["id"]) else "secondary")
		btn.name = "Sky%sButton" % bid.to_pascal_case()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 52
		btn.disabled = not is_open
		btn.pressed.connect(func() -> void:
			var bk := Progress.book(Save.data)
			if bk.set_background(bid):
				Save.flush()
				App.go("collection", {}, true))
		skies.add_child(btn)


func on_back() -> bool:
	App.go("home", {})
	return true
