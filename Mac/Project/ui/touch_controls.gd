class_name TouchControls
extends Control
## Floating stick on the left, look area on the right, buttons from the platform layout file.
## Positions are fractions of the safe area, so they hold on phones and tablets of any shape.

const DEFAULT := {"stick": {"radius": 92}, "buttons": [
	{"action": "fire", "x": 0.93, "y": 0.62, "r": 54, "icon": "pulse"}, {"action": "interact", "x": 0.82, "y": 0.78, "r": 46, "icon": "hand"},
	{"action": "jump", "x": 0.95, "y": 0.86, "r": 44, "icon": "jump"}, {"action": "crouch", "x": 0.83, "y": 0.95, "r": 36, "icon": "crouch"},
	{"action": "focus", "x": 0.83, "y": 0.58, "r": 36, "icon": "focus"}, {"action": "torch", "x": 0.95, "y": 0.42, "r": 32, "icon": "torch"},
	{"action": "decoy", "x": 0.72, "y": 0.90, "r": 36, "icon": "decoy"}, {"action": "pause", "x": 0.98, "y": 0.04, "r": 30, "icon": "pause"}]}
var player: Player
var _layout: Dictionary = DEFAULT
var _stick_id := -1
var _stick_at := Vector2.ZERO
var _stick_now := Vector2.ZERO
var _look_id := -1
var _held: Dictionary = {}


func _ready() -> void:
	UiKit.full(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	var l: Variant = Settings.platform_profile.get("touch")
	if l is Dictionary and l.has("buttons"):
		_layout = l


func bind(p: Player) -> void:
	release_all()
	player = p
	if p is ArenaPlayer:
		# The same thumb positions, with jobs that make sense in a match.
		_layout = _layout.duplicate(true)
		for b in _layout.buttons:
			var to: Array = {"interact": ["reload", "reload"], "decoy": ["next_gun", "next"], "torch": ["prev_gun", "prev"]}.get(b.action, [])
			if b.action == "fire":
				b.icon = "bullet"
			if to:
				b.action = to[0]
				b.icon = to[1]
		_layout.buttons.append({"action": "decoy", "x": 0.72, "y": 0.74, "r": 34, "icon": "frag"})
		_layout.buttons.append({"action": "smoke", "x": 0.72, "y": 0.59, "r": 30, "icon": "smoke"})
		_layout.buttons.append({"action": "strike", "x": 0.62, "y": 0.86, "r": 32, "icon": "strike"})
		if p.arena == null or p.arena.teams():
			_layout.buttons.append({"action": "mark", "x": 0.62, "y": 0.68, "r": 30, "icon": "mark"})


func release_all() -> void:
	for id in _held:
		Input.action_release(_held[id])
	_held.clear()
	_stick_id = -1
	_look_id = -1
	if is_instance_valid(player):
		player.touch_move = Vector2.ZERO


func spot(b: Dictionary) -> Vector2:
	var i := UiKit.insets(self)
	return Vector2(lerpf(i.x, size.x - i.z, b.x), lerpf(i.y, size.y - i.w, b.y))


func _scale() -> float:
	return Settings.data.controls.touch_scale


func button_at(p: Vector2) -> String:
	for b in _layout.buttons:
		if spot(b).distance_to(p) < b.r * _scale() * 1.15:
			return b.action
	return ""


func _input(event: InputEvent) -> void:
	if not visible or not is_instance_valid(player):
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var a := button_at(event.position)
			if a:
				_held[event.index] = a
				var e := InputEventAction.new()
				e.action = a
				e.pressed = true
				Input.parse_input_event(e)
			elif event.position.x < size.x * 0.42 and _stick_id < 0:
				_stick_id = event.index
				_stick_at = event.position
				_stick_now = event.position
			elif _look_id < 0:
				_look_id = event.index
		else:
			if _held.has(event.index):
				var e := InputEventAction.new()
				e.action = _held[event.index]
				e.pressed = false
				Input.parse_input_event(e)
				_held.erase(event.index)
			if event.index == _stick_id:
				_stick_id = -1
				player.touch_move = Vector2.ZERO
				Input.action_release("sprint")
			if event.index == _look_id:
				_look_id = -1
	elif event is InputEventScreenDrag:
		if event.index == _stick_id:
			_stick_now = event.position
			var r: float = _layout.stick.radius * _scale()
			var v := (_stick_now - _stick_at) / r
			# Pushing well past the rim sprints.
			if v.length() > 1.35 and v.y < -0.8:
				Input.action_press("sprint")
			elif v.length() < 1.1:
				Input.action_release("sprint")
			player.touch_move = v.limit_length(1.0)
		elif event.index == _look_id or _held.get(event.index, "") in ["fire", "focus"]:
			player.touch_look += event.relative


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(player):
		return
	var r: float = _layout.stick.radius * _scale()
	var home := Vector2(UiKit.insets(self).x + r * 1.25, size.y - UiKit.insets(self).w - r * 1.2)
	var at := _stick_at if _stick_id >= 0 else home
	draw_circle(at, r, Color(0, 0, 0, 0.16))
	draw_arc(at, r, 0, TAU, 56, Color(UiKit.INK, 0.35), 2.0, true)
	draw_circle(at + player.touch_move * r * 0.7, r * 0.40, Color(UiKit.INK, 0.42 if _stick_id >= 0 else 0.2))
	for b in _layout.buttons:
		if b.action in ["fire", "focus"] and not player.armed:
			continue
		var p := spot(b)
		var br: float = b.r * _scale()
		var down: bool = b.action in _held.values()
		var live: bool = b.action == "interact" and player.focus_item != null
		var c := UiKit.AMBER if live or down else UiKit.INK
		draw_circle(p, br, Color(0.02, 0.03, 0.04, 0.42 if not down else 0.7))
		draw_arc(p, br, 0, TAU, 44, Color(c, 0.75 if live or down else 0.42), 2.0, true)
		_icon(b.icon, p, br * 0.46, Color(c, 0.95 if live or down else 0.75))


func _icon(kind: String, p: Vector2, k: float, c: Color) -> void:
	match kind:
		"pulse":
			draw_polyline(PackedVector2Array([p + Vector2(0.25, -1) * k, p + Vector2(-0.45, 0.1) * k, p + Vector2(0.1, 0.1) * k, p + Vector2(-0.25, 1) * k, p + Vector2(0.5, -0.15) * k, p + Vector2(-0.05, -0.15) * k, p + Vector2(0.25, -1) * k]), c, 2.5, true)
		"bullet":
			# A round, nose up.
			var nose := PackedVector2Array([p + Vector2(-0.34, 0.95) * k])
			for i in 9:
				var a := PI + PI * i / 8.0
				nose.append(p + Vector2(cos(a) * 0.34, -0.25 + sin(a) * 0.72) * k)
			nose.append(p + Vector2(0.34, 0.95) * k)
			nose.append(nose[0])
			draw_polyline(nose, c, 2.5, true)
			draw_line(p + Vector2(-0.34, 0.12) * k, p + Vector2(0.34, 0.12) * k, c, 2.5, true)
		"frag":
			draw_circle(p + Vector2(0, 0.22) * k, k * 0.62, c)
			draw_rect(Rect2(p + Vector2(-0.22, -0.78) * k, Vector2(0.44, 0.34) * k), c)
			draw_line(p + Vector2(0.2, -0.72) * k, p + Vector2(0.72, -0.2) * k, c, 2.5, true)
		"smoke":
			for o: Array in [[-0.45, 0.2, 0.42], [0.4, 0.22, 0.45], [0.0, -0.2, 0.55]]:
				draw_circle(p + Vector2(o[0], o[1]) * k, k * o[2], c)
		"strike":
			# A blow landing: three short lines spreading from a point.
			draw_line(p + Vector2(-0.9, 0.7) * k, p + Vector2(-0.05, 0.05) * k, c, 5.0, true)
			for a in [-1.25, -0.6, 0.05]:
				draw_line(p + Vector2.from_angle(a) * k * 0.4, p + Vector2.from_angle(a) * k, c, 2.5, true)
		"mark":
			# A pin stuck in a map.
			draw_arc(p + Vector2(0, -0.3) * k, k * 0.55, 0, TAU, 24, c, 2.5, true)
			draw_circle(p + Vector2(0, -0.3) * k, k * 0.18, c)
			draw_polyline(PackedVector2Array([p + Vector2(-0.45, 0.02) * k, p + Vector2(0, 1.0) * k, p + Vector2(0.45, 0.02) * k]), c, 2.5, true)
		"hand":
			draw_arc(p, k * 0.8, 0, TAU, 28, c, 2.5, true)
			draw_circle(p, k * 0.28, c)
		"jump", "crouch":
			var s := -1.0 if kind == "jump" else 1.0
			draw_polyline(PackedVector2Array([p + Vector2(-0.8, -0.3 * s) * k, p + Vector2(0, 0.5 * s) * k, p + Vector2(0.8, -0.3 * s) * k]), c, 3.0, true)
		"focus":
			draw_arc(p, k * 0.65, 0, TAU, 28, c, 2.0, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(p + d * k * 0.4, p + d * k, c, 2.0, true)
		"decoy":
			draw_circle(p, k * 0.26, c)
			for r in [0.6, 0.95]:
				draw_arc(p, k * r, -PI / 3, PI / 3, 14, c, 2.0, true)
				draw_arc(p, k * r, PI * 2 / 3, PI * 4 / 3, 14, c, 2.0, true)
		"next", "prev":
			var s := 1.0 if kind == "next" else -1.0
			for o in [-0.45, 0.25]:
				draw_polyline(PackedVector2Array([p + Vector2(o * s - 0.25 * s, -0.65) * k, p + Vector2(o * s + 0.35 * s, 0) * k, p + Vector2(o * s - 0.25 * s, 0.65) * k]), c, 3.0, true)
		"reload":
			draw_arc(p, k * 0.75, -PI * 0.35, PI * 1.35, 28, c, 3.0, true)
			var tip := p + Vector2.from_angle(-PI * 0.35) * k * 0.75
			draw_polyline(PackedVector2Array([tip + Vector2(-0.5, -0.15) * k, tip, tip + Vector2(-0.1, 0.5) * k]), c, 3.0, true)
		"torch":
			draw_circle(p, k * 0.34, c)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8)
				draw_line(p + d * k * 0.55, p + d * k * 0.95, c, 2.0, true)
		"pause":
			for x in [-0.4, 0.4]:
				draw_line(p + Vector2(x, -0.7) * k, p + Vector2(x, 0.7) * k, c, 4.0)
