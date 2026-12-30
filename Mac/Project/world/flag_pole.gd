class_name FlagPole
extends Node3D
## A pole with a flag that shows everyone the wind.

@export var color := Color(0.55, 0.09, 0.07)
@export var height := 7.0


func _ready() -> void:
	var pole := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.035
	c.bottom_radius = 0.06
	c.height = height
	c.radial_segments = 8
	c.rings = 0
	c.material = Kit.material("metal_bare")
	pole.mesh = c
	pole.position.y = height * 0.5
	add_child(pole)
	var flag := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.orientation = PlaneMesh.FACE_Z
	q.size = Vector2(1.5, 0.9)
	q.subdivide_width = 14
	q.subdivide_depth = 3
	flag.mesh = q
	var m: ShaderMaterial = load("res://assets/materials/flag.tres").duplicate()
	m.set_shader_parameter("color", color)
	flag.material_override = m
	flag.position.y = height - 0.5
	flag.custom_aabb = AABB(Vector3(-1.7, -1.8, -1.7), Vector3(3.4, 2.6, 3.4))
	flag.visibility_range_end = 90.0
	add_child(flag)
