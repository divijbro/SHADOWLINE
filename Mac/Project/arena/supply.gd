class_name Supply
extends Node3D
## A medical kit on the ground. The host decides who gets it, and everyone sees it go and come back.

const HEAL := 110.0
const AGAIN := 20.0
const REACH := 1.3

var _kit: Node3D
var _ring: MeshInstance3D
var _time := 0.0


func _ready() -> void:
	add_to_group("supply")
	_kit = Kit.build("medkit")
	_kit.scale = Vector3.ONE * 1.15
	add_child(_kit)
	_ring = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.44
	t.outer_radius = 0.50
	t.rings = 24
	t.ring_segments = 6
	_ring.mesh = t
	_ring.scale.y = 0.25
	_ring.position.y = 0.03
	_ring.material_override = Kit.glow(Color(0.35, 1.0, 0.5), 2.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


func _process(delta: float) -> void:
	_time += delta
	_kit.position.y = 0.42 + sin(_time * 2.2) * 0.07
	_kit.rotation.y = _time * 1.1


func near(u: Node3D) -> bool:
	var to := u.global_position - global_position
	return absf(to.y) < 1.4 and Vector2(to.x, to.z).length() < REACH
