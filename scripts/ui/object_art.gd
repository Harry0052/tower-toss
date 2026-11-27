class_name ObjectArt
extends RefCounted
## Chunky toy drawings of every object, built on its outline (the same
## outline the physics uses), with a few details each so they read at a glance.


## The largest font size (up to `want`, down to 12) at which `text` fits in `width`.
static func fit_size(font: Font, text: String, width: float, want: int) -> int:
	var fs := want
	while fs > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


## The area the drawing covers, decorations included (the pan's handle sticks out).
static func extent(o: Dictionary) -> Rect2:
	var pts := Shapes.outline(o)
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	if str(o.get("id", "")) == "pan":
		r = r.expand(Vector2(92, 0))
	return r


static func draw(ci: CanvasItem, o: Dictionary, at: Vector2 = Vector2.ZERO, scale: float = 1.0, rot: float = 0.0) -> void:
	ci.draw_set_transform(at, rot, Vector2(scale, scale))
	var pts := Shapes.outline(o)
	var col := Color(str(o.get("color", "C8CED6")))
	var edge := col.darkened(0.35)
	ci.draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, edge, 2.5 / maxf(scale, 0.1), true)
	var id := str(o["id"])
	match id:
		"toaster":
			ci.draw_rect(Rect2(-22, -26, 16, 6), Color("4B5C71"))
			ci.draw_rect(Rect2(6, -26, 16, 6), Color("4B5C71"))
			ci.draw_rect(Rect2(28, -4, 8, 10), Color("E97C68"))
		"mug":
			Draw.arc(ci, Vector2(24, 0), 12.0, -PI * 0.5, PI * 0.5, edge, 5.0)
			ci.draw_rect(Rect2(-16, -10, 32, 12), Color(1, 1, 1, 0.5))
		"cheese":
			ci.draw_circle(Vector2(10, 8), 5.0, col.darkened(0.15))
			ci.draw_circle(Vector2(24, -4), 4.0, col.darkened(0.15))
		"loaf":
			for i in 3:
				ci.draw_line(Vector2(-24 + i * 22, -14), Vector2(-16 + i * 22, -4), edge, 2.5, true)
		"soap":
			Draw.ellipse(ci, Vector2(-8, -3), Vector2(12, 4), Color(1, 1, 1, 0.6), 12)
			for b in [Vector2(14, -18), Vector2(24, -24), Vector2(6, -26)]:
				Draw.ring(ci, b, 4.0, Color(1, 1, 1, 0.8), 1.5)
		"washer":
			ci.draw_rect(Rect2(-55, -59, 110, 22), Color("DDE3EA"))
			ci.draw_circle(Vector2(30, -48), 5.0, Color("E97C68"))
			ci.draw_circle(Vector2(12, -48), 4.0, Color("4B5C71"))
			ci.draw_circle(Vector2(0, 14), 36.0, Color("4B5C71"))
			ci.draw_circle(Vector2(0, 14), 29.0, Color("9FC8E0"))
			Draw.arc(ci, Vector2(-8, 6), 18.0, PI * 1.1, PI * 1.6, Color(1, 1, 1, 0.7), 4.0)
		"duck":
			ci.draw_circle(Vector2(12, -18), 13.0, col)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(22, -20), Vector2(34, -16), Vector2(22, -12)]), Color("F09A3E"))
			ci.draw_circle(Vector2(15, -22), 2.5, Color("27323D"))
			Draw.arc(ci, Vector2(-4, 4), 12.0, PI * 0.1, PI * 0.8, col.darkened(0.2), 3.0)
		"pan":
			ci.draw_rect(Rect2(52, -4, 40, 8), Color("2D3742"))
			ci.draw_rect(Rect2(-48, -7, 96, 4), Color(1, 1, 1, 0.25))
		"block":
			if UI.font_display != null:
				Draw.text(ci, UI.font_display, Vector2.ZERO, "A", 34, Color.WHITE)
		"ball":
			Draw.arc(ci, Vector2.ZERO, 26.0, -0.6, 0.6, Color.WHITE, 6.0)
			Draw.arc(ci, Vector2.ZERO, 26.0, PI - 0.6, PI + 0.6, Color.WHITE, 6.0)
		"teddy":
			for sx in [-1.0, 1.0]:
				ci.draw_circle(Vector2(sx * 20, -38), 10.0, col)
				ci.draw_circle(Vector2(sx * 9, -24), 3.0, Color("27323D"))
			Draw.ellipse(ci, Vector2(0, 8), Vector2(16, 20), col.lightened(0.25), 16)
		"robot":
			ci.draw_rect(Rect2(-18, -26, 36, 16), Color("27323D"))
			ci.draw_circle(Vector2(-8, -18), 4.0, Color("7FD8B0"))
			ci.draw_circle(Vector2(8, -18), 4.0, Color("7FD8B0"))
			ci.draw_line(Vector2(0, -38), Vector2(0, -48), edge, 3.0, true)
			ci.draw_circle(Vector2(0, -50), 4.0, Color("E97C68"))
		"train":
			ci.draw_rect(Rect2(-40, -14, 22, 14), Color("BFE3F2"))
			ci.draw_rect(Rect2(-8, -14, 22, 14), Color("BFE3F2"))
			for wx in [-30.0, 0.0, 30.0]:
				ci.draw_circle(Vector2(wx, 20), 8.0, Color("27323D"))
		"drum":
			for i in 5:
				ci.draw_line(Vector2(-32 + i * 16, -25), Vector2(-24 + i * 16, 25), edge, 2.0, true)
			ci.draw_rect(Rect2(-32, -25, 64, 8), Color("F4F6F8"))
		"pyramid":
			ci.draw_line(Vector2(-22, -10), Vector2(22, -10), col.lightened(0.3), 4.0)
			ci.draw_line(Vector2(-30, 10), Vector2(30, 10), col.lightened(0.3), 4.0)
		"marble_box":
			for i in 4:
				ci.draw_circle(Vector2(-24 + i * 16, 0), 6.0, [Color("E97C68"), Color("7FD8B0"), Color("F7D046"), Color("7FB8E0")][i])
		"pot":
			ci.draw_rect(Rect2(-30, -28, 60, 10), col.darkened(0.15))
			for i in 3:
				ci.draw_line(Vector2(-10 + i * 10, -28), Vector2(-14 + i * 14, -50), Color("4FB79A"), 4.0, true)
		"brick":
			for hx in [-20.0, 0.0, 20.0]:
				ci.draw_circle(Vector2(hx, 0), 5.0, col.darkened(0.3))
		"gnome":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-10, -44), Vector2(10, -44), Vector2(0, -70)]), Color("E97C68"))
			ci.draw_circle(Vector2(0, -20), 12.0, Color("F2C9A0"))
			Draw.ellipse(ci, Vector2(0, -4), Vector2(14, 12), Color("F4F6F8"), 14)
			ci.draw_rect(Rect2(-24, 6, 48, 34), Color("5C8FD6"))
		"pumpkin":
			for sx in [-12.0, 0.0, 12.0]:
				Draw.ellipse(ci, Vector2(sx, 0), Vector2(14, 32), col.darkened(0.12), 14)
			ci.draw_rect(Rect2(-4, -42, 8, 12), Color("4FB79A"))
		"can":
			ci.draw_line(Vector2(38, -6), Vector2(62, -26), edge, 6.0, true)
			Draw.arc(ci, Vector2(-30, -6), 18.0, PI, PI * 1.8, edge, 5.0)
		"crate":
			for yy in [-12.0, 8.0]:
				ci.draw_line(Vector2(-45, yy), Vector2(45, yy), edge, 2.0, true)
			if UI.font_display != null:
				Draw.text(ci, UI.font_display, Vector2(0, -2), "SEEDS", 14, edge)
		"sled":
			ci.draw_line(Vector2(-60, 12), Vector2(56, 12), Color("E97C68"), 4.0, true)
			Draw.arc(ci, Vector2(56, 2), 10.0, -PI * 0.5, PI * 0.5, Color("E97C68"), 4.0)
		"bucket":
			Draw.arc(ci, Vector2(0, -30), 26.0, PI, TAU, edge, 3.0)
			ci.draw_rect(Rect2(-28, -22, 56, 6), col.darkened(0.15))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
