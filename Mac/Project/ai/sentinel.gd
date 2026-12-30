class_name Sentinel
extends Machine
## Three-legged patrol machine. Patrols, investigates, hunts, fires slow bolts and searches.

enum Mode { PATROL, LOOK, HUNT, SEARCH, STUNNED, DEAD }

const SPEEDS := {Mode.PATROL: 1.7, Mode.LOOK: 2.5, Mode.HUNT: 4.3, Mode.SEARCH: 2.7}

@export var route: PackedVector3Array = PackedVector3Array()
@export var asleep := false

var mode := Mode.PATROL
var facing := 0.0
var _agent: NavigationAgent3D
var _head: Node3D
var _core: Node3D
var _legs: Array = []
var _gait := 0.0
var _point := 0
var _wait := 0.0
var _target := Vector3.ZERO
var _search := 0
var _lost := 0.0
var _charge_up := 0.0
var _reload := 0.0
var _scan := 0.0
var _hum: AudioStreamPlayer3D
var _stuck := 0.0
var _repath := 0.0


func _ready() -> void:
	_setup("sentinel")
	add_to_group("actor")
	collision_mask = 1 | 2 | 4
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.5
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 2.05
	c.shape = cap
	c.position.y = 1.03
	add_child(c)
	_core = body.find_child("body", true, false)
	_head = body.find_child("head", true, false)
	for i in 3:
		_legs.append([body.find_child("leg_%d" % i, true, false), body.find_child("shin_%d" % i, true, false)])
	_head.add_child(eye_light)
	eye_light.position = Vector3(0, 0.18, 0.5)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.7
	_agent.target_desired_distance = 0.9
	_agent.path_max_distance = 3.0
	_agent.radius = 0.6
	add_child(_agent)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Audio.looped("sentinel_loop")
	_hum.bus = "Effects"
	_hum.unit_size = 3.0
	_hum.max_distance = 22.0
	_hum.volume_db = -8.0
	add_child(_hum)
	_hum.play()
	facing = rotation.y
	rotation.y = 0.0
	body.rotation.y = facing
	_point = 0
	Events.noise_made.connect(_hear)
	if asleep:
		eye(Color.BLACK)


func threat() -> float:
	if dead or asleep:
		return 0.0
	return 1.0 if mode == Mode.HUNT else 0.55 if mode in [Mode.SEARCH, Mode.LOOK] else detection * 0.4


func wake(at: Vector3) -> void:
	asleep = false
	eye(WARY)
	investigate(at)


## Where this machine believes the player is.
func prey() -> Vector3:
	return find_player().global_position


## Detection gained per second from this machine's senses.
func sense(delta: float, alerted: bool) -> float:
	return look_for_player(delta, eye_point(), _head.global_basis.z, alerted)


func eye_point() -> Vector3:
	return _head.global_position + Vector3.UP * 0.18


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.55


func investigate(at: Vector3) -> void:
	if dead or asleep or mode in [Mode.HUNT, Mode.STUNNED]:
		return
	if mode == Mode.PATROL:
		Audio.play_at("notice", aim_point())
	_enter(Mode.LOOK)
	_go(at)


func _hear(at: Vector3, radius: float) -> void:
	if dead or asleep or stun > 0.0 or mode == Mode.HUNT:
		return
	var d := global_position.distance_to(at)
	if d > radius:
		return
	var q := PhysicsRayQueryParameters3D.create(aim_point(), at + Vector3.UP, 1)
	if Perception.hears(d, radius, not get_world_3d().direct_space_state.intersect_ray(q).is_empty()):
		detection = maxf(detection, 0.35)
		investigate(at)


func _enter(m: Mode) -> void:
	mode = m
	_wait = 0.0
	_lost = 0.0
	eye({Mode.PATROL: CALM, Mode.LOOK: WARY, Mode.SEARCH: WARY, Mode.HUNT: HOSTILE}.get(m, _eye))


func _go(at: Vector3) -> void:
	_target = at
	_agent.target_position = at


func _physics_process(delta: float) -> void:
	velocity.y -= 15.0 * delta
	if dead or asleep:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			move_and_slide()
		return
	if stun > 0.0:
		stun -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_head.rotation = Vector3(0.45, sin(stun * 23.0) * 0.12, 0.2)
		_core.position.y = lerpf(_core.position.y, 1.12, delta * 6.0)
		if stun <= 0.0:
			_core.position.y = 1.45
			detection = 0.6
			_enter(Mode.SEARCH)
			_search = 3
			_go(global_position)
		return
	var alerted := mode in [Mode.HUNT, Mode.SEARCH]
	var gain := sense(delta, alerted)
	detection = clampf(detection + (gain if gain > 0.0 else (-0.10 if alerted else -0.22)) * delta, 0.0, 1.0)
	_reload -= delta
	match mode:
		Mode.PATROL: _patrol(delta)
		Mode.LOOK: _look(delta)
		Mode.HUNT: _hunt(delta, gain)
		Mode.SEARCH: _searching(delta)
	if mode != Mode.HUNT:
		if detection >= 1.0:
			_enter(Mode.HUNT)
			Events.spotted.emit()
			Audio.play_at("alert", aim_point(), 4.0)
			_call_others()
		elif detection > 0.45 and mode == Mode.PATROL:
			investigate(prey())
	_move(delta)
	_animate(delta)


func _call_others() -> void:
	for m in get_tree().get_nodes_in_group("machine"):
		if m != self and m is Sentinel and m.global_position.distance_to(global_position) < 24.0:
			m.investigate(prey())


func _patrol(delta: float) -> void:
	if route.is_empty():
		_scan += delta
		return
	if _wait > 0.0:
		_wait -= delta
		_scan += delta
		return
	if _agent.target_position.distance_to(route[_point]) > 0.1:
		_go(route[_point])
	if _agent.is_navigation_finished():
		_point = (_point + 1) % route.size()
		_wait = randf_range(1.6, 3.4)
		_scan = 0.0


func _look(delta: float) -> void:
	if _agent.is_navigation_finished() or _stuck > 1.5:
		_wait += delta
		_scan += delta
		if _wait > 3.6:
			detection = minf(detection, 0.2)
			_enter(Mode.PATROL)


func _hunt(delta: float, gain: float) -> void:
	var p := find_player()
	if p == null or p.state == Player.State.DOWN:
		_enter(Mode.PATROL)
		detection = 0.0
		return
	if gain > 0.0:
		_lost = 0.0
		_repath -= delta
		if _repath <= 0.0:
			_repath = 0.25
			_go(prey())
	else:
		_lost += delta
		if _lost > 1.0 and _agent.is_navigation_finished() or _lost > 6.0:
			_search = 4
			_enter(Mode.SEARCH)
			return
	var at := prey()
	var d := global_position.distance_to(at)
	if _charge_up > 0.0:
		_charge_up -= delta
		eye_light.light_energy = 3.5 + (1.0 - _charge_up / 0.75) * 9.0
		if _charge_up <= 0.0:
			eye_light.light_energy = 3.5
			_reload = [2.6, 1.9, 1.4][clampi(int(Settings.data.game.difficulty), 0, 2)]
			var from := eye_point() + _head.global_basis.z * 0.55
			# Aim where the player is now, not where they will be: moving sideways dodges.
			Bolt.launch(get_parent(), from, (at + Vector3.UP * (0.6 if p.crouched else 1.1) - from).normalized(), get_rid())
	elif gain > 0.0 and d < 17.0 and _reload <= 0.0:
		_charge_up = 0.75
		Audio.play_at("notice", aim_point(), 2.0, 0.6)


func _searching(delta: float) -> void:
	if _agent.is_navigation_finished() or _stuck > 1.5:
		_wait += delta
		_scan += delta
		if _wait > 1.8:
			_wait = 0.0
			_search -= 1
			if _search <= 0:
				detection = 0.0
				_enter(Mode.PATROL)
				return
			var a := randf() * TAU
			var near := _target + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 7.0)
			_agent.target_position = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), near)


func _move(delta: float) -> void:
	var want := Vector3.ZERO
	var speed: float = SPEEDS.get(mode, 1.7)
	var p := find_player()
	var hold: bool = mode == Mode.HUNT and p != null and _lost <= 0.0 and global_position.distance_to(prey()) < 6.5
	if not _agent.is_navigation_finished() and _wait <= 0.0 and not hold and _charge_up <= 0.0:
		want = _agent.get_next_path_position() - global_position
		want.y = 0.0
		want = want.normalized() * speed
	velocity.x = lerpf(velocity.x, want.x, 1.0 - exp(-6.0 * delta))
	velocity.z = lerpf(velocity.z, want.z, 1.0 - exp(-6.0 * delta))
	move_and_slide()
	var v := Vector2(velocity.x, velocity.z).length()
	_stuck = _stuck + delta if want != Vector3.ZERO and v < 0.25 else 0.0
	var aim := facing
	if mode == Mode.HUNT and p and _lost <= 0.0:
		aim = atan2(prey().x - global_position.x, prey().z - global_position.z)
	elif want != Vector3.ZERO:
		aim = atan2(want.x, want.z)
	facing = rotate_toward(facing, aim, delta * (4.0 if mode == Mode.HUNT else 2.4))
	body.rotation.y = facing


func _animate(delta: float) -> void:
	var v := Vector2(velocity.x, velocity.z).length()
	var before := _gait
	_gait += delta * v * 1.75
	if int(before * 3.0) != int(_gait * 3.0) and v > 0.3:
		Audio.play_at("sentinel_step", global_position, -9.0 if mode == Mode.PATROL else -4.0, randf_range(0.93, 1.07))
	var k := clampf(v / 2.0, 0.0, 1.0)
	for i in 3:
		var ph := (_gait + i / 3.0) * TAU
		var leg: Node3D = _legs[i][0]
		var shin: Node3D = _legs[i][1]
		var out := leg.position.normalized()
		var axis := Vector3.UP.cross(Vector3(out.x, 0, out.z).normalized())
		leg.transform.basis = Basis(Vector3.UP, sin(ph) * 0.30 * k) * Basis(axis, -maxf(cos(ph), 0.0) * 0.32 * k)
		shin.transform.basis = Basis(axis, maxf(cos(ph), 0.0) * 0.45 * k)
	_core.position.y = 1.45 + sin(_gait * TAU * 1.5) * 0.025 * k
	_core.rotation.z = sin(_gait * TAU) * 0.02 * k
	var head_yaw := sin(_scan * 1.3) * 0.95 if _wait > 0.0 or route.is_empty() else sin(Time.get_ticks_msec() * 0.0009 + facing) * 0.25
	var tilt := 0.06
	var p := find_player()
	if mode == Mode.HUNT and p and _lost <= 0.0:
		head_yaw = 0.0
		var to := prey() + Vector3.UP - eye_point()
		tilt = -atan2(to.y, Vector2(to.x, to.z).length())
	_head.rotation.y = lerp_angle(_head.rotation.y, head_yaw, 1.0 - exp(-5.0 * delta))
	_head.rotation.x = lerpf(_head.rotation.x, clampf(tilt, -0.6, 0.6), 1.0 - exp(-7.0 * delta))
	_head.rotation.z = lerpf(_head.rotation.z, 0.0, delta * 5.0)


func on_stun() -> void:
	_charge_up = 0.0
	eye_light.light_energy = 3.5
	mode = Mode.STUNNED


func on_shut_down(quiet: bool) -> void:
	mode = Mode.DEAD
	_hum.stop()
	var t := create_tween().set_parallel()
	var s := 0.01 if quiet else 0.9
	t.tween_property(_core, "position:y", 0.62, s).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_property(_core, "rotation", Vector3(0.3, 0, 0.35), s)
	t.tween_property(_head, "rotation", Vector3(0.7, 0.3, 0), s)
	for l in _legs:
		var out: Vector3 = l[0].position.normalized()
		var axis := Vector3.UP.cross(Vector3(out.x, 0, out.z).normalized())
		t.tween_property(l[0], "quaternion", Quaternion(axis, -0.75), s)
		t.tween_property(l[1], "quaternion", Quaternion(axis, 0.25), s)
