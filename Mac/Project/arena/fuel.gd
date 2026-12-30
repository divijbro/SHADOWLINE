class_name Fuel
extends StaticBody3D
## A red fuel barrel that goes up when it is shot. The host counts the damage and decides who is caught;
## everyone sees the same blast. Other barrels close by follow.

## tools/find_places.gd finds these: beside a wall, away from where fighters start.
const PLACES := {
	"arena_town": [Vector3(0.77, 1.20, 3.30), Vector3(-5.58, 4.20, -20.00), Vector3(15.67, 4.20, -13.08), Vector3(-22.74, 4.20, -2.00), Vector3(-13.64, 4.80, 17.00), Vector3(8.09, 1.20, 19.71)],
	"arena_hall": [Vector3(26.29, 0.0, 14.27), Vector3(10.83, 0.0, 35.03), Vector3(37.17, 0.0, 35.03), Vector3(46.00, 0.0, 8.35)],
	"arena_yard": [Vector3(-0.04, -0.02, 0.76), Vector3(0.88, -0.09, -20.00), Vector3(-22.00, -0.07, -10.72), Vector3(28.72, 0.05, 5.00), Vector3(-19.79, 0.03, 14.88), Vector3(7.92, 0.0, 18.56), Vector3(16.42, 0.12, -9.00)],
	"arena_lake": [Vector3(-2.46, 0.24, 10.43), Vector3(20.98, 0.26, -10.02), Vector3(24.00, 0.48, 16.77), Vector3(-12.99, 0.03, -7.62), Vector3(5.00, 0.45, 27.53), Vector3(-15.02, 0.44, 24.08)],
}
const STRENGTH := 45.0
const AGAIN := 30.0
static var _paint: ShaderMaterial

var index := 0
var full := true
var left := STRENGTH  # host only
var due := 0.0  # host only: seconds until a new one stands here
var _shape: CollisionShape3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	set_meta("surface", "metal")
	var c := CylinderShape3D.new()
	c.radius = 0.31
	c.height = 0.93
	_shape = CollisionShape3D.new()
	_shape.shape = c
	_shape.position.y = 0.465
	add_child(_shape)
	if _paint == null:
		_paint = Kit.material("ph_barrel_03").duplicate()
		_paint.set_shader_parameter("dye", Color(0.72, 0.05, 0.03, 0.9))
	var look := Kit.build("barrel")
	for m: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _paint
	add_child(look)
	# A yellow band, so the ones that explode are easy to tell from the blue ones that do not.
	var band := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.319
	ring.bottom_radius = 0.319
	ring.height = 0.12
	ring.radial_segments = 24
	ring.rings = 1
	ring.cap_top = false
	ring.cap_bottom = false
	band.mesh = ring
	band.position.y = 0.60
	band.material_override = Kit.glow(Color(1.0, 0.72, 0.08), 0.55)
	add_child(band)


func stand(on: bool) -> void:
	full = on
	left = STRENGTH
	visible = on
	_shape.set_deferred("disabled", not on)
