class_name Zone
extends Area3D
## Named trigger volume. "water" zones slow the player and make footsteps loud.

@export var id := ""
@export var size := Vector3(4, 4, 4)
@export var kind := "trigger"
@export var hint := ""


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	add_to_group("zone")
	add_child(Kit.shape_box(size))
	body_entered.connect(_enter)


func _enter(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if hint:
		Events.notice.emit(hint)
		hint = ""
	if id:
		Events.area_entered.emit(id)


func holds(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) < size.x / 2 and absf(l.y) < size.y / 2 and absf(l.z) < size.z / 2
