extends RefCounted

const HOLD_SECONDS := 0.24
const FLIGHT_SPEED := 22.0
const GLIDE_SPEED := 16.0
const MAX_ALTITUDE := 1600.0
const BOOST_SPEED := 58.0
const BOOST_RAMP := 0.42
const NEUTRAL_PITCH := 0.18
const BOOST_CLIMB := 0.55
var enabled := false
var armed := false
var held := false
var active := false
var hold_age := 0.0
var boost_age := 0.0
var _boost_pending := false

func set_enabled(value: bool) -> void:
	enabled = value
	cancel()

func set_jump(value: bool) -> void:
	if value == held: return
	if not value:
		suspend_input()
		return
	held = true
	if active: _boost_pending = true

func note_double_jump() -> void:
	if enabled:
		armed = true
		hold_age = 0.0

func tick(dt: float, allowed: bool, grounded: bool) -> bool:
	if not is_finite(dt) or dt <= 0.0: return false
	if not enabled or not allowed or grounded:
		cancel()
		return false
	if active:
		if boosting(): boost_age += dt
		return false
	if armed and held:
		hold_age += dt
		if hold_age >= HOLD_SECONDS:
			active = true
			_boost_pending = true
			return true
	return false

func boosting() -> bool:
	return enabled and active and held

func consume_boost() -> bool:
	var result := _boost_pending
	_boost_pending = false
	return result

func suspend_input() -> void:
	boost_age = 0.0
	held = false
	hold_age = 0.0
	_boost_pending = false

func boost_direction(stick: Vector2, yaw: float, pitch := 0.0) -> Vector3:
	if not stick.is_finite() or not is_finite(yaw) or not is_finite(pitch): return Vector3.ZERO

	# Level flight at the camera's resting tilt; look further up or down to climb or dive.
	var tilt := clampf(pitch - NEUTRAL_PITCH, -BOOST_CLIMB, BOOST_CLIMB)
	return Vector3(-sin(yaw) * cos(tilt), -sin(tilt), -cos(yaw) * cos(tilt))

func desired_velocity(stick: Vector2, yaw: float, pitch: float) -> Vector3:
	if not active or not stick.is_finite() or not is_finite(yaw) or not is_finite(pitch): return Vector3.ZERO
	stick = stick.limit_length()
	if boosting():

		return boost_direction(stick, yaw, pitch) * lerpf(FLIGHT_SPEED, BOOST_SPEED, smoothstep(0.0, BOOST_RAMP, boost_age))
	if stick.length() < 0.12: return Vector3.ZERO
	var forward := boost_direction(stick, yaw, pitch)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	return (right * stick.x - forward * stick.y) * GLIDE_SPEED

func cancel() -> void:
	suspend_input()
	armed = false
	active = false
