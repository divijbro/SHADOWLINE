class_name OwnHands
extends Node3D
## The player's own arms: a soldier's gloves and sleeves, wrapped around the gun in view.
## The gun and the hands move together, so the pose is worked out once for each gun.

const SHOULDERS := [Vector3(0.27, -0.24, -0.40), Vector3(-0.12, -0.26, -0.44)]  # left and right, from the gun
var _man: HumanRig


func _ready() -> void:
	var rig: Node3D = (load("res://assets/people/arms.glb") as PackedScene).instantiate()
	add_child(rig)
	_man = HumanRig.new(rig.find_children("*", "Skeleton3D", true, false)[0])
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		m.material_override = FighterBody._material("soldier_a", Wardrobe.checked(Profile.look())[0])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))


func carry(i: int) -> void:
	var hold: Vector3 = GunModel.get_gun(i).hold
	for k in 2:
		var s: String = ["L ", "R "][k]
		var hand := hold if k == 0 else HumanRig.GRIP
		# Shoulders move up behind long guns, so the hand always reaches.
		_man.p[s + "UpperArm"] = hand + ((SHOULDERS[k] as Vector3) - hand).limit_length(0.57)
		_man.g[s + "UpperArm"] = _man.bind[s + "UpperArm"]
		_man.g[s + "Forearm"] = _man.bind[s + "Forearm"]
	_man.hold_gun(Transform3D.IDENTITY, hold)
	_man.send_arms()
