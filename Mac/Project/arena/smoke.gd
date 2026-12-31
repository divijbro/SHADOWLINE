class_name Smoke
extends Node3D
## A cloud of smoke. It stands in the same place on every machine, hides whoever is behind or inside it from people
## and bots alike, and looks as thick on the lowest graphics level as on the highest.

const LIFE := 11.0
const GROW := 1.1
const THIN := 2.2  # the last seconds, while it fades
const REACH := 3.3
const DEEP := 1.8  # metres of smoke that hide somebody. Measured in pictures: at 1.5 part of a fighter still shows

var arena: ArenaMatch
var age := 0.0
var _puffs: Array[MeshInstance3D] = []
var _homes: Array[Vector3] = []
var _tint: Array[float] = []


static func spread(m: ArenaMatch, at: Vector3) -> void:
	var s := Smoke.new()
	s.arena = m
	m.smokes.append(s)
	m.get_parent().add_child(s)
	s.global_position = at


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 13:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/textures/smoke_puff.png")
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		if Settings.active.surface >= 1 and Settings.hardware.get("has_rd", false):
			# Melts into the ground and walls instead of ending in a line.
			mat.proximity_fade_enabled = true
			mat.proximity_fade_distance = 0.3  # more would thin the smoke in front of people too, and show them
		var n := MeshInstance3D.new()
		n.mesh = q
		# Some are mirrored, so that no two beside each other look alike.
		mat.uv1_scale.x = -1.0 if i % 2 else 1.0
		n.material_override = mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_puffs.append(n)
		# One in the middle and the rest round it, in two rings, one above the other.
		var ring := 0 if i == 0 else 1 if i < 8 else 2
		var turn := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / (7.0 if ring == 1 else 5.0) + ring)
		_homes.append(turn * [0.0, 1.75, 1.15][ring] + Vector3.UP * ([1.1, 0.85, 2.1][ring] + rng.randf_range(-0.2, 0.2)))
		_tint.append([0.86, 0.80, 1.0][ring] + rng.randf_range(-0.05, 0.05))
	_draw_cloud()


func _exit_tree() -> void:
	if is_instance_valid(arena):
		arena.smokes.erase(self)


func _physics_process(delta: float) -> void:
	age += delta
	if age >= LIFE:
		queue_free()


func _process(_delta: float) -> void:
	_draw_cloud()


## 0 before it has opened and after it is gone, 1 while it is thick.
func thickness() -> float:
	return smoothstep(0.0, GROW, age) * (1.0 - smoothstep(LIFE - THIN, LIFE, age))


func middle() -> Vector3:
	return global_position + Vector3.UP * 1.3


## Metres of smoke between two points.
func between(from: Vector3, to: Vector3) -> float:
	var r := REACH * 0.86 * thickness()
	var way := to - from
	var far := way.length()
	if r < 0.3 or far < 0.01:
		return 0.0
	way /= far
	var off := middle() - from
	var along := off.dot(way)
	var miss := off.length_squared() - along * along
	if miss >= r * r:
		return 0.0
	var half := sqrt(r * r - miss)
	return maxf(minf(along + half, far) - maxf(along - half, 0.0), 0.0)


func _draw_cloud() -> void:
	var k := thickness()
	var open := 0.35 + 0.65 * sqrt(smoothstep(0.0, GROW, age))
	var tone := color()
	for i in _puffs.size():
		var n := _puffs[i]
		var sway := Vector3(sin(age * 0.5 + i * 1.7), sin(age * 0.37 + i) * 0.5, cos(age * 0.43 + i * 2.1)) * 0.16
		n.position = _homes[i] * open + sway
		n.scale = Vector3.ONE * (3.3 + 0.5 * sin(i * 2.4)) * (open + age * 0.012)
		n.material_override.albedo_color = Color(tone * _tint[i], minf(k * 1.4, 1.0))


## Smoke takes the light of the moment, so it does not glow at night.
func color() -> Color:
	var sky: LivingSky = arena._level.living
	if sky == null or sky.state.is_empty() or sky.level.indoor:
		return Color(0.82, 0.81, 0.79)
	return (sky.state.fog as Color).lerp(Color.WHITE, 0.6) * lerpf(1.1, 0.6, sky.state.night)
