class_name CoreColumn
extends Node3D
## The Warden itself: counter-rotating rings that wind down when its circuit is cut.

@export var circuit := "core"
var _body: Node3D
var _rate := 1.0
var _on := true


func _ready() -> void:
	_body = Kit.build("warden_core")
	add_child(_body)
	_paint(1.0)
	Events.circuit_changed.connect(func(c: String, on: bool):
		if c == circuit:
			_on = on
			_paint(1.0 if on else 0.0))


func _paint(k: float) -> void:
	Kit.set_glow(_body, Color(1.0, 0.34, 0.12), 5.0 * k)


func _process(delta: float) -> void:
	_rate = move_toward(_rate, 1.0 if _on else 0.0, delta * 0.25)
	for i in 3:
		(_body.get_node("ring_%d" % i) as Node3D).rotate_y(delta * _rate * [0.5, -0.8, 0.35][i])
