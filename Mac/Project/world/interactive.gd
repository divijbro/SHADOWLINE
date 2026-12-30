class_name Interactive
extends StaticBody3D
## Anything the player can use by looking at it. Subclasses override label(), usable() and use().

@export var id := ""
@export var prompt := "Use"
@export var hold := 0.0
@export var gated := false
var enabled := true


func _init() -> void:
	collision_layer = 8 | 1
	collision_mask = 0


func _ready() -> void:
	add_to_group("interactive")
	add_to_group("persist")
	if gated:
		enabled = false


func label() -> String:
	return prompt


func usable(_player: Node) -> bool:
	return enabled


func use(_player: Node) -> void:
	Events.interacted.emit(id)


func save_state() -> Dictionary:
	return {"enabled": enabled}


func load_state(d: Dictionary) -> void:
	enabled = d.get("enabled", enabled)
