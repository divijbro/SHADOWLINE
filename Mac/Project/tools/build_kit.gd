extends Node
## Turns imported .glb kit files into material-assigned mesh resources plus a manifest.
## Run: Godot --headless --path . res://tools/run.tscn -- build_kit

const TEX := "res://assets/textures/"
# name: [texture set, uv scale, tint, normal strength, roughness multiplier, metal add, grime]
const SURFACES := {
	"concrete": ["concrete", 0.25, Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.4],
	"floor": ["floor", 0.25, Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.4],
	"paint_teal": ["metal_painted", 0.5, Color(0.17, 0.25, 0.25), 1.0, 1.0, 0.0, 0.7],
	"paint_grey": ["metal_painted", 0.5, Color(0.42, 0.45, 0.46), 1.0, 1.0, 0.0, 0.7],
	"paint_white": ["metal_painted", 0.6, Color(0.80, 0.80, 0.77), 1.0, 0.85, 0.0, 0.5],
	"paint_yellow": ["metal_painted", 0.6, Color(0.86, 0.55, 0.10), 1.0, 1.0, 0.0, 0.7],
	"paint_orange": ["metal_painted", 0.6, Color(0.80, 0.27, 0.09), 1.0, 0.95, 0.0, 0.6],
	"paint_red": ["metal_painted", 0.8, Color(0.60, 0.08, 0.05), 1.0, 0.9, 0.0, 0.5],
	"metal_dark": ["metal_painted", 0.7, Color(0.085, 0.09, 0.098), 0.8, 1.05, 0.0, 0.5],
	"metal_bare": ["metal_bare", 0.5, Color(0.80, 0.82, 0.84), 1.0, 1.1, 0.0, 0.5],
	"copper": ["metal_bare", 2.0, Color(0.85, 0.42, 0.22), 1.0, 0.8, 1.0, 0.3],
	"rust": ["rust", 0.6, Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.4],
	"rubber": ["fabric", 0.9, Color(0.45, 0.45, 0.45), 0.4, 0.8, 0.0, 0.3],
	"fabric": ["fabric", 1.6, Color(1.1, 1.15, 1.2), 1.0, 1.0, 0.0, 0.0],
	"fabric_orange": ["fabric", 1.5, Color(3.6, 1.25, 0.42), 1.0, 1.0, 0.0, 0.0],
	"armor": ["metal_painted", 0.9, Color(0.155, 0.165, 0.155), 0.8, 1.15, 0.0, 0.35],
	"armor_pale": ["metal_painted", 0.8, Color(0.36, 0.37, 0.35), 0.8, 1.1, 0.0, 0.4],
	"cloth_dark": ["fabric", 2.4, Color(0.95, 1.0, 0.98), 1.3, 1.05, 0.0, 0.25],
	"cloth_field": ["fabric", 2.4, Color(1.55, 1.58, 1.46), 1.3, 1.05, 0.0, 0.5],
	"rock": ["rock", 0.35, Color(1.15, 1.13, 1.12), 1.5, 1.0, 0.0, 0.3],
	"bark": ["bark", 0.8, Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.0],
	"planks": ["planks", 0.5, Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.5],
	"ceramic": ["metal_painted", 0.9, Color(0.40, 0.21, 0.14), 0.3, 0.45, 0.0, 0.4],
	# Old Town
	"plaster_ochre": ["plaster_ochre", 0.33, Color(0.92, 0.82, 0.68), 1.0, 1.0, 0.0, 0.5],
	"plaster_rose": ["plaster_rose", 0.33, Color(0.88, 0.74, 0.66), 1.0, 1.0, 0.0, 0.5],
	"plaster_white": ["plaster_white", 0.33, Color(0.84, 0.81, 0.75), 1.0, 1.0, 0.0, 0.6],
	"plaster_aqua": ["plaster_aqua", 0.33, Color(0.80, 0.90, 0.88), 1.0, 1.0, 0.0, 0.4],
	"plaster_broken": ["plaster_broken", 0.33, Color(0.90, 0.86, 0.80), 1.2, 1.0, 0.0, 0.4],
	"stone_rough": ["stone_rough", 0.4, Color(0.80, 0.76, 0.70), 1.3, 1.0, 0.0, 0.5],
	"stone_dressed": ["stone_dressed", 0.5, Color(0.84, 0.80, 0.73), 1.0, 1.0, 0.0, 0.5],
	"cobble": ["cobble", 0.4, Color(0.72, 0.70, 0.68), 1.3, 1.0, 0.0, 0.4],
	"cobble_fan": ["cobble_fan", 0.33, Color(0.76, 0.74, 0.72), 1.2, 1.0, 0.0, 0.4],
	"roof_clay": ["roof_clay", 0.3, Color(0.95, 0.84, 0.76), 1.6, 1.0, 0.0, 0.5],
	"wood_blue": ["wood_blue", 0.7, Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.2],
	"wood_green": ["wood_green", 0.7, Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.2],
	"wood_door": ["wood_door", 0.5, Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.2],
	"tiles_clay": ["tiles_clay", 0.5, Color(1.0, 1.0, 1.0), 1.0, 1.0, 0.0, 0.5],
	"brick_red": ["brick_red", 0.36, Color(0.92, 0.86, 0.82), 1.2, 1.0, 0.0, 0.7],
	"floor_check": ["floor_check", 0.25, Color(0.86, 0.84, 0.80), 0.8, 0.75, 0.0, 0.7],
	"timber_dark": ["timber_dark", 0.4, Color(1.0, 0.92, 0.84), 1.2, 1.0, 0.0, 0.3],
	"planks_raw": ["planks_raw", 0.4, Color(0.82, 0.76, 0.68), 1.0, 1.0, 0.0, 0.5],
	"roof_slate": ["roof_slate", 0.4, Color(0.9, 0.9, 0.92), 1.2, 1.0, 0.0, 0.4],
	"cloth_town": ["cloth_town", 1.0, Color(1.0, 1.0, 1.0), 0.8, 1.0, 0.0, 0.15],
	"paper": ["metal_painted", 0.5, Color(0.95, 0.92, 0.82), 0.2, 1.6, 0.0, 0.2],
}
## Scanned objects (tools/assets/props.py) use their own picture as it is, unless a tint is given here.
const SCANNED_TINT := {}
const SNOWLESS := ["planks", "ph_moss_rock", "fabric", "fabric_orange", "paper", "copper", "floor", "armor", "armor_pale", "cloth_dark", "cloth_field", "floor_check", "planks_raw", "plaster_ochre", "plaster_rose", "plaster_white", "plaster_aqua", "plaster_broken", "cobble", "cobble_fan", "roof_clay", "wood_blue", "wood_green", "wood_door", "tiles_clay", "cloth_town",
	"ph_street_lamp_01", "ph_street_lamp_02", "ph_wine_barrel_01", "ph_wooden_crate_01", "ph_wooden_crate_02", "ph_planter_box_02", "ph_planter_box_03", "ph_planter_pot_clay", "ph_horse_statue_01", "ph_outdoor_table_chair_set_01_chair", "ph_outdoor_table_chair_set_01_table", "ph_painted_wooden_bench", "ph_wicker_basket_01", "ph_cannon_01", "ph_coffeecart_01_cart", "ph_wooden_table_02", "ph_barrel_stove", "ph_wooden_bookshelf_worn", "ph_armchair_01", "ph_wooden_stool_02", "ph_painted_wooden_cabinet", "ph_large_castle_door", "ph_wooden_bucket_01"]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/materials"))
	_materials()
	_meshes()
	get_tree().quit()


func _materials() -> void:
	var shader: Shader = load("res://assets/shaders/surface.gdshader")
	var surfaces := SURFACES.duplicate()
	for f in DirAccess.get_files_at(TEX):
		if f.begins_with("ph_") and f.ends_with("_albedo.webp"):
			var id := f.trim_suffix("_albedo.webp")
			surfaces[id] = [id, 1.0, SCANNED_TINT.get(id, Color.WHITE), 1.0, 1.0, 0.0, 0.25]
	for id: String in surfaces:
		var s: Array = surfaces[id]
		for snow in ([0.0] if id in SNOWLESS else [0.0, 1.0]):
			var m := ShaderMaterial.new()
			m.shader = shader
			for k in ["albedo", "normal", "orm"]:
				m.set_shader_parameter(k + "_tex", load("%s%s_%s.webp" % [TEX, s[0], k]))
			m.set_shader_parameter("macro_tex", load(TEX + "macro_noise.png"))
			m.set_shader_parameter("snow_normal", load(TEX + "snow_normal.webp"))
			m.set_shader_parameter("uv_scale", s[1])
			m.set_shader_parameter("tint", s[2])
			m.set_shader_parameter("normal_strength", s[3])
			m.set_shader_parameter("rough_mul", s[4])
			m.set_shader_parameter("metal_add", s[5])
			m.set_shader_parameter("grime", s[6])
			m.set_shader_parameter("snow", snow)
			if id.begins_with("ph_"):
				m.set_shader_parameter("scanned", true)
			_save(m, id + ("_snow" if snow > 0.0 else ""))
	for c in [["grating", 0.5, 0.0, 0.35, 0.0], ["needles", 1.0, 0.012, 0.35, 0.25], ["leaf", 1.0, 0.010, 0.38, 0.55], ["tree_card", 1.0, 0.003, 0.36, 0.45], ["fern", 1.0, 0.05, 0.4, 0.4], ["tuft", 1.0, 0.16, 0.36, 0.35], ["vine", 1.0, 0.0, 0.4, 0.35]]:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/cutout.gdshader")
		for k in ["albedo", "normal", "orm"]:
			m.set_shader_parameter(k + "_tex", load("%s%s_%s.webp" % [TEX, c[0], k]))
		m.set_shader_parameter("uv_scale", c[1])
		m.set_shader_parameter("sway", c[2])
		m.set_shader_parameter("cutoff", c[3])
		m.set_shader_parameter("backlight", c[4])
		m.set_shader_parameter("macro_tex", load(TEX + "macro_noise.png"))
		if c[0] in ["leaf", "fern", "tuft", "tree_card"]:
			m.set_shader_parameter("through", Color(0.42, 0.55, 0.12))
		if c[0] == "vine":
			m.set_shader_parameter("tint", Color(0.86, 0.80, 0.80))
			m.set_shader_parameter("through", Color(0.30, 0.16, 0.12))
		if c[0] == "tuft":
			m.set_shader_parameter("reach", 30.0)
		_save(m, c[0])
	var chain := ShaderMaterial.new()
	chain.shader = load("res://assets/shaders/chainlink.gdshader")
	_save(chain, "chainlink")
	var t := ShaderMaterial.new()
	t.shader = load("res://assets/shaders/terrain.gdshader")
	for k in [["snow_a", "snow_albedo.webp"], ["snow_n", "snow_normal.webp"], ["rock_a", "rock_albedo.webp"], ["rock_n", "rock_normal.webp"], ["ground_a", "ground_albedo.webp"], ["ground_n", "ground_normal.webp"], ["ground_orm", "ground_orm.webp"], ["macro_tex", "macro_noise.png"]]:
		t.set_shader_parameter(k[0], load(TEX + k[1]))
	_save(t, "terrain")
	var g: ShaderMaterial = t.duplicate()
	for k in [["snow_a", "grass_albedo.webp"], ["snow_n", "grass_normal.webp"], ["ground_a", "trail_albedo.webp"], ["ground_n", "trail_normal.webp"], ["ground_orm", "trail_orm.webp"], ["shore_a", "shore_albedo.webp"], ["shore_n", "shore_normal.webp"]]:
		g.set_shader_parameter(k[0], load(TEX + k[1]))
	g.set_shader_parameter("grassy", true)
	g.set_shader_parameter("water_y", -0.15)
	_save(g, "terrain_grass")
	var fp := ShaderMaterial.new()
	fp.shader = load("res://assets/shaders/floor_paint.gdshader")
	fp.set_shader_parameter("macro_tex", load(TEX + "macro_noise.png"))
	_save(fp, "floor_paint")
	var w := ShaderMaterial.new()
	w.shader = load("res://assets/shaders/water.gdshader")
	w.set_shader_parameter("noise_n", load(TEX + "snow_normal.webp"))
	w.set_shader_parameter("foam_tex", load(TEX + "macro_noise.png"))
	_save(w, "water")
	var lake: ShaderMaterial = w.duplicate()
	lake.set_shader_parameter("deep", Color(0.018, 0.060, 0.070))
	lake.set_shader_parameter("shallow", Color(0.075, 0.15, 0.12))
	lake.set_shader_parameter("swell", 0.11)
	lake.set_shader_parameter("foam", 1.0)
	lake.set_shader_parameter("hill_height", 0.24)
	_save(lake, "water_lake")
	var flag := ShaderMaterial.new()
	flag.shader = load("res://assets/shaders/flag.gdshader")
	flag.set_shader_parameter("weave", load(TEX + "fabric_albedo.webp"))
	_save(flag, "flag")
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.25, 0.32, 0.34, 0.16)
	glass.roughness = 0.06
	glass.metallic_specular = 0.8
	_save(glass, "glass")
	var gd := StandardMaterial3D.new()
	gd.albedo_color = Color(0.015, 0.02, 0.025)
	gd.roughness = 0.08
	_save(gd, "glass_dark")
	for q in [["glow_lamp", Color(1.0, 0.8, 0.55), 5.0], ["glow_state", Color(1.0, 0.55, 0.15), 2.5], ["glow_eye", Color(1.0, 0.75, 0.4), 6.0], ["glow_screen", Color(0.35, 0.75, 0.75), 1.1]]:
		var e := StandardMaterial3D.new()
		e.albedo_color = q[1] * 0.25
		e.emission_enabled = true
		e.emission = q[1]
		e.emission_energy_multiplier = q[2]
		_save(e, q[0])
	for f in DirAccess.get_files_at("res://assets/textures"):
		if f.begins_with("sign_") and f.ends_with(".png"):
			var s := StandardMaterial3D.new()
			s.albedo_texture = load(TEX + f)
			s.roughness = 0.6
			_save(s, f.get_basename())


func _save(m: Material, id: String) -> void:
	var p := "res://assets/materials/%s.tres" % id
	ResourceSaver.save(m, p)
	m.take_over_path(p)


func _meshes() -> void:
	var manifest := {}
	for f in DirAccess.get_files_at("res://assets/models"):
		if not f.ends_with(".glb"):
			continue
		var id := f.get_basename()
		var scene: Node3D = (load("res://assets/models/" + f) as PackedScene).instantiate()
		var parts := []
		var box := AABB()
		var first := true
		var queue: Array = []
		for c in scene.get_children():
			queue.append([c, "", Vector3.ZERO])
		while queue:
			var e: Array = queue.pop_front()
			var n: Node3D = e[0]
			var at: Vector3 = e[2] + n.position
			var entry := {"name": str(n.name), "parent": e[1], "pos": [n.position.x, n.position.y, n.position.z], "mesh": "", "mats": []}
			if n is MeshInstance3D and n.mesh:
				var mesh: ArrayMesh = n.mesh.duplicate()
				for s in mesh.get_surface_count():
					var mat: Material = n.mesh.surface_get_material(s)
					var mn: String = mat.resource_name
					if not ResourceLoader.exists("res://assets/materials/%s.tres" % mn):
						push_error("%s uses unknown material %s" % [id, mn])
					mesh.surface_set_material(s, load("res://assets/materials/%s.tres" % mn))
					entry.mats.append(mn)
				var p := "res://assets/meshes/%s_%s.res" % [id, n.name]
				ResourceSaver.save(mesh, p, ResourceSaver.FLAG_COMPRESS)
				entry.mesh = p
				var b := mesh.get_aabb()
				b.position += at
				box = b if first else box.merge(b)
				first = false
			parts.append(entry)
			for c in n.get_children():
				if c is Node3D:
					queue.append([c, str(n.name), at])
		manifest[id] = {"parts": parts, "aabb": [box.position.x, box.position.y, box.position.z, box.size.x, box.size.y, box.size.z]}
		scene.free()
	var out := FileAccess.open("res://assets/meshes/manifest.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(manifest, "\t"))
	print("kit: %d assets" % manifest.size())
