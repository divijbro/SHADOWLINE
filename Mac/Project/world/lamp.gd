class_name Lamp
extends Node3D
## A light fixture on a named circuit. Pulsing it shorts it out for a while, which makes cover.

@export var model := "lamp_wall"
@export var color := Color(1.0, 0.72, 0.42)
@export var energy := 3.0
@export var reach := 11.0
@export var circuit := ""
@export var lit := true
@export var flicker := 0.0
@export var spot := false
@export var spot_angle := 48.0
@export var pitch := -90.0
@export var light_offset := Vector3(0, 0, 0.35)
@export var outdoor := false

var light: Light3D
var _body: Node3D
var _cone: MeshInstance3D
var _short := 0.0
var _phase := 0.0
var _shown := -1.0


func _ready() -> void:
	add_to_group("lamp")
	add_to_group("persist")
	if model:
		_body = Kit.build(model, outdoor)
		add_child(_body)
		var target := StaticBody3D.new()
		target.collision_layer = 8 | (1 if model in ["floodlight", "work_light"] else 0)
		target.collision_mask = 0
		var box := Kit.aabb(model)
		var shape: CollisionShape3D
		if model == "floodlight":
			shape = Kit.shape_box(Vector3(0.4, 7.4, 0.4))
			shape.position.y = 3.7
			var headshape := Kit.shape_box(Vector3(2.2, 0.9, 0.9))
			headshape.position.y = 7.4
			target.add_child(headshape)
		else:
			shape = Kit.shape_box(box.size + Vector3(0.15, 0.15, 0.15))
			shape.position = box.get_center()
		target.add_child(shape)
		target.set_meta("lamp", self)
		add_child(target)
	if spot:
		var s := SpotLight3D.new()
		s.spot_angle = spot_angle
		s.spot_range = reach
		s.spot_attenuation = 0.9
		s.spot_angle_attenuation = 0.7
		s.rotation_degrees = Vector3(pitch, 180.0, 0)
		light = s
	else:
		var o := OmniLight3D.new()
		o.omni_range = reach
		o.omni_attenuation = 1.25
		light = o
	light.position = light_offset
	light.light_color = color
	light.shadow_enabled = false
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.2
	light.light_volumetric_fog_energy = 1.6 if spot else 0.7
	light.distance_fade_enabled = true
	light.distance_fade_begin = 48.0
	light.distance_fade_shadow = 34.0
	light.distance_fade_length = 12.0
	add_child(light)
	if spot:
		_cone = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.18
		c.bottom_radius = tan(deg_to_rad(spot_angle * 0.72)) * reach * 0.55
		c.height = reach * 0.55
		c.cap_top = false
		c.cap_bottom = false
		c.radial_segments = 28
		_cone.mesh = c
		_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/shaders/light_cone.gdshader")
		m.set_shader_parameter("color", color)
		_cone.material_override = m
		_cone.transform = light.transform * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -c.height / 2))
		add_child(_cone)
	_phase = randf() * 60.0
	Events.circuit_changed.connect(_on_circuit)
	Events.settings_changed.connect(_quality)
	_quality()
	_show(1.0 if lit else 0.0)


func _quality() -> void:
	if _cone:
		_cone.visible = not Settings.active.volumetric and is_on()


func is_on() -> bool:
	return lit and _short <= 0.0


func _on_circuit(c: String, on: bool) -> void:
	if c == circuit and circuit != "":
		lit = on
		_show(1.0 if is_on() else 0.0)


func short_out(seconds := 25.0) -> void:
	if is_on():
		_short = seconds
		Audio.play_at("stun", global_position, -4.0, 1.2)
		_show(0.0)


func _show(k: float) -> void:
	if absf(k - _shown) < 0.02:
		return
	_shown = k
	light.light_energy = energy * k
	light.visible = k > 0.01
	if _cone:
		_cone.visible = k > 0.01 and not Settings.active.volumetric
	if _body:
		# Quantised so the shared glow materials stay few.
		Kit.set_glow(_body, color, snappedf(k, 0.25) * 5.0)


func _process(delta: float) -> void:
	if _short > 0.0:
		_short -= delta
		if _short < 1.2:
			_show(1.0 if lit and fmod(_short * 9.0, 1.0) > 0.6 else 0.0)
		if _short <= 0.0:
			_show(1.0 if lit else 0.0)
	elif lit and flicker > 0.0:
		_phase += delta
		var n := sin(_phase * 13.0) * sin(_phase * 4.7) * sin(_phase * 1.9)
		_show(1.0 - flicker if n > 0.38 else 1.0)


## Light reaching a point, 0..1+, ignoring walls. Callers check line of sight.
func at_point(p: Vector3) -> float:
	if not is_on():
		return 0.0
	var from := light.global_position
	var d := from.distance_to(p)
	if d >= reach:
		return 0.0
	var k := pow(1.0 - d / reach, 1.3) * clampf(energy / 3.0, 0.4, 2.0)
	if spot:
		var a := rad_to_deg((-light.global_basis.z).angle_to(p - from))
		k *= 1.0 - smoothstep(spot_angle * 0.75, spot_angle, a)
	return k


func save_state() -> Dictionary:
	return {"lit": lit}


func load_state(d: Dictionary) -> void:
	lit = d.get("lit", lit)
	_show(1.0 if is_on() else 0.0)
