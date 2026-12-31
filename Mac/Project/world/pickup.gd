class_name Pickup
extends Interactive
## Batteries, medkits, fuses, the pulse tool, and schematics that fund upgrades.

@export_enum("battery", "medkit", "schematic", "fuse", "pulse_tool", "decoy") var kind := "battery"
var taken := false
var _model: Node3D


func _ready() -> void:
	super()
	collision_layer = 8
	_model = Kit.build("battery" if kind == "decoy" else kind)
	if kind == "pulse_tool":
		_model.get_node("hand").queue_free()
		_model.position.y = 0.06
		_model.rotation.z = PI / 2
	add_child(_model)
	var c := Kit.shape_box(Vector3(0.6, 0.6, 0.6))
	c.position.y = 0.2
	add_child(c)
	var tint: Color = {"battery": Color(0.35, 0.8, 1.0), "medkit": Color(1, 1, 1), "schematic": Color(0.4, 0.9, 0.8), "fuse": Color(1.0, 0.6, 0.2), "pulse_tool": Color(0.4, 0.8, 1.0), "decoy": Color(1.0, 0.62, 0.2)}[kind]
	Kit.set_glow(_model, tint, 3.0)
	var l := OmniLight3D.new()
	l.light_color = tint
	l.light_energy = 0.5
	l.omni_range = 1.8
	l.position.y = 0.45
	l.distance_fade_enabled = true
	l.distance_fade_begin = 16.0
	add_child(l)


func label() -> String:
	return {"battery": "Take charge cell", "medkit": "Take medical kit", "schematic": "Take schematic", "fuse": "Take fuse", "pulse_tool": "Take pulse tool", "decoy": "Take decoys"}[kind]


func usable(player: Node) -> bool:
	if taken or not enabled or player == null:
		return false
	if kind == "battery":
		return player.charge < player.max_charge()
	if kind == "medkit":
		return player.health < player.max_health()
	if kind == "decoy":
		return player.decoys < Player.MAX_DECOYS
	return true


func use(player: Node) -> void:
	if kind == "battery":
		player.charge = minf(player.charge + 50.0, player.max_charge())
	elif kind == "medkit":
		player.health = minf(player.health + 60.0, player.max_health())
	elif kind == "decoy":
		player.decoys = mini(player.decoys + 2, Player.MAX_DECOYS)
	elif kind == "schematic":
		if SaveGame.collect(id):
			Events.notice.emit("Schematic recovered. Spend it between missions.")
	elif kind == "pulse_tool":
		player.armed = true
	Audio.play("pickup", 0.0, 1.0, "Effects")
	_take()
	Events.interacted.emit(id)


func _take() -> void:
	taken = true
	visible = false
	collision_layer = 0


func save_state() -> Dictionary:
	return {"taken": taken, "enabled": enabled}


func load_state(d: Dictionary) -> void:
	enabled = d.get("enabled", enabled)
	if d.get("taken", false):
		_take()
