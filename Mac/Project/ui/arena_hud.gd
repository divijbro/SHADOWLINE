class_name ArenaHud
extends Control
## Match display, drawn directly: crosshair, health, ammunition, guns, score, names and who got whom.

const FEED_TIME := 5.0
var level: Level
var _feed: Array = []  # [killer, victim, gun name, head, colors, seconds]
var _hits: Array = []
var _mark := 0.0
var _mark_kill := false
var _mark_head := false
var _head_left := 0.0
var _notice: Label
var _notice_left := 0.0
var _gap := 10.0
var _guns_left := 0.0
var _last_gun := -1
var _on_foe := false

const CROSS_COLORS := [Color(0.93, 0.95, 0.96), Color(0.35, 1.0, 0.45), Color(0.3, 0.95, 1.0), Color(1.0, 0.9, 0.25), Color(1.0, 0.45, 0.95)]
const IRON_SIGHTS := ["k7", "breaker"]


func _ready() -> void:
	UiKit.full(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	_notice = UiKit.shadowed(UiKit.text("", 24, UiKit.INK, 0.2))
	_notice.set_anchors_preset(PRESET_TOP_WIDE)
	_notice.anchor_top = 0.68
	_notice.anchor_bottom = 0.68
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_notice)
	Events.notice.connect(func(t: String):
		_notice.text = t
		_notice_left = 2.4)
	Events.player_hurt.connect(func(_a: float, from: Vector3): _hits.append([from, 1.0]))


func bind(l: Level) -> void:
	level = l
	_feed.clear()
	_hits.clear()
	_notice_left = 0.0
	l.arena.feed.connect(func(k: String, v: String, g: int, h: bool, c: Array):
		_feed.push_front([k, v, Arsenal.gun(g).name, h, c, FEED_TIME])
		if _feed.size() > 5:
			_feed.pop_back())
	(l.player as ArenaPlayer).hit_marker.connect(func(head: bool, kill: bool):
		_mark = 1.0
		_mark_head = head
		_mark_kill = kill
		if head:
			_head_left = 0.9)


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(level) or level.arena == null:
		return
	_mark = move_toward(_mark, 0.0, delta * 3.5)
	_notice_left -= delta
	_head_left -= delta
	_notice.modulate.a = clampf(_notice_left * 2.0, 0.0, 1.0)
	for f in _feed:
		f[5] -= delta
	_feed = _feed.filter(func(f): return f[5] > 0.0)
	for h in _hits:
		h[1] -= delta * 0.9
	_hits = _hits.filter(func(h): return h[1] > 0.0)
	var p := level.player as ArenaPlayer
	if p.gun != _last_gun:
		_last_gun = p.gun
		_guns_left = 2.2
	_guns_left -= delta
	# The gap matches the real spread, so the crosshair tells the truth.
	var per_degree := size.y / maxf(p.cam.fov, 1.0)
	_gap = lerpf(_gap, clampf(p.spread() * per_degree, 4.0, 160.0), 1.0 - exp(-22.0 * delta))
	queue_redraw()


static func put(on: CanvasItem, at: Vector2, s: String, px: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := 400.0, bold := 0.2) -> void:
	var f := UiKit.font(bold)
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= width / 2
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= width
	on.draw_string_outline(f, at, s, align, width, px, 6, Color(0, 0, 0, 0.6 * c.a))
	on.draw_string(f, at, s, align, width, px, c)


## Table of fighters from best to worst. The results screen uses it too.
static func draw_scores(on: CanvasItem, a: ArenaMatch, at: Vector2, width: float) -> void:
	if a.config.mode == "guns":
		put(on, at + Vector2(width - 206, 20), "Gun", 16, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 100)
	put(on, at + Vector2(width - 110, 20), "Kills", 16, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 100)
	put(on, at + Vector2(width - 14, 20), "Deaths", 16, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 100)
	var y := at.y + 30.0
	for uid in a.ranking():
		var r: Dictionary = a.roster[uid]
		var tone := a.color_of(uid)
		on.draw_rect(Rect2(at.x, y, width, 31), Color(tone, 0.24 if uid == a.me else 0.10))
		on.draw_rect(Rect2(at.x, y, 4, 31), tone)
		put(on, Vector2(at.x + 18, y + 22), str(r.name) + ("" if not r.bot else "   bot"), 19, UiKit.INK if not r.bot else Color(UiKit.INK, 0.75), HORIZONTAL_ALIGNMENT_LEFT, width - 240)
		put(on, Vector2(at.x + width - 110, y + 22), str(r.kills), 19, UiKit.INK, HORIZONTAL_ALIGNMENT_RIGHT, 100)
		put(on, Vector2(at.x + width - 14, y + 22), str(r.deaths), 19, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 100)
		if a.config.mode == "guns":
			put(on, Vector2(at.x + width - 206, y + 22), "%d / %d" % [mini(r.step + 1, a.config.goal), a.config.goal], 19, UiKit.AMBER, HORIZONTAL_ALIGNMENT_RIGHT, 100)
		y += 34.0


func _draw() -> void:
	if not is_instance_valid(level) or level.arena == null or not is_instance_valid(level.player):
		return
	var p := level.player as ArenaPlayer
	var a := level.arena
	var c := size / 2
	var ins := UiKit.insets(self)
	var touch := Settings.is_touch()
	_names(p, a)
	if not p.dead:
		_crosshair(p, c)
	if _mark > 0.0:
		var tone := Color(UiKit.DANGER if _mark_kill else UiKit.AMBER if _mark_head else UiKit.INK, _mark)
		var far := 15.0 + (1.0 - _mark) * 5.0 + (4.0 if _mark_kill else 0.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 7.0, c + d * far, tone, 2.5, true)
	if _head_left > 0.0:
		put(self, c + Vector2(0, -44 - (0.9 - _head_left) * 14.0), "Headshot", 24, Color(UiKit.AMBER, clampf(_head_left * 2.5, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, 300, 0.4)
	for h in _hits:
		var b := Hud._bearing(p.cam, h[0])
		draw_arc(c, 128, b - 0.35, b + 0.35, 20, Color(UiKit.DANGER, h[1]), 9.0, true)
	_score(a, c.x, ins.y)
	_zones(p, a, c.x, ins.y + 62.0)
	# Health and ammunition sit in the bottom corners, or along the top where thumbs would cover them.
	var hx := ins.x
	var hy := size.y - ins.w
	var ax := size.x - ins.z
	var ay := size.y - ins.w
	if touch:
		hy = ins.y + 56.0
		ax = ins.x + 250.0
		ay = ins.y + 140.0
	var k := clampf(p.health / 100.0, 0.0, 1.0)
	var tone := UiKit.DANGER if k < 0.35 else UiKit.INK
	put(self, Vector2(hx, hy - 16), str(ceili(p.health)), 42, tone)
	draw_rect(Rect2(hx, hy - 6, 250, 7), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(hx, hy - 6, 250 * k, 7), tone)
	var g := p.current()
	var left := p.ammo[p.gun]
	put(self, Vector2(ax, ay - 16), "Reloading" if p.reloading > 0.0 else "%d / %d" % [left, g.mag], 26 if p.reloading > 0.0 else 38, UiKit.DANGER if left <= g.mag * 0.25 and p.reloading <= 0.0 else UiKit.INK, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	put(self, Vector2(ax, ay - 56), g.name, 20, UiKit.AMBER, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	if p.reloading > 0.0:
		draw_rect(Rect2(ax - 160, ay - 6, 160, 5), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(ax - 160, ay - 6, 160 * (1.0 - p.reloading / g.reload), 5), UiKit.AMBER)
	if _guns_left > 0.0 and not p.dead:
		_gun_list(p, clampf(_guns_left * 2.0, 0.0, 1.0), ins)
	_feed_list(ins)
	if p.dead and not a.over:
		put(self, Vector2(c.x, size.y * 0.30), "Down", 54, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, 600, 0.45)
		put(self, Vector2(c.x, size.y * 0.30 + 36), "Back in a moment", 20, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER, 600)
	if p.dead or Input.is_action_pressed("scores"):
		var h := 34.0 * (a.roster.size() + 1)
		var at := Vector2(c.x - 310, size.y * 0.37)
		draw_rect(Rect2(at - Vector2(20, 12), Vector2(660, h + 30)), Color(0.012, 0.016, 0.022, 0.72))
		draw_scores(self, a, at, 620.0)
	if Settings.data.graphics.show_fps or Settings.args.has("show-fps"):
		put(self, Vector2(ins.x, ins.y + 14), "%d fps   graphics memory %d MB   memory %d MB" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, OS.get_static_memory_usage() / 1048576], 16, UiKit.DIM)


func _crosshair(p: ArenaPlayer, c: Vector2) -> void:
	if p.scoped():
		var r := size.y * 0.42
		var dark := Color(0.004, 0.005, 0.007, 1.0)
		# A ring wide enough to cover everything outside the lens.
		draw_arc(c, r + size.x * 0.5, 0, TAU, 96, dark, size.x, true)
		draw_arc(c, r, 0, TAU, 96, Color(0, 0, 0, 0.9), 6.0, true)
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
			draw_line(c + d * r, c + d * r * 0.32, Color(0, 0, 0, 0.85), 3.0)
			draw_line(c + d * r * 0.32, c + d * 9.0, Color(0, 0, 0, 0.8), 1.2)
		for i in range(1, 4):
			draw_line(c + Vector2(-7, i * r * 0.09), c + Vector2(7, i * r * 0.09), Color(0, 0, 0, 0.8), 1.2)
		# The middle is lit, so it stays readable against dark walls.
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
			draw_line(c + d * 6.0, c + d * 30.0, Color(1.0, 0.16, 0.10, 0.9), 1.6)
		draw_circle(c, 2.6 if _on_foe else 1.9, Color(1.0, 0.16, 0.10))
		put(self, c + Vector2(r * 0.62, r * 0.66), "%.0fx" % p.magnification(), 18, Color(UiKit.INK, 0.9), HORIZONTAL_ALIGNMENT_LEFT, 80)
		return
	var g: Dictionary = Settings.data.game
	var ink: Color = UiKit.DANGER if _on_foe else CROSS_COLORS[clampi(g.cross_color, 0, CROSS_COLORS.size() - 1)]
	ink.a = 0.95
	if p.sighted():
		_reticle(p, c)
		return
	draw_crosshair(self, c, _gap if g.cross_moves else 8.0, ink, g.cross_style, g.cross_size)


## Styles: 0 cross and dot, 1 cross, 2 dot, 3 circle and dot, 4 none.
static func draw_crosshair(on: CanvasItem, c: Vector2, gap: float, ink: Color, style: int, k: float) -> void:
	var dark := Color(0, 0, 0, 0.6)
	if style in [0, 2, 3]:
		on.draw_circle(c, 3.0 * k, dark)
		on.draw_circle(c, 2.0 * k, ink)
	if style in [0, 1]:
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
			on.draw_line(c + d * (gap + 2.0), c + d * (gap + 3.0 + 12.0 * k), dark, 2.6 * k + 2.4)
			on.draw_line(c + d * (gap + 3.0), c + d * (gap + 2.0 + 12.0 * k), ink, 2.6 * k)
	elif style == 3:
		var r := gap + 6.0 * k
		on.draw_arc(c, r, 0, TAU, 48, dark, 2.0 * k + 2.4, true)
		on.draw_arc(c, r, 0, TAU, 48, ink, 2.0 * k, true)


## What the eye sees in the sights once the gun is up. Always dead centre, where the shot goes.
func _reticle(p: ArenaPlayer, c: Vector2) -> void:
	var lit := Color(1.0, 0.16, 0.10)
	if p.current().id in IRON_SIGHTS:
		draw_circle(c, 1.8, Color(lit, 0.9))
		return
	# A lit dot in a ring, with a soft bloom, like a red-dot sight.
	draw_circle(c, 6.0, Color(lit, 0.16))
	draw_circle(c, 2.4, Color(lit, 0.95))
	draw_arc(c, 17.0, 0, TAU, 48, Color(lit, 0.18), 5.0, true)
	draw_arc(c, 17.0, 0, TAU, 48, Color(lit, 0.85), 1.6, true)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		draw_line(c + d * 17.0, c + d * 23.0, Color(lit, 0.85), 1.6)


func _score(a: ArenaMatch, x: float, y: float) -> void:
	var t := maxi(ceili(a.time_left), 0)
	put(self, Vector2(x, y + 24), "%d:%02d" % [t / 60, t % 60], 26, UiKit.INK if t > 30 else UiKit.DANGER, HORIZONTAL_ALIGNMENT_CENTER, 120)
	if not a.roster.has(a.me):
		return
	var mine: int
	var theirs: int
	if a.teams():
		mine = a.team_score(a.roster[a.me].team)
		theirs = a.team_score(1 - a.roster[a.me].team)
	else:
		mine = a.standing(a.me)
		for u in a.roster:
			if u != a.me:
				theirs = maxi(theirs, a.standing(u))
	for s in [[-1.0, mine, FighterBody.BLUE], [1.0, theirs, FighterBody.RED]]:
		var w := 150.0
		var left := x + 60.0 if s[0] > 0 else x - 60.0 - w
		put(self, Vector2(x + s[0] * 92.0, y + 28), str(s[1]), 34, s[2], HORIZONTAL_ALIGNMENT_CENTER, 90, 0.4)
		draw_rect(Rect2(left, y + 38, w, 5), Color(0, 0, 0, 0.5))
		var fill := w * clampf(float(s[1]) / a.config.goal, 0.0, 1.0)
		draw_rect(Rect2(left if s[0] > 0 else left + w - fill, y + 38, fill, 5), s[2])


## Each zone's letter under the score, and floating over the zone itself with its distance.
func _zones(p: ArenaPlayer, a: ArenaMatch, x: float, y: float) -> void:
	for i in a.zones.size():
		var tone := a.color_of_team(a.owners[i])
		var at := Vector2(x + (i - 1) * 46.0, y + 14.0)
		_zone_badge(at, i, tone, a)
		var over: Vector3 = a.zones[i] + Vector3.UP * 2.6
		if a.units.has(a.me) and not p.dead and not a.in_zone(i, p) and not p.cam.is_position_behind(over):
			var q := p.cam.unproject_position(over)
			_zone_badge(q, i, tone, a)
			put(self, q + Vector2(0, 34), "%d m" % int(p.global_position.distance_to(a.zones[i])), 15, Color(UiKit.INK, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 90)


func _zone_badge(at: Vector2, i: int, tone: Color, a: ArenaMatch) -> void:
	draw_circle(at, 15.0, Color(0, 0, 0, 0.55))
	var side := 0 if a.grip[i] < 0.0 else 1
	if absf(a.grip[i]) > 0.01:
		draw_arc(at, 16.0, -PI / 2, -PI / 2 + TAU * absf(a.grip[i]), 32, a.color_of_team(side), 3.0, true)
	put(self, at + Vector2(0, 7), char(65 + i), 19, tone, HORIZONTAL_ALIGNMENT_CENTER, 40, 0.4)


func _feed_list(ins: Vector4) -> void:
	var y := ins.y + (100.0 if Settings.is_touch() else 18.0)
	var f := UiKit.font(0.2)
	for e in _feed:
		var alpha := clampf(e[5], 0.0, 1.0)
		var x := size.x - ins.z
		for part in [[e[1], e[4][1]], [e[2] + ("  headshot" if e[3] else ""), UiKit.DIM], [e[0], e[4][0]]]:
			if part[0]:
				put(self, Vector2(x, y), part[0], 18, Color(part[1], alpha), HORIZONTAL_ALIGNMENT_RIGHT, 300)
				x -= f.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 16.0
		y += 26.0


func _gun_list(p: ArenaPlayer, alpha: float, ins: Vector4) -> void:
	var y := size.y * (0.5 if not Settings.is_touch() else 0.42) - 5 * 27.0
	var x := size.x - ins.z if not Settings.is_touch() else ins.x + 250.0
	var ladder: bool = p.arena.fixed_gun(p.uid) >= 0
	for i in Arsenal.GUNS.size():
		if ladder:
			var step: bool = i == p.arena.roster[p.uid].step
			put(self, Vector2(x, y + i * 27.0), "%s   %d" % [Arsenal.gun(Arsenal.index_of(ArenaMatch.LADDER[i])).name, i + 1], 20 if step else 17, Color(UiKit.AMBER if step else UiKit.INK, alpha * (1.0 if step else 0.85)), HORIZONTAL_ALIGNMENT_RIGHT, 300)
			continue
		var on := i == p.gun
		put(self, Vector2(x, y + i * 27.0), "%s   %d" % [Arsenal.GUNS[i].name, (i + 1) % 10], 20 if on else 17, Color(UiKit.AMBER if on else UiKit.INK, alpha * (1.0 if on else 0.85)), HORIZONTAL_ALIGNMENT_RIGHT, 300)


## Names float over team-mates always, and over an enemy only while the crosshair is on them.
func _names(p: ArenaPlayer, a: ArenaMatch) -> void:
	_on_foe = false
	for uid in a.units:
		var u: Node3D = a.units[uid]
		if uid == a.me or not is_instance_valid(u) or u.dead or not a.roster.has(uid):
			continue
		var at: Vector3 = u.global_position + Vector3.UP * (1.45 if u.crouched else 2.05)
		if p.cam.is_position_behind(at):
			continue
		var foe := a.enemies(a.me, uid)
		var q := p.cam.unproject_position(at)
		if foe:
			var mid := p.cam.unproject_position(u.aim_point())
			if mid.distance_to(size / 2) > 60.0:
				continue
			var ray := PhysicsRayQueryParameters3D.create(p.cam.global_position, u.aim_point(), 1)
			if not u.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			_on_foe = _on_foe or mid.distance_to(size / 2) < maxf(12.0, size.y * 0.45 / maxf(p.cam.global_position.distance_to(u.global_position) * tan(deg_to_rad(p.cam.fov * 0.5)), 0.5) * 0.6)
		put(self, q, str(a.roster[uid].name), 16, Color(a.color_of(uid), 0.95 if foe else 0.7), HORIZONTAL_ALIGNMENT_CENTER, 200)
