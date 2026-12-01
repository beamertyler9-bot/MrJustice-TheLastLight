extends Node3D
## A short-lived spell effect: grows in, holds, then shrinks away and frees itself.
## mode "pop" scales the whole effect; "expand" widens it outward (a shockwave ring);
## "rise" pushes it up out of the ground (spikes, pillars); "spin" just turns forever (a
## bolt's body, freed with its projectile). flicker strobes it (lightning).

var life := 0.65
var grow := 0.1
var mode := "pop"
var flicker := false
var spin_rate := 0.0
var age := 0.0

func _process(dt: float) -> void:
	age += dt
	if spin_rate != 0.0: rotate_object_local(Vector3.FORWARD, spin_rate * dt)
	if mode == "spin": return
	var into := smoothstep(0.0, grow, age)
	var out := 1.0 - smoothstep(life - 0.25, life, age)
	match mode:
		"expand":
			var reach := lerpf(0.25, 1.0, 1.0 - pow(1.0 - clampf(age / (life * 0.6), 0.0, 1.0), 3.0))
			scale = Vector3(reach, maxf(0.01, out), reach)
		"rise":
			scale = Vector3(maxf(0.01, out), maxf(0.01, into * out), maxf(0.01, out))
		_:
			scale = Vector3.ONE * maxf(0.01, into * out)
	if flicker: visible = fmod(age * 26.0, 2.0) < 1.35
	if age >= life: queue_free()
