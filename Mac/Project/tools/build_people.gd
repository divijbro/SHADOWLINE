extends Node
## Packs the sampled motion capture for the fighters. Run after tools/assets/people.py:
## Godot --headless --path . res://tools/run.tscn -- build_people

const DIR := "res://assets/people/"


func _ready() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "motion_raw.json"))
	var rest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "soldier_a.rest.json"))
	var sk: Skeleton3D = load(DIR + "soldier_a.glb").instantiate().find_children("*", "Skeleton3D")[0]
	var m := PeopleMotion.new()
	m.bones = PackedStringArray(raw.bones)
	# The capture is stored against the bind pose, which makes it independent of how each file turns its bones.
	var bind: Array = []
	for b in raw.bones:
		var q := _q(rest[b])
		var g := sk.get_bone_global_rest(sk.find_bone(b)).basis.get_rotation_quaternion()
		print(b, " differs from the model by ", snappedf(rad_to_deg(q.angle_to(g)), 0.1), " degrees")
		bind.append(q.inverse())
	for id in raw.clips:
		var c: Dictionary = raw.clips[id]
		var n: int = c.rows.size() - 1
		var h := PackedFloat32Array()
		var t := PackedFloat32Array()
		for i in n:
			h.append(c.rows[i][0][1])
			for j in raw.bones.size():
				var d: Quaternion = (_q(c.rows[i][1][j]) * bind[j]).normalized()
				t.append_array([d.x, d.y, d.z, d.w])
		m.clips[id] = {"seconds": c.seconds, "count": n, "height": h, "turn": t}
	print("saved ", ResourceSaver.save(m, DIR + "motion.res", ResourceSaver.FLAG_COMPRESS))
	get_tree().quit()


func _q(a: Array) -> Quaternion:
	return Quaternion(a[0], a[1], a[2], a[3]).normalized()
