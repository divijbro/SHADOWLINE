extends Node
## Lists good places for fuel barrels: beside a wall, open on the other side, away from spawns and medical kits.
## Run: godot --headless --path . res://tools/run.tscn -- find_places


func _ready() -> void:
	for id in ["arena_town", "arena_hall", "arena_yard", "arena_lake", "arena_port"]:
		var level: Level = (load("res://levels/%s.tscn" % id) as PackedScene).instantiate()
		add_child(level)
		for f in 20:
			await get_tree().physics_frame
		var map := level.get_world_3d().navigation_map
		var space := level.get_world_3d().direct_space_state
		var box := AABB(level.spawns[0].origin, Vector3.ZERO)
		for s in level.spawns:
			box = box.expand(s.origin)
		var good: Array = []
		for x in range(int(box.position.x) - 2, int(box.end.x) + 3):
			for z in range(int(box.position.z) - 2, int(box.end.z) + 3):
				for h in [0.3, 1.4, 4.4]:
					var at := NavigationServer3D.map_get_closest_point(map, Vector3(x, h, z))
					if Vector2(at.x - x, at.z - z).length() > 0.7:
						continue
					var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.8, 1))
					if down.is_empty() or down.normal.y < 0.98:
						continue
					at = down.position
					for k in 8:
						var d := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 4)
						var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.7, at + Vector3.UP * 0.7 + d * 1.3, 1))
						if wall.is_empty() or absf(wall.normal.y) > 0.1 or d.dot(-wall.normal) < 0.95:
							continue
						var spot: Vector3 = Vector3(wall.position.x, at.y, wall.position.z) + wall.normal * 0.42
						var open := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.7, spot + Vector3.UP * 0.7 + wall.normal * 5.0, 1))
						if not open.is_empty():
							continue
						var q := PhysicsShapeQueryParameters3D.new()
						var c := CylinderShape3D.new()
						c.radius = 0.34
						c.height = 0.8
						q.shape = c
						q.transform.origin = spot + Vector3.UP * 0.48
						q.collision_mask = 1
						if not space.intersect_shape(q, 1).is_empty():
							continue
						if level.spawns.any(func(s: Transform3D): return s.origin.distance_to(spot) < 5.0) or level.supplies.any(func(s: Vector3): return s.distance_to(spot) < 4.0):
							continue
						good.append(spot)
						break
		# Spread out: always the one farthest from those already picked, starting near the middle.
		var picked: Array = []
		var middle := box.get_center()
		good.sort_custom(func(a, b): return a.distance_to(middle) < b.distance_to(middle))
		while picked.size() < 7 and not good.is_empty():
			var best: Vector3 = good[0]
			var far := -1.0
			if picked:
				for g in good:
					var near := 1e9
					for p in picked:
						near = minf(near, g.distance_to(p))
					near -= maxf(g.distance_to(middle) - 20.0, 0.0)
					if near > far:
						far = near
						best = g
			picked.append(best)
			good.erase(best)
		print('\t"%s": [%s],' % [id, ", ".join(picked.map(func(p): return "Vector3(%.2f, %.2f, %.2f)" % [p.x, p.y, p.z]))])
		level.queue_free()
		await get_tree().process_frame
	get_tree().quit()
