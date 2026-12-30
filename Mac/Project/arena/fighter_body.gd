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
var _head: Node3D
var _legs: Array = []
var _gun: MeshInstance3D
var _gun_index := -1
var _gait := 0.0
var _fall := 0.0
var _kick := 0.0
var _bend := 0.0
var _move := Vector2.ZERO
var _air := 0.0
var _was_air := false
var _land := 0.0
var _swap := 0.0
var _side := 1.0
var _clock := randf() * 9.0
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
		var ankle := Node3D.new()
		ankle.position.y = -0.40
		knee.add_child(ankle)
		_part(ankle, "foot")
		_legs.append([hip, knee, ankle])
	_chest = Node3D.new()
	_chest.position.y = 0.08
	_hips.add_child(_chest)
	_part(_chest, "chest")
	_aim = Node3D.new()
	_aim.position = Vector3(0, 0.42, 0)
	_chest.add_child(_aim)
	_part(_aim, "arms")
	var head := Node3D.new()
	_head = head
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
		_swap = 1.0
	_gun_index = i


func muzzle() -> Vector3:
	return _gun.global_transform * (GunModel.get_gun(_gun_index).muzzle as Vector3)


func shot() -> void:
	_kick = 1.0
	_flash.light_energy = 2.4
	_flash.visible = true


func fall(on: bool) -> void:
	if on:
		_side = 1.0 if randf() < 0.5 else -1.0
		create_tween().tween_property(self, "_fall", 1.0, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	else:
		_fall = 0.0


func _process(delta: float) -> void:
	# Everything eases towards its target, so starts, stops and changes of direction blend.
	var settle := 1.0 - exp(-9.0 * delta)
	_move = _move.lerp(speed, settle)
	_bend = lerpf(_bend, crouch, 1.0 - exp(-10.0 * delta))
	_air = lerpf(_air, 1.0 if airborne else 0.0, 1.0 - exp(-(14.0 if airborne else 9.0) * delta))
	if _was_air and not airborne:
		_land = 1.0
	_was_air = airborne
	_land = lerpf(_land, 0.0, 1.0 - exp(-7.0 * delta))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-14.0 * delta))
	_swap = lerpf(_swap, 0.0, 1.0 - exp(-6.0 * delta))
	_clock += delta
	if _flash.visible:
		_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 30.0)
		_flash.visible = _flash.light_energy > 0.0
	var v := _move.length()
	var k := smoothstep(0.15, 2.0, v)
	var run := smoothstep(2.5, 6.5, v)
	# Steps get longer and quicker with speed, and each planted foot moves back exactly as fast as the
	# body moves forward, so feet grip the ground instead of skating.
	var stance := lerpf(0.60, 0.40, run)
	var stride := lerpf(0.42, 0.92, clampf(v / 7.0, 0.0, 1.0)) * (1.0 - _bend * 0.25)
	_gait = fposmod(_gait + delta * v * stance / stride, 1.0)
	var dir := _move / maxf(v, 0.01)
	var bob := cos(_gait * TAU * 2.0) * lerpf(0.016, 0.036, run) * k
	_hips.position.y = 0.94 - _bend * 0.36 - run * 0.035 + bob - _land * 0.12 - _fall * 0.10
	_hips.position.x = sin(_gait * TAU) * 0.018 * k
	_hips.rotation.y = clampf(-dir.x * signf(dir.y + 0.01), -1.0, 1.0) * 0.38 * k + sin(_gait * TAU) * 0.10 * k
	_hips.rotation.z = cos(_gait * TAU) * 0.035 * k
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var ph := fposmod(_gait + i * 0.5, 1.0)
		var along := 0.0
		var lift := 0.0
		var toe := 0.0
		if ph < stance:
			along = lerpf(0.5, -0.5, ph / stance) * stride
			toe = -smoothstep(0.7, 1.0, ph / stance) * 0.45 * k
		else:
			var s := (ph - stance) / (1.0 - stance)
			along = lerpf(-0.5, 0.5, s * s * (3.0 - 2.0 * s)) * stride
			lift = sin(s * PI) * lerpf(0.09, 0.27, run) * k
			toe = lerpf(-0.45, 0.22, s) * k
		var idle := 1.0 - k
		var foot := Vector2(along * k * dir.x, along * k * dir.y)
		foot.y += idle * side * (0.09 + _bend * 0.16)
		foot.x += idle * side * 0.05
		# In the air one leg leads and both tuck.
		foot = foot.lerp(Vector2(0.0, 0.16 if i == 0 else -0.20), _air)
		lift = lerpf(lift, 0.24 if i == 0 else 0.12, _air)
		var down := _hips.position.y - 0.04 - 0.075 - lift
		_solve(_legs[i], foot, down, toe * (1.0 - _air) - _air * 0.35, side)
	var breath := sin(_clock * 1.7) * 0.012
	_chest.rotation = Vector3(-lerpf(0.03, 0.17, run) * k * dir.y - _bend * 0.28 - _land * 0.14 + breath, -_hips.rotation.y * 0.9 - sin(_gait * TAU) * 0.05 * k, -0.07 * k * dir.x - _hips.rotation.z * 1.4)
	_aim.rotation = Vector3(clampf(pitch, -1.1, 1.1) * (1.0 - _fall) - _chest.rotation.x * (1.0 - _fall * 0.6), -_hips.rotation.y - _chest.rotation.y, 0)
	_head.rotation = Vector3(_fall * 0.5, 0, 0.07)
	_gun.position = Vector3(0.10, -0.13 - _swap * 0.16 + bob * 0.25, -0.30 + _kick * 0.05)
	_gun.rotation.x = -_kick * 0.10 - _swap * 0.7
	# Falling: knees give way, then the body goes over backwards with a twist.
	rotation.x = _fall * _fall * 1.45
	rotation.z = _fall * 0.22 * _side
	position.y = _fall * 0.13


## Bends one leg so its ankle reaches `foot` (sideways, forwards) at `down` metres below the hip.
func _solve(leg: Array, foot: Vector2, down: float, toe: float, side: float) -> void:
	var a := 0.43
	var b := 0.40
	var roll := atan2(foot.x, down)
	var h := sqrt(down * down + foot.x * foot.x)
	var d := clampf(sqrt(h * h + foot.y * foot.y), 0.30, a + b - 0.004)
	var hip := atan2(foot.y, h) + acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var knee := acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0)) - PI
	if _fall > 0.0:
		hip = lerpf(hip, 0.35 + side * 0.2, _fall)
		knee = lerpf(knee, -0.7 + side * 0.3, _fall)
	leg[0].rotation = Vector3(hip, -_hips.rotation.y * 0.35, roll + side * 0.03)
	leg[1].rotation.x = knee
	leg[2].rotation = Vector3(clampf(-hip - knee + toe, -0.9, 0.9), 0, -roll)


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
			s.loft(Vector3(0, -0.10, 0), Vector3(0, 0.16, 0), [Vector3(0, 0.10, 0.085), Vector3(0.35, 0.172, 0.125), Vector3(0.7, 0.165, 0.12), Vector3(1, 0.150, 0.108)], "cloth_field", 0.0, 22, 0.35)
			s.loft(Vector3(0, 0.07, 0), Vector3(0, 0.125, 0), [Vector3(0, 0.172, 0.128), Vector3(0.5, 0.180, 0.136), Vector3(1, 0.172, 0.128)], "rubber", 0.0, 22, 0.35)
			s.box(Vector3(0.055, 0.045, 0.02), Vector3(0, 0.098, -0.142), "metal_bare", Vector3.ZERO, 0.3)
			for x in [-0.172, 0.172]:
				s.box(Vector3(0.062, 0.13, 0.12), Vector3(x, 0.02, 0.03), "cloth_dark", Vector3(0, 0, signf(x) * 0.08), 0.45)
				s.box(Vector3(0.066, 0.035, 0.124), Vector3(x, 0.072, 0.03), "cloth_dark", Vector3(0, 0, signf(x) * 0.08), 0.5)
			for x in [-0.085, 0.085]:
				s.box(Vector3(0.075, 0.09, 0.055), Vector3(x, 0.065, 0.140), "cloth_dark", Vector3.ZERO, 0.45)
		"thigh":
			s.loft(Vector3(0, 0.06, 0), Vector3(0, -0.44, 0), [Vector3(0, 0.080, 0.090), Vector3(0.22, 0.100, 0.108), Vector3(0.55, 0.086, 0.094), Vector3(0.85, 0.064, 0.070), Vector3(1, 0.060, 0.064)], "cloth_field", 0.012)
			s.loft(Vector3(0, -0.10, -0.052), Vector3(0, -0.31, -0.036), [Vector3(0, 0.045, 0.030), Vector3(0.12, 0.066, 0.052), Vector3(0.8, 0.056, 0.048), Vector3(1, 0.036, 0.026)], "armor", 0.0, 18, 0.6)
			s.box(Vector3(0.18, 0.022, 0.19), Vector3(0, -0.155, 0), "rubber", Vector3.ZERO, 0.8)
		"shin":
			s.ball(0.062, Vector3.ZERO, "cloth_field")
			s.loft(Vector3(0, 0.01, 0), Vector3(0, -0.40, 0), [Vector3(0, 0.058, 0.062), Vector3(0.28, 0.064, 0.074), Vector3(0.7, 0.050, 0.056), Vector3(1, 0.050, 0.056)], "cloth_field", -0.012)
			s.loft(Vector3(0, 0.075, -0.034), Vector3(0, -0.075, -0.034), [Vector3(0, 0.026, 0.020), Vector3(0.2, 0.052, 0.042), Vector3(0.55, 0.056, 0.050), Vector3(1, 0.030, 0.022)], "armor_pale", 0.0, 18, 0.5)
			s.loft(Vector3(0, -0.10, -0.030), Vector3(0, -0.345, -0.022), [Vector3(0, 0.040, 0.030), Vector3(0.12, 0.058, 0.050), Vector3(0.75, 0.048, 0.042), Vector3(1, 0.034, 0.026)], "armor", 0.0, 18, 0.6)
			s.loft(Vector3(0, -0.29, 0.004), Vector3(0, -0.42, 0), [Vector3(0, 0.054, 0.060), Vector3(0.5, 0.060, 0.068), Vector3(1, 0.056, 0.066)], "rubber")
		"foot":
			s.loft(Vector3(0, -0.012, 0.085), Vector3(0, -0.028, -0.185), [Vector3(0, 0.034, 0.030), Vector3(0.12, 0.046, 0.048), Vector3(0.4, 0.048, 0.054), Vector3(0.75, 0.053, 0.036), Vector3(0.93, 0.045, 0.028), Vector3(1, 0.026, 0.016)], "rubber", 0.0, 18, 0.35)
			s.box(Vector3(0.108, 0.026, 0.285), Vector3(0, -0.062, -0.050), "metal_dark", Vector3.ZERO, 0.6)
		"chest":
			s.loft(Vector3(0, 0.0, 0), Vector3(0, 0.50, 0), [Vector3(0, 0.150, 0.108), Vector3(0.25, 0.158, 0.112), Vector3(0.6, 0.196, 0.132), Vector3(0.82, 0.186, 0.118), Vector3(0.94, 0.120, 0.086), Vector3(1, 0.070, 0.066)], "cloth_field", 0.0, 24, 0.4)
			# Plate carrier, front and back, with pouches and straps
			s.loft(Vector3(0, 0.13, -0.052), Vector3(0, 0.455, -0.044), [Vector3(0, 0.110, 0.070), Vector3(0.1, 0.150, 0.096), Vector3(0.6, 0.160, 0.106), Vector3(0.86, 0.122, 0.092), Vector3(1, 0.088, 0.064)], "armor", 0.0, 24, 0.7)
			s.loft(Vector3(0, 0.13, 0.055), Vector3(0, 0.455, 0.045), [Vector3(0, 0.110, 0.066), Vector3(0.1, 0.148, 0.088), Vector3(0.7, 0.155, 0.094), Vector3(1, 0.086, 0.062)], "armor", 0.0, 24, 0.7)
			for x in [-0.088, 0.0, 0.088]:
				s.box(Vector3(0.076, 0.125, 0.045), Vector3(x, 0.185, -0.160), "cloth_dark", Vector3(-0.05, 0, 0), 0.4)
				s.box(Vector3(0.079, 0.036, 0.050), Vector3(x, 0.240, -0.160), "cloth_dark", Vector3(-0.05, 0, 0), 0.5)
			for y in [0.300, 0.335]:
				s.box(Vector3(0.235, 0.014, 0.012), Vector3(0, y, -0.158), "rubber", Vector3.ZERO, 0.4)
			for x in [-0.108, 0.108]:
				s.box(Vector3(0.052, 0.035, 0.225), Vector3(x, 0.462, 0.0), "rubber", Vector3(0, 0, -signf(x) * 0.30), 0.5)
				s.box(Vector3(0.075, 0.13, 0.17), Vector3(x * 1.62, 0.185, 0.0), "cloth_dark", Vector3(0, 0, -signf(x) * 0.1), 0.45)
			s.box(Vector3(0.050, 0.095, 0.036), Vector3(0.118, 0.375, -0.150), "metal_dark", Vector3(-0.1, 0, 0), 0.35)
			s.bar(Vector3(0.132, 0.42, -0.150), Vector3(0.137, 0.60, -0.135), 0.0045, 0.003, "rubber", 6)
			# Backpack
			s.box(Vector3(0.25, 0.32, 0.12), Vector3(0, 0.30, 0.195), "cloth_dark", Vector3(0.04, 0, 0), 0.42)
			s.box(Vector3(0.19, 0.13, 0.055), Vector3(0, 0.235, 0.265), "cloth_dark", Vector3.ZERO, 0.45)
			s.loft(Vector3(-0.15, 0.485, 0.185), Vector3(0.15, 0.485, 0.185), [Vector3(0, 0.050, 0.050), Vector3(0.05, 0.058, 0.058), Vector3(0.95, 0.058, 0.058), Vector3(1, 0.050, 0.050)], "cloth_field", 0.0, 16)
			s.box(Vector3(0.085, 0.020, 0.010), Vector3(-0.055, 0.378, -0.156), team)
			s.box(Vector3(0.12, 0.022, 0.010), Vector3(0, 0.375, 0.258), team)
		"arms":
			for x in [-1.0, 1.0]:
				var shoulder := Vector3(x * 0.205, 0.0, 0.0)
				var elbow := Vector3(x * 0.275, -0.245, -0.07) if x > 0 else Vector3(-0.235, -0.20, -0.21)
				var hand := Vector3(0.10, -0.205, -0.285) if x > 0 else Vector3(0.055, -0.165, -0.57)
				s.ball(0.082, shoulder, "cloth_field")
				s.loft(shoulder, elbow, [Vector3(0, 0.074, 0.076), Vector3(0.35, 0.066, 0.070), Vector3(0.8, 0.050, 0.053), Vector3(1, 0.049, 0.051)], "cloth_field")
				s.ball(0.050, elbow, "cloth_field")
				s.loft(elbow, hand, [Vector3(0, 0.049, 0.050), Vector3(0.3, 0.052, 0.054), Vector3(0.8, 0.036, 0.038), Vector3(1, 0.034, 0.036)], "cloth_field")
				# Shoulder cap, elbow pad and forearm guard
				s.box(Vector3(0.115, 0.165, 0.165), shoulder + Vector3(x * 0.032, -0.018, 0), "armor", Vector3(0, 0, x * 0.22), 0.75)
				s.box(Vector3(0.010, 0.050, 0.070), shoulder + Vector3(x * 0.090, -0.020, 0), team, Vector3(0, 0, x * 0.22), 0.5)
				s.ball(0.058, elbow + Vector3(x * 0.006, -0.006, 0.010), "armor_pale", Vector3(0.9, 1.0, 0.9))
				s.loft(elbow.lerp(hand, 0.28), elbow.lerp(hand, 0.78), [Vector3(0, 0.050, 0.050), Vector3(0.12, 0.059, 0.060), Vector3(0.85, 0.047, 0.048), Vector3(1, 0.039, 0.040)], "armor", 0.0, 16, 0.4)
				# Gloves: a palm, a thumb and four curled fingers
				s.box(Vector3(0.070, 0.075, 0.090), hand, "rubber", Vector3(0.2, 0, 0), 0.7)
				for f in 4:
					var root := hand + Vector3(-x * 0.030, 0.022 - f * 0.018, -0.030)
					s.bar(hand + Vector3(x * 0.030, 0.022 - f * 0.018, -0.030), root + Vector3(0, 0, -0.018), 0.011, 0.010, "rubber", 8)
					s.ball(0.011, root + Vector3(0, 0, -0.018), "rubber")
				s.bar(hand + Vector3(0, 0.03, 0.02), hand + Vector3(-x * 0.030, 0.042, -0.032), 0.012, 0.010, "rubber", 8)
		"head":
			s.loft(Vector3(0, -0.10, 0.012), Vector3(0, 0.07, 0.0), [Vector3(0, 0.066, 0.068), Vector3(0.5, 0.054, 0.058), Vector3(1, 0.058, 0.062)], "cloth_dark")
			# Face wrap, goggles and helmet
			s.loft(Vector3(0, 0.022, -0.014), Vector3(0, 0.20, -0.006), [Vector3(0, 0.046, 0.052), Vector3(0.25, 0.068, 0.082), Vector3(0.7, 0.078, 0.094), Vector3(1, 0.070, 0.086)], "cloth_dark", 0.0, 22)
			s.box(Vector3(0.150, 0.060, 0.050), Vector3(0, 0.138, -0.086), "rubber", Vector3.ZERO, 0.7)
			s.box(Vector3(0.128, 0.038, 0.030), Vector3(0, 0.139, -0.104), "visor", Vector3.ZERO, 0.75)
			s.loft(Vector3(0, 0.150, 0.008), Vector3(0, 0.292, 0.004), [Vector3(0, 0.104, 0.126), Vector3(0.12, 0.110, 0.134), Vector3(0.45, 0.105, 0.128), Vector3(0.78, 0.078, 0.096), Vector3(0.95, 0.036, 0.045), Vector3(1, 0.006, 0.008)], "armor", 0.0, 26, 0.12)
			s.box(Vector3(0.190, 0.014, 0.060), Vector3(0, 0.171, -0.118), "armor", Vector3(0.16, 0, 0), 0.8)
			for x in [-1.0, 1.0]:
				s.box(Vector3(0.030, 0.085, 0.080), Vector3(x * 0.094, 0.125, 0.018), "metal_dark", Vector3(0, 0, x * 0.04), 0.7)
				s.box(Vector3(0.012, 0.018, 0.110), Vector3(x * 0.110, 0.196, 0.0), "metal_dark", Vector3.ZERO, 0.3)
				s.bar(Vector3(x * 0.088, 0.10, 0.0), Vector3(x * 0.030, 0.022, -0.055), 0.006, 0.006, "rubber", 6)
			s.box(Vector3(0.040, 0.034, 0.022), Vector3(0, 0.232, -0.112), "metal_dark", Vector3(-0.35, 0, 0), 0.4)
			s.box(Vector3(0.060, 0.016, 0.012), Vector3(0, 0.200, 0.134), team)
			s.box(Vector3(0.040, 0.010, 0.010), Vector3(0.096, 0.226, -0.030), team, Vector3(0, 0.2, 0))
	var mesh := s.done()
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) is StandardMaterial3D and mesh.surface_get_material(i) != Shapes.visor():
			mesh.surface_set_material(i, Kit.glow(color, 1.7))
	return mesh
