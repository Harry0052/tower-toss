extends Bot
## Captures the store-listing screenshots at full device resolution (portrait).
## Towers are built by careful lobs (the same throw a player makes).
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (Helpers here must not be named _start or _finish: those belong to Bot.)

const SIZE := Vector2i(1290, 2796)


func _book() -> RecordBook:
	return Progress.book(Save.data)


func _arena() -> Arena:
	return App.current.get("_arena")


func _run() -> TowerRun:
	return App.current.get("run")


func _screen_at(a: Arena, w: Vector2) -> Vector2:
	return a.get_global_rect().position + (w - a.cam.position) * a.zoom_k() + a.size * 0.5


## One careful lob onto the top of the tower, then wait for it to settle.
func _lob(pick: int = -1) -> void:
	if _run().over or _arena().state != "aim":
		return
	App.current.call("pick", pick if pick >= 0 else _run().careful_pick())
	await wait_frames(2)
	var a := _arena()
	a.throw_with(TossMath.aim_for(a.pad_pos(), Vector2(Arena.PEDESTAL_X, -a.stable_height() - 30.0), a.tun))
	for i in 600:
		if a.state != "settling":
			break
		await wait_frames(1)
	await wait(0.2)


func _tower(pid: String) -> void:
	App.go("tower", {"pack": pid}, true)
	await wait_screen("tower")
	await wait(0.6)


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_tower_toss", SIZE)
	Save.data["tutorial_complete"] = true
	await _tower("kitchen")
	# aiming: a finger pulled back from the pad (not let go)
	var a := _arena()
	var start := _screen_at(a, a.pad_pos())
	var pull := TossMath.aim_for(a.pad_pos(), Vector2(Arena.PEDESTAL_X, -30.0), a.tun) * a.zoom_k()
	touch_down(start)
	await wait_frames(2)
	for k in 8:
		touch_move(start + pull * (k + 1) / 8.0)
		await wait_frames(1)
	await wait(0.3)
	await shot_hires("02_pull_back_and_toss", SIZE)
	touch_up(start + pull)
	for i in 600:
		if a.state != "settling":
			break
		await wait_frames(1)
	for i in 6:
		await _lob()
	await shot_hires("03_stack_it_high", SIZE)
	# a flying object over the tower
	if a.state == "aim":
		App.current.call("pick", _run().careful_pick())
		await wait_frames(2)
		a.throw_with(TossMath.aim_for(a.pad_pos(), Vector2(Arena.PEDESTAL_X, -a.stable_height() - 30.0), a.tun))
		await wait(0.35)
		await shot_hires("04_will_it_wobble", SIZE)
		for i in 600:
			if a.state != "settling":
				break
			await wait_frames(1)
	if not bool(App.current.get("ended")):
		await wait(0.3)
		App.current.call("finish")
	expect(await wait_for("ResultModal", 8.0) != null, "the result")
	await wait(1.0)
	await shot_hires("05_postcard_records", SIZE)
	# open the toybox and the sunset sky for the next shots
	var b := _book()
	var fake := TowerRun.new(GameData.db(), b.pack("kitchen"), 1)
	fake.height = 230.0
	fake.score = 4000
	b.record("kitchen", fake, 999001, {})
	b.set_background("sunset")
	Save.flush()
	App.go("collection", {})
	await wait_screen("collection")
	await wait(1.0)
	await shot_hires("06_silly_objects", SIZE)
	App.go("postcards", {})
	await wait_screen("postcards")
	await wait(1.0)
	await shot_hires("07_your_best_towers", SIZE)
	await _tower("toybox")
	for i in 5:
		await _lob()
	await shot_hires("08_new_packs_and_skies", SIZE)
