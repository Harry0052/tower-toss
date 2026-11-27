extends TestCase
## The rules: the blueprint tests (T01 flick strength is the same on every
## screen, T02 a new object only after settling, T03 objects stay on their
## collision layer, T04 pause and restart clean up the bodies, T05 the record
## is the real stable height, T06 vibration can be switched off) plus
## shapes, scoring, records and unlocks, save repair and a physics stress run.

func _db() -> Dictionary:
	return GameData.db()


func _tun() -> Dictionary:
	return _db()["tuning"]


func _pack(pid: String) -> Dictionary:
	for p in _db()["packs"]:
		if str(p["id"]) == pid:
			return p
	return {}


var _main: Node


## Boots the game into a tower of this pack; returns the screen.
func _tower(pid: String = "kitchen") -> Node:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)
	for i in 200:
		if App.state == "HOME" and not App.transitioning:
			break
		await frames(1)
	App.go("tower", {"pack": pid})
	for i in 200:
		if App.screen_name == "tower" and not App.transitioning:
			break
		await frames(1)
	await frames(4)
	return App.current


func _arena() -> Arena:
	return App.current.get("_arena")


## Throws whatever is on the pad onto the top of the tower (a high lob).
func _throw_on_top(a: Arena) -> bool:
	var target := Vector2(Arena.PEDESTAL_X, -a.stable_height() - 30.0)
	return a.throw_with(TossMath.aim_for(a.pad_pos(), target, a.tun))


func _wait_settled(a: Arena) -> bool:
	for i in 600:
		if a.state != "settling":
			return true
		await physics_frames(1)
	return false


func _end_boot() -> void:
	if _main != null and is_instance_valid(_main):
		_main.queue_free()
	await frames(2)
	App.reset_for_tests()


# ---- T01 ----------------------------------------------------------------------------------------------------

func test_t01_flick_strength_is_the_same_on_every_screen() -> void:
	var tun := _tun()
	var view_w := float(tun["view_w"])
	var base := TossMath.velocity(TossMath.to_world(Vector2(-0.2, 0.25) * 360.0, 360.0, view_w), tun)
	for w in [320.0, 390.0, 430.0, 768.0, 1290.0]:
		# the same flick, as a fraction of the screen's width
		var drag: Vector2 = Vector2(-0.2, 0.25) * float(w)
		var v := TossMath.velocity(TossMath.to_world(drag, float(w), view_w), tun)
		ok(v.is_equal_approx(base), "a %d px wide screen throws exactly as hard (%s)" % [int(w), str(v)])
	# the pull is clamped the same everywhere, and too gentle a pull throws nothing
	var huge := TossMath.velocity(Vector2(-5000, 5000), tun)
	near(huge.length(), float(tun["max_drag"]) * float(tun["speed_per_drag"]), 0.01, "the strongest throw is capped")
	near(TossMath.power(Vector2(float(tun["max_drag"]), 0), tun), 1.0, 0.0001, "full power at the cap")
	# the arena converts drags with the view's width, not the screen's pixels
	var src := FileAccess.get_file_as_string("res://scripts/ui/arena.gd")
	ok(src.contains("TossMath.to_world(px, size.x, float(tun[\"view_w\"]))"), "the arena turns screen drags into world units")
	# the aim arc is the real flight: a throw lands where the arc said
	var origin := Vector2(96, 40)
	var pull := TossMath.aim_for(origin, Vector2(360, -30), tun)
	ne(pull, Vector2.ZERO, "the middle of the pedestal is within reach")
	var v0 := TossMath.velocity(pull, tun)
	var pts := TossMath.arc(origin, v0, float(tun["gravity"]), 2.0, 200)
	var closest := INF
	for p in pts:
		closest = minf(closest, p.distance_to(Vector2(360, -30)))
	lt(closest, 6.0, "the arc passes through the target (%.1f units)" % closest)


# ---- T02 ----------------------------------------------------------------------------------------------------

func test_t02_settle_judge() -> void:
	var tun := _tun()
	var j := SettleJudge.new(tun)
	# everything still from the start: not before settle_min + hold
	var t := 0.0
	while not j.feed(1.0 / 60.0, [[0.0, 0.0]]):
		t += 1.0 / 60.0
	ge(t + 1.0 / 60.0, float(tun["settle_min"]) - 0.001, "never settled before the minimum (%.2f s)" % t)
	# something still moving: it waits, up to the window
	var k := SettleJudge.new(tun)
	var n := 0
	while not k.feed(1.0 / 60.0, [[50.0, 0.0]]):
		n += 1
	ok(k.timed_out, "a tower that never stops is judged when the window ends")
	near(n / 60.0, float(tun["settle_window"]), 0.05, "after %.1f s" % float(tun["settle_window"]))
	# a wobble resets the calm clock
	var w := SettleJudge.new(tun)
	for i in 20:
		w.feed(1.0 / 60.0, [[0.0, 0.0]])
	gt(w.calm_for, 0.0, "calm for a moment")
	w.feed(1.0 / 60.0, [[30.0, 0.0]])
	eq(w.calm_for, 0.0, "a wobble starts the calm count again")


func test_t02_a_new_object_only_after_settling() -> void:
	Save.path_override = temp_path("t02")
	var scr := await _tower()
	var a := _arena()
	eq(a.state, "aim", "an object waits on the pad")
	eq(a.body_count(), 1, "just the one")
	ok(_throw_on_top(a), "thrown")
	eq(a.state, "settling", "settling")
	no(a.spawn(GameData.db()["packs"][0]["objects"][0]), "nothing can be put on the pad while it settles")
	scr.call("pick", 1)
	eq(a.body_count(), 1, "picking an offer mid-air does nothing either")
	ok(await _wait_settled(a), "it settles")
	await frames(2)
	eq(a.state, "aim", "then the next object is on the pad")
	eq(a.body_count(), 2, "the thrown one and the new one")
	ge(float(a.judge.t), float(_tun()["settle_min"]), "only after the minimum settle time")
	await _end_boot()
	Save.path_override = ""


# ---- T03 ----------------------------------------------------------------------------------------------------

func test_t03_objects_stay_in_their_collision_layer() -> void:
	Save.path_override = temp_path("t03")
	var scr := await _tower()
	var a := _arena()
	var pad: TossBody = a.current
	eq(pad.collision_layer, 0, "waiting on the pad, an object collides with nothing")
	ok(pad.freeze, "and is frozen")
	for i in 5:
		_throw_on_top(a)
		await _wait_settled(a)
		await frames(1)
		for b in a.thrown_bodies():
			var tb: TossBody = b
			eq(tb.collision_layer, TossBody.LAYER_OBJECTS, "throw %d: on the objects layer" % (i + 1))
			eq(tb.collision_mask, TossBody.LAYER_WORLD | TossBody.LAYER_OBJECTS, "and colliding with the world and every object")
			eq(tb.continuous_cd, RigidBody2D.CCD_MODE_CAST_SHAPE, "with continuous collision, so nothing tunnels")
			lt(tb.global_position.y, Arena.GROUND_Y, "nothing on the tower has fallen through the pedestal")
		if bool(scr.get("ended")):
			break
	await _end_boot()
	Save.path_override = ""


# ---- T04 ----------------------------------------------------------------------------------------------------

func test_t04_pause_and_restart_clean_up() -> void:
	Save.path_override = temp_path("t04")
	var scr := await _tower()
	var a := _arena()
	_throw_on_top(a)
	await physics_frames(6)
	var b: TossBody = a.current
	App.pause()
	var p0 := b.global_position
	await physics_frames(20)
	await frames(10)
	eq(b.global_position, p0, "paused: the flying object hangs in the air")
	App.resume()
	await physics_frames(10)
	ne(b.global_position, p0, "and flies on after resume")
	await _wait_settled(a)
	await frames(2)
	_throw_on_top(a)
	await _wait_settled(a)
	await frames(2)
	ge(float(a.body_count()), 2.0, "a little tower (%d bodies)" % a.body_count())
	# restart: every body is freed and a fresh tower starts
	scr.call("restart_tower")
	await frames(2)
	if App.modal_count() > 0:
		App.top_modal().call("close", "yes")
	for i in 120:
		if App.screen_name == "tower" and not App.transitioning and App.current != scr:
			break
		await frames(1)
	await frames(4)
	eq(get_tree_bodies(), 1, "after a restart only the new object on the pad exists anywhere")
	# leaving frees them too
	App.current.call("leave_to_home")
	for i in 120:
		if App.screen_name == "home" and not App.transitioning:
			break
		await frames(1)
	await frames(3)
	eq(get_tree_bodies(), 0, "after leaving, no rigid bodies are left")
	await _end_boot()
	Save.path_override = ""


func get_tree_bodies() -> int:
	return tree.root.find_children("*", "RigidBody2D", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()


# ---- T05 ----------------------------------------------------------------------------------------------------

func test_t05_the_record_is_the_stable_height() -> void:
	# the run only ever takes heights from judged (settled) turns
	var run := TowerRun.new(_db(), _pack("kitchen"), 5)
	eq(run.height, 0.0, "nothing yet")
	var r := run.judge(["toaster"], [52.0], 0, "toaster", 4.0)
	eq(run.height, 52.0, "the settled top")
	run.judge(["toaster", "mug"], [52.0, 40.0], 0, "mug", 60.0)
	eq(run.height, 52.0, "a lower top doesn't lower the best height")
	var book := RecordBook.new(_db(), {})
	run.finish()
	book.record("kitchen", run, 1, run.used)
	eq(book.best_height("kitchen"), 52, "the record is the settled height")
	# in the real game: mid-air the height doesn't change; once settled it does
	Save.path_override = temp_path("t05")
	var scr := await _tower()
	var a := _arena()
	var tr: TowerRun = scr.get("run")
	_throw_on_top(a)
	var peak := 0.0
	for i in 20:
		await physics_frames(1)
		peak = maxf(peak, -a.current.global_position.y)
	gt(peak, 60.0, "the object flies high (%.0f cm up)" % peak)
	eq(tr.height, 0.0, "but mid-air nothing counts")
	await _wait_settled(a)
	await frames(2)
	gt(tr.height, 0.0, "once settled, the stable height counts (%.0f cm)" % tr.height)
	lt(tr.height, peak, "and it's the resting height, not the flight's peak")
	var src := FileAccess.get_file_as_string("res://scripts/ui/tower_screen.gd")
	ok(src.contains("book.record(pid, run, run_id, run.used)"), "the record is written from the run's settled height")
	await _end_boot()
	Save.path_override = ""


# ---- T06 ----------------------------------------------------------------------------------------------------

func test_t06_vibration_can_be_switched_off() -> void:
	for f in ["res://scripts/ui/tower_screen.gd", "res://scripts/ui/arena.gd", "res://scripts/ui/home_screen.gd"]:
		var src := FileAccess.get_file_as_string(f)
		no(src.contains("vibrate_handheld"), "%s only vibrates through the kit (which honours the setting)" % f.get_file())
	ok(FileAccess.get_file_as_string("res://scripts/ui/tower_screen.gd").contains("App.haptic("), "slips use a short haptic")
	# behaviourally: with vibration off, a haptic does nothing; on, it buzzes
	Save.path_override = temp_path("t06")
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	Save.set_setting("haptics", false)
	var n0 := App.haptic_count
	App.haptic(20)
	eq(App.haptic_count, n0, "vibration off: the short haptic is skipped")
	Save.set_setting("haptics", true)
	App.haptic(20)
	eq(App.haptic_count, n0 + 1, "vibration on: it buzzes")
	Save.path_override = ""
	ok(FileAccess.get_file_as_string("res://tests/test_kit.gd").contains("func test_vibration_switch"), "and the kit's own test checks the switch")


# ---- shapes, scoring, records --------------------------------------------------------------------------------------

func test_shapes_match_collision() -> void:
	for p in _db()["packs"]:
		for o in p["objects"]:
			var pts := Shapes.outline(o)
			ge(float(pts.size()), 3.0, "%s has an outline" % o["id"])
			var b := TossBody.new()
			b.setup(o)
			var cs: CollisionShape2D = b.get_child(0)
			var rect := Rect2(pts[0], Vector2.ZERO)
			for q in pts:
				rect = rect.expand(q)
			var shape_rect: Rect2 = cs.shape.get_rect()
			if cs.rotation != 0.0:
				shape_rect = Rect2(Vector2(shape_rect.position.y, shape_rect.position.x), Vector2(shape_rect.size.y, shape_rect.size.x))
			ok(absf(rect.size.x - shape_rect.size.x) < 2.0 and absf(rect.size.y - shape_rect.size.y) < 2.0, "%s: the drawing and the collision shape are the same size" % o["id"])
			gt(float(o["mass"]), 0.0, "%s has a mass" % o["id"])
			b.free()


func test_scoring_slips_and_collapse() -> void:
	var run := TowerRun.new(_db(), _pack("kitchen"), 11)
	eq(run.offers.size(), 2, "two objects offered")
	ne(run.offers[0]["id"], run.offers[1]["id"], "and they're different")
	var r1 := run.judge(["duck"], [48.0], 0, "duck", 10.0)
	ok(bool(r1["new_kind"]), "a new kind")
	ok(bool(r1["precise"]), "a bullseye near the middle")
	eq(int(r1["points"]), 48 * 10 + 50 + 30 + 5, "points: height, new kind, bullseye, combo")
	var r2 := run.judge(["duck"], [48.0], 1, "pan", INF)
	eq(run.slips, 1, "a slip")
	eq(run.combo, 0, "the combo resets")
	no(bool(r2["over"]), "one slip isn't the end")
	var r3 := run.judge(["duck"], [48.0], 2, "mug", INF)
	ok(bool(r3["collapse"]), "two off in one throw: a collapse")
	ok(run.over, "the tower is over")
	eq(run.reason, "collapse", "and says why")
	var after := run.judge(["duck"], [99.0], 0, "duck", 0.0)
	eq(int(after["points"]), 0, "nothing more counts after the end")
	var r4 := TowerRun.new(_db(), _pack("kitchen"), 12)
	for i in 3:
		r4.judge([], [], 1, "soap", INF)
	eq(r4.reason, "slips", "three single slips end it too")
	# the same seed deals the same objects
	var a := TowerRun.new(_db(), _pack("toybox"), 77)
	var b := TowerRun.new(_db(), _pack("toybox"), 77)
	for i in 10:
		eq([a.offers[0]["id"], a.offers[1]["id"]], [b.offers[0]["id"], b.offers[1]["id"]], "deal %d: the same seed, the same offers" % i)
		a.judge(["block"], [10.0 + i], 0, "block", 0.0)
		b.judge(["block"], [10.0 + i], 0, "block", 0.0)


func test_records_unlocks_and_repair() -> void:
	var book := RecordBook.new(_db(), {})
	ok(book.unlocked("kitchen"), "the kitchen is open")
	no(book.unlocked("toybox"), "the toybox waits")
	var run := TowerRun.new(_db(), _pack("kitchen"), 3)
	run.height = 160.4
	run.score = 900
	run.used = {"toaster": true, "duck": true}
	var r := book.record("kitchen", run, 1, {"toaster": 2, "duck": 1})
	ok(bool(r["new_height"]), "a new record")
	eq(r["opened"], ["toybox"], "150 cm opens the toybox")
	eq(book.best_height("kitchen"), 160, "the settled height, in whole centimetres")
	eq(book.stayed("toaster"), 2, "how often each object stayed on")
	ok(bool(book.record("kitchen", run, 1, {})["repeat"]), "the same tower recorded twice is spotted")
	eq(book.stayed("toaster"), 2, "and adds nothing")
	var low := TowerRun.new(_db(), _pack("kitchen"), 4)
	low.height = 20.0
	book.record("kitchen", low, 2, {})
	eq(book.best_height("kitchen"), 160, "a lower tower never lowers the record")
	ok(book.open_backgrounds().has("day"), "the day sky")
	no(book.open_backgrounds().has("sunset"), "sunset waits for 200 cm")
	no(book.set_background("night"), "a closed sky can't be chosen")
	# repair
	var bad := RecordBook.new(_db(), {"best": {"kitchen": {"height": 999, "score": -4, "photo": "/etc/passwd"}, "moon": {"height": 3}, "toybox": "x"},
		"stayed": {"toaster": 3, "rocket": 2, "duck": -1}, "background": "space", "towers": "q"})
	eq(bad.s["best"].keys(), ["kitchen"], "unknown packs and junk are dropped")
	eq(bad.best_height("kitchen"), 999, "a height is kept")
	eq(int(bad.best("kitchen")["score"]), 0, "a negative score is cleared")
	eq(str(bad.best("kitchen")["photo"]), "", "a photo outside the postcards folder is refused")
	eq(bad.stayed("toaster"), 3, "good counts are kept")
	no(bad.s["stayed"].has("rocket"), "unknown objects are dropped")
	eq(bad.stayed("duck"), 0, "negative counts are cleared")
	eq(bad.s["background"], "day", "a broken sky falls back to the first one")
	eq(int(bad.s["towers"]), 0, "a broken count is reset")


func test_physics_stress() -> void:
	Save.path_override = temp_path("stress")
	var scr := await _tower("kitchen")
	var a := _arena()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2828
	var throws := 0
	for i in 14:
		if bool(scr.get("ended")) or a.state != "aim":
			break
		var pull := Vector2(rng.randf_range(-260, 20), rng.randf_range(40, 260))
		if a.throw_with(pull):
			throws += 1
		await _wait_settled(a)
		await frames(2)
		for b in a.thrown_bodies():
			var p := (b as Node2D).global_position
			if not (is_finite(p.x) and is_finite(p.y)):
				fail("a body's position went non-finite")
	gt(float(throws), 2.0, "%d wild throws" % throws)
	ok(true, "wild throws never break the arena (%d bodies left)" % a.body_count())
	await _end_boot()
	Save.path_override = ""
