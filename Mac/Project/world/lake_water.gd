class_name LakeWater
extends Node3D
## Open water with a shore. The mesh carries the depth of the ground below it, so shallows and foam need
## no depth buffer. Waves are in the shader and too small to matter to anyone standing in them.

@export var meshes: Array[Mesh] = []
## The part of the map, in metres, where the surface may be walked under.
@export var area := Rect2()
var _material: ShaderMaterial


func _ready() -> void:
	add_to_group("water")
	_material = load("res://assets/materials/water_lake.tres").duplicate()
	for m in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = _material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.ignore_occlusion_culling = true
		add_child(mi)


func surface() -> ShaderMaterial:
	return _material


## How deep a point is. Ground above the surface keeps everything on land out of it by itself.
func depth_at(p: Vector3) -> float:
	if not area.has_point(Vector2(p.x, p.z)) or p.y < global_position.y - 6.0:
		return 0.0
	return maxf(global_position.y - p.y, 0.0)
