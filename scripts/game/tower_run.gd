class_name TowerRun
extends RefCounted
## One tower (StackHeight + scoring). Each turn it offers two objects from the
## pack (seeded, so a run can be replayed - no hidden forces anywhere); you pick
## one and throw it. When the throw has settled, the arena reports what's left
## standing and judge() scores the turn:
##  - the stable height is the top of the highest object resting on the tower
##    (measured only after settling: T05);
##  - points for every new centimetre, a bonus the first time each kind of
##    object stays on, and a bonus for a precise landing near the middle;
##  - objects that slid off are slips: two in one turn is a collapse, and
##    `slips` in all ends the tower.

var db: Dictionary
var tun: Dictionary
var pack: Dictionary
var rng := RandomNumberGenerator.new()
var run_seed: int
var offers: Array = []        # two object dicts
var turn: int = 0
var height: float = 0.0       # best stable height so far (cm)
var score: int = 0
var slips: int = 0
var combo: int = 0
var used: Dictionary = {}     # object id -> true (stayed on at least once)
var over: bool = false
var reason: String = ""
var events: Array[Dictionary] = []


func _init(p_db: Dictionary, p_pack: Dictionary, p_seed: int) -> void:
	db = p_db
	tun = db["tuning"]
	pack = p_pack
	run_seed = p_seed
	rng.seed = p_seed
	deal()


func objects() -> Array:
	return pack["objects"]


func object(oid: String) -> Dictionary:
	for o in objects():
		if str(o["id"]) == oid:
			return o
	return {}


## How easy an object is to stack: grippy, flat-sided and not bouncy is good;
## round things roll and slippery things slide.
static func steadiness(o: Dictionary) -> float:
	var v := float(o["friction"]) - float(o["bounce"]) * 1.5
	match str(o["shape"]):
		"circle":
			v -= 0.8
		"capsule":
			v -= 0.3
	return v


## Which of the two offers a careful builder would pick (used by the bots, tests and report).
func careful_pick() -> int:
	return 0 if offers.size() < 2 or steadiness(offers[0]) >= steadiness(offers[1]) else 1


## Two different objects to choose from.
func deal() -> void:
	var all := objects()
	var a := rng.randi_range(0, all.size() - 1)
	var b := rng.randi_range(0, all.size() - 2)
	if b >= a:
		b += 1
	offers = [all[a], all[b]]


## Judges a settled turn. `stood` = ids of the objects resting on the tower,
## `tops` = their top heights (cm above the platform), `dropped` = how many slid
## off this turn, `thrown` = the id thrown, `landed_x` = its distance from the
## tower's middle (or INF if it didn't stay). Returns what happened.
func judge(stood: Array, tops: Array, dropped: int, thrown: String, landed_x: float) -> Dictionary:
	var out := {"height": 0.0, "gain": 0.0, "points": 0, "new_kind": false, "precise": false, "dropped": dropped, "collapse": false, "over": false}
	if over:
		return out
	turn += 1
	var h := 0.0
	for x in tops:
		h = maxf(h, float(x))
	out["height"] = h
	var gain := maxf(0.0, h - height)
	out["gain"] = gain
	var pts := int(round(gain)) * 10
	if stood.has(thrown):
		if not used.has(thrown):
			used[thrown] = true
			out["new_kind"] = true
			pts += 50
		if absf(landed_x) <= float(tun["precise_x"]):
			out["precise"] = true
			pts += 30
		combo += 1
		pts += mini(combo, 10) * 5
	else:
		combo = 0
	slips += dropped
	if dropped >= int(tun["collapse_drops"]):
		out["collapse"] = true
		over = true
		reason = "collapse"
	elif slips >= int(tun["slips"]):
		over = true
		reason = "slips"
	height = maxf(height, h)
	score += pts
	out["points"] = pts
	out["over"] = over
	events.append({"type": "turn", "points": pts})
	if not over:
		deal()
	return out


## Ends the tower by choice (the "That's my tower" button).
func finish() -> void:
	if not over:
		over = true
		reason = "finished"
