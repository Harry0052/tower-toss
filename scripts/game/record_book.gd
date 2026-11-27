class_name RecordBook
extends RefCounted
## The player's records (RecordSave): for each pack the best stable height and
## best score (and the postcard photo of the best tower), how many of each
## object have stayed on a tower, and the backgrounds and packs opened by
## height. A record only ever goes up, and it's only the stable height that
## counts (T05). Recording the same tower twice changes nothing. `s` is the
## "tower" dictionary in the save, edited in place.

var db: Dictionary
var s: Dictionary


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	s = state
	repair()


func packs() -> Array:
	return db["packs"]


func pack(pid: String) -> Dictionary:
	for p in packs():
		if str(p["id"]) == pid:
			return p
	return {}


func index_of(pid: String) -> int:
	for i in packs().size():
		if str(packs()[i]["id"]) == pid:
			return i
	return -1


func best(pid: String) -> Dictionary:
	return s["best"].get(pid, {})


func best_height(pid: String) -> int:
	return int(best(pid).get("height", 0))


func top_height() -> int:
	var m := 0
	for p in packs():
		m = maxi(m, best_height(str(p["id"])))
	return m


## A pack opens when the one before reaches its `opens_at` height.
func unlocked(pid: String) -> bool:
	var i := index_of(pid)
	return i == 0 or (i > 0 and best_height(str(packs()[i - 1]["id"])) >= int(packs()[i]["opens_at"]))


func backgrounds() -> Array:
	return db["backgrounds"]


func open_backgrounds() -> Array:
	return backgrounds().filter(func(b: Dictionary) -> bool: return top_height() >= int(b["opens_at"])).map(func(b: Dictionary) -> String: return str(b["id"]))


func background() -> Dictionary:
	for b in backgrounds():
		if str(b["id"]) == str(s["background"]):
			return b
	return backgrounds()[0]


func set_background(bid: String) -> bool:
	if not open_backgrounds().has(bid):
		return false
	s["background"] = bid
	return true


func stayed(oid: String) -> int:
	return int(s["stayed"].get(oid, 0))


## Records a finished tower. Returns {"new_height", "new_score", "opened" (packs), "backgrounds"}.
func record(pid: String, run: TowerRun, run_id: int, kinds: Dictionary) -> Dictionary:
	var out := {"new_height": false, "new_score": false, "opened": [], "backgrounds": [], "repeat": false}
	if int(s["last_run"]) == run_id:
		out["repeat"] = true
		return out
	s["last_run"] = run_id
	var packs_before := packs().filter(func(p: Dictionary) -> bool: return unlocked(str(p["id"]))).map(func(p: Dictionary) -> String: return str(p["id"]))
	var bg_before := open_backgrounds()
	var b := best(pid)
	var h := int(floor(run.height))
	if h > int(b.get("height", 0)):
		out["new_height"] = true
	if run.score > int(b.get("score", 0)):
		out["new_score"] = true
	s["best"][pid] = {"height": maxi(h, int(b.get("height", 0))), "score": maxi(run.score, int(b.get("score", 0))), "photo": str(b.get("photo", ""))}
	for oid in kinds:
		s["stayed"][oid] = stayed(str(oid)) + int(kinds[oid])
	s["towers"] = int(s["towers"]) + 1
	for p in packs():
		if unlocked(str(p["id"])) and not packs_before.has(str(p["id"])):
			(out["opened"] as Array).append(str(p["id"]))
	for bid in open_backgrounds():
		if not bg_before.has(bid):
			(out["backgrounds"] as Array).append(bid)
	return out


## Remembers the postcard photo of a pack's best tower.
func set_photo(pid: String, path: String) -> void:
	if not (s["best"] as Dictionary).has(pid):
		return
	s["best"][pid]["photo"] = path


func repair() -> void:
	for key in ["best", "stayed"]:
		if typeof(s.get(key)) != TYPE_DICTIONARY:
			s[key] = {}
	for pid in (s["best"] as Dictionary).keys():
		var e: Variant = s["best"][pid]
		if pack(str(pid)).is_empty() or typeof(e) != TYPE_DICTIONARY:
			s["best"].erase(pid)
			continue
		var h := _num(e.get("height"))
		var sc := _num(e.get("score"))
		var photo := str(e.get("photo", "")) if typeof(e.get("photo")) == TYPE_STRING and str(e.get("photo", "")).begins_with("user://postcards/") else ""
		(e as Dictionary).clear()
		e["height"] = h
		e["score"] = sc
		e["photo"] = photo
	var kinds := {}
	for p in packs():
		for o in p["objects"]:
			kinds[str(o["id"])] = true
	for oid in (s["stayed"] as Dictionary).keys():
		if not kinds.has(str(oid)):
			s["stayed"].erase(oid)
		else:
			s["stayed"][oid] = _num(s["stayed"][oid])
	for key in ["towers", "last_run"]:
		s[key] = _num(s.get(key))
	if typeof(s.get("background")) != TYPE_STRING or not open_backgrounds().has(str(s["background"])):
		s["background"] = str(backgrounds()[0]["id"])


static func _num(v: Variant) -> int:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) and float(v) >= 0.0:
		return int(v)
	return 0
