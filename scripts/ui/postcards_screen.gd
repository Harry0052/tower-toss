extends Screen
## Postcards: a photo of the best tower in each pack, taken the moment it set
## the record, with its height. Packs without a record yet show an empty frame.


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
	var title := UI.fit(UI.title("Postcards", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var body := UI.vbox(14)
	col.add_child(UI.scroll(body))
	for p in book.packs():
		var pid := str(p["id"])
		var card := PanelContainer.new()
		card.name = "Postcard%s" % pid.to_pascal_case()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Pal.WHITE
		sb.set_content_margin_all(10)
		sb.set_corner_radius_all(10)
		sb.shadow_color = Pal.SHADOW
		sb.shadow_size = 6
		card.add_theme_stylebox_override("panel", sb)
		body.add_child(card)
		var v := UI.vbox(6)
		card.add_child(v)
		var photo := str(book.best(pid).get("photo", ""))
		var tex: Texture2D = null
		if photo != "" and FileAccess.file_exists(photo):
			var img := Image.load_from_file(photo)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(0, 260)
			v.add_child(tr)
		else:
			var empty := UI.body("No record yet - build a tower in %s!" % str(p["name"]) if book.unlocked(pid) else "Opens at %d cm." % int(p["opens_at"]), 17, Pal.INK_SOFT)
			empty.custom_minimum_size.y = 80
			v.add_child(empty)
		v.add_child(UI.label("%s   ·   %d cm" % [str(p["name"]), book.best_height(pid)], 18, Pal.INK, true))


func on_back() -> bool:
	App.go("home", {})
	return true
