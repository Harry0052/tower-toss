class_name TossMath
extends RefCounted
## The throw (ImpulseLauncher + AimArc), in world units so it feels the same
## on every screen (T01): a drag on screen is first turned into world units
## (screen pixels / the view's pixels-per-unit), clamped to `max_drag`, then
## the launch velocity is the pull-back times `speed_per_drag`. The aim arc is
## the same ballistic path the physics will fly (no hidden forces).


## Screen pixels to world units, for a view showing `world_w` units across `view_px_w` pixels.
static func to_world(drag_px: Vector2, view_px_w: float, world_w: float) -> Vector2:
	return drag_px * (world_w / maxf(1.0, view_px_w))


## The launch velocity for a pull-back of `pull` world units (the object flies the opposite way).
static func velocity(pull: Vector2, tun: Dictionary) -> Vector2:
	var p := pull
	var maxd := float(tun["max_drag"])
	if p.length() > maxd:
		p = p.normalized() * maxd
	return -p * float(tun["speed_per_drag"])


## How hard the throw is, 0..1 (for the power meter).
static func power(pull: Vector2, tun: Dictionary) -> float:
	return clampf(pull.length() / float(tun["max_drag"]), 0.0, 1.0)


## Points along the flight for the first `secs` seconds.
static func arc(origin: Vector2, v: Vector2, gravity: float, secs: float = 1.2, steps: int = 18) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps + 1:
		var t := secs * i / float(steps)
		out.append(origin + v * t + Vector2(0, 0.5 * gravity * t * t))
	return out


## The pull-back that lands a throw from `origin` on `target` (world units), at
## the steepest of a few launch angles that's within reach (a high lob lands
## softly); or ZERO if none is.
static func aim_for(origin: Vector2, target: Vector2, tun: Dictionary) -> Vector2:
	var g := float(tun["gravity"])
	var dx := target.x - origin.x
	var dy := origin.y - target.y      # positive when the target is higher
	var vmax := float(tun["max_drag"]) * float(tun["speed_per_drag"])
	for deg in [72.0, 66.0, 60.0, 54.0, 48.0, 42.0]:
		var a := deg_to_rad(deg)
		var c := cos(a)
		var denom := 2.0 * c * c * (absf(dx) * tan(a) - dy)
		if denom <= 0.0:
			continue
		var v := sqrt(g * dx * dx / denom)
		if v <= vmax:
			var vel := Vector2(v * c * signf(dx if dx != 0.0 else 1.0), -v * sin(a))
			return -vel / float(tun["speed_per_drag"])
	return Vector2.ZERO
