class_name GunsPanel
extends PanelBase
## What each gun does, as plain numbers, beside the gun itself.

var _stand: Node3D
var _shown := -1
const TONES := [Color(0.6, 0.62, 0.64), Color(0.80, 0.52, 0.30), Color(0.78, 0.82, 0.88), Color(0.98, 0.78, 0.28), Color(0.55, 0.85, 1.0)]


func _init() -> void:
	heading = "Guns and record"


## Everything played so far, in one row.
func build_head(v: VBoxContainer) -> void:
	var c := Profile.career
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	for x in [["Matches", c.matches], ["Wins", c.wins], ["Takedowns", c.kills], ["Headshots", c.heads], ["Most in one life", c.streak], ["Most waves held", c.waves]]:
		var box := UiKit.column(0)
		box.add_child(UiKit.text(str(x[1]), 30, UiKit.INK, 0.4))
		box.add_child(UiKit.text(x[0], 16, UiKit.DIM))
		row.add_child(box)
	v.add_child(row)


func build() -> void:
	body.add_child(UiKit.text("Everyone has all ten, all the time. Change with the number keys, the mouse wheel, RB and D-pad left, or the arrows on a touch screen.", 18, UiKit.DIM))
	body.get_child(0).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in Arsenal.GUNS.size():
		var g: Dictionary = Arsenal.GUNS[i]
		body.add_child(UiKit.gap(10))
		var b := UiKit.button("%d   %s" % [(i + 1) % 10, g.name], _show.bind(i), 24)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.focus_entered.connect(_show.bind(i))
		b.mouse_entered.connect(_show.bind(i))
		body.add_child(b)
		var hit := "%d damage" % g.damage
		if g.has("pellets"):
			hit = "%d pellets of %d damage" % [g.pellets, g.damage]
		var ttk := Arsenal.time_to_kill(g, minf(g.best, g.near))
		body.add_child(UiKit.text("%s.   %s,   %d in the magazine,   %s" % [g.kind, hit, g.mag, "one hit can finish it" if ttk <= 0.0 else "%.2f seconds to take someone down" % ttk], 18, UiKit.DIM))
		body.add_child(_mastery(int(Profile.guns.get(g.id, 0))))
	_stand = Node3D.new()
	var view := stage(0.56, 30.0, Vector3(0, 0.25, -2.0), Vector3.ZERO)
	view.add_child(_stand)
	# Guns are dark metal: one more light from beside the viewer, and one along the top edge.
	for l in [[Vector3(-0.35, 3.4, 0), 0.8], [Vector3(-1.2, 0.4, 0), 1.2]]:
		var d := DirectionalLight3D.new()
		d.rotation = l[0]
		d.light_energy = l[1]
		view.add_child(d)
	_show(int(Settings.data.game.gun))


func _show(i: int) -> void:
	if i == _shown or _stand == null:
		return
	_shown = i
	for c in _stand.get_children():
		c.queue_free()
	var m := GunModel.instance(i)
	var box := m.mesh.get_aabb()
	# Every gun fills the view about the same, and turns about its middle.
	var k := 0.82 / maxf(box.size.z, 0.42)
	m.scale = Vector3.ONE * k
	m.position = -box.get_center() * k
	_stand.add_child(m)
	_stand.rotation.y = 1.9


func _process(delta: float) -> void:
	if _stand:
		_stand.rotation.y += delta * 0.5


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
