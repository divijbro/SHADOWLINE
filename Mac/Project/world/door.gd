class_name Door
extends Interactive
## Sliding door. Opens by hand, by power (circuit) or when the mission unlocks it.

@export var model := "door_leaf"
@export var locked := false
@export var lock_text := "Sealed"
@export var travel := Vector3(1.9, 0, 0)
@export var outdoor := false
@export var stays_open := false
var open := false
var _leaf: Node3D
var _shape: CollisionShape3D
var _closed_at := Vector3.ZERO
var _t := 0.0
var _body: Node3D


func _ready() -> void:
	super()
	_body = Kit.build(model, outdoor)
	add_child(_body)
	_leaf = _body.find_child("leaf", true, false) if model == "gate" else _body
	_closed_at = _leaf.position
	_shape = Kit.shape_box(Vector3(6.4, 3.9, 0.3) if model == "gate" else Vector3(2.0, 2.8, 0.2))
	_shape.position.y = 1.95 if model == "gate" else 1.4
	add_child(_shape)
	_paint()


func label() -> String:
	return lock_text if locked else "Open door"


func usable(_player: Node) -> bool:
	return not open and enabled


func use(_player: Node) -> void:
	if locked:
		Audio.play_at("pulse_empty", global_position + Vector3.UP)
		Events.notice.emit(lock_text)
		return
	set_open(true)


func unlock(and_open := false) -> void:
	locked = false
	_paint()
	if and_open:
		set_open(true)


func set_open(on: bool, instant := false) -> void:
	if on == open:
		return
	open = on
	_t = 0.0
	if not instant:
		Audio.play_at("door", global_position + Vector3.UP * 1.5, 2.0, 0.75 if model == "gate" else 1.0)
	var span := 0.01 if instant else (3.2 if model == "gate" else 0.9)
	var move := travel if model != "gate" else Vector3(6.3, 0, 0)
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_leaf, "position", _closed_at + (move if on else Vector3.ZERO), span)
	tw.parallel().tween_property(_shape, "position:x", move.x if on else 0.0, span)
	_paint()


func _physics_process(delta: float) -> void:
	# Ordinary doors close behind the player, once nobody is standing in them.
	if not open or stays_open or model == "gate":
		return
	_t += delta
	if _t > 4.0:
		for b in get_tree().get_nodes_in_group("actor"):
			if b.global_position.distance_to(global_position) < 3.0:
				return
		set_open(false)


func _paint() -> void:
	Kit.set_glow(_body, Color(0.9, 0.13, 0.07) if locked else Color(0.3, 0.9, 0.6), 2.5)


func save_state() -> Dictionary:
	return {"locked": locked, "open": open and (stays_open or model == "gate"), "enabled": enabled}


func load_state(d: Dictionary) -> void:
	enabled = d.get("enabled", enabled)
	locked = d.get("locked", locked)
	_paint()
	if d.get("open", false):
		set_open(true, true)
