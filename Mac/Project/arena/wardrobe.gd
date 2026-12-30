class_name Wardrobe
extends RefCounted
## Uniforms and gun finishes. They change looks only, are bought with coins earned by playing, and can
## never be bought with money. Team bands stay the same on every uniform, so nobody can hide their side.

# "tones" are the light and dark parts of the cloth's own pattern. None keeps the photographed colours.
const OUTFITS: Array[Dictionary] = [
	{"id": "field", "name": "Field", "price": 0},
	{"id": "olive", "name": "Olive", "price": 150, "tones": [Color(0.42, 0.42, 0.27), Color(0.23, 0.25, 0.15)]},
	{"id": "desert", "name": "Desert", "price": 250, "tones": [Color(0.74, 0.63, 0.47), Color(0.47, 0.36, 0.25)]},
	{"id": "woodland", "name": "Woodland", "price": 350, "tones": [Color(0.38, 0.42, 0.25), Color(0.21, 0.16, 0.11)]},
	{"id": "winter", "name": "Winter", "price": 450, "tones": [Color(0.90, 0.92, 0.94), Color(0.55, 0.60, 0.66)]},
	{"id": "navy", "name": "Navy", "price": 500, "tones": [Color(0.24, 0.30, 0.41), Color(0.11, 0.14, 0.21)]},
	{"id": "midnight", "name": "Midnight", "price": 700, "tones": [Color(0.20, 0.20, 0.22), Color(0.07, 0.07, 0.08)]},
	{"id": "crimson", "name": "Crimson", "price": 900, "tones": [Color(0.50, 0.12, 0.11), Color(0.15, 0.07, 0.07)]},
	{"id": "violet", "name": "Violet", "price": 1200, "tones": [Color(0.42, 0.28, 0.56), Color(0.14, 0.10, 0.20)]},
	{"id": "gold", "name": "Gold leaf", "price": 2000, "tones": [Color(0.86, 0.64, 0.24), Color(0.13, 0.11, 0.09)]},
]
const FINISHES: Array[Dictionary] = [
	{"id": "factory", "name": "Factory", "price": 0},
	{"id": "sand", "name": "Sand", "price": 100, "tint": Color(0.62, 0.50, 0.33)},
	{"id": "forest", "name": "Forest", "price": 200, "tint": Color(0.20, 0.27, 0.14)},
	{"id": "arctic", "name": "Arctic", "price": 300, "tint": Color(0.82, 0.86, 0.90)},
	{"id": "cobalt", "name": "Cobalt", "price": 450, "tint": Color(0.07, 0.17, 0.50)},
	{"id": "blackout", "name": "Blackout", "price": 600, "tint": Color(0.035, 0.036, 0.04)},
	{"id": "ruby", "name": "Ruby", "price": 900, "tint": Color(0.45, 0.02, 0.04), "metal": 0.35},
	{"id": "gold", "name": "Solid gold", "price": 2500, "tint": Color(0.95, 0.62, 0.20), "metal": 0.45},
]
const KINDS := {"outfit": OUTFITS, "finish": FINISHES}
const PAY := {"kill": 10, "head": 5, "streak": 5, "finish": 20, "win": 50, "zone": 10, "assist": 5, "award": 15}
static var _mats: Dictionary = {}


static func index(kind: String, id: String) -> int:
	for i in KINDS[kind].size():
		if KINDS[kind][i].id == id:
			return i
	return 0


## A look is [uniform, finish] as two small numbers. It comes from other machines, so anything odd becomes plain.
static func checked(look: Variant) -> Array:
	var out := [0, 0]
	if look is Array and look.size() == 2:
		for k in 2:
			if look[k] is int and look[k] >= 0 and look[k] < [OUTFITS, FINISHES][k].size():
				out[k] = look[k]
	return out


## Coins for taking someone down.
static func reward(head: bool, streak: int) -> int:
	return PAY.kill + (PAY.head if head else 0) + (PAY.streak if streak >= 3 else 0)


## Recolours the painted parts of a gun. Barrels, grips and sights keep their own material.
static func paint(gun: MeshInstance3D, finish: int) -> void:
	if gun.mesh == null:
		return
	var f := FINISHES[clampi(finish, 0, FINISHES.size() - 1)]
	for s in gun.mesh.get_surface_count():
		var part: String = (gun.mesh as ArrayMesh).surface_get_name(s)
		var m: Material = null
		if f.has("tint") and (part.begins_with("paint_") or part.begins_with("gun_")) and part != "gun_scope":
			var key := "%s/%s" % [f.id, part]
			if not _mats.has(key):
				var made: ShaderMaterial = GunModel.material(part).duplicate()
				if part.begins_with("gun_"):
					made.set_shader_parameter("dye", Color(f.tint, 0.85))
				else:
					made.set_shader_parameter("tint", f.tint)
				if f.has("metal"):
					made.set_shader_parameter("metal_add", f.metal)
					made.set_shader_parameter("rough_mul", 0.55)
				_mats[key] = made
			m = _mats[key]
		gun.set_surface_override_material(s, m)
