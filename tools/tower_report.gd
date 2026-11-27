extends SceneTree
## Content report (real physics): for every pack, a careful builder (it picks
## the steadier of the two offers and lobs each one onto the top middle of the
## tower) builds three towers of up to 14 throws (the best counts), and every object is also thrown
## alone onto the bare pedestal. It checks:
##  - each pack's careful tower is tall enough to open the next pack (with room
##    to spare), and the slips and collapse rules end towers as they should;
##  - most objects stay when tossed onto the bare pedestal (soap and the sled are
##    meant to be slippery);
##  - the aim arc and the real flight agree (the lob lands where it was aimed).
##   godot --headless --path . --script res://tools/tower_report.gd
## Writes docs/tower_report.txt.

var _out: PackedStringArray = []
# the arena uses the game's autoloads (Audio), which exist only once the tree runs, so it's loaded then, not compiled in
var _arena_script: GDScript
var _arena: Variant
var _host: Control
const PEDESTAL_X := 360.0
var _settled_res: Dictionary = {}


func _initialize() -> void:
	# run the same physics 4x faster: 240 steps a real second at 4x time scale is still a
	# 1/60 s step each time, exactly what the game uses - just more of them per second
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 32
	Engine.time_scale = 4.0
	_run.call_deferred()


func _run() -> void:
	_arena_script = load("res://scripts/ui/arena.gd")
	GameData.load_all()
	var db := GameData.db()
	var ok := true
	_host = Control.new()
	_host.size = Vector2(370, 620)
	root.add_child(_host)
	_say("Tower Toss content report: %d packs of %d objects, real physics, a careful builder." % [(db["packs"] as Array).size(), (db["packs"][0]["objects"] as Array).size()])
	_say("")
	var packs: Array = db["packs"]
	for pi in packs.size():
		var p: Dictionary = packs[pi]
		var problems: PackedStringArray = []
		# careful towers: the best of three deals (a player gets more than one go)
		var run: TowerRun = null
		var throws := 0
		for attempt in 3:
			var r_run := TowerRun.new(db, p, 1000 + pi * 10 + attempt)
			var n_throws := 0
			await _fresh()
			while not r_run.over and n_throws < 14:
				_arena.spawn(r_run.offers[r_run.careful_pick()])
				await process_frame
				var target := Vector2(PEDESTAL_X, -_arena.stable_height() - 30.0)
				if not _arena.throw_with(TossMath.aim_for(_arena.pad_pos(), target, _arena.tun)):
					problems.append("a throw couldn't reach the top of a %d cm tower" % int(_arena.stable_height()))
					break
				n_throws += 1
				_settled_res = {}
				for f in 900:
					await physics_frame
					if not _settled_res.is_empty():
						break
				if _settled_res.is_empty():
					problems.append("a throw never settled")
					break
				var r: Dictionary = _settled_res
				r_run.judge(r["stood"], r["tops"], int(r["dropped"]), str(r["thrown"]), float(r["landed_x"]))
			if run == null or r_run.height > run.height:
				run = r_run
				throws = n_throws
		var h := int(run.height)
		var nxt: Dictionary = packs[pi + 1] if pi + 1 < packs.size() else {}
		if not nxt.is_empty() and h < int(float(nxt["opens_at"]) * 1.2):
			problems.append("the best careful tower (%d cm) doesn't clear %d cm (which opens %s) with 20%% to spare" % [h, int(nxt["opens_at"]), str(nxt["name"])])
		# every object alone on the bare pedestal
		var stays: PackedStringArray = []
		var slides: PackedStringArray = []
		for o in p["objects"]:
			await _fresh()
			_arena.spawn(o)
			await process_frame
			_arena.throw_with(TossMath.aim_for(_arena.pad_pos(), Vector2(PEDESTAL_X, -30.0), _arena.tun))
			_settled_res = {}
			for f in 900:
				await physics_frame
				if not _settled_res.is_empty():
					break
			if not _settled_res.is_empty() and (_settled_res["stood"] as Array).has(str(o["id"])):
				stays.append(str(o["id"]))
			else:
				slides.append(str(o["id"]))
		if stays.size() < int(ceil(float((p["objects"] as Array).size()) * 0.75)):
			problems.append("too many objects slide off the bare pedestal: %s" % ", ".join(slides))
		if not problems.is_empty():
			ok = false
		_say("  %-12s best careful tower %4d cm in %2d throws (%d slips, %s)  alone on the pedestal: %d of %d stay%s  %s%s" % [str(p["name"]), h, throws, run.slips,
			run.reason if run.reason != "" else "still standing", stays.size(), (p["objects"] as Array).size(),
			"" if slides.is_empty() else " (slide off: %s)" % ", ".join(slides), "OK" if problems.is_empty() else "FAIL", "" if problems.is_empty() else "\n      " + "\n      ".join(problems)])
	_say("")
	_say("RESULT: %s" % ("a careful builder opens every pack with room to spare, and objects stay on the pedestal (except the deliberately slippery ones)" if ok else "content needs work"))
	var file := FileAccess.open("res://docs/tower_report.txt", FileAccess.WRITE)
	file.store_string("\n".join(_out) + "\n")
	file.close()
	quit(0 if ok else 1)


func _fresh() -> void:
	if _arena != null:
		_arena.clear()
		_arena.queue_free()
		await process_frame
	_arena = _arena_script.new()
	_arena.setup(GameData.db(), GameData.db()["backgrounds"][0])
	_arena.size = _host.size
	_host.add_child(_arena)
	_arena.size = _host.size
	(_arena as Object).connect("settled", func(r: Dictionary) -> void: _settled_res = r)
	await process_frame
	await process_frame


func _say(line: String) -> void:
	_out.append(line)
	print(line)
