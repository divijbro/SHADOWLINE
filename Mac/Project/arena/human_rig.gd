class_name HumanRig
extends RefCounted
## The skeleton of one person: looks up its bones once, bends limbs to a goal, and closes the hands around a gun.
## Bone directions (g) and positions (p) are in the model's own space, where +Z is forward and +X is the left.

const GRIP := Vector3(0.0, -0.075, -0.012)
var sk: Skeleton3D
var bone: Dictionary = {}
var bind: Dictionary = {}
var off: Dictionary = {}
var up: Dictionary = {}
var g: Dictionary = {}
var p: Dictionary = {}
var _wrist: Array = []


func _init(skeleton: Skeleton3D) -> void:
	sk = skeleton
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		bone[n] = i
		bind[n] = sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
		off[n] = sk.get_bone_rest(i).origin
		var parent := sk.get_bone_parent(i)
		up[n] = sk.get_bone_name(parent) if parent >= 0 else ""
	for s: String in ["L", "R"]:
		var at := func(b: String) -> Vector3: return sk.get_bone_global_rest(bone[s + " " + b]).origin
		var w: Vector3 = at.call("Hand")
		var along: Vector3 = (at.call("Finger2") - w).normalized()
		var palm: Vector3 = (at.call("Finger1") - w).cross(at.call("Finger4") - w).normalized() * (-1.0 if s == "L" else 1.0)
		_wrist.append(frame(along, palm).get_rotation_quaternion())
		# Fingers close around the grip once and stay there. The trigger finger stays straighter.
		var axis := along.cross(palm).normalized()
		for f in 5:
			var bends: Array = [[0.25, 0.35, 0.3], [0.75, 0.95, 0.6], [0.85, 1.05, 0.7], [0.9, 1.05, 0.7], [0.95, 1.05, 0.7]][f]
			if s == "R" and f == 1:
				bends = [0.35, 0.65, 0.4]
			for j in 3:
				var name := "%s Finger%d%s" % [s, f, "" if j == 0 else str(j)]
				var q: Quaternion = bind[name]
				sk.set_bone_pose_rotation(bone[name], sk.get_bone_rest(bone[name]).basis.get_rotation_quaternion() * (q.inverse() * Quaternion(axis, bends[j]) * q))


func bind_height() -> float:
	return sk.get_bone_global_rest(bone["Pelvis"]).origin.y


## Axes for a hand: Z along the fingers, Y out of the palm.
static func frame(along: Vector3, palm: Vector3) -> Basis:
	var z := along.normalized()
	var x := palm.cross(z).normalized()
	return Basis(x, z.cross(x), z)


func place(b: String) -> void:
	var parent: String = up[b]
	p[b] = (p[parent] as Vector3) + (g[parent] as Quaternion) * (off[b] as Vector3)


## Turns the two bones of a limb so its end reaches `goal`, with the joint pointing towards `pole`.
func bend_limb(top: String, mid: String, end: String, goal: Vector3, pole: Vector3) -> void:
	var from: Vector3 = p[top]
	var la: float = (off[mid] as Vector3).length()
	var lb: float = (off[end] as Vector3).length()
	var to := goal - from
	var d := clampf(to.length(), absf(la - lb) + 0.03, la + lb - 0.002)
	var dir := to.normalized()
	var out := (pole - dir * pole.dot(dir)).normalized()
	var c := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var joint := from + (dir * c + out * sqrt(1.0 - c * c)) * la
	var tip := from + dir * d
	g[top] = swing(g[top], off[mid], joint - from)
	g[mid] = swing(g[mid], off[end], tip - joint)
	p[mid] = joint
	p[end] = tip


## The smallest turn that points a bone's `along` axis at `want`.
static func swing(q: Quaternion, along: Vector3, want: Vector3) -> Quaternion:
	var a := (q * along).normalized()
	var b := want.normalized()
	if a.dot(b) < -0.9999:
		return q
	return (Quaternion(a, b) * q).normalized()


## Puts both hands on a gun. Needs the shoulders placed first.
func hold_gun(gun: Transform3D, hold: Vector3) -> void:
	for i in 2:
		var s: String = ["L ", "R "][i]
		var along := (gun.basis * (Vector3(-0.50, 0.20, 0.84) if i == 0 else Vector3(0.18, 0.12, 0.97))).normalized()
		var palm := (gun.basis * (Vector3(-0.35, 0.93, -0.05) if i == 0 else Vector3(0.97, 0.10, -0.20))).normalized()
		palm = (palm - along * palm.dot(along)).normalized()
		var grip := gun * (hold if i == 0 else GRIP)
		var wrist := grip - along * 0.085 - palm * (0.045 if i == 0 else 0.030)
		var pole := gun.basis * (Vector3(0.45, -1.0, -0.1) if i == 0 else Vector3(-0.75, -0.75, -0.15))
		bend_limb(s + "UpperArm", s + "Forearm", s + "Hand", wrist, pole)
		var hand := frame(along, palm).get_rotation_quaternion() * (_wrist[i] as Quaternion).inverse()
		# Half of the hand's roll goes into the forearm, as in a real arm.
		var fore: Quaternion = (g[s + "Forearm"] as Quaternion) * (bind[s + "Forearm"] as Quaternion).inverse()
		var axis := ((p[s + "Hand"] as Vector3) - (p[s + "Forearm"] as Vector3)).normalized()
		var rel := (hand * fore.inverse()).normalized()
		var roll := 2.0 * atan2(Vector3(rel.x, rel.y, rel.z).dot(axis), rel.w)
		g[s + "Forearm"] = Quaternion(axis, wrapf(roll, -PI, PI) * 0.5) * (g[s + "Forearm"] as Quaternion)
		g[s + "Hand"] = hand * (bind[s + "Hand"] as Quaternion)


## Hands the finished pose to the skeleton.
func send() -> void:
	if p.has("Pelvis"):
		sk.set_bone_pose_position(bone["Pelvis"], p["Pelvis"])
	for b: String in g:
		var q: Quaternion = g[b]
		var parent: String = up[b]
		if parent:
			q = (g[parent] as Quaternion).inverse() * q
		sk.set_bone_pose_rotation(bone[b], q.normalized())


## For arms without a body: places each upper arm directly, and hangs the rest from it.
func send_arms() -> void:
	for s: String in ["L ", "R "]:
		var top: int = bone[s + "UpperArm"]
		var at := sk.get_bone_global_pose(sk.get_bone_parent(top)).affine_inverse() * Transform3D(Basis(g[s + "UpperArm"] as Quaternion), p[s + "UpperArm"])
		sk.set_bone_pose_position(top, at.origin)
		sk.set_bone_pose_rotation(top, at.basis.get_rotation_quaternion())
		for b: String in [s + "Forearm", s + "Hand"]:
			sk.set_bone_pose_rotation(bone[b], ((g[up[b]] as Quaternion).inverse() * (g[b] as Quaternion)).normalized())
