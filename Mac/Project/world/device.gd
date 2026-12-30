class_name Device
extends Interactive
## One-shot machinery: breakers, valves, consoles, terminals, relays and the summit dish.

@export var model := "breaker"
@export var circuit := ""
@export var sound := "breaker"
@export var done_text := ""
@export var outdoor := false
@export var turns := 0.0
var done := false
var body: Node3D
var _spin: Node3D


func _ready() -> void:
	super()
	body = Kit.build(model, outdoor)
	add_child(body)
	var box := Kit.aabb(model)
	if model == "dish":
		box = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 4.5, 3))
	var c := Kit.shape_box(box.size)
	c.position = box.get_center()
	add_child(c)
	if model == "breaker" or model == "valve":
		# Wall fittings reach further than their mesh, so they are easy to target.
		var pad := Kit.shape_box(Vector3(1.1, 1.8, 0.9))
		pad.position = Vector3(0, 1.2, 0.35)
		var grab := StaticBody3D.new()
		grab.collision_layer = 8
		grab.collision_mask = 0
		grab.set_meta("owner_item", self)
		grab.add_child(pad)
		add_child(grab)
	_paint()


func label() -> String:
	return prompt


func usable(_player: Node) -> bool:
	return enabled and not done


func use(_player: Node) -> void:
	if done:
		return
	done = true
	Audio.play_at(sound, global_position + Vector3.UP)
	_animate()
	_paint()
	if circuit:
		Events.circuit_changed.emit(circuit, true)
	if done_text:
		Events.notice.emit(done_text)
	Events.noise_made.emit(global_position, 9.0)
	Events.interacted.emit(id)


func _animate() -> void:
	var t := create_tween()
	if model == "breaker":
		var h: Node3D = body.find_child("handle", true, false)
		t.tween_property(h, "rotation:x", -1.1, 0.16).set_trans(Tween.TRANS_BACK)
	elif model == "valve":
		var w: Node3D = body.find_child("wheel", true, false)
		t.tween_property(w, "rotation:z", TAU * 1.5, 1.6).set_trans(Tween.TRANS_SINE)
	elif model == "dish":
		var h: Node3D = body.find_child("head", true, false)
		t.tween_property(h, "rotation:y", deg_to_rad(turns), 5.0).set_trans(Tween.TRANS_SINE)


func _paint() -> void:
	var color := Color(0.25, 0.9, 0.65) if done else Color(1.0, 0.5, 0.12) if enabled else Color(0.8, 0.12, 0.08)
	if model in ["console", "terminal"]:
		color = Color(0.3, 0.8, 0.75) if enabled or done else Color(0.7, 0.2, 0.12)
	Kit.set_glow(body, color, 1.4 if model in ["console", "terminal"] else 3.0)


func set_enabled(on: bool) -> void:
	enabled = on
	if body:
		_paint()


## Relays can also be broken from a distance with the pulse tool.
func pulsed(_from: Vector3) -> void:
	if model == "relay_node" and enabled and not done:
		Audio.play_at("shutdown", global_position)
		use(null)


func save_state() -> Dictionary:
	return {"enabled": enabled, "done": done}


func load_state(d: Dictionary) -> void:
	enabled = d.get("enabled", enabled)
	if d.get("done", false):
		done = true
		_animate()
	_paint()
