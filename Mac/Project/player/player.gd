class_name Player
extends CharacterBody3D
## First-person controller: movement, states, look input for every device, tool, health and light exposure.

enum State { IDLE, WALK, SPRINT, CROUCH, AIR, USING, DOWN }

const WALK := 3.7
const SPRINT := 6.3
const CROUCH := 1.9
const JUMP := 5.4
const SLIDE_TIME := 0.85
const GRAVITY := 15.0
const STAND_H := 1.8
const CROUCH_H := 1.05
const PULSE_COST := 25.0
const MAX_DECOYS := 4

var state := State.IDLE
var yaw := 0.0
var pitch := 0.0
var health := 100.0
var charge := 100.0
var can_slide := false
var slide := 0.0  # seconds left of a slide
var _slid_at := -100000
var _slide_dir := Vector3.ZERO
var stamina := 1.0
var armed := false
var decoys := 2
var torch_on := false
var crouched := false
var exposure := 0.0
var aiming := false
var controls_on := true
var invulnerable := false
var touch_move := Vector2.ZERO
var touch_look := Vector2.ZERO
var bot_move := Vector3.ZERO
var bot := false
var aim_cut := 0.04  # while aiming, anything nearer than this is left out
var aim_rest := Vector3(0.0, -0.16, -0.42)
var aim_zoom := 14.0
var hip_rest := Vector3(0.215, -0.215, -0.50)
var pace := 1.0
var focus_item: Interactive
var hold_progress := 0.0

var cam: Camera3D
var _tool: Node3D
var _toe := 0.06
var _torch: SpotLight3D
var _muzzle: OmniLight3D
var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _head := STAND_H - 0.14
var _bob := 0.0
var _bob_amount := 0.0
var _step_at := 0.0
var _land := 0.0
var _fall := 0.0
var _kick := 0.0
var _sway := Vector2.ZERO
var _cool := 0.0
var _hurt_wait := 0.0
var _expose_wait := 0.0
var _sprint_latch := false
var _aim_latch := false
var _coyote := 0.0
var _last_mouse := Vector2(-1, -1)
var _edge := Vector2.ZERO
var _tilt := 0.0
var _hold_lock := false
var _shake := 0.0
var _tool_shown := true


func _ready() -> void:
	add_to_group("player")
	add_to_group("actor")
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50)
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.34
	_capsule.height = STAND_H
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = STAND_H / 2
	add_child(_shape)
	cam = Camera3D.new()
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.near = 0.04
	cam.far = 420.0
	add_child(cam)
	_tool = Kit.build("pulse_tool")
	for m in _tool.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.set_glow(_tool, Color(0.30, 0.72, 0.95), 0.9)
	_tool.scale = Vector3.ONE * 0.82
	cam.add_child(_tool)
	_torch = SpotLight3D.new()
	_torch.spot_range = 24.0
	_torch.spot_angle = 27.0
	_torch.spot_angle_attenuation = 1.4
	_torch.light_energy = 5.0
	_torch.light_color = Color(1.0, 0.93, 0.82)
	_torch.position = Vector3(-0.16, -0.1, 0.05)
	_torch.light_volumetric_fog_energy = 0.35
	_torch.visible = false
	cam.add_child(_torch)
	_muzzle = OmniLight3D.new()
	_muzzle.light_color = Color(0.45, 0.85, 1.0)
	_muzzle.omni_range = 9.0
	_muzzle.light_energy = 0.0
	_muzzle.position = Vector3(0.18, -0.15, -0.8)
	cam.add_child(_muzzle)
	health = max_health()
	charge = max_charge()
	_place_camera(1.0)


func set_tool_shown(on: bool) -> void:
	_tool_shown = on
	_tool.visible = on and armed


func max_health() -> float:
	return 100.0 + 20.0 * SaveGame.level("frame")


func max_charge() -> float:
	return 100.0 + 25.0 * SaveGame.level("capacity")


func pulse_range() -> float:
	return 14.0 + 3.0 * SaveGame.level("range")


func place(at: Transform3D) -> void:
	global_position = at.origin
	yaw = at.basis.get_euler().y
	pitch = 0.0
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_place_camera(1.0)


func grab_mouse() -> void:
	_last_mouse = Vector2(-1, -1)
	_edge = Vector2.ZERO
	if Settings.is_touch() or bot:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if Settings.uses_absolute_mouse() else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not controls_on or state == State.DOWN or bot:
		return
	if event is InputEventMouseMotion and not Settings.is_touch():
		var k: float = 0.0006 + 0.0034 * Settings.data.controls.sensitivity
		if Settings.uses_absolute_mouse():
			# Virtual machines and remote desktops report positions, not movement. Turn by the change
			# in position, and keep turning while the pointer rests against the window edge.
			var size := Vector2(get_window().size)
			if _last_mouse.x >= 0.0:
				_look((event.position - _last_mouse) * k * 1.4)
			_last_mouse = event.position
			_edge = edge_turn(event.position, get_viewport().get_visible_rect().size if size.x > 0 else size)
		else:
			_look(event.screen_relative * k)
	if event.is_action_pressed("torch"):
		torch_on = not torch_on
		Audio.play("ui_click", -4.0, 1.4, "Effects")
	if event.is_action_pressed("crouch") and Settings.data.controls.toggle_crouch:
		_set_crouch(not crouched)
	if event.is_action_pressed("sprint") and Settings.data.controls.toggle_sprint:
		_sprint_latch = not _sprint_latch


static func edge_turn(pos: Vector2, size: Vector2) -> Vector2:
	if size.x < 8.0 or size.y < 8.0:
		return Vector2.ZERO
	var m := size * 0.06
	var out := Vector2.ZERO
	if pos.x < m.x: out.x = -(1.0 - pos.x / m.x)
	elif pos.x > size.x - m.x: out.x = 1.0 - (size.x - pos.x) / m.x
	if pos.y < m.y: out.y = -(1.0 - pos.y / m.y)
	elif pos.y > size.y - m.y: out.y = 1.0 - (size.y - pos.y) / m.y
	return out.clampf(-1.0, 1.0)


func _look(by: Vector2) -> void:
	if aiming:
		# The view turns in step with the magnification, so a scope feels as steady as plain sights.
		var wide: float = Settings.data.graphics.view
		by *= clampf((wide - aim_zoom) / wide, 0.08, 0.85) * 1.7 * maxf(Settings.data.controls.aim_sensitivity, 0.05)
	yaw = wrapf(yaw - by.x, -PI, PI)
	pitch = clampf(pitch - by.y * (-1.0 if Settings.data.controls.invert_y else 1.0), -1.45, 1.45)
	_sway += Vector2(by.x, by.y) * 0.35


func _process(delta: float) -> void:
	if controls_on and state != State.DOWN and not bot:
		var c: Dictionary = Settings.data.controls
		var pad := Vector2.ZERO
		for id in Input.get_connected_joypads():
			var v := Vector2(Input.get_joy_axis(id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y))
			if v.length() > pad.length():
				pad = v
		pad = shape_stick(pad)
		if pad != Vector2.ZERO:
			_look(pad * (1.2 + 3.6 * c.pad_sensitivity) * delta)
		var keys := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.1)
		_look(keys * (1.2 + 2.4 * c.sensitivity) * delta)
		_look(_edge * 2.2 * delta)
		_look(touch_look * (0.0015 + 0.006 * c.touch_sensitivity))
		touch_look = Vector2.ZERO
	_place_camera(delta)
	_muzzle.light_energy = move_toward(_muzzle.light_energy, 0.0, delta * 45.0)
	_torch.visible = torch_on and state != State.DOWN


## Round dead zone, then a curve that keeps small movements fine.
static func shape_stick(v: Vector2) -> Vector2:
	var l := v.length()
	if l < 0.16:
		return Vector2.ZERO
	var k := minf((l - 0.16) / 0.82, 1.0)
	return v / l * k * k


func _place_camera(delta: float) -> void:
	var ground := Vector2(velocity.x, velocity.z).length()
	var bob_on: float = 1.0 if Settings.data.controls.head_bob else 0.25
	_bob_amount = lerpf(_bob_amount, clampf(ground / SPRINT, 0.0, 1.0) if is_on_floor() else 0.0, 1.0 - exp(-9.0 * delta))
	var target := (CROUCH_H if crouched else STAND_H) - 0.14
	if state == State.DOWN:
		target = 0.35
	_head = lerpf(_head, target, 1.0 - exp(-11.0 * delta))
	_land = lerpf(_land, 0.0, 1.0 - exp(-9.0 * delta))
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	var bob := Vector3(cos(_bob * 0.5) * 0.032, sin(_bob) * 0.036, 0) * _bob_amount * bob_on
	var body := get_global_transform_interpolated().origin if is_inside_tree() and is_physics_interpolated_and_enabled() else global_position
	var side := velocity.dot(Basis(Vector3.UP, yaw).x)
	_tilt = lerpf(_tilt, clampf(-side * 0.0035, -0.022, 0.022) + (0.5 if state == State.DOWN else 0.0) + (0.07 if slide > 0.0 else 0.0), 1.0 - exp(-7.0 * delta))
	var jitter := Vector2(sin(Time.get_ticks_msec() * 0.061), cos(Time.get_ticks_msec() * 0.053)) * _shake * 0.022
	var b := Basis.from_euler(Vector3(pitch + jitter.y - _kick * 0.02, yaw + jitter.x, _tilt))
	cam.global_transform = Transform3D(b, body + Vector3.UP * (_head - _land) + b * bob)
	var fov: float = Settings.data.graphics.view
	if state == State.SPRINT:
		fov += 6.0
	if aiming:
		fov -= aim_zoom
	cam.fov = lerpf(cam.fov, fov, 1.0 - exp(-8.0 * delta))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-10.0 * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta)).limit_length(0.11)
	var rest := aim_rest if aiming else hip_rest
	if state == State.SPRINT:
		rest += Vector3(-0.02, -0.055, 0.05)
	if not armed or state == State.USING:
		rest += Vector3(0.05, -0.42, 0.1)
	var tb := Vector3(cos(_bob * 0.5) * 0.011, -absf(sin(_bob * 0.5)) * 0.013, 0) * _bob_amount
	var goal := rest + tb + Vector3(-_sway.x * 0.18, _sway.y * 0.15 + _land * 0.18, _kick * 0.09)
	_tool.position = _tool.position.lerp(goal, 1.0 - exp(-16.0 * delta))
	# Held a little inwards from the hip, and dead straight along the sights.
	# Aiming: whatever is right against the eye, such as the stock, would only be a grey blur in the way.
	cam.near = lerpf(cam.near, aim_cut if aiming else 0.04, 1.0 - exp(-16.0 * delta))
	_toe = lerpf(_toe, 0.0 if aiming else 0.06, 1.0 - exp(-16.0 * delta))
	_tool.rotation = Vector3(_kick * 0.24 + _sway.y * 0.6 + (-0.28 if state == State.SPRINT else 0.0), PI - _toe - _sway.x * 0.7 + (0.28 if state == State.SPRINT else 0.0), _sway.x * 0.5)
	_tool.visible = _tool_shown and (armed or _tool.position.y > -0.55)


func _physics_process(delta: float) -> void:
	_cool -= delta
	_hurt_wait -= delta
	_expose_wait -= delta
	if _expose_wait <= 0.0:
		_expose_wait = 0.12
		exposure = lerpf(exposure, _measure_exposure(), 0.55)
	if state == State.DOWN:
		velocity.x = move_toward(velocity.x, 0, delta * 14)
		velocity.z = move_toward(velocity.z, 0, delta * 14)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	var wish := Vector3.ZERO
	var want_sprint := false
	aiming = false
	if bot:
		wish = bot_move
		want_sprint = bot_move.length() > 0.9
	elif controls_on:
		var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.2)
		if v == Vector2.ZERO:
			for id in Input.get_connected_joypads():
				v += shape_stick(Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y)))
		v = (v + touch_move).limit_length(1.0)
		wish = Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y)
		want_sprint = (Input.is_action_pressed("sprint") or _sprint_latch) and v.y < -0.3
		if v.length() < 0.1:
			_sprint_latch = false
		if not Settings.data.controls.toggle_crouch:
			_set_crouch(Input.is_action_pressed("crouch"))
		if Settings.data.controls.toggle_aim:
			if Input.is_action_just_pressed("focus"):
				_aim_latch = not _aim_latch
			_aim_latch = _aim_latch and armed and state != State.SPRINT
			aiming = _aim_latch
		else:
			aiming = armed and Input.is_action_pressed("focus")
		if Input.is_action_just_pressed("fire"):
			fire()
		if Input.is_action_just_pressed("decoy"):
			throw_decoy()
		_interaction(delta)
	if state == State.USING:
		wish = Vector3.ZERO
	var deep := water_depth()
	var sprinting := want_sprint and stamina > 0.02 and not crouched and wish.length() > 0.4 and deep < 0.25
	stamina = clampf(stamina + delta * (-0.16 if sprinting else 0.24), 0.0, 1.0)
	var speed := CROUCH if crouched else SPRINT if sprinting else WALK
	if aiming:
		speed *= 0.6
	if slide > 0.0:
		# Fast at first, then down to a crouch. Steering only bends it.
		slide -= delta
		_slide_dir = _slide_dir.slerp(wish.normalized(), minf(delta * 1.2, 1.0)).normalized() if wish.length() > 0.3 and wish.normalized().dot(_slide_dir) > -0.5 else _slide_dir
		wish = _slide_dir
		speed = lerpf(CROUCH, SPRINT * 1.45, clampf(slide / SLIDE_TIME, 0.0, 1.0))
	speed *= pace
	speed *= 1.0 - clampf(deep * 0.42, 0.0, 0.5)
	var on_floor := is_on_floor()
	var accel := 12.0 if on_floor else 3.0
	var flat := Vector3(velocity.x, 0, velocity.z)
	flat = flat.lerp(wish * speed, 1.0 - exp(-accel * delta))
	velocity.x = flat.x
	velocity.z = flat.z
	_coyote = 0.12 if on_floor else _coyote - delta
	if not on_floor:
		velocity.y -= GRAVITY * delta
		_fall = minf(_fall, velocity.y)
	var jump := controls_on and not bot and Input.is_action_just_pressed("jump")
	if jump and _coyote > 0.0 and state != State.USING:
		if crouched:
			_set_crouch(false)
		else:
			velocity.y = JUMP
			_coyote = 0.0
			Audio.play_at("jump", global_position, -6.0)
	_step_up(wish, delta)
	move_and_slide()
	if is_on_floor() and _fall < -2.0:
		_land = clampf(-_fall * 0.022, 0.0, 0.3)
		Audio.play_at("land", global_position, -4.0)
		make_noise(clampf(-_fall * 1.1, 3.0, 14.0))
		if _fall < -13.5:
			hurt((-_fall - 13.5) * 9.0, global_position)
		_fall = 0.0
	elif is_on_floor():
		_fall = 0.0
	_footsteps(delta)
	if state != State.USING:
		if not is_on_floor():
			state = State.AIR
		elif crouched:
			state = State.CROUCH
		elif sprinting:
			state = State.SPRINT
		else:
			state = State.WALK if flat.length() > 0.4 else State.IDLE
	charge = minf(charge + delta * 1.1, maxf(charge, PULSE_COST))
	if _hurt_wait < -5.0:
		health = minf(health + delta * 5.0, maxf(health, max_health() * 0.5))
	if global_position.y < -60.0:
		hurt(9999.0, global_position)


## Lets the capsule climb kerbs, rails and stair treads up to 45 cm.
func _step_up(wish: Vector3, delta: float) -> void:
	if not is_on_floor() or wish.length() < 0.1:
		return
	var ahead := wish.normalized() * maxf(0.12, Vector2(velocity.x, velocity.z).length() * delta + 0.06)
	if not test_move(global_transform, ahead):
		return
	var up := global_transform.translated(Vector3.UP * 0.45)
	if test_move(global_transform, Vector3.UP * 0.45) or test_move(up, ahead):
		return
	var hit := KinematicCollision3D.new()
	if test_move(up.translated(ahead), Vector3.DOWN * 0.45, hit) and hit.get_normal().y > 0.7:
		var rise := 0.45 - hit.get_travel().length()
		if rise > 0.02:
			global_position.y += rise + 0.01
			_land += rise * 0.6


func water_depth() -> float:
	var d := 0.0
	for w in get_tree().get_nodes_in_group("water"):
		d = maxf(d, w.depth_at(global_position))
	return d


func _footsteps(delta: float) -> void:
	var v := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or v < 0.5:
		return
	_bob += delta * v * (2.9 if crouched else 2.35)
	_step_at += delta * v
	var stride := 1.5 if crouched else 2.45 if state == State.SPRINT else 1.95
	if _step_at < stride:
		return
	_step_at = 0.0
	var surface := surface_below()
	var loud := 2.0 if crouched else 11.0 if state == State.SPRINT else 5.5
	loud *= {"metal": 1.35, "water": 1.5, "snow": 0.75, "wood": 1.1, "grass": 0.8}.get(surface, 1.0)
	loud *= 1.0 - 0.25 * SaveGame.level("soft")
	Audio.step(surface, global_position, -18.0 if crouched else -5.0 if state == State.SPRINT else -10.0)
	make_noise(loud)


func surface_below() -> String:
	if water_depth() > 0.04:
		return "water"
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.5, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return str(hit.collider.get_meta("surface", "concrete")) if hit else "concrete"


func make_noise(radius: float) -> void:
	Events.noise_made.emit(global_position, radius)


func _set_crouch(on: bool) -> void:
	if on == crouched:
		return
	if not on and test_move(global_transform.translated(Vector3.UP * 0.02), Vector3.UP * (STAND_H - CROUCH_H)):
		return
	if on and can_slide and state == State.SPRINT and is_on_floor() and slide <= 0.0:
		slide = SLIDE_TIME
		_slid_at = Time.get_ticks_msec()
		_slide_dir = Vector3(velocity.x, 0, velocity.z).normalized()
		Audio.play_at("land", global_position, -6.0, 0.7)
	elif not on:
		slide = 0.0
	crouched = on
	_capsule.height = CROUCH_H if on else STAND_H
	_shape.position.y = _capsule.height / 2


func slid_lately() -> bool:
	return Time.get_ticks_msec() - _slid_at < 1800


## How well lit the player is, 0 in full shadow and 1 in open light. Machines see by this.
func _measure_exposure() -> float:
	var space := get_world_3d().direct_space_state
	var p := global_position + Vector3.UP * (_capsule.height * 0.6)
	var total := 0.04
	for l in get_tree().get_nodes_in_group("lamp"):
		var k: float = l.at_point(p)
		if k > 0.03:
			var from: Vector3 = l.light.global_position
			var q := PhysicsRayQueryParameters3D.create(p, from.move_toward(p, 0.5), 1)
			if space.intersect_ray(q).is_empty():
				total += k
	for s in get_tree().get_nodes_in_group("sky_light"):
		var q := PhysicsRayQueryParameters3D.create(p, p + s.global_basis.z * 80.0, 1)
		if space.intersect_ray(q).is_empty():
			total += s.get_meta("exposure", 0.2)
	if torch_on:
		total += 0.45
	return clampf(total, 0.0, 1.0)


func visibility() -> float:
	return clampf(exposure * (0.62 if crouched else 1.0) + (0.12 if state == State.SPRINT else 0.0), 0.04, 1.0)


# --- interaction and tool -------------------------------------------------------------------

func aim_ray(length: float, mask: int) -> Dictionary:
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * length, mask)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


func _interaction(delta: float) -> void:
	focus_item = null
	var hit := aim_ray(2.7, 1 | 8)
	if hit:
		var n: Object = hit.collider
		if n.has_meta("owner_item"):
			n = n.get_meta("owner_item")
		if n is Interactive and n.usable(self):
			focus_item = n
	if focus_item == null or not Input.is_action_pressed("interact"):
		hold_progress = 0.0
		_hold_lock = false
		if state == State.USING:
			state = State.IDLE
		return
	if _hold_lock:
		return
	if focus_item.hold <= 0.0:
		if Input.is_action_just_pressed("interact"):
			_hold_lock = true
			focus_item.use(self)
		return
	state = State.USING
	hold_progress += delta / focus_item.hold
	if hold_progress >= 1.0:
		hold_progress = 0.0
		_hold_lock = true
		state = State.IDLE
		focus_item.use(self)


func fire() -> void:
	if not armed or _cool > 0.0 or state in [State.USING, State.DOWN]:
		return
	if charge < PULSE_COST:
		_cool = 0.3
		Audio.play("pulse_empty", 0.0, 1.0, "Effects")
		Events.notice.emit("Pulse tool needs charge")
		return
	charge -= PULSE_COST
	_cool = 0.65
	_kick = 1.0
	_shake = maxf(_shake, 0.25)
	_muzzle.light_energy = 7.0
	Audio.play("pulse_fire", 0.0, randf_range(0.96, 1.04), "Effects")
	Audio.buzz(0.7, 0.14)
	make_noise(13.0)
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var end := from + dir * pulse_range()
	var hit := aim_ray(pulse_range(), 1 | 4 | 8)
	if hit:
		end = hit.position
	var target := _assist(from, dir)
	if target:
		end = target.global_position + Vector3.UP * 1.3
		target.pulsed(global_position)
	elif hit:
		var c: Object = hit.collider
		if c.has_meta("owner_item"):
			c = c.get_meta("owner_item")
		if c.has_meta("lamp"):
			c.get_meta("lamp").short_out()
		elif c.has_method("pulsed"):
			c.pulsed(global_position)
	Effects.arc(get_tree().current_scene, cam.to_global(Vector3(0.14, -0.13, -0.85)), end)


## Lobs a noisemaker along the aim line. Machines go to where it lands.
func throw_decoy() -> void:
	if state in [State.USING, State.DOWN]:
		return
	if decoys <= 0:
		Audio.play("pulse_empty", -4.0, 1.3, "Effects")
		Events.notice.emit("No decoys left")
		return
	decoys -= 1
	Audio.play("jump", 0.0, 1.3, "Effects")
	var dir := -cam.global_basis.z
	var from := cam.global_position + dir * 0.35 + cam.global_basis.x * 0.12
	# Never start on the far side of a wall the player is leaning against.
	var hit := aim_ray(0.6, 1)
	if hit:
		from = cam.global_position
	Decoy.throw(Game.level, from, dir * 11.0 + Vector3.UP * 3.2 + velocity * 0.4)


## The discharge jumps to a machine within a few degrees of the aim line, if nothing is in the way.
func _assist(from: Vector3, dir: Vector3) -> Node3D:
	var best: Node3D = null
	var best_a := deg_to_rad(6.5 if aiming else 5.0)
	for m in get_tree().get_nodes_in_group("machine"):
		if m.dead:
			continue
		var p: Vector3 = m.aim_point()
		var to := p - from
		if to.length() > pulse_range():
			continue
		var a := dir.angle_to(to)
		if a < best_a + 0.45 / maxf(to.length(), 1.0):
			var q := PhysicsRayQueryParameters3D.create(from, p, 1)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				best_a = a
				best = m
	return best


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func hurt(amount: float, from: Vector3) -> void:
	if state == State.DOWN or invulnerable:
		return
	health -= amount * [0.55, 1.0, 1.45][clampi(int(Settings.data.game.difficulty), 0, 2)]
	_hurt_wait = 0.0
	_shake = 0.6
	Audio.play("hurt", 0.0, 1.0, "Effects")
	Audio.buzz(1.0, 0.25)
	Events.player_hurt.emit(amount, from)
	if health <= 0.0:
		health = 0.0
		state = State.DOWN
		controls_on = false
		Events.player_down.emit()


func save_state() -> Dictionary:
	return {"p": [global_position.x, global_position.y, global_position.z], "yaw": yaw, "health": health, "charge": charge, "armed": armed, "decoys": decoys}


func load_state(d: Dictionary) -> void:
	var p: Array = d.p
	place(Transform3D(Basis(Vector3.UP, d.yaw), Vector3(p[0], p[1], p[2])))
	health = maxf(d.health, 50.0)
	charge = maxf(d.charge, PULSE_COST * 2)
	armed = d.armed
	decoys = int(d.get("decoys", 2))
