class_name Shapes
extends RefCounted
## An object's outline (ThrowableObject): its points in its own space, used
## to draw it, to build its collision shape, and to measure how high it
## reaches - so what you see, what collides and what counts are the same.


## The outline points of an object (centred on its middle, y down).
static func outline(o: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match str(o["shape"]):
		"box":
			var w := float(o["w"]) * 0.5
			var h := float(o["h"]) * 0.5
			pts = PackedVector2Array([Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)])
		"circle":
			var r := float(o["r"])
			for i in 20:
				var a := TAU * i / 20.0
				pts.append(Vector2(cos(a), sin(a)) * r)
		"capsule":
			var r := float(o["r"])
			var half := float(o["h"]) * 0.5 - r
			for i in 11:
				var a := PI + PI * i / 10.0
				pts.append(Vector2(cos(a) * r, -half + sin(a) * r))
			for i in 11:
				var a := PI * i / 10.0
				pts.append(Vector2(cos(a) * r, half + sin(a) * r))
			if bool(o.get("rotated", false)):
				for i in pts.size():
					pts[i] = Vector2(pts[i].y, -pts[i].x)
		"poly":
			for p in o["points"]:
				pts.append(Vector2(float(p[0]), float(p[1])))
	return pts


## The highest point (smallest y) of an object placed with this transform.
static func top(o: Dictionary, xf: Transform2D) -> float:
	var best := INF
	for p in outline(o):
		best = minf(best, (xf * p).y)
	return best


## The lowest point (largest y).
static func bottom(o: Dictionary, xf: Transform2D) -> float:
	var best := -INF
	for p in outline(o):
		best = maxf(best, (xf * p).y)
	return best


## Roughly how wide it is (for placing on the pad).
static func radius(o: Dictionary) -> float:
	var r := 0.0
	for p in outline(o):
		r = maxf(r, p.length())
	return r
