class_name GunsPanel
extends PanelBase
## What each gun does, as plain numbers.


const TONES := [Color(0.6, 0.62, 0.64), Color(0.80, 0.52, 0.30), Color(0.78, 0.82, 0.88), Color(0.98, 0.78, 0.28), Color(0.55, 0.85, 1.0)]


func _init() -> void:
	heading = "Guns"


func build() -> void:
	body.add_child(UiKit.text("Everyone has all ten, all the time. Change with the number keys, the mouse wheel, RB and D-pad left, or the arrows on a touch screen.", 18, UiKit.DIM))
	body.get_child(0).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in Arsenal.GUNS.size():
		var g: Dictionary = Arsenal.GUNS[i]
		body.add_child(UiKit.gap(10))
		body.add_child(UiKit.text("%d   %s" % [(i + 1) % 10, g.name], 26, UiKit.INK, 0.2))
		var hit := "%d damage" % g.damage
		if g.has("pellets"):
			hit = "%d pellets of %d damage" % [g.pellets, g.damage]
		var ttk := Arsenal.time_to_kill(g, minf(g.best, g.near))
		body.add_child(UiKit.text("%s.   %s,   %d in the magazine,   %s" % [g.kind, hit, g.mag, "one hit can finish it" if ttk <= 0.0 else "%.2f seconds to take someone down" % ttk], 18, UiKit.DIM))
		body.add_child(_mastery(int(Profile.guns.get(g.id, 0))))


## The rank with this gun and how far the next one is.
static func _mastery(kills: int) -> Control:
	var n := Career.mastery(kills)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var rank := UiKit.text(Career.MASTERY[n - 1][1] if n else "No rank yet", 18, TONES[n], 0.3)
	rank.custom_minimum_size.x = 100
	row.add_child(rank)
	if n >= Career.MASTERY.size():
		row.add_child(UiKit.text("%d takedowns" % kills, 18, UiKit.DIM))
		return row
	var next: Array = Career.MASTERY[n]
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(220, 6)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.draw.connect(func():
		bar.draw_rect(Rect2(0, 0, 220, 6), Color(1, 1, 1, 0.16))
		bar.draw_rect(Rect2(0, 0, 220.0 * kills / next[0], 6), TONES[n + 1]))
	row.add_child(bar)
	row.add_child(UiKit.text("%d of %d takedowns for %s, %d coins" % [kills, next[0], next[1], next[2]], 18, UiKit.DIM))
	return row
