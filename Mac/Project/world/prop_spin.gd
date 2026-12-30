class_name PropSpin
extends Node3D
## Rotating machinery that follows a circuit: turbines and ventilation fans.

@export var model := "turbine"
@export var circuit := ""
@export var running := false
@export var part := "rotor"
@export var axis := Vector3.UP
@export var speed := 9.0
var _rate := 0.0
var _part: Node3D
var _body: Node3D
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("persist")
	_body = Kit.build(model)
	add_child(_body)
	_part = _body.find_child(part, true, false)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = Audio.looped("turbine_loop" if model == "turbine" else "amb_hum")
	_sound.bus = "Ambience"
	_sound.unit_size = 7.0 if model == "turbine" else 2.0
	_sound.max_distance = 50.0 if model == "turbine" else 16.0
	_sound.position.y = 2.0 if model == "turbine" else 0.0
	add_child(_sound)
	Events.circuit_changed.connect(func(c: String, on: bool):
		if c == circuit and circuit != "":
			running = on
			_paint())
	_rate = speed if running else 0.0
	_paint()


func _paint() -> void:
	Kit.set_glow(_body, Color(0.3, 0.9, 0.7) if running else Color(0.9, 0.2, 0.08), 3.0)


func _process(delta: float) -> void:
	_rate = move_toward(_rate, speed if running else 0.0, delta * speed * 0.3)
	if _rate > 0.01:
		_part.rotate_object_local(axis, _rate * delta)
		_sound.pitch_scale = 0.35 + 0.65 * _rate / speed
		if not _sound.playing:
			_sound.play()
	elif _sound.playing:
		_sound.stop()


func save_state() -> Dictionary:
	return {"running": running}


func load_state(d: Dictionary) -> void:
	running = d.get("running", running)
	_paint()
