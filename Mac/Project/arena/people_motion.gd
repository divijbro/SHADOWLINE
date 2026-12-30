class_name PeopleMotion
extends Resource
## Motion capture sampled at even steps, as bone directions in the model's own space, so it fits every soldier.
## Made by tools/build_people.gd.

@export var bones: PackedStringArray
@export var clips: Dictionary  # name: {"seconds", "count", "height": PackedFloat32Array, "turn": PackedFloat32Array of xyzw}
