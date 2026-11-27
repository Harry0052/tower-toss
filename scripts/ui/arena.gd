class_name Arena
extends Control
## The tower arena: a physics world of its own (in a SubViewport), with the
## pedestal, the thrown objects (TossBody), a camera that rises with the
## tower (CameraFollow), the throwing pad at the lower left, and the aim arc.
##
## Pull back from the object on the pad and let go to throw it. The drag is
## turned into world units first, so the same flick throws the same way on
## any screen (T01). After a throw the settle judge watches every object; only
## when they've all come to rest (or the window runs out) is the turn reported
## and a new object allowed on the pad (T02). Objects that fall past the
## pedestal to the ground are slips and are removed. clear() frees every body (T04).

signal settled(result: Dictionary)

const PEDESTAL_X := 360.0
## The ground under the pedestal (world y; the pedestal's top is 0).
const GROUND_Y := 120.0

var db: Dictionary
var tun: Dictionary
var bg: Dictionary
var state: String = "idle"     # idle | aim | settling | over
var judge: SettleJudge
var current: TossBody          # the object on the pad / just thrown
var turn: int = 0
var dropped_this_turn: int = 0
var aim_pull: Vector2 = Vector2.ZERO
var aiming: bool = false
var nudge_left: int = 0
var cam_y: float = 0.0
var _framed: bool = false
var _t: float = 0.0
var vp: SubViewport
var world: Node2D
var objects: Node2D
var cam: Camera2D
var backdrop: Backdrop
var overlay: Overlay


## Sky and skyline behind the tower; follows the camera.
class Backdrop extends Node2D:
	var arena: Variant

	func _init(a: Variant) -> void:
		arena = a
		z_index = -10

	func _draw() -> void:
		var a: Arena = arena
		var vh := a.view_h()
		var top := a.cam_y - vh * 0.5 - 20.0
		var w := float(a.tun["world_w"])
		draw_rect(Rect2(-40, top, w + 80, vh + 400), Color(str(a.bg.get("sky", "BFE0EE"))))
		# far and near rooftops, drifting slowly as the camera rises
		for layer in 2:
			var col := Color(str(a.bg.get("far" if layer == 0 else "near", "9FB9CC")))
			var base := 160.0
			var k := 0
			var x := -40.0
			while x < w + 40.0:
				var bw := 50.0 + float((k * 37 + layer * 11) % 4) * 22.0
				var bh := 140.0 + float((k * 53 + layer * 29) % 5) * 60.0 - layer * 60.0
				draw_rect(Rect2(x, base - bh + 40.0 * layer, bw, bh + 400), col)
				if layer == 1:
					for wy in range(int(bh / 40.0)):
						draw_rect(Rect2(x + 10, base - bh + 40.0 + 20 + wy * 40, 10, 14), col.lightened(0.15))
				x += bw + 6.0
				k += 1
		# the pedestal and the ground
		var half := float(a.tun["platform_w"]) * 0.5
		draw_rect(Rect2(-40, 120, w + 80, 600), Color("8FA27F"))
		draw_rect(Rect2(PEDESTAL_X - half, 0, half * 2.0, 40), Pal.STEEL)
		draw_rect(Rect2(PEDESTAL_X - half, 0, half * 2.0, 8), Pal.STEEL_SOFT)
		draw_rect(Rect2(PEDESTAL_X - half * 0.7, 40, half * 1.4, 80), Pal.STEEL_DEEP)
		# height marks every 50 cm on the left of the pedestal
		var h := 50.0
		while h < -a.cam_y + vh:
			var y := -h
			draw_line(Vector2(PEDESTAL_X - half - 30, y), Vector2(PEDESTAL_X - half - 14, y), Draw.alpha(Pal.STEEL_DEEP, 0.5), 2.0)
			if UI.font_bold != null:
				draw_string(UI.font_bold, Vector2(PEDESTAL_X - half - 96, y + 6), "%d cm" % int(h), HORIZONTAL_ALIGNMENT_RIGHT, 60, 16, Draw.alpha(Pal.STEEL_DEEP, 0.7))
			h += 50.0


## The pad, the aim arc, the power meter and the best-height line.
class Overlay extends Node2D:
	var arena: Variant

	func _init(a: Variant) -> void:
		arena = a
		z_index = 10

	func _draw() -> void:
		var a: Arena = arena
		var pad := a.pad_pos()
		if a.state == "aim" or a.state == "idle":
			Draw.ellipse(self, pad + Vector2(0, 54), Vector2(56, 12), Draw.alpha(Pal.STEEL_DEEP, 0.35), 20)
		if a.state == "aim" and a.aiming and a.current != null:
			var v := TossMath.velocity(a.aim_pull, a.tun)
			var pts := TossMath.arc(pad, v, float(a.tun["gravity"]), 1.0, 22)
			for i in pts.size():
				draw_circle(pts[i], 5.0 - i * 0.15, Draw.alpha(Pal.CORAL_DEEP, 0.85 - i * 0.03))
			# the pull-back band and a power meter
			draw_line(pad, pad + a.aim_pull, Draw.alpha(Pal.STEEL_DEEP, 0.6), 4.0, true)
			var pw := TossMath.power(a.aim_pull, a.tun)
			var r := Rect2(pad + Vector2(-50, 70), Vector2(100, 12))
			draw_rect(r, Draw.alpha(Pal.WHITE, 0.8))
			draw_rect(Rect2(r.position, Vector2(100 * pw, 12)), Pal.CORAL if pw > 0.85 else Pal.HONEY)


var holder: SubViewportContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	# the physics world is shown by a viewport container that ignores the mouse; this Control takes the gestures
	holder = SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	vp = SubViewport.new()
	vp.handle_input_locally = false
	vp.physics_object_picking = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	holder.add_child(vp)
	world = Node2D.new()
	world.name = "World"
	vp.add_child(world)
	backdrop = Backdrop.new(self)
	world.add_child(backdrop)
	var ped := StaticBody2D.new()
	ped.name = "Pedestal"
	ped.collision_layer = TossBody.LAYER_WORLD
	ped.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(float(tun["platform_w"]), 40)
	cs.shape = rs
	cs.position = Vector2(PEDESTAL_X, 20)
	ped.add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	ped.physics_material_override = pm
	world.add_child(ped)
	objects = Node2D.new()
	objects.name = "Objects"
	world.add_child(objects)
	overlay = Overlay.new(self)
	world.add_child(overlay)
	cam = Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	resized.connect(_fit)
	call_deferred("_fit")


func setup(p_db: Dictionary, p_bg: Dictionary) -> void:
	db = p_db
	tun = db["tuning"]
	bg = p_bg


## How many screen pixels one world unit is (the view always shows `view_w` units across).
func zoom_k() -> float:
	return size.x / float(tun["view_w"]) if size.x > 0.0 else 1.0


## The view's height in world units.
func view_h() -> float:
	return size.y / zoom_k()


func _fit() -> void:
	if cam == null or tun.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	var z := zoom_k()
	cam.zoom = Vector2(z, z)
	if not _framed:
		_framed = true
		cam_y = cam_target()
	cam.position = Vector2(float(tun["view_x"]), cam_y)


## Where the camera rests before the tower grows: the ground near the bottom of the view.
func rest_y() -> float:
	return 170.0 - view_h() * 0.5


## Where the next object waits: off to the left, a little below the top of the
## tower (so it rises as the tower grows) - never tied to the moving camera.
func pad_pos() -> Vector2:
	return Vector2(96.0, minf(40.0, -stable_height() + 40.0))


## Where the camera wants to be: the ground near the bottom of the view, until
## the tower grows; then the top of the tower a little above the middle.
func cam_target() -> float:
	return minf(rest_y(), -stable_height() + view_h() * 0.1)


func to_world(local: Vector2) -> Vector2:
	return cam.position + (local - size * 0.5) / zoom_k()


# ---- objects -----------------------------------------------------------------------------------------------

## Puts an object on the pad. Only when nothing is in the air or settling (T02).
func spawn(o: Dictionary) -> bool:
	if state == "settling" or state == "over":
		return false
	if current != null and not current.thrown:
		current.queue_free()
	var b := TossBody.new()
	b.name = "Toss%d" % (turn + 1)
	b.setup(o)
	b.position = pad_pos()
	objects.add_child(b)
	current = b
	state = "aim"
	nudge_left = 1
	return true


func thrown_bodies() -> Array:
	return objects.get_children().filter(func(n: Node) -> bool: return n is TossBody and (n as TossBody).thrown and not (n as TossBody).dropped and not n.is_queued_for_deletion())


func body_count() -> int:
	return objects.get_children().filter(func(n: Node) -> bool: return n is RigidBody2D and not n.is_queued_for_deletion()).size()


## Frees every object (restart / leaving: T04).
func clear() -> void:
	for n in objects.get_children():
		objects.remove_child(n)
		n.queue_free()
	current = null
	state = "idle"
	turn = 0
	aiming = false


# ---- aiming and throwing -----------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var w := to_world((event as InputEventMouseButton).position)
		if (event as InputEventMouseButton).pressed:
			if state == "aim" and current != null and w.distance_to(pad_pos()) < Shapes.radius(current.o) + 90.0:
				aiming = true
				aim_pull = Vector2.ZERO
		elif aiming:
			aiming = false
			throw_with(aim_pull)
		accept_event()
	elif event is InputEventMouseMotion and aiming:
		# pull-back in world units: the same flick on any screen (T01)
		var px := (event as InputEventMouseMotion).position - (pad_pos() - cam.position) * zoom_k() - size * 0.5
		aim_pull = TossMath.to_world(px, size.x, float(tun["view_w"]))
		accept_event()


## Throws the object on the pad with this pull-back (world units). Returns false if it's too gentle.
func throw_with(pull: Vector2) -> bool:
	if state != "aim" or current == null:
		return false
	if pull.length() < float(tun["min_drag"]):
		aim_pull = Vector2.ZERO
		return false
	current.launch(TossMath.velocity(pull, tun))
	Audio.play("throw", -6.0)
	current.landed_turn = turn
	turn += 1
	state = "settling"
	judge = SettleJudge.new(tun)
	dropped_this_turn = 0
	aim_pull = Vector2.ZERO
	return true


## Casual mode: one little push of the last throw, left (-1) or right (1).
func nudge(dir: int) -> bool:
	if state != "settling" or nudge_left <= 0 or current == null or not current.thrown:
		return false
	nudge_left -= 1
	current.linear_velocity += Vector2(float(tun["nudge_speed"]) * dir, 0)
	current.sleeping = false
	return true


func _physics_process(delta: float) -> void:
	if tun.is_empty():
		return
	# anything that's fallen past the pedestal is a slip
	var half := float(tun["platform_w"]) * 0.5
	for b in objects.get_children():
		var tb := b as TossBody
		if tb == null or not tb.thrown or tb.dropped:
			continue
		var p := tb.global_position
		# fallen past the pedestal to the ground (or out of the world sideways)
		var off := p.x < -200.0 or p.x > float(tun["world_w"]) + 200.0
		if p.y > GROUND_Y + float(tun["drop_margin"]) or off:
			tb.dropped = true
			dropped_this_turn += 1
			tb.freeze = true
			tb.collision_layer = 0
			tb.collision_mask = 0
			tb.visible = false
			tb.queue_free()
	if state == "settling":
		var speeds: Array = []
		for b in thrown_bodies():
			speeds.append([(b as RigidBody2D).linear_velocity.length(), (b as RigidBody2D).angular_velocity])
		if judge.feed(delta, speeds):
			_report()


func _report() -> void:
	state = "idle"
	var stood: Array = []
	var tops: Array = []
	for b in thrown_bodies():
		var tb: TossBody = b
		stood.append(str(tb.o["id"]))
		tops.append(-Shapes.top(tb.o, tb.global_transform))
	var landed_x := INF
	if current != null and is_instance_valid(current) and not current.dropped:
		landed_x = current.global_position.x - PEDESTAL_X
	var res := {"stood": stood, "tops": tops, "dropped": dropped_this_turn, "thrown": str(current.o["id"]) if current != null and is_instance_valid(current) else "", "landed_x": landed_x, "timed_out": judge.timed_out}
	settled.emit(res)


## The current stable height: top of the highest resting object, measured now.
func stable_height() -> float:
	var h := 0.0
	for b in thrown_bodies():
		h = maxf(h, -Shapes.top((b as TossBody).o, (b as Node2D).global_transform))
	return h


func _process(delta: float) -> void:
	_t += delta
	if tun.is_empty() or cam == null:
		return
	# the camera keeps the top of the tower in view
	var want := cam_target()
	cam_y = want if App.reduced_motion() else lerpf(cam_y, want, minf(1.0, delta * 2.5))
	cam.position = Vector2(float(tun["view_x"]), cam_y)
	if current != null and is_instance_valid(current) and not current.thrown:
		current.position = pad_pos()
	backdrop.queue_redraw()
	overlay.queue_redraw()


## A picture of the arena as it is now (for the postcard).
func capture() -> Image:
	return vp.get_texture().get_image()
