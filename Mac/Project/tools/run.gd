extends Node
## Runs a tool script with the game's autoloads available: res://tools/run.tscn -- <tool> [args]


func _ready() -> void:
	var n: Node = load("res://tools/%s.gd" % OS.get_cmdline_user_args()[0]).new()
	add_child.call_deferred(n)
