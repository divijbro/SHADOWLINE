class_name WaterLevel
extends Node3D
## Flood surface that drains to a new height when its circuit is thrown.

@export var size := Vector2(40, 40)
@export var circuit := ""
@export var drop := 1.2
var drained := false
var _y := 0.0


func _ready() -> void:
	add_to_group("persist")
	add_to_group("water")
	_y = position.y
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = size
	m.mesh = p
	m.material_override = load("res://assets/materials/water.tres")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	Events.circuit_changed.connect(func(c: String, on: bool):
		if c == circuit and on and not drained:
			drained = true
			Audio.play_at("valve", global_position, 4.0, 0.6)
			create_tween().tween_property(self, "position:y", _y - drop, 7.0).set_trans(Tween.TRANS_SINE))


func depth_at(p: Vector3) -> float:
	var l := to_local(p)
	if absf(l.x) > size.x / 2 or absf(l.z) > size.y / 2 or l.y < -4.5:
		return 0.0
	return maxf(-l.y, 0.0)


func save_state() -> Dictionary:
	return {"drained": drained}


func load_state(d: Dictionary) -> void:
	if d.get("drained", false):
		drained = true
		position.y = _y - drop
