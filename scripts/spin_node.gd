extends Node3D
## Turns slowly and bobs: the orbiting rings of the sunsteel orb.
var rate := Vector3(0.6, 1.3, 0.35)
var _t := 0.0
func _process(dt: float) -> void:
	_t += dt
	rotation += rate * dt
	position.y = 0.3 + sin(_t * 2.1) * 0.015
