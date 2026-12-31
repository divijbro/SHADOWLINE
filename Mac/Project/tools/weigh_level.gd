extends Node
## Lists what a level costs to draw: surfaces by material, and the biggest single items.
## res://tools/run.tscn -- weigh_level arena_town


func _ready() -> void:
	var id: String = OS.get_cmdline_user_args()[1]
	var root: Node = (load("res://levels/%s.tscn" % id) as PackedScene).instantiate()
	var by := {}
	var total := 0
	var shadows := 0
	for n: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = n.mesh if n is MeshInstance3D else n.multimesh.mesh if n is MultiMeshInstance3D else null
		if mesh == null:
			continue
		var kind := "%s/%s" % [n.get_parent().name, "multi" if n is MultiMeshInstance3D else "mesh"]
		if not by.has(kind):
			by[kind] = [0, 0, 0, {}]
		by[kind][0] += 1
		by[kind][1] += mesh.get_surface_count()
		total += mesh.get_surface_count()
		if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadows += mesh.get_surface_count()
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			var key := m.resource_path.get_file() if m and m.resource_path else m.resource_name if m else "none"
			by[kind][3][key] = by[kind][3].get(key, 0) + 1
	print("WEIGHT %s: %d surfaces, %d cast shadows" % [id, total, shadows])
	var kinds := by.keys()
	kinds.sort_custom(func(a, b): return by[a][1] > by[b][1])
	for k in kinds.slice(0, 25):
		print("  %5d surfaces  %4d items  %s   %d materials" % [by[k][1], by[k][0], k, by[k][3].size()])
	get_tree().quit()
