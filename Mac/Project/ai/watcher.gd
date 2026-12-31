class_name Watcher
extends Machine
## Ceiling eye that sweeps an arc and calls nearby Sentinels to whatever it sees.

@export var sweep := 55.0
@export var tilt := 32.0
@export var period := 9.0
var _head: Node3D
var _time := 0.0
var _called := 0.0
var _yaw := 0.0


func _ready() -> void:
	_setup("watcher")
	collision_mask = 0
	var c := Kit.shape_box(Vector3(0.6, 0.8, 0.6))
	c.position.y = -0.45
	add_child(c)
	_head = body.find_child("head", true, false)
	_head.add_child(eye_light)
	eye_light.position = Vector3(0, -0.02, 0.36)
	eye_light.spot_range = 20.0
	eye_light.spot_angle = 21.0
	eye_light.light_energy = 6.0
	_time = randf() * period


func aim_point() -> Vector3:
	return _head.global_position if _head else global_position


func threat() -> float:
	return 0.0 if dead else 0.8 if detection >= 1.0 else detection * 0.5


func _physics_process(delta: float) -> void:
	if dead:
		return
	if stun > 0.0:
		stun -= delta
		_head.rotation.x = lerpf(_head.rotation.x, 1.2, delta * 4.0)
		if stun <= 0.0:
			eye(CALM)
		return
	var gain := look_for_player(delta, aim_point(), _head.global_basis.z, detection > 0.5)
	detection = clampf(detection + (gain * 1.15 if gain > 0.0 else -0.25) * delta, 0.0, 1.0)
	_called -= delta
	var tilt_now := deg_to_rad(tilt)
	if gain > 0.0 and detection > 0.25:
		var to := find_player().global_position + Vector3.UP - aim_point()
		var local := global_basis.inverse() * to
		_yaw = rotate_toward(_yaw, atan2(local.x, local.z), delta * 1.8)
		tilt_now = atan2(-to.y, Vector2(to.x, to.z).length())
	else:
		_time += delta
		_yaw = rotate_toward(_yaw, deg_to_rad(sweep) * sin(_time / period * TAU), delta * 1.2)
	_head.rotation = Vector3(lerpf(_head.rotation.x, tilt_now, delta * 4.0), _yaw, 0)
	eye(HOSTILE if detection >= 1.0 else WARY if detection > 0.3 else CALM)
	if detection >= 1.0 and _called <= 0.0:
		_called = 5.0
		Events.spotted.emit()
		Audio.play_at("alert", aim_point(), 3.0, 1.15)
		for m in get_tree().get_nodes_in_group("machine"):
			if m is Sentinel and m.global_position.distance_to(global_position) < 40.0:
				m.investigate(find_player().global_position)


func on_shut_down(_quiet: bool) -> void:
	_head.rotation.x = 1.25
