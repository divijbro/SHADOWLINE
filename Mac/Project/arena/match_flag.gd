class_name MatchFlag
extends Node3D
## One team's flag as people see it: on its stand, on somebody's back, or on the ground.

const TALL := 2.3
const CLOTH := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform vec3 tone : source_color = vec3(0.8);
void vertex() {
	float far = UV.x;
	VERTEX.z += sin(far * 6.0 - TIME * 5.0) * 0.09 * far + sin(far * 11.0 + UV.y * 3.0 - TIME * 7.3) * 0.03 * far;
	VERTEX.y -= far * far * 0.10;
	NORMAL = normalize(vec3(-cos(far * 6.0 - TIME * 5.0) * 0.5 * far, 0.0, 1.0));
}
void fragment() {
	float weave = 0.92 + 0.08 * sin(UV.x * 420.0) * sin(UV.y * 300.0);
	float hem = step(0.03, UV.y) * step(UV.y, 0.97) * step(UV.x, 0.98);
	// Folds follow the wave, and a pale chevron makes it a banner and not a sheet.
	float fold = 0.80 + 0.20 * cos(UV.x * 6.0 - TIME * 5.0 + 0.6) + 0.06 * cos(UV.x * 11.0 + UV.y * 3.0 - TIME * 7.3);
	float bend = abs(UV.y - 0.5) * 0.45 + UV.x;
	float mark = step(0.40, bend) * step(bend, 0.50) + step(0.58, bend) * step(bend, 0.63);
	vec3 dye = mix(tone * tone * 0.75 + tone * 0.12, vec3(0.80), clamp(mark, 0.0, 1.0));
	ALBEDO = dye * weave * fold * mix(0.55, 1.0, hem);
	ROUGHNESS = 0.9;
	EMISSION = dye * fold * 0.12;
}
"""
static var _shader: Shader

var flags: Flags
var arena: ArenaMatch
var team := 0
var _cloth: ShaderMaterial
var _tone := Color.BLACK
var _pole := Node3D.new()
var _ring := MeshInstance3D.new()


func _ready() -> void:
	add_child(_pole)
	var stick := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.022
	c.bottom_radius = 0.028
	c.height = TALL
	c.radial_segments = 10
	stick.mesh = c
	stick.position.y = TALL * 0.5
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.45, 0.45, 0.47)
	steel.metallic = 0.6
	steel.roughness = 0.45
	stick.material_override = steel
	_pole.add_child(stick)
	var sheet := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.orientation = PlaneMesh.FACE_Z
	p.size = Vector2(1.05, 0.66)
	p.subdivide_width = 16
	p.subdivide_depth = 3
	sheet.mesh = p
	sheet.position = Vector3(0.54, TALL - 0.38, 0)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CLOTH
	_cloth = ShaderMaterial.new()
	_cloth.shader = _shader
	sheet.material_override = _cloth
	sheet.extra_cull_margin = 0.3
	_pole.add_child(sheet)
	# A ring on the ground marks the stand, also while the flag is away.
	var t := TorusMesh.new()
	t.inner_radius = Flags.HOME - 0.08
	t.outer_radius = Flags.HOME
	t.rings = 48
	t.ring_segments = 5
	_ring.mesh = t
	_ring.scale.y = 0.3
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	add_child(_ring)
	_ring.global_position = flags.homes[team] + Vector3.UP * 0.05


func _process(_delta: float) -> void:
	var tone := arena.color_of_team(team)
	if tone != _tone:
		_tone = tone
		_cloth.set_shader_parameter("tone", tone)
		_ring.material_override = Kit.glow(tone, 1.4)
	var by: int = flags.holder[team]
	var u: Node3D = arena.units.get(by) if by else null
	# Your own back is out of your sight. The screen says that you have it.
	_pole.visible = by != arena.me or by == 0
	if is_instance_valid(u):
		global_transform = Transform3D(Basis(Vector3.UP, u.yaw) * Basis(Vector3.RIGHT, 0.22), u.global_position + Basis(Vector3.UP, u.yaw) * Vector3(0.05, 0.55 if u.crouched else 0.85, 0.27)).scaled_local(Vector3.ONE * 0.85)
	else:
		# On the ground it leans.
		global_transform = Transform3D(Basis() if flags.home[team] else Basis(Vector3.RIGHT, 0.5), flags.at[team])
