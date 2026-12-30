class_name LockerPanel
extends PanelBase
## Uniforms and gun finishes, with a soldier wearing whatever is highlighted. Everything costs coins, which
## come only from playing.

var _purse: Label
var _say: Label
var _doll: FighterBody
var _turn := 0.35
var _asked := ""  # the item whose price was just shown, so that one tap never spends coins
var _rows: Dictionary = {}  # "kind/id" -> Button


func _init() -> void:
	heading = "Locker"


func build_head(v: VBoxContainer) -> void:
	_purse = UiKit.text("", 26, UiKit.AMBER, 0.2)
	v.add_child(_purse)
	var c := Profile.career
	v.add_child(UiKit.text("Level %d %s.  %d takedowns, %d headshots, %d matches, %d won, best streak %d." % [Career.level(c.xp), Career.title(Career.level(c.xp)), c.kills, c.heads, c.matches, c.wins, c.streak], 18, UiKit.INK))
	_say = UiKit.text("Earn coins by playing: 10 for each takedown, 5 more for a headshot, 20 for finishing a match and 50 for winning. Each new level pays a bonus.", 18, UiKit.DIM)
	v.add_child(UiKit.wrap(_say, 700))
	_say.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func build() -> void:
	var scroll: ScrollContainer = body.get_parent()
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	scroll.custom_minimum_size.x = 640
	body.custom_minimum_size.x = 620
	for kind: String in Wardrobe.KINDS:
		body.add_child(UiKit.gap(10))
		body.add_child(UiKit.text({"outfit": "Uniforms", "finish": "Gun finishes"}[kind], 24, UiKit.INK, 0.3))
		for item: Dictionary in Wardrobe.KINDS[kind]:
			var row := UiKit.button(item.name, _pick.bind(kind, item), 22)
			var tag := UiKit.text("", 18, UiKit.DIM)
			tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tag.offset_right = -14
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(tag)
			row.focus_entered.connect(_try_on.bind(kind, item))
			body.add_child(row)
			_rows[kind + "/" + item.id] = tag
	_stage()
	_refresh()


func _stage() -> void:
	var view := stage(0.52, 34.0, Vector3(0, 1.25, -3.7), Vector3(0, 0.98, 0))
	_doll = FighterBody.new(FighterBody.BLUE, 0, Profile.look())
	view.add_child(_doll)
	_doll.carry(2)


func _process(delta: float) -> void:
	if _doll:
		_turn += delta * 0.45
		_doll.rotation.y = _turn


func _try_on(kind: String, item: Dictionary) -> void:
	var wears := Profile.look()
	wears[0 if kind == "outfit" else 1] = Wardrobe.index(kind, item.id)
	_doll.wear(wears)


func _pick(kind: String, item: Dictionary) -> void:
	_try_on(kind, item)
	var key: String = kind + "/" + item.id
	var had: bool = item.id in Profile.owned[kind]
	if not had and Profile.coins < item.price:
		_say.text = "%s costs %d coins. You need %d more." % [item.name, item.price, item.price - Profile.coins]
	elif not had and _asked != key:
		_asked = key
		_say.text = "%s costs %d coins. Choose it again to buy it." % [item.name, item.price]
	elif Profile.buy(kind, item.id):
		_asked = ""
		_say.text = "%s is on." % item.name if had else "%s is yours." % item.name
		if not had:
			Audio.play("gun_kill", -6.0)
	_refresh()


func _refresh() -> void:
	_purse.text = "%d coins" % Profile.coins
	for kind: String in Wardrobe.KINDS:
		for item: Dictionary in Wardrobe.KINDS[kind]:
			var tag: Label = _rows[kind + "/" + item.id]
			var on: bool = Profile.worn[kind] == item.id
			tag.text = "In use" if on else "Owned" if item.id in Profile.owned[kind] else "%d coins" % item.price
			tag.add_theme_color_override("font_color", UiKit.AMBER if on else UiKit.DIM)
