class_name FighterBody
extends Node3D
## The person other people see. Legs, hips and back follow motion capture, and are then corrected so the feet
## reach the ground in a crouch or a landing. The chest turns to the aim, and both arms reach for the gun.
## Faces -Z. Everything comes from a few numbers, so the network sends no animation.

const BLUE := Color(0.20, 0.62, 1.0)
const RED := Color(1.0, 0.30, 0.16)
const PEOPLE := ["soldier_a", "soldier_d", "soldier_b", "soldier_e", "soldier_c"]
const DIR := "res://assets/people/"
# Where the grip of the gun sits from the base of the neck, in the direction of aim. +X is the fighter's left.
const GUN_AT := Vector3(-0.115, -0.035, 0.30)
## The scanned people are slim. Broad shoulders and heavy kit read better at a distance.
const BUILD := Vector3(1.13, 1.0, 1.11)
static var _scenes: Dictionary = {}
static var _mats: Dictionary = {}
static var _motion: PeopleMotion

var pitch := 0.0
var speed := Vector2.ZERO  # metres per second: sideways, forwards
var crouch := 0.0
var airborne := false
var posing := false  # holds the gun low across the body, for pictures
var color := RED
var who := 0
var look := [0, 0]  # uniform and gun finish, see Wardrobe
var _rig: Node3D
var _rig_rest: Basis
var _gun: MeshInstance3D
var _gun_index := -1
var _gait := randf()
var _fall := 0.0
var _way := 1.0  # 1 falls on the back, -1 on the face
var _turn_to := 0.0  # how far the body turns while it falls
var _slip := Vector3.ZERO  # where the push carries it
var _lift := 0.0  # how high a blast throws it
var _kick := 0.0
var _jab := 0.0  # 1 as a close strike starts, 0 when it is over
var _bend := 0.0
var _move := Vector2.ZERO
var _air := 0.0
var _was_air := false
var _land := 0.0
var _swap := 0.0
var _side := 1.0
var _clock := randf() * 9.0
var _calm := 0.0  # seconds since the last shot, which lets a runner lower the gun
var _low := 0.0
var _heading := 0.0
var _back := false
var _flash: OmniLight3D

var _man: HumanRig
var _tall := 1.0


func _init(c := RED, id := 0, wears := [0, 0]) -> void:
	color = c
	look = Wardrobe.checked(wears)
	who = posmod(id, PEOPLE.size())


func _ready() -> void:
	var id: String = PEOPLE[who]
	if not _scenes.has(id):
		_scenes[id] = load(DIR + id + ".glb")
	if _motion == null:
		_motion = load(DIR + "motion.res")
	_rig = (_scenes[id] as PackedScene).instantiate()
	_rig.rotation.y = PI  # the model faces +Z
	_rig.scale = BUILD
	_rig_rest = _rig.basis
	add_child(_rig)
	_man = HumanRig.new(_rig.find_children("*", "Skeleton3D", true, false)[0])
	_tall = _man.bind_height() / 0.895
	for m: MeshInstance3D in _rig.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _material(id, look[0], color)
		# Room for crouching, falling and reaching, so a fighter at the edge of view never vanishes.
		m.custom_aabb = AABB(Vector3(-1.2, -0.4, -1.2), Vector3(2.4, 2.6, 2.4))
	_gun = MeshInstance3D.new()
	_rig.add_child(_gun)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.75, 0.42)
	_flash.omni_range = 5.0
	_flash.light_energy = 0.0
	_flash.visible = false
	_flash.position = Vector3(0, 0.05, 0.8)
	_gun.add_child(_flash)
	carry(maxi(_gun_index, 0))


## Pass no team colour for someone who needs no band, such as the player's own arms.
static func _material(id: String, outfit: int, team := Color.TRANSPARENT) -> ShaderMaterial:
	var key := "%s/%d/%s" % [id, outfit, team.to_html()]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/soldier.gdshader")
		for k in ["albedo", "normal", "orm"]:
			m.set_shader_parameter(k + "_tex", Kit.texture("%s_%s.webp" % [id, k]))
		var tones: Array = Wardrobe.OUTFITS[outfit].get("tones", [])
		if tones:
			m.set_shader_parameter("tone_light", tones[0])
			m.set_shader_parameter("tone_dark", tones[1])
			m.set_shader_parameter("dyed", 1.0)
		if team.a > 0.0:
			m.set_shader_parameter("band", team)
			m.set_shader_parameter("banded", 1.0)
		_mats[key] = m
	return _mats[key]


## Called when the texture quality changes.
static func dress() -> void:
	for key: String in _mats:
		for k in ["albedo", "normal", "orm"]:
			_mats[key].set_shader_parameter(k + "_tex", Kit.texture("%s_%s.webp" % [key.get_slice("/", 0), k]))


func carry(i: int) -> void:
	if _gun and (i != _gun_index or _gun.mesh == null):
		_gun.mesh = GunModel.get_gun(i).mesh
		Wardrobe.paint(_gun, look[1])
		_swap = 1.0
	_gun_index = i


func muzzle() -> Vector3:
	return _gun.global_transform * (GunModel.get_gun(_gun_index).muzzle as Vector3)


## Changes clothes on the spot, for the locker's preview.
func wear(wears: Array) -> void:
	look = Wardrobe.checked(wears)
	for m: MeshInstance3D in _rig.find_children("*", "MeshInstance3D", true, false):
		if m != _gun:
			m.material_override = _material(PEOPLE[who], look[0], color)
	Wardrobe.paint(_gun, look[1])


## The middle of the head, where a headshot lands.
func head_point() -> Vector3:
	if _man == null or not _man.p.has("Head"):
		return global_position + Vector3.UP * (1.62 - crouch * 0.34) * scale.y
	return _rig.global_transform * ((_man.p["Head"] as Vector3) + (_man.g["Head"] as Quaternion) * (_man.bind["Head"] as Quaternion).inverse() * Vector3(0, 0.09, 0.02))


func strike() -> void:
	_jab = 1.0
	_calm = 0.0


func shot() -> void:
	_kick = 1.0
	_calm = 0.0
	_flash.light_energy = 2.4
	_flash.visible = true


## `push` is the way the hit was travelling, in this fighter's own space. A blast (`hard` 1) throws the body.
func fall(on: bool, push := Vector3.BACK, hard := 0.0) -> void:
	position = Vector3.ZERO
	if on:
		_side = 1.0 if randf() < 0.5 else -1.0
		push.y = 0.0
		push = push.normalized() if push.length() > 0.01 else Vector3.BACK
		_way = 1.0 if push.z > -0.25 else -1.0
		_turn_to = clampf(atan2(push.x * _way, push.z * _way), -0.9, 0.9) + randf_range(-0.2, 0.2)
		_slip = push * lerpf(randf_range(0.15, 0.45), 1.7, hard)
		_lift = 0.75 * hard
		create_tween().tween_property(self, "_fall", 1.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	else:
		_fall = 0.0


func _process(delta: float) -> void:
	if _flash.visible:
		_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 30.0)
		_flash.visible = _flash.light_energy > 0.0
	if not is_visible_in_tree():
		return
	# Everything eases towards its target, so starts, stops and changes of direction blend.
	_move = _move.lerp(speed, 1.0 - exp(-9.0 * delta))
	_bend = lerpf(_bend, crouch, 1.0 - exp(-10.0 * delta))
	_air = lerpf(_air, 1.0 if airborne else 0.0, 1.0 - exp(-(14.0 if airborne else 9.0) * delta))
	if _was_air and not airborne:
		_land = 1.0
	_was_air = airborne
	_land = lerpf(_land, 0.0, 1.0 - exp(-7.0 * delta))
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-14.0 * delta))
	_jab = maxf(_jab - delta / 0.4, 0.0)
	_swap = lerpf(_swap, 0.0, 1.0 - exp(-6.0 * delta))
	_clock += delta
	_calm += delta
	var v := _move.length()
	var go := smoothstep(0.15, 1.3, v)
	var run := smoothstep(1.7, 3.3, v)
	_low = lerpf(_low, 1.0 if posing else run * smoothstep(0.8, 1.6, _calm) * (1.0 - _bend), 1.0 - exp(-6.0 * delta))
	# The hips face the way the legs are going. Walking backwards plays the steps in reverse.
	var a := atan2(_move.x, _move.y) if v > 0.2 else 0.0
	_back = absf(a) > (1.6 if _back else 1.9)
	if _back:
		a -= PI * signf(a)
	_heading = lerp_angle(_heading, clampf(a, -1.35, 1.35), 1.0 - exp(-9.0 * delta))
	var reach := 1.0 + clampf((v - 3.0) / 4.0, 0.0, 1.0) * 0.45
	var step := lerpf(1.496, 2.357, run) * reach * _tall * maxf(go, 0.45)
	_gait = fposmod(_gait + delta * v / step * (-1.0 if _back else 1.0), 1.0)
	_legs(go, run, reach)
	_torso(go, run)
	_man.hold_gun(_gun.transform, GunModel.get_gun(_gun_index).hold)
	_man.send()
	# Falling: knees give way, then the body goes over the way it was hit, with a twist.
	if _fall > 0.0:
		var over := Basis(Vector3.UP, _turn_to * _fall) * Basis(Vector3.RIGHT, _fall * _fall * 1.56 * _way) * Basis(Vector3.BACK, _fall * 0.22 * _side)
		_rig.basis = over * _rig_rest
		position = _slip.rotated(Vector3.UP, rotation.y) * _fall
		position.y = _fall * (0.05 if _way > 0.0 else 0.07) - sin(_fall * PI) * (0.17 - _lift)
	elif _rig.basis != _rig_rest:
		_rig.basis = _rig_rest


## Reads one bone's turn from a clip, blended between samples.
func _read(clip: Dictionary, at: float, j: int) -> Quaternion:
	var n: int = clip.count
	var f := fposmod(at, 1.0) * n
	var i := int(f) % n
	var k := (i + 1) % n
	var t: PackedFloat32Array = clip.turn
	var w := _motion.bones.size() * 4
	var a := i * w + j * 4
	var b := k * w + j * 4
	return Quaternion(t[a], t[a + 1], t[a + 2], t[a + 3]).slerp(Quaternion(t[b], t[b + 1], t[b + 2], t[b + 3]), f - int(f))


func _tallness(clip: Dictionary, at: float) -> float:
	var n: int = clip.count
	var f := fposmod(at, 1.0) * n
	var i := int(f) % n
	return lerpf(clip.height[i], clip.height[(i + 1) % n], f - int(f))


func _legs(go: float, run: float, reach: float) -> void:
	var idle: Dictionary = _motion.clips.idle
	var walk: Dictionary = _motion.clips.walk
	var fast: Dictionary = _motion.clips.run
	var still: float = _clock / idle.seconds
	var turn := Quaternion(Vector3.UP, -_heading * go)
	for j in _motion.bones.size():
		var q := Quaternion.IDENTITY
		if go < 0.999:
			q = _read(idle, still, j)
		if go > 0.001:
			var m := _read(walk, _gait, j)
			if run > 0.001:
				m = m.slerp(_read(fast, _gait, j), run)
			q = q.slerp(m, go)
		var b := _motion.bones[j]
		_man.g[b] = turn * q * (_man.bind[b] as Quaternion)
	var h := lerpf(_tallness(idle, still), lerpf(_tallness(walk, _gait), _tallness(fast, _gait), run), go) * _tall
	var drop := _bend * 0.34 + _land * 0.13 + run * _bend * 0.05 + sin(_fall * PI) * 0.22
	var full := Vector3(0, h, 0)
	_man.p["Pelvis"] = Vector3(0, h - drop, 0)
	_man.place("Spine")
	var idle_k := (1.0 - go) * (1.0 - _air)
	for i in 2:
		var s: String = ["L ", "R "][i]
		var side := 1.0 if i == 0 else -1.0
		_man.place(s + "Thigh")
		var hip: Vector3 = _man.p[s + "Thigh"]
		var knee: Vector3 = hip + _man.g[s + "Thigh"] * _man.off[s + "Calf"]
		var ankle: Vector3 = knee + _man.g[s + "Calf"] * _man.off[s + "Foot"]
		# Where the capture puts the foot, before the body was lowered.
		var goal := ankle + full - (_man.p["Pelvis"] as Vector3)
		var local := turn.inverse() * (goal - full)
		local.z *= lerpf(1.0, reach, go)
		goal = full + turn * local
		# Standing: a shooter's stance, left foot leading.
		goal += Vector3(side * (0.045 + _bend * 0.03), 0, side * (0.13 + _bend * 0.15)) * idle_k
		if _air > 0.01:
			goal = goal.lerp(hip + turn * Vector3(side * 0.05, -0.62 if i == 0 else -0.72, 0.20 if i == 0 else -0.24) * _tall, _air)
		if _fall > 0.0:
			goal = goal.lerp(hip + Vector3(side * 0.14, -0.70 - side * 0.08, 0.10 + side * 0.10) * _tall, _fall)
		var ahead := turn * Vector3(side * (0.10 + _bend * 0.25), 0, 1)
		_man.bend_limb(s + "Thigh", s + "Calf", s + "Foot", goal, ahead)
		if idle_k > 0.01:
			_man.g[s + "Foot"] = Quaternion(Vector3.UP, side * 0.22 * idle_k - 0.12 * idle_k) * (_man.g[s + "Foot"] as Quaternion)


func _torso(go: float, run: float) -> void:
	var stand := 1.0 - _fall
	var look := clampf(pitch, -1.1, 1.1) * stand
	# The left shoulder leads, as when holding a long gun.
	var lean := 0.07 + run * 0.13 * (-0.4 if _back else 1.0) + _bend * 0.20 + _land * 0.12 + sin(_clock * 1.7) * 0.010
	var twist := -0.42 * stand
	var chest := Quaternion(Vector3.UP, twist) * Quaternion(Vector3.RIGHT, lean - look * 0.45)
	# Some of the captured sway stays in the back, more of it lower down.
	var sway := Quaternion.IDENTITY.slerp((_man.g["Spine2"] as Quaternion) * (_man.bind["Spine2"] as Quaternion).inverse() * Quaternion(Vector3.UP, _heading * go), 0.30 * go)
	chest = (chest * sway).normalized()
	_man.place("Spine1")
	_man.g["Spine1"] = (_man.g["Spine1"] as Quaternion).slerp(chest * (_man.bind["Spine1"] as Quaternion), 0.55)
	_man.place("Spine2")
	_man.g["Spine2"] = chest * (_man.bind["Spine2"] as Quaternion)
	_man.place("Neck")
	var head := Quaternion(Vector3.UP, -0.06) * Quaternion(Vector3.RIGHT, -look * 0.9 + 0.10 - _fall * 0.5) * Quaternion(Vector3.BACK, -0.16 * (1.0 - _low) * stand)
	_man.g["Neck"] = (chest * (_man.bind["Neck"] as Quaternion)).slerp(head * (_man.bind["Neck"] as Quaternion), 0.5)
	_man.place("Head")
	_man.g["Head"] = head * (_man.bind["Head"] as Quaternion)
	for s: String in ["L ", "R "]:
		_man.place(s + "Clavicle")
		_man.g[s + "Clavicle"] = chest * (_man.bind[s + "Clavicle"] as Quaternion)
		_man.place(s + "UpperArm")
		_man.g[s + "UpperArm"] = chest * (_man.bind[s + "UpperArm"] as Quaternion)
		_man.g[s + "Forearm"] = chest * (_man.bind[s + "Forearm"] as Quaternion)
	# The gun: at the shoulder along the aim, or low across the body while running.
	var aim := Quaternion(Vector3.UP, _low * 0.75) * Quaternion(Vector3.RIGHT, -look + _low * 0.50 + _swap * 0.55 + _fall * 0.9 - _kick * 0.05)
	var at := (_man.p["Neck"] as Vector3) + aim * (GUN_AT * _tall + Vector3(0.05, -0.12, -0.10) * _low - Vector3(0, _swap * 0.10, _kick * 0.045))
	at.y -= _fall * 0.12
	if posing:
		at += Vector3(0.02, -0.05, 0.13)  # clear of the chest, short guns too
	if _jab > 0.0:
		var out := sin(_jab * _jab * PI)
		aim = Quaternion(Vector3.UP, 0.7 * out) * aim
		at += aim * Vector3(-0.05, 0.02, 0.22) * out
	_gun.transform = Transform3D(Basis(aim), at)
