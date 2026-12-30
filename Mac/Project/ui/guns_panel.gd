class_name GunsPanel
extends PanelBase
## What each gun does, as plain numbers.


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
