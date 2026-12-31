class_name AchievementsPanel
extends PanelBase


func _init() -> void:
	heading = "Achievements"


func build() -> void:
	body.add_child(UiKit.text("%d of %d" % [Profile.achieved.size(), Profile.ACHIEVEMENTS.size()], 20, UiKit.AMBER))
	body.add_child(UiKit.gap(8))
	for id in Profile.ACHIEVEMENTS:
		var on: bool = id in Profile.achieved
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 22)
		h.custom_minimum_size.y = 44
		var dot := ColorRect.new()
		dot.color = UiKit.AMBER if on else Color(UiKit.DIM, 0.3)
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var n := UiKit.text(Profile.ACHIEVEMENTS[id][0], 22, UiKit.INK if on else UiKit.DIM)
		n.custom_minimum_size.x = 340
		h.add_child(n)
		h.add_child(UiKit.text(Profile.ACHIEVEMENTS[id][1], 18, UiKit.DIM))
		body.add_child(h)
