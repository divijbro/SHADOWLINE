class_name Kit
extends RefCounted
## Instantiates processed kit models. tools/build_kit.gd writes the manifest and meshes.

const MANIFEST := "res://assets/meshes/manifest.json"
const MAT_DIR := "res://assets/materials/"
const TEX_DIR := "res://assets/textures/"
const HD_DIR := "res://assets/textures_hd/"
const SHARP_DIR := "res://assets/textures_2k/"
## Sets whose largest size is already 2K, so the middle level can use them from the high-resolution folder.
const SHARP_FROM_HD := ["fabric_", "metal_bare_", "metal_painted_", "snow_", "plaster_", "stone_rough_", "stone_dressed_", "cobble_", "roof_", "wood_", "brick_", "floor_check_", "timber_dark_", "planks_raw_", "tiles_clay_"]
## 0: 1K. 1: 2K on the surfaces that fill the view. 2: up to 4K.
static var _level := 0
static var _manifest: Dictionary = {}
static var _mats: Dictionary = {}
static var _glow: Dictionary = {}


static func manifest() -> Dictionary:
	if _manifest.is_empty():
		_manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return _manifest


static func material(id: String, outdoor := false) -> Material:
	var key := id + ("_snow" if outdoor else "")
	if not _mats.has(key):
		var p := MAT_DIR + key + ".tres"
		_mats[key] = load(p) if ResourceLoader.exists(p) else load(MAT_DIR + id + ".tres")
	return _mats[key]


static func level_for(q: Dictionary) -> int:
	return 2 if q.hd_textures else 1 if q.sharp_textures else 0


## Swaps every surface between the texture sizes. Only the set in use is in memory.
static func use_textures(level: int) -> void:
	if level == _level:
		return
	_level = level
	for f in ResourceLoader.list_directory(MAT_DIR):
		if f.ends_with(".tres"):
			var id := f.get_basename()
			_dress(material(id))
	for key in _mats:
		_dress(_mats[key])
	FighterBody.dress()


## A texture from whichever set is in use.
static func texture(file: String) -> Texture2D:
	return load(texture_path(file, _level))


## Where the best copy of a texture for this level is.
static func texture_path(file: String, level: int) -> String:
	if level >= 2 and ResourceLoader.exists(HD_DIR + file):
		return HD_DIR + file
	if level == 1:
		if ResourceLoader.exists(SHARP_DIR + file):
			return SHARP_DIR + file
		if SHARP_FROM_HD.any(func(s: String): return file.begins_with(s)) and ResourceLoader.exists(HD_DIR + file):
			return HD_DIR + file
	return TEX_DIR + file


static func _dress(m: Material) -> void:
	if not m is ShaderMaterial:
		return
	for u in m.shader.get_shader_uniform_list():
		var t: Variant = m.get_shader_parameter(u.name)
		if t is Texture2D and t.resource_path.contains("/textures"):
			var file: String = t.resource_path.get_file()
			var path := texture_path(file, _level)
			if ResourceLoader.exists(path) and path != t.resource_path:
				m.set_shader_parameter(u.name, load(path))


## The same surface for something that moves: its wear is fixed to the object, and it never gathers snow.
static func carried(id: String) -> Material:
	var key := id + "_carried"
	if not _mats.has(key):
		var m: Material = material(id).duplicate()
		if m is ShaderMaterial:
			m.set_shader_parameter("carried", true)
			m.set_shader_parameter("snow", 0.0)
		_mats[key] = m
	return _mats[key]


## Returns a Node3D whose children keep the names used in the model file, so scripts can animate parts.
static func build(id: String, outdoor := false) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var made := {}
	for part in manifest()[id].parts:
		var n: Node3D
		if part.mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = load(part.mesh)
			if outdoor:
				for s in mi.mesh.get_surface_count():
					mi.set_surface_override_material(s, material(part.mats[s], true))
			n = mi
		else:
			n = Node3D.new()
		n.name = part.name
		n.position = Vector3(part.pos[0], part.pos[1], part.pos[2])
		(made[part.parent] if part.parent else root).add_child(n)
		made[part.name] = n
	return root


static func aabb(id: String) -> AABB:
	var a: Array = manifest()[id].aabb
	return AABB(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]))


## Shared emissive material for a colour and strength.
static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color.to_html(), energy]
	if not _glow.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color * 0.25
		m.emission_enabled = energy > 0.0
		m.emission = color
		m.emission_energy_multiplier = energy
		m.roughness = 0.35
		_glow[key] = m
	return _glow[key]


static func set_glow(root: Node, color: Color, energy: float) -> void:
	var m := glow(color, energy)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			if src and src.resource_path.get_file().begins_with("glow"):
				mi.set_surface_override_material(s, m)


static func shape_box(size: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	return c
