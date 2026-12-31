extends Node
## Bakes one bounce of lamp light into a probe grid per interior level.
## Run after build_levels: Godot --headless --path . res://tools/run.tscn -- bake_light [level]

const BOXES := {
	"long_gallery": AABB(Vector3(-1, 0.0, -1), Vector3(54, 12, 106)),
	"arena_hall": AABB(Vector3(-1, 0.0, -1), Vector3(50, 8, 38)),
	"undertow": AABB(Vector3(-1, 0.0, -1), Vector3(58, 8, 63)),
}
const STEP := 2.0
const RAYS := 40


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for id: String in ([args[1]] if args.size() > 1 else BOXES.keys()):
		await _bake(id, BOXES[id])
	get_tree().quit()


func _bake(id: String, box: AABB) -> void:
	var level: Node3D = (load("res://levels/%s.tscn" % id) as PackedScene).instantiate()
	add_child(level)
	for f in 3:
		await get_tree().physics_frame
	var space := level.get_world_3d().direct_space_state
	var lamps := get_tree().get_nodes_in_group("lamp").filter(func(l): return l.circuit == "" and l.lit and level.is_ancestor_of(l))
	var n := Vector3i((box.size / STEP).ceil()) + Vector3i.ONE
	var dirs: Array[Vector3] = []
	for i in RAYS:
		var y := 1.0 - 2.0 * (i + 0.5) / RAYS
		var a := i * 2.399963
		dirs.append(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
	var light: Array[Vector3] = []
	var valid := PackedByteArray()
	var inside := PhysicsPointQueryParameters3D.new()
	inside.collision_mask = 1
	for z in n.z:
		for y in n.y:
			for x in n.x:
				var p := box.position + Vector3(x, y, z) * STEP
				p.y = maxf(p.y, 0.25)
				inside.position = p
				var sum := Vector3.ZERO
				var ok := space.intersect_point(inside, 1).is_empty()
				var hits := 0
				if ok:
					for d in dirs:
						var q := PhysicsRayQueryParameters3D.create(p, p + d * 22.0, 1)
						var h := space.intersect_ray(q)
						if h.is_empty():
							continue
						hits += 1
						var s: Vector3 = h.position + h.normal * 0.05
						for l in lamps:
							var k: float = l.at_point(s)
							if k <= 0.01:
								continue
							var from: Vector3 = l.light.global_position
							var facing := maxf(h.normal.dot((from - s).normalized()), 0.0)
							if facing <= 0.0 or not space.intersect_ray(PhysicsRayQueryParameters3D.create(s, from.move_toward(s, 0.5), 1)).is_empty():
								continue
							sum += Vector3(l.color.r, l.color.g, l.color.b) * k * facing
					ok = hits > RAYS / 2
				light.append(sum / RAYS)
				valid.append(1 if ok else 0)
	# Probes buried in walls copy their neighbours, so surfaces never sample darkness.
	for pass_n in 3:
		var next := valid.duplicate()
		for z in n.z:
			for y in n.y:
				for x in n.x:
					var i := x + n.x * (y + n.y * z)
					if valid[i]:
						continue
					var sum := Vector3.ZERO
					var c := 0
					for o in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
						var q: Vector3i = Vector3i(x, y, z) + o
						if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= n.x or q.y >= n.y or q.z >= n.z:
							continue
						var j: int = q.x + n.x * (q.y + n.y * q.z)
						if valid[j]:
							sum += light[j]
							c += 1
					if c:
						light[i] = sum / c
						next[i] = 1
		valid = next
	var bytes := PackedByteArray()
	bytes.resize(light.size() * 8)
	var peak := 0.0
	for i in light.size():
		peak = maxf(peak, light[i].length())
		bytes.encode_half(i * 8, light[i].x)
		bytes.encode_half(i * 8 + 2, light[i].y)
		bytes.encode_half(i * 8 + 4, light[i].z)
		bytes.encode_half(i * 8 + 6, 1.0)
	var b := BakedLight.new()
	b.cells = n
	# Sample positions sit at texel centres.
	b.origin = box.position - Vector3.ONE * STEP * 0.5
	b.extent = Vector3(n) * STEP
	b.data = bytes
	ResourceSaver.save(b, "res://levels/%s/baked_light.res" % id, ResourceSaver.FLAG_COMPRESS)
	print("baked %s: %s probes, %d lamps, peak %.3f" % [id, n, lamps.size(), peak])
	level.queue_free()
	await get_tree().process_frame
