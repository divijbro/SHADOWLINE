extends Node
## Entry scene. Hands control to Game once the autoloads exist.


func _ready() -> void:
	Game.boot(self)
