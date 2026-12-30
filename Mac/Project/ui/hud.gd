class_name Hud
extends Control
## In-game display. Drawn directly, so the whole HUD costs a handful of draw calls.

var level: Level
var _objective: Label
var _detail: Label
var _prompt: Label
var _subtitle: Label
var _speaker: Label
var _notice: Label
var _title: Label
var _place: Label
var _save: Label
var _corner: Control
var _fps: Label
var _sub_left := 0.0
var _notice_left := 0.0
var _marker_target: Node3D
var _find_wait := 0.0
var _hits: Array = []
var _shown_charge := 0.0
var _shown_vis := 0.0
var _health_alpha := 0.0


func _ready() -> void:
	UiKit.full(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	var m := UiKit.margins(self)
	add_child(m)
	var tl := UiKit.column(0)
	tl.size_flags_horizontal = SIZE_SHRINK_BEGIN
	tl.size_flags_vertical = SIZE_SHRINK_BEGIN
	tl.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(tl)
	_objective = UiKit.shadowed(UiKit.text("", 21, UiKit.INK, 0.1))
	_detail = UiKit.shadowed(UiKit.text("", 21, UiKit.AMBER, 0.25))
	tl.add_child(_objective)
	tl.add_child(_detail)
	var tr := UiKit.column(0)
	tr.size_flags_horizontal = SIZE_SHRINK_END
	tr.size_flags_vertical = SIZE_SHRINK_BEGIN
	tr.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(tr)
	# Clears the pause button on touch screens.
	_corner = UiKit.gap(72)
	tr.add_child(_corner)
	_save = UiKit.shadowed(UiKit.text("", 18, UiKit.INK))
	_save.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_save.modulate.a = 0.0
	tr.add_child(_save)
	_fps = UiKit.shadowed(UiKit.text("", 16, UiKit.DIM))
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(_fps)
	_prompt = _centred(0.60, 22, UiKit.INK)
	_notice = _centred(0.67, 20, UiKit.AMBER)
	_speaker = _centred(0.775, 18, UiKit.AMBER)
	_subtitle = _centred(0.80, 25, UiKit.INK)
	_title = _centred(0.36, 84, UiKit.INK)
	_title.add_theme_font_override("font", UiKit.font(0.45, 4))
	_place = _centred(0.485, 20, UiKit.DIM)
	_title.modulate.a = 0.0
	_place.modulate.a = 0.0
	Events.objective_changed.connect(_on_objective)
	Events.radio.connect(_on_radio)
	Events.notice.connect(func(t: String):
		_notice.text = t
		_notice_left = 3.2)
	Events.game_saved.connect(_on_saved)
	Events.checkpoint_reached.connect(func(_id: String): Audio.play("checkpoint", -6.0))
	Events.player_hurt.connect(func(_a: float, from: Vector3): _hits.append([from, 1.0]))


func _centred(y: float, size_px: int, color: Color) -> Label:
	var l := UiKit.shadowed(UiKit.text("", size_px, color))
	l.set_anchors_preset(PRESET_TOP_WIDE)
	l.anchor_top = y
	l.anchor_bottom = y
	l.offset_left = 60
	l.offset_right = -60
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func bind(l: Level) -> void:
	level = l
	_hits.clear()
	_sub_left = 0.0
	_marker_target = null
	level.director._announce()


func title(text: String, place: String) -> void:
	_title.text = text
	_place.text = place
	for l in [_title, _place]:
		var t := create_tween()
		t.tween_property(l, "modulate:a", 1.0, 1.0).set_delay(0.5)
		t.tween_interval(2.0)
		t.tween_property(l, "modulate:a", 0.0, 1.2)


func _on_objective(text: String, detail: String) -> void:
	if _objective.text != text:
		_objective.modulate.a = 0.0
		create_tween().tween_property(_objective, "modulate:a", 1.0, 0.7)
	_objective.text = text
	_detail.text = detail
	_find_wait = 0.0


func _on_radio(who: String, text: String, seconds: float) -> void:
	if not Settings.data.audio.subtitles:
		return
	_speaker.text = who
	_subtitle.text = text
	_sub_left = seconds
	Audio.play("ui_hover", 0.0, 0.7 if who != "Warden" else 0.35)


func _on_saved(ok: bool) -> void:
	_corner.visible = Settings.is_touch()
	_save.text = "Checkpoint saved" if ok else "Could not save. Check free storage."
	_save.add_theme_color_override("font_color", UiKit.INK if ok else UiKit.DANGER)
	var t := create_tween()
	t.tween_property(_save, "modulate:a", 1.0, 0.3)
	t.tween_interval(2.2)
	t.tween_property(_save, "modulate:a", 0.0, 0.8)


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(level) or not is_instance_valid(level.player):
		return
	var p := level.player
	_sub_left -= delta
	var a := clampf(_sub_left * 3.0, 0.0, 1.0)
	_subtitle.modulate.a = a
	_speaker.modulate.a = a
	_notice_left -= delta
	_notice.modulate.a = clampf(_notice_left * 2.0, 0.0, 1.0)
	_prompt.text = ""
	if p.focus_item:
		var verb := "Hold" if p.focus_item.hold > 0.0 else ""
		var key := "" if Settings.is_touch() else Settings.binding_text("interact")
		_prompt.text = ("%s %s   %s" % [verb, key, p.focus_item.label()]).strip_edges()
	_fps.visible = Settings.data.graphics.show_fps or Settings.args.has("show-fps")
	if _fps.visible:
		_fps.text = "%d fps   %.1f ms" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0)]
	_shown_charge = lerpf(_shown_charge, p.charge / p.max_charge(), 1.0 - exp(-9.0 * delta))
	_shown_vis = lerpf(_shown_vis, p.visibility(), 1.0 - exp(-6.0 * delta))
	var hurt := p.health < p.max_health() - 0.5
	_health_alpha = move_toward(_health_alpha, 1.0 if hurt else 0.0, delta * 1.5)
	for h in _hits:
		h[1] -= delta * 0.9
	_hits = _hits.filter(func(h): return h[1] > 0.0)
	_find_wait -= delta
	if _find_wait <= 0.0:
		_find_wait = 0.5
		_marker_target = _nearest_target(p)
	queue_redraw()


func _nearest_target(p: Player) -> Node3D:
	var ids := level.director.remaining_targets()
	var best: Node3D = null
	var best_d := INF
	for g in ["interactive", "zone"]:
		for n in get_tree().get_nodes_in_group(g):
			if n.id in ids:
				var d: float = n.global_position.distance_to(p.global_position)
				if d < best_d:
					best_d = d
					best = n
	return best


func _draw() -> void:
	if not is_instance_valid(level) or not is_instance_valid(level.player):
		return
	var p := level.player
	var s := size
	var c := s / 2
	var ins := UiKit.insets(self)
	# Reticle
	if p.armed and p.state != Player.State.DOWN:
		draw_circle(c, 2.2, Color(UiKit.INK, 0.9))
		if p.aiming:
			draw_arc(c, 13, 0, TAU, 40, Color(UiKit.INK, 0.5), 1.2, true)
	else:
		draw_circle(c, 1.8, Color(UiKit.INK, 0.5))
	if p.hold_progress > 0.0:
		draw_arc(c, 24, -PI / 2, -PI / 2 + TAU * p.hold_progress, 48, UiKit.AMBER, 4.0, true)
	# The shadow line: how much of you is in the light.
	var y := s.y - ins.w - 6.0
	if Settings.is_touch():
		y = ins.y + 14.0
	var half := 150.0
	draw_line(Vector2(c.x - half, y), Vector2(c.x + half, y), Color(0.55, 0.62, 0.7, 0.35), 2.0)
	var lit := half * _shown_vis
	var tone := UiKit.INK.lerp(UiKit.AMBER, clampf(_shown_vis * 1.5 - 0.3, 0.0, 1.0))
	draw_line(Vector2(c.x - lit, y), Vector2(c.x + lit, y), Color(tone, 0.95), 3.0)
	if p.crouched:
		draw_line(Vector2(c.x - 12, y + 8), Vector2(c.x + 12, y + 8), Color(UiKit.INK, 0.7), 2.0)
	# Charge cells and health
	var x := ins.x
	var by := s.y - ins.w - 6.0
	if Settings.is_touch():
		x = ins.x
		by = ins.y + 78.0
	if p.armed:
		var cells := roundi(p.max_charge() / Player.PULSE_COST)
		for i in cells:
			var r := Rect2(x + i * 30.0, by - 8.0, 26.0, 8.0)
			draw_rect(r, Color(0.0, 0.0, 0.0, 0.45))
			var fill := clampf(_shown_charge * cells - i, 0.0, 1.0)
			var col := Color(0.45, 0.85, 1.0) if fill >= 0.99 else Color(0.35, 0.5, 0.6)
			draw_rect(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), Color(col, 0.95))
	for i in p.decoys:
		var at := Vector2(x + 7.0 + i * 18.0, by + (14.0 if Settings.is_touch() else -42.0 if _health_alpha > 0.0 else -24.0))
		draw_circle(at, 6.5, Color(0, 0, 0, 0.45))
		draw_circle(at, 4.5, Color(UiKit.AMBER, 0.95))
	if _health_alpha > 0.0:
		var w := 200.0
		var k := p.health / p.max_health()
		draw_rect(Rect2(x, by - 24.0, w, 6.0), Color(0, 0, 0, 0.45 * _health_alpha))
		draw_rect(Rect2(x, by - 24.0, w * k, 6.0), Color(UiKit.DANGER if k < 0.4 else UiKit.INK, 0.95 * _health_alpha))
	# Who is noticing you, and from where
	var cam := p.cam
	for m in get_tree().get_nodes_in_group("machine"):
		if m.dead or m.stun > 0.0 or m.detection < 0.04:
			continue
		var a := _bearing(cam, m.global_position)
		var hot: bool = m.detection >= 1.0 or (m is Sentinel and m.mode == Sentinel.Mode.HUNT)
		var col := UiKit.DANGER if hot else UiKit.AMBER
		draw_arc(c, 96, a - 0.26, a + 0.26, 16, Color(0, 0, 0, 0.35), 6.0, true)
		draw_arc(c, 96, a - 0.26 * m.detection, a + 0.26 * m.detection, 16, Color(col, 0.95), 5.0, true)
	for h in _hits:
		var a := _bearing(cam, h[0])
		draw_arc(c, 128, a - 0.4, a + 0.4, 20, Color(UiKit.DANGER, h[1]), 9.0, true)
	# Objective marker
	if is_instance_valid(_marker_target) and _title.modulate.a < 0.05:
		var at := _marker_target.global_position + Vector3.UP * (1.6 if _marker_target is Interactive else 0.5)
		var d := p.global_position.distance_to(at)
		var behind := cam.is_position_behind(at)
		var q := cam.unproject_position(at)
		if behind:
			q = s - q
		var pad := Vector2(70, 90)
		var inside := not behind and Rect2(pad, s - pad * 2).has_point(q)
		if not inside:
			var dir := (q - c).normalized()
			if behind and absf(dir.y) < 0.4:
				dir = Vector2(signf(dir.x), 0.3).normalized()
			var lim := (s / 2 - pad)
			q = c + dir * minf(lim.x / maxf(absf(dir.x), 0.001), lim.y / maxf(absf(dir.y), 0.001))
		var alpha := clampf((d - 2.5) * 0.4, 0.0, 0.9)
		var z := 7.0
		draw_colored_polygon(PackedVector2Array([q + Vector2(0, -z), q + Vector2(z, 0), q + Vector2(0, z), q + Vector2(-z, 0)]), Color(UiKit.AMBER, alpha))
		var label := "%d m" % roundi(d)
		draw_string_outline(UiKit.font(), q + Vector2(-40, 27), label, HORIZONTAL_ALIGNMENT_CENTER, 80, 16, 5, Color(0, 0, 0, 0.6 * alpha))
		draw_string(UiKit.font(), q + Vector2(-40, 27), label, HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color(UiKit.INK, alpha))


static func _bearing(cam: Camera3D, at: Vector3) -> float:
	var l := cam.global_basis.inverse() * (at - cam.global_position)
	return atan2(l.x, -l.z) - PI / 2
