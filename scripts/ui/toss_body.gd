class_name TossBody
extends RigidBody2D
## One thrown object: a rigid body whose collision shape and drawing both
## come from the object's outline (Shapes). While it waits on the throwing
## pad it's frozen and collides with nothing, so it can never nudge the
## tower; once thrown it's on the objects layer for good (T03).

const LAYER_WORLD := 1
const LAYER_OBJECTS := 2

var o: Dictionary
var thrown: bool = false
var dropped: bool = false
var landed_turn: int = -1


func setup(p: Dictionary) -> void:
	o = p
	mass = float(o["mass"])
	var mat := PhysicsMaterial.new()
	mat.friction = float(o["friction"])
	mat.bounce = float(o["bounce"])
	physics_material_override = mat
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	can_sleep = true
	var cs := CollisionShape2D.new()
	match str(o["shape"]):
		"box":
			var r := RectangleShape2D.new()
			r.size = Vector2(float(o["w"]), float(o["h"]))
			cs.shape = r
		"circle":
			var c := CircleShape2D.new()
			c.radius = float(o["r"])
			cs.shape = c
		"capsule":
			var k := CapsuleShape2D.new()
			k.radius = float(o["r"])
			k.height = float(o["h"])
			cs.shape = k
			if bool(o.get("rotated", false)):
				cs.rotation = -PI * 0.5
		_:
			var poly := ConvexPolygonShape2D.new()
			poly.points = Shapes.outline(o)
			cs.shape = poly
	add_child(cs)
	hold()


## On the pad: frozen, colliding with nothing.
func hold() -> void:
	freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0


## Thrown: real physics, on the objects layer, colliding with the world and every object.
func launch(v: Vector2) -> void:
	thrown = true
	collision_layer = LAYER_OBJECTS
	collision_mask = LAYER_WORLD | LAYER_OBJECTS
	freeze = false
	linear_velocity = v
	angular_velocity = 0.0


func _draw() -> void:
	if not o.is_empty():
		ObjectArt.draw(self, o)
