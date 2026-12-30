class_name Offscreen
extends Node
## Lets test runs render at full speed when the window cannot be shown (locked screen, CI).
## The main viewport is detached from the window, and frames are drawn explicitly if the OS withholds them.

var forced := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	RenderingServer.viewport_attach_to_screen(get_tree().root.get_viewport_rid(), Rect2(), -1)
	RenderingServer.viewport_set_update_mode(get_tree().root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)


func _process(delta: float) -> void:
	if not DisplayServer.window_can_draw():
		forced += 1
		RenderingServer.force_draw(false, delta)
