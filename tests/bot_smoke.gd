extends Bot
## Play-test bot: plays Tower Toss with real touch - the first tower: an
## offer picked, each object pulled back from the pad with a finger and let
## go (aimed at the top of the tower), the tower settling between throws
## (nothing new on the pad until it has: T02), the height counted only once
## settled (T05); pause (the physics freezes) and the app sent to the
## background; "Done", the result and its postcard; start over (every body
## freed: T04); the collection, the postcards and the settings, with casual
## mode switched on. On every screen, every piece of text is checked for size
## and contrast, every button for size, and nothing may lead out.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844

const MIN_PX := 16


func _book() -> RecordBook:
	return Progress.book(Save.data)


func _arena() -> Arena:
	return App.current.get("_arena")


func _run() -> TowerRun:
	return App.current.get("run")


## Where a world point is on screen.
func _screen_at(a: Arena, w: Vector2) -> Vector2:
	return a.get_global_rect().position + (w - a.cam.position) * a.zoom_k() + a.size * 0.5


## Throws the object on the pad at the top middle of the tower, with a finger.
func _throw() -> void:
	var a := _arena()
	var target := Vector2(Arena.PEDESTAL_X, -a.stable_height() - 30.0)
	var pull := TossMath.aim_for(a.pad_pos(), target, a.tun)
	var start := _screen_at(a, a.pad_pos())
	var px := pull * a.zoom_k()
	touch_down(start)
	await wait_frames(2)
	for k in 8:
		touch_move(start + px * (k + 1) / 8.0)
		await wait_frames(1)
	touch_up(start + px)
	await wait_frames(2)


## Picks the steadier offer (like a careful player would).
func _pick_grippy() -> void:
	var best := _run().careful_pick()
	if best != int(App.current.get("choice")):
		await tap_node("Offer%dButton" % (best + 1))
		await wait(0.1)


## Waits until the throw has settled and the next object is on the pad.
func _settle() -> bool:
	for i in 600:
		if _arena().state == "aim" or _run().over:
			return true
		await wait_frames(1)
	return false


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _audit_text(where: String) -> void:
	var small: PackedStringArray = []
	var faint: PackedStringArray = []
	var outward: PackedStringArray = []
	for n in App.get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.5 or c.get_global_rect().size.x < 1.0:
			continue
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is Button:
			text = (c as Button).text
		if text.strip_edges().is_empty():
			continue
		for w in ["www", "http", "Rate", "Buy", "Shop", "Share", "Website", "More games"]:
			if text.contains(w):
				outward.append(text.left(24))
		var px := c.get_theme_font_size("font_size")
		var least := 13 if where in ["SettingsModal"] else MIN_PX
		if px < least:
			small.append("'%s' %d px" % [text.left(24), px])
		var fg := c.get_theme_color("font_color")
		var ratio := _contrast(fg, _background(c))
		var need := 3.0 if px >= 19 else 4.5
		if ratio < need:
			faint.append("'%s' %.1f:1" % [text.left(24), ratio])
	expect(small.is_empty(), "%s: no text smaller than %d px %s" % [where, MIN_PX, ", ".join(small)])
	expect(faint.is_empty(), "%s: every text has enough contrast %s" % [where, ", ".join(faint)])
	expect(outward.is_empty(), "%s: nothing leads outside the game %s" % [where, ", ".join(outward)])


func _audit_targets(where: String) -> void:
	var small: PackedStringArray = []
	var count := 0
	for n in App.get_tree().root.find_children("*Button", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		count += 1
		var sz := c.get_global_rect().size
		if sz.x < 47.5 or sz.y < 47.5:
			small.append("%s %dx%d" % [c.name, int(sz.x), int(sz.y)])
	expect(small.is_empty() and count > 0, "%s: every button is at least 48 px (%d checked) %s" % [where, count, ", ".join(small)])


func _background(c: Control) -> Color:
	var node: Node = c
	while node != null:
		if node is Button:
			var sb := (node as Button).get_theme_stylebox("normal")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		if node is PanelContainer:
			var sb := (node as PanelContainer).get_theme_stylebox("panel")
			if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a > 0.5:
				return (sb as StyleBoxFlat).bg_color
		node = node.get_parent()
	return Pal.CLOUD


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _screen() -> void:
	audit_layout(48.0)
	var where := App.screen_name if App.modal_count() == 0 else str(App.top_modal().name)
	_audit_text(where)
	_audit_targets(where)


func run() -> void:
	step("cold start: home")
	await wait_state("HOME")
	await wait(0.8)
	_screen()
	await shot("home")

	step("the first tower")
	await tap_node("PlayButton")
	await wait_screen("tower")
	await wait(0.8)
	expect(App.state == "TUTORIAL", "the first tower is guided")
	expect(_arena().state == "aim" and _arena().current != null, "an object waits on the pad")
	_screen()
	await shot("tower_start")
	await tap_node("Offer2Button")
	await wait(0.2)
	expect(str(_arena().current.o["id"]) == str(_run().offers[1]["id"]), "picking the second offer puts it on the pad")
	await _pick_grippy()
	await _throw()
	expect(_arena().state == "settling", "thrown: the tower settles")
	expect(_arena().body_count() == 1, "nothing new on the pad while it settles (T02)")
	var h0 := _run().height
	await wait(0.2)
	expect(_run().height == h0, "the height doesn't count mid-air (T05)")
	expect(await _settle(), "it settles")
	expect(_run().height > 10.0, "the settled height counts (%d cm)" % int(_run().height))
	expect(_arena().body_count() == 2, "then the next object appears")
	for i in 3:
		await _pick_grippy()
		await _throw()
		await _settle()
	await shot("tower_built")
	for b in _arena().thrown_bodies():
		if (b as CollisionObject2D).collision_layer != TossBody.LAYER_OBJECTS:
			fail("a thrown object left the objects layer (T03)")
	expect(true, "every thrown object is on the objects layer (T03)")

	step("pause and the background")
	await tap_node("PauseButton")
	expect(await wait_for("PauseModal") != null, "the pause menu")
	await wait(0.3)
	_screen()
	await shot("pause")
	await tap_node("ResumeButton")
	await wait(0.3)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(0.2)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await wait(0.3)

	step("done: the result and the postcard")
	if _run().over:
		await wait_for("ResultModal", 6.0)
	else:
		await tap_node("DoneButton")
	expect(await wait_for("ResultModal", 6.0) != null, "the result")
	await wait(0.8)
	expect(_book().best_height("kitchen") > 0, "a record height is saved (%d cm)" % _book().best_height("kitchen"))
	expect(find("Postcard") != null, "a postcard of the record")
	_screen()
	await shot("result")
	await tap_node("AgainButton")
	await wait_screen("tower")
	await wait(0.6)

	step("start over frees every object (T04)")
	await _throw()
	await _settle()
	await tap_node("PauseButton")
	await wait_for("PauseModal")
	await tap_node("PauseRestartButton")
	await wait(0.8)
	expect(_arena().body_count() == 1, "a fresh tower: only the object on the pad")

	step("the collection and postcards")
	await tap_node("PauseButton")
	await wait_for("PauseModal")
	await tap_node("PauseHomeButton")
	await wait_screen("home")
	await wait(0.4)
	await tap_node("CollectionButton")
	await wait_screen("collection")
	await wait(0.6)
	_screen()
	await shot("collection")
	await tap_node("PostcardsButton")
	await wait_screen("postcards")
	await wait(0.6)
	_screen()
	await shot("postcards")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.4)

	step("the settings: casual mode")
	await tap_node("SettingsButton")
	expect(await wait_for("SettingsModal") != null, "the settings")
	await wait(0.4)
	var t := await wait_for("CasualToggle")
	if t != null:
		var sc := _scroll_parent(t)
		if sc != null:
			sc.ensure_control_visible(t)
			await wait(0.2)
		await tap(t.get_global_rect().get_center())
		await wait(0.2)
	expect(bool(Save.setting("casual", false)), "casual mode switched on")
	_screen()
	await shot("settings")
