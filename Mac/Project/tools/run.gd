extends Node
## Runs a tool script with the game's autoloads available: res://tools/run.tscn -- <tool> [args]


func _ready() -> void:
	var script := load("res://tools/%s.gd" % OS.get_cmdline_user_args()[0]) as GDScript
	if script == null or not script.can_instantiate():
		push_error("Tool failed to load")
		get_tree().quit(1)
		return
	add_child.call_deferred(script.new())
