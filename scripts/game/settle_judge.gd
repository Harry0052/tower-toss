class_name SettleJudge
extends RefCounted
## Decides when a throw has settled (RigidBodySettleJudge). After a throw it
## waits at least `settle_min` seconds, then until every object has been calm
## (slower than `settle_speed` and turning slower than `settle_spin`) for
## `settle_hold` seconds - or the `settle_window` runs out. Only then is the
## turn judged and the next object brought out (T02). Pure: fed each physics
## step with the objects' speeds.

var tun: Dictionary
var t: float = 0.0
var calm_for: float = 0.0
var done: bool = false
var timed_out: bool = false


func _init(p_tun: Dictionary) -> void:
	tun = p_tun


## Feed one step: `speeds` = [[linear speed, angular speed], ...] of every object still in play.
func feed(dt: float, speeds: Array) -> bool:
	if done:
		return true
	t += dt
	var calm := true
	for s in speeds:
		if float(s[0]) > float(tun["settle_speed"]) or absf(float(s[1])) > float(tun["settle_spin"]):
			calm = false
			break
	calm_for = calm_for + dt if calm else 0.0
	if t >= float(tun["settle_min"]) and calm_for >= float(tun["settle_hold"]):
		done = true
	elif t >= float(tun["settle_window"]):
		done = true
		timed_out = true
	return done
