extends TestCase
## Boots the real main scene headless and walks the whole flow: BOOT -> HOME
## -> PLAY (the first tower, guided: TUTORIAL) -> objects lobbed onto the tower
## (the next one only after each settles) -> "Done" -> the result (the stable
## height saved, a postcard) -> the app closed and reopened (the record is
## kept) -> pause (physics frozen) -> start over (asks first) -> the
## collection -> the postcards -> settings -> reset progress.

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func _modal(n: String) -> bool:
	return await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == n)


func _arena() -> Arena:
	return App.current.get("_arena")


func _lob() -> bool:
	# like a careful player: the grippier of the two offers
	var run: TowerRun = App.current.get("run")
	App.current.call("pick", run.careful_pick())
	await tree.process_frame
	var a := _arena()
	var target := Vector2(Arena.PEDESTAL_X, -a.stable_height() - 30.0)
	if not a.throw_with(TossMath.aim_for(a.pad_pos(), target, a.tun)):
		return false
	return await _wait(func() -> bool: return a.state != "settling", 3000)


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("tower"), "a tower")
	eq(App.state, "TUTORIAL", "the first tower is guided")
	await tree.process_frame
	eq(_arena().state, "aim", "an object waits on the pad")
	# three careful lobs
	var run: TowerRun = App.current.get("run")
	for i in 3:
		ok(await _lob(), "throw %d settles" % (i + 1))
		await tree.process_frame
	gt(run.height, 20.0, "a tower (%d cm)" % int(run.height))
	eq(App.state, "TUTORIAL", "still building")
	# done
	ok(await _press("DoneButton"), "Done")
	ok(await _modal("ResultModal"), "the result")
	eq(App.state, "RESULTS", "RESULTS")
	var bk := Progress.book(Save.data)
	eq(bk.best_height("kitchen"), int(floor(run.height)), "the stable height is the record")
	eq(int(_disk()["tower"]["best"]["kitchen"]["height"]), int(floor(run.height)), "saved")
	ok(bool(Save.data["tutorial_complete"]), "the guide is done")
	# (the postcard photo needs real rendering: the play-through checks it; headless there's nothing to photograph)
	var photo := str(bk.best("kitchen")["photo"])
	ok(photo.begins_with("user://postcards/") or DisplayServer.get_name() == "headless", "a postcard where there's a picture (%s)" % photo)
	ok(await _press("AgainButton"), "build again")
	ok(await _wait(func() -> bool: return App.screen_name == "tower" and not App.transitioning and App.current.get("run") != run), "a fresh tower")
	eq(App.state, "PLAYING", "playing")
	var best := bk.best_height("kitchen")

	# ---- closed and reopened
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened")
	eq(Progress.book(Save.data).best_height("kitchen"), best, "the record is kept")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("tower"), "a tower")
	await tree.process_frame

	# ---- pause freezes the physics (whatever was dealt: the test doesn't rely on it staying on)
	ok(await _lob(), "one throw settles")
	var a := _arena()
	ok(a.throw_with(TossMath.aim_for(a.pad_pos(), Vector2(Arena.PEDESTAL_X, -200), a.tun)), "a high throw")
	for i in 3:
		await tree.physics_frame
	App.pause()
	eq(App.state, "PAUSED", "paused")
	var flying: TossBody = a.current
	var p0 := flying.global_position
	for i in 20:
		await tree.process_frame
	eq(flying.global_position, p0, "mid-air, the physics is frozen")
	App.resume()
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "resumed")
	ok(await _wait(func() -> bool: return a.state != "settling", 3000), "it settles")

	# ---- start over asks first once there's a tower (two throws so far)
	var before := a.body_count()
	App.current.call("restart_tower")
	ok(await _modal("ConfirmModal"), "start over asks first")
	ok(await _press("NoButton"), "keep building")
	await _wait(func() -> bool: return App.modal_count() == 0)
	eq(a.body_count(), before, "nothing changed")

	# ---- the collection and the postcards
	App.current.call("leave_to_home")
	ok(await _on("home"), "home")
	eq(tree.root.find_children("*", "RigidBody2D", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size(), 0, "leaving freed every object")
	ok(await _press("CollectionButton"), "the collection")
	ok(await _on("collection"), "collection")
	ok(await _press("PostcardsButton"), "the postcards")
	ok(await _on("postcards"), "postcards")
	ok(tree.root.find_children("PostcardKitchen", "", true, false).size() == 1, "the kitchen postcard frame")

	# ---- settings
	App.go("home", {})
	ok(await _on("home"), "home")
	ok(await _press("SettingsButton"), "the gear")
	ok(await _modal("SettingsModal"), "the settings")

	# ---- reset progress
	Save.reset_progress()
	var b3 := Progress.book(Save.data)
	eq(b3.top_height(), 0, "no records after a reset")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
