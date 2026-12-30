class_name FighterBody
extends Node3D
## The figure other people see: an armoured line trooper with moving legs, an aiming upper body and the
## gun they are carrying. Faces -Z. Everything is posed from a few numbers, so the network sends no animation.

const BLUE := Color(0.20, 0.62, 1.0)
const RED := Color(1.0, 0.30, 0.16)
static var _cache: Dictionary = {}

var pitch := 0.0
var speed := Vector2.ZERO  # metres per second: sideways, forwards
var crouch := 0.0
var airborne := false
var color := RED
var _hips: Node3D
var _chest: Node3D
var _aim: Node3D
var _legs: Array = []
var _gun: MeshInstance3D
var _gun_index := -1
var _gait := 0.0
var _fall := 0.0
var _kick := 0.0
var _bend := 0.0
var _flash: OmniLight3D


func _init(c := RED) -> void:
	color = c


func _ready() -> void:
	_hips = Node3D.new()
	_hips.position.y = 0.94
	add_child(_hips)
	_part(_hips, "pelvis")
	for x in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(x * 0.105, -0.04, 0)
		_hips.add_child(hip)
		_part(hip, "thigh")
		var knee := Node3D.new()
		knee.position.y = -0.43
		hip.add_child(knee)
		_part(knee, "shin")
		_legs.append([hip, knee])
	_chest = Node3D.new()
	_chest.position.y = 0.08
	_hips.add_child(_chest)
	_part(_chest, "chest")
	_aim = Node3D.new()
	_aim.position = Vector3(0, 0.42, 0)
	_chest.add_child(_aim)
	_part(_aim, "arms")
	var head := Node3D.new()
	head.position = Vector3(0, 0.075, -0.015)
	_aim.add_child(head)
	_part(head, "head")
	_gun = MeshInstance3D.new()
	_gun.rotation.y = PI
	_gun.position = Vector3(0.10, -0.13, -0.30)
	_aim.add_child(_gun)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.75, 0.42)
	_flash.omni_range = 5.0
	_flash.light_energy = 0.0
	_flash.visible = false
	_flash.position = Vector3(0.1, -0.1, -1.0)
	_aim.add_child(_flash)
	carry(maxi(_gun_index, 0))


func carry(i: int) -> void:
	if _gun and (i != _gun_index or _gun.mesh == null):
		_gun.mesh = GunModel.get_gun(i).mesh
		_kick = 1.4
	_gun_index = i


func muzzle() -> Vector3:
	return _gun.global_transform * (GunModel.get_gun(_gun_index).muzzle as Vector3)


func shot() -> void:
	_kick = 1.0
	_flash.light_energy = 2.4
	_flash.visible = true


func fall(on: bool) -> void:
	if on:
		create_tween().tween_property(self, "_fall", 1.0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	else:
		_fall = 0.0


func _process(delta: float) -> void:
	var v := speed.length()
	_gait += delta * v * 2.5
	_bend = lerpf(_bend, crouch, 1.0 - exp(-10.0 * delta))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-14.0 * delta))
	if _flash.visible:
		_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 30.0)
		_flash.visible = _flash.light_energy > 0.0
	var k := clampf(v / 5.0, 0.0, 1.0)
	_hips.position.y = 0.94 - _bend * 0.36 + absf(sin(_gait)) * 0.04 * k
	# Legs swing along the direction of travel, so sideways steps look like steps.
	var dir := speed / maxf(v, 0.01)
	for i in 2:
		var ph := _gait + i * PI
		var swing := sin(ph) * 0.62 * k
		var hip: Node3D = _legs[i][0]
		var knee: Node3D = _legs[i][1]
		var tuck := 0.5 if airborne else 0.0
		hip.rotation = Vector3(swing * dir.y + _bend * 0.95 + tuck, 0, swing * dir.x * 0.7)
		knee.rotation.x = -maxf(cos(ph), 0.0) * 0.95 * k - _bend * 1.55 - tuck * 1.6
	_chest.rotation = Vector3(-0.10 * k * dir.y - _bend * 0.28, sin(_gait) * 0.07 * k, -0.06 * k * dir.x)
	_aim.rotation.x = clampf(pitch, -1.1, 1.1) + _bend * 0.28 + 0.1 * k * dir.y
	_gun.position.z = -0.30 + _kick * 0.05
	_gun.rotation.x = -_kick * 0.10
	rotation.x = _fall * 1.45
	position.y = _fall * 0.16


func _part(parent: Node3D, id: String) -> void:
	var key := id + color.to_html()
	if not _cache.has(key):
		_cache[key] = _sculpt(id)
	var m := MeshInstance3D.new()
	m.mesh = _cache[key]
	parent.add_child(m)


func _sculpt(id: String) -> ArrayMesh:
	var s := Shapes.Sculpt.new()
	var team := "glow"
	match id:
		"pelvis":
			s.box(Vector3(0.30, 0.20, 0.21), Vector3(0, 0.02, 0), "fabric", Vector3.ZERO, 0.5)
			s.box(Vector3(0.33, 0.055, 0.24), Vector3(0, 0.09, 0), "rubber", Vector3.ZERO, 0.4)
			for x in [-0.17, 0.17]:
				s.box(Vector3(0.05, 0.12, 0.13), Vector3(x, 0.03, 0.01), "metal_dark")
			s.box(Vector3(0.10, 0.08, 0.05), Vector3(0, 0.06, 0.13), "metal_dark")
		"thigh":
			s.bar(Vector3.ZERO, Vector3(0, -0.42, 0), 0.088, 0.062, "fabric")
			s.box(Vector3(0.12, 0.22, 0.06), Vector3(0, -0.20, -0.062), "paint_grey", Vector3(-0.05, 0, 0), 0.4)
		"shin":
			s.ball(0.066, Vector3.ZERO, "fabric")
			s.box(Vector3(0.11, 0.12, 0.07), Vector3(0, 0.0, -0.052), "metal_dark", Vector3.ZERO, 0.45)
			s.bar(Vector3.ZERO, Vector3(0, -0.38, 0.01), 0.060, 0.048, "fabric")
			s.box(Vector3(0.105, 0.25, 0.06), Vector3(0, -0.20, -0.045), "paint_grey", Vector3.ZERO, 0.4)
			s.box(Vector3(0.105, 0.095, 0.27), Vector3(0, -0.415, -0.045), "rubber", Vector3.ZERO, 0.4)
			s.box(Vector3(0.016, 0.16, 0.012), Vector3(0, -0.20, -0.078), team)
		"chest":
			s.box(Vector3(0.31, 0.24, 0.20), Vector3(0, 0.10, 0), "fabric", Vector3.ZERO, 0.5)
			s.box(Vector3(0.41, 0.31, 0.25), Vector3(0, 0.29, 0), "fabric", Vector3.ZERO, 0.5)
			s.box(Vector3(0.35, 0.27, 0.09), Vector3(0, 0.30, -0.105), "paint_grey", Vector3(0.06, 0, 0), 0.35)
			s.box(Vector3(0.27, 0.12, 0.07), Vector3(0, 0.12, -0.10), "metal_dark", Vector3.ZERO, 0.35)
			s.box(Vector3(0.30, 0.36, 0.13), Vector3(0, 0.28, 0.16), "metal_dark", Vector3.ZERO, 0.3)
			for x in [-0.08, 0.08]:
				s.bar(Vector3(x, 0.12, 0.25), Vector3(x, 0.44, 0.25), 0.042, 0.042, "paint_grey", 14)
				s.box(Vector3(0.05, 0.30, 0.015), Vector3(x * 1.75, 0.33, -0.142), "rubber", Vector3(0.06, 0, 0))
			s.box(Vector3(0.17, 0.018, 0.012), Vector3(0, 0.37, -0.152), team)
			s.box(Vector3(0.022, 0.26, 0.012), Vector3(0, 0.28, 0.296), team)
		"arms":
			for x in [-1.0, 1.0]:
				var shoulder := Vector3(x * 0.225, 0.0, 0.0)
				var elbow := Vector3(x * 0.27, -0.24, -0.10) if x > 0 else Vector3(-0.24, -0.20, -0.22)
				var hand := Vector3(0.10, -0.20, -0.29) if x > 0 else Vector3(0.06, -0.16, -0.58)
				s.ball(0.078, shoulder, "fabric")
				s.box(Vector3(0.15, 0.14, 0.18), shoulder + Vector3(x * 0.025, 0.02, 0), "paint_grey", Vector3(0, 0, -x * 0.35), 0.45)
				s.box(Vector3(0.012, 0.06, 0.11), shoulder + Vector3(x * 0.102, 0.0, 0), team, Vector3(0, 0, -x * 0.35))
				s.bar(shoulder, elbow, 0.058, 0.048, "fabric")
				s.ball(0.052, elbow, "metal_dark")
				s.bar(elbow, hand, 0.050, 0.038, "fabric")
				s.bar(elbow.lerp(hand, 0.25), elbow.lerp(hand, 0.8), 0.056, 0.047, "paint_grey")
				s.box(Vector3(0.075, 0.075, 0.10), hand, "rubber", Vector3.ZERO, 0.5)
		"head":
			s.bar(Vector3(0, -0.12, 0.01), Vector3(0, 0.04, 0), 0.058, 0.055, "fabric")
			s.box(Vector3(0.215, 0.25, 0.265), Vector3(0, 0.13, 0), "paint_grey", Vector3.ZERO, 0.62)
			s.box(Vector3(0.17, 0.10, 0.10), Vector3(0, 0.045, -0.095), "metal_dark", Vector3.ZERO, 0.45)
			s.box(Vector3(0.195, 0.062, 0.12), Vector3(0, 0.142, -0.088), "rubber", Vector3.ZERO, 0.4)
			s.box(Vector3(0.165, 0.026, 0.02), Vector3(0, 0.145, -0.146), team, Vector3.ZERO, 0.5)
			for x in [-0.112, 0.112]:
				s.bar(Vector3(x * 0.85, 0.12, 0.02), Vector3(x * 1.08, 0.12, 0.02), 0.042, 0.036, "metal_dark")
	var mesh := s.done()
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) is StandardMaterial3D:
			mesh.surface_set_material(i, Kit.glow(color, 2.6))
	return mesh
