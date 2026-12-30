class_name PhotoMode
extends Control
## Free camera over a frozen scene. Works with keys, mouse, controller and touch.

const REACH := 14.0
var _cam: Camera3D
var _home := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _fov := 70.0
var _bar: HBoxContainer
var _hint: Label
var _clean := false
var _drag := Vector2.ZERO
var _said := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiKit.full(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	var from: Camera3D = Game.level.player.cam
	_cam = Camera3D.new()
	_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	_cam.near = 0.05
	_cam.far = 420.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.level.add_child(_cam)
	_cam.global_transform = from.global_transform
	_home = from.global_position
	_yaw = from.global_rotation.y
	_pitch = from.global_rotation.x
	_fov = from.fov
	_cam.make_current()
	Game.level.player.set_tool_shown(false)
	var m := UiKit.margins(self)
	add_child(m)
	var v := UiKit.column(6)
	v.size_flags_vertical = SIZE_SHRINK_END
	v.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(v)
	var keys := "Drag to look, drag on the left to move" if Settings.is_touch() else "Move and look as usual   %s up   %s down   %s narrower   %s wider" % ["jump", "crouch", "focus", "sprint"].map(Settings.binding_text)
	_hint = UiKit.shadowed(UiKit.text(keys, 18, UiKit.DIM))
	v.add_child(_hint)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 30)
	v.add_child(_bar)
	var take := UiKit.button("Take picture  (%s)" % Settings.binding_text("interact") if not Settings.is_touch() else "Take picture", shoot, 22)
	_bar.add_child(take)
	_bar.add_child(UiKit.button("Done", func(): Game.leave_photo(), 22))
	for b in _bar.get_children():
		b.focus_mode = FOCUS_NONE


func _exit_tree() -> void:
	if is_instance_valid(_cam):
		_cam.queue_free()
	if is_instance_valid(Game.level) and is_instance_valid(Game.level.player):
		Game.level.player.cam.make_current()
		Game.level.player.set_tool_shown(true)


static func folder() -> String:
	if OS.has_feature("mobile") or Settings.args.has("tool"):
		return "user://photos"
	var p := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	return p + "/SHADOWLINE" if p else "user://photos"


func shoot() -> void:
	if _clean:
		return
	_clean = true
	_bar.get_parent().visible = false
	for f in 2:
		await get_tree().process_frame
	var ok := false
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var dir := folder()
		DirAccess.make_dir_recursive_absolute(dir)
		var p := "%s/shadowline_%s.png" % [dir, Time.get_datetime_string_from_system().replace(":", "-")]
		ok = img != null and img.save_png(p) == OK
		_hint.text = "Saved to %s" % ProjectSettings.globalize_path(p) if ok else "The picture could not be saved"
		_said = 4.0
	_bar.get_parent().visible = true
	_clean = false
	Audio.play("ui_click", 0.0, 1.5)
	if ok:
		Profile.unlock("photo")


func _unhandled_input(event: InputEvent) -> void:
	var k: float = 0.0006 + 0.0034 * Settings.data.controls.sensitivity
	if event is InputEventMouseMotion and not Settings.is_touch() and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or event.button_mask != 0):
		_turn(event.relative * k)
	elif event is InputEventScreenDrag:
		if event.position.x < size.x * 0.35:
			_drag += event.relative * 0.012
		else:
			_turn(event.relative * 0.004)
	elif event.is_action_pressed("interact"):
		shoot()


func _turn(by: Vector2) -> void:
	by *= _fov / 75.0
	_yaw = wrapf(_yaw - by.x, -PI, PI)
	_pitch = clampf(_pitch - by.y, -1.5, 1.5)


func _process(delta: float) -> void:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.2)
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.1)
	for id in Input.get_connected_joypads():
		v += Player.shape_stick(Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y)))
		look += Player.shape_stick(Vector2(Input.get_joy_axis(id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y)))
	_turn(look * 1.8 * delta)
	_fov = clampf(_fov + (Input.get_action_strength("sprint") - Input.get_action_strength("focus")) * 30.0 * delta, 18.0, 100.0)
	var up := Input.get_action_strength("jump") - Input.get_action_strength("crouch")
	var b := Basis.from_euler(Vector3(_pitch, _yaw, 0))
	var step := (b * Vector3(v.x, 0, v.y) + Vector3.UP * up) * 3.5 * delta + b * Vector3(_drag.x, 0, _drag.y)
	_drag = Vector2.ZERO
	# Stay near the player and out of the walls.
	var to := _cam.global_position + step
	to = _home + (to - _home).limit_length(REACH)
	if step.length() > 0.0001:
		var q := PhysicsRayQueryParameters3D.create(_cam.global_position, to + step.normalized() * 0.2, 1)
		if get_viewport().world_3d.direct_space_state.intersect_ray(q).is_empty():
			_cam.global_position = to
	_cam.global_basis = b
	_cam.fov = _fov
	if _said > 0.0:
		_said -= delta
		if _said <= 0.0:
			_hint.text = ""
