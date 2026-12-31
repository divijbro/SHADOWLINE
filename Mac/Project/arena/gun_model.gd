class_name GunModel
extends RefCounted
## The ten guns, made from public-domain models by tools/assets/guns.py. The muzzle points along +Z, up is +Y
## and the origin is the top of the grip.

const DIR := "res://assets/guns/"
## muzzle and sight: how far forward shots leave, and the height of the line of sight. hold: the support hand.
## side: how far the sight sits to one side. cut: while aiming, how near to the eye the gun stops being drawn.
const SPEC := {
	"k7": {"muzzle": Vector3(0, 0.012, 0.185), "sight": 0.030, "cut": 0.26, "hold": Vector3(-0.012, -0.075, 0.012)},
	"wasp": {"muzzle": Vector3(0, 0.035, 0.24), "sight": 0.184, "hold": Vector3(0, -0.02, 0.16)},
	"kestrel": {"muzzle": Vector3(0, 0.081, 0.616), "sight": 0.137, "cut": 0.17, "hold": Vector3(0, 0.045, 0.30)},
	"trident": {"muzzle": Vector3(0, 0.049, 0.62), "sight": 0.100, "side": 0.012, "hold": Vector3(0, 0.022, 0.296)},
	"breaker": {"muzzle": Vector3(0, 0.012, 0.75), "sight": 0.030, "cut": 0.12, "hold": Vector3(0, -0.05, 0.38)},
	"avalanche": {"muzzle": Vector3(0, 0.10, 0.673), "sight": 0.165, "hold": Vector3(0, 0.03, 0.33)},
	"ridgeline": {"muzzle": Vector3(0, 0.077, 0.772), "sight": 0.163, "hold": Vector3(0, 0.022, 0.33)},
	"longline": {"muzzle": Vector3(0, -0.009, 0.895), "sight": 0.046, "hold": Vector3(0, -0.045, 0.32)},
	"sluice": {"muzzle": Vector3(0, -0.005, 0.60), "sight": 0.08, "cut": 0.15, "hold": Vector3(0, -0.045, 0.125)},
	"pulse": {"muzzle": Vector3(0, 0.045, 0.48), "sight": 0.19, "cut": 0.26, "hold": Vector3(0, -0.005, 0.27)},
}
## Colours of the painted parts. Guns with photographed surfaces are not listed.
const PAINT := {"paint_wasp": Color(0.40, 0.34, 0.24), "paint_breaker": Color(0.20, 0.10, 0.045), "paint_avalanche": Color(0.19, 0.20, 0.12)}
static var _made: Array = []
static var _mats: Dictionary = {}


## {mesh, muzzle, sight, hold}
static func get_gun(i: int) -> Dictionary:
	if _made.is_empty():
		for g in Arsenal.GUNS:
			_made.append(_load(g.id))
	return _made[posmod(i, _made.size())]


static func instance(i: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = get_gun(i).mesh
	return m


static func _load(id: String) -> Dictionary:
	var out: Dictionary = SPEC[id].duplicate()
	var scene: Node = (load(DIR + id + ".glb") as PackedScene).instantiate()
	var mesh: ArrayMesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, material(mesh.surface_get_name(s)))
	scene.free()
	out.mesh = mesh
	return out


## The surface for one part of a gun. Every one of them stays fixed to the gun as it moves.
static func material(part: String) -> Material:
	if not _mats.has(part):
		var m: Material
		if part.begins_with("gun_"):
			m = Kit.material("paint_grey").duplicate()
			for k in ["albedo", "normal", "orm"]:
				m.set_shader_parameter(k + "_tex", Kit.texture("%s_%s.webp" % [part, k]))
			if part == "gun_pulse":
				# Its own yellow camouflage would give the owner away.
				m.set_shader_parameter("dye", Color(0.42, 0.45, 0.48, 0.9))
			for v in [["tint", Color.WHITE], ["uv_scale", 1.0], ["grime", 0.15], ["snow", 0.0], ["scanned", true], ["held", true]]:
				m.set_shader_parameter(v[0], v[1])
		elif PAINT.has(part):
			m = Kit.carried("paint_grey").duplicate()
			m.set_shader_parameter("tint", PAINT[part])
			m.set_shader_parameter("uv_scale", 1.6)
		elif part == "glow":
			m = Kit.glow(Color(1.0, 0.16, 0.10), 2.2)
		else:
			m = Kit.carried(part)
		_mats[part] = m
	return _mats[part]
