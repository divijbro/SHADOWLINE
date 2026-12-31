class_name ArenaHud
extends Control
## Match display, drawn directly: crosshair, health, ammunition, guns, score, names and who got whom.

const FEED_TIME := 5.0
const INTRO := 4.5  # seconds the opening title stays
var _intro_left := 0.0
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
var _lag := Arsenal.HEALTH  # the pale part of the health bar, which drains after a hit
var _down_for := 0.0  # seconds since going down
var _dealt := 0.0  # damage in the current run of hits
var _dealt_left := 0.0
var _radar := Radar.new()
var _dealt_to := 0
var _coach := Coach.new()
var _goal := ""
var _goal_left := 0.0
var _announcer := Announcer.new()
var _news := []
var _news_left := 0.0
var _streak := ""
var _streak_left := 0.0
var _struck := {}  # uid -> seconds their health stays visible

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
	add_child(_radar)
	Events.streak.connect(func(t: String):
		_streak = t
		_streak_left = 1.8
		Audio.play("objective", -8.0, 1.25))
	Events.goal.connect(func(t: String, n: int):
		_goal = "%s     +%d coins" % [t, n]
		_goal_left = 3.5
		Audio.play("checkpoint", -6.0, 1.15))
	Events.notice.connect(func(t: String):
		_notice.text = t
		_notice_left = 2.4)
	Events.player_hurt.connect(func(_a: float, from: Vector3): _hits.append([from, 1.0]))


func bind(l: Level) -> void:
	level = l
	_radar.bind(l)
	_coach.reset()
	_intro_left = 0.0 if Settings.args.has("shot") else INTRO
	_streak_left = 0.0
	_announcer = Announcer.new()
	_news_left = 0.0
	_goal_left = 0.0
	_feed.clear()
	_hits.clear()
	_notice_left = 0.0
	l.arena.feed.connect(func(k: String, v: String, g: int, h: bool, c: Array):
		_feed.push_front([k, v, Arsenal.gun(g).name, h, c, FEED_TIME])
		if _feed.size() > 5:
			_feed.pop_back())
	(l.player as ArenaPlayer).hit_marker.connect(func(head: bool, kill: bool, amount: float, whom: int):
		# Hits add up on one enemy. Another enemy starts a new count.
		_dealt = (_dealt if _dealt_left > 0.0 and whom == _dealt_to else 0.0) + amount
		_dealt_to = whom
		_dealt_left = 1.1
		_struck[whom] = 2.5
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
	_dealt_left -= delta
	_streak_left -= delta
	_intro_left -= delta
	_goal_left -= delta
	var corner := UiKit.insets(self)
	var wide := 140.0 if Settings.is_touch() else 200.0
	_radar.position = Vector2(corner.x, corner.y + (92.0 if Settings.is_touch() else 0.0))
	_radar.size = Vector2(wide, wide)
	_radar.visible = Settings.data.game.radar
	for u in _struck.keys():
		_struck[u] -= delta
		if _struck[u] <= 0.0:
			_struck.erase(u)
	_notice.modulate.a = clampf(_notice_left * 2.0, 0.0, 1.0)
	for f in _feed:
		f[5] -= delta
	_feed = _feed.filter(func(f): return f[5] > 0.0)
	for h in _hits:
		h[1] -= delta * 0.9
	_hits = _hits.filter(func(h): return h[1] > 0.0)
	var p := level.player as ArenaPlayer
	_lag = maxf(p.health, move_toward(_lag, p.health, delta * 160.0))
	if p.gun != _last_gun:
		_last_gun = p.gun
		_guns_left = 2.2
	_guns_left -= delta
	_news_left -= delta
	# One at a time: what happens meanwhile is said when this one has gone.
	var news := _announcer.run(delta, level.arena) if _news_left <= 0.0 else []
	if news:
		_news = news
		_news_left = 3.0
		Audio.play("notice", -9.0, 1.0 if news[1] else 0.8)
		if "win" in news[0] or "last gun" in news[0] or "minute" in news[0]:
			Audio.music("finale")
	_down_for = _down_for + delta if p.dead else 0.0
	if _intro_left <= 0.0:
		_coach.run(delta, p, level.arena)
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
	for uid in a.listed():
		var r: Dictionary = a.roster[uid]
		var tone := a.color_of(uid)
		on.draw_rect(Rect2(at.x, y, width, 31), Color(tone, 0.24 if uid == a.me else 0.10))
		on.draw_rect(Rect2(at.x, y, 4, 31), tone)
		put(on, Vector2(at.x + 18, y + 22), str(r.name) + ("   bot" if r.bot else "   %d ms" % int(a.delays[uid]) if a.delays.has(uid) and not a.over else ""), 19, UiKit.INK if not r.bot else Color(UiKit.INK, 0.75), HORIZONTAL_ALIGNMENT_LEFT, 168.0 if a.awards.has(uid) else width - 240)
		if a.awards.has(uid):
			put(on, Vector2(at.x + 190, y + 21), a.awards[uid], 15, UiKit.AMBER, HORIZONTAL_ALIGNMENT_LEFT, width - 190 - (300 if a.config.mode == "guns" else 210))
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
	_inside_smoke(p, a)
	_calls(p, a)
	_names(p, a)
	if not p.dead:
		_crosshair(p, c)
	if _mark > 0.0:
		var tone := Color(UiKit.DANGER if _mark_kill else UiKit.AMBER if _mark_head else UiKit.INK, _mark)
		var far := 15.0 + (1.0 - _mark) * 5.0 + (4.0 if _mark_kill else 0.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 7.0, c + d * far, tone, 2.5, true)
	if _dealt_left > 0.0:
		put(self, c + Vector2(34, 30), str(roundi(_dealt)), 22, Color(UiKit.DANGER if _mark_kill else UiKit.INK, clampf(_dealt_left * 3.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_LEFT, 120, 0.4)
		if a.practice() and a.units.has(_dealt_to):
			var u: Node3D = a.units[_dealt_to]
			put(self, c + Vector2(34, 54), "%d left     %d m" % [ceili(u.health), roundi(u.global_position.distance_to(p.global_position))], 18, Color(UiKit.INK, 0.85 * clampf(_dealt_left * 3.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_LEFT, 240)
	if _head_left > 0.0:
		put(self, c + Vector2(0, -44 - (0.9 - _head_left) * 14.0), "Headshot", 24, Color(UiKit.AMBER, clampf(_head_left * 2.5, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, 300, 0.4)
	for h in _hits:
		var b := Hud._bearing(p.cam, h[0])
		draw_arc(c, 128, b - 0.35, b + 0.35, 20, Color(UiKit.DANGER, h[1]), 9.0, true)
	_score(a, c.x, ins.y)
	_grenades(p, a, c)
	if _goal_left > 0.0:
		var show_ := clampf(minf(_goal_left * 2.0, (3.5 - _goal_left) * 5.0), 0.0, 1.0)
		_banner(c.x, "Goal reached", _goal, UiKit.AMBER, show_)
	elif _news_left > 0.0:
		_banner(c.x, "Match", _news[0], UiKit.AMBER if _news[1] else UiKit.DANGER, clampf(minf(_news_left * 2.0, (3.0 - _news_left) * 5.0), 0.0, 1.0))
	elif _coach.alpha > 0.0:
		_banner(c.x, "Tip", _coach.text, UiKit.INK, _coach.alpha)
	if _intro_left > 0.0 and _streak_left <= 0.0 and not p.dead and not Input.is_action_pressed("scores"):
		_intro(a, c.x, clampf(minf(_intro_left * 1.5, (INTRO - _intro_left) * 3.0), 0.0, 1.0))
	if _streak_left > 0.0:
		var pop := 1.0 + maxf(_streak_left - 1.6, 0.0) * 2.0
		put(self, Vector2(c.x, size.y * 0.32), _streak, int(46 * pop), Color(UiKit.AMBER, clampf(_streak_left * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, 600, 0.5)
	_zones(p, a, c.x, ins.y + 62.0)
	if a.flags and a.roster.has(a.me):
		_flags(p, a, c.x, ins.y + 62.0)
	# Health and ammunition sit in the bottom corners, or along the top where thumbs would cover them.
	var hx := ins.x
	var hy := size.y - ins.w
	var ax := size.x - ins.z
	var ay := size.y - ins.w
	if touch:
		hy = ins.y + 56.0
		ax = ins.x + 415.0
		ay = ins.y + 76.0
	if not p.watching:
		_own(p, a, Vector2(hx, hy), ax, ay, touch)
	if _guns_left > 0.0 and not p.dead:
		_gun_list(p, clampf(_guns_left * 2.0, 0.0, 1.0), ins)
	if (a.hold or a.rounds) and (a.rounds or not _down_for > 1.5):
		_squad(a, Vector2(ins.x, _radar.position.y + (_radar.size.y + 14.0 if _radar.visible else 0.0) + (24.0 if Settings.data.graphics.show_fps else 0.0)))
	_feed_list(ins)
	if p.dead and not a.over and a.rounds and (p.watching or a.fallen.is_empty()):
		put(self, Vector2(c.x, size.y * 0.80), "Watching %s" % a.roster[p.watching].name if p.watching and a.roster.has(p.watching) else "You are in from the next round", 26, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, 600, 0.4)
		if p.watching:
			put(self, Vector2(c.x, size.y * 0.80 + 28), "Fire for the next one.  You are back when the round ends", 18, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, 700)
	elif p.dead and not a.over:
		put(self, Vector2(c.x, size.y * 0.30), "Down", 54, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, 600, 0.45)
		var how := "Back in a moment"
		if a.fallen and a.roster.has(a.fallen.by):
			how = "%s, %s%s%s.  They had %d health left" % [a.roster[a.fallen.by].name, Arsenal.gun(a.fallen.gun).name, ", headshot" if a.fallen.head else "", ", %d m" % roundi(a.fallen.far) if a.fallen.far >= 0.0 else "", ceili(a.fallen.left)]
			if a.fallen.left <= 0.0:
				how = how.get_slice(".  ", 0)
		if a.hold or a.flags:
			how += ".  Back in %d" % maxi(ceili(a.respawn() - _down_for), 1)
		put(self, Vector2(c.x, size.y * 0.30 + 36), how, 20, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, 900)
	# The table waits a moment, so it does not cover the view of whoever got you.
	if _down_for > 1.5 and a.rounds == null or Input.is_action_pressed("scores"):
		var h := 34.0 * (a.listed().size() + 1)
		var at := Vector2(c.x - 310, size.y * 0.37)
		draw_rect(Rect2(at - Vector2(20, 12), Vector2(660, h + 44 + 28 * a.goals.size())), Color(0.012, 0.016, 0.022, 0.72))
		draw_scores(self, a, at, 620.0)
		for i in a.goals.size():
			var goal := a.goals[i]
			var row := at + Vector2(0, h + 24 + 28 * i)
			var tone := UiKit.AMBER if goal.done else UiKit.INK
			put(self, row, Challenges.text(goal), 18, tone, HORIZONTAL_ALIGNMENT_LEFT, 460)
			put(self, row + Vector2(620, 0), "Done, +%d coins" % goal.pay if goal.done else "%d / %d     %d coins" % [Challenges.progress(goal, a.mine), goal.need, goal.pay], 18, tone, HORIZONTAL_ALIGNMENT_RIGHT, 200)
	if Settings.data.graphics.show_fps or Settings.args.has("show-fps"):
		put(self, Vector2(ins.x, ins.y + 14 + (_radar.size.y + 10.0 if _radar.visible and not touch else 0.0)), "%d fps   graphics memory %d MB   memory %d MB" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, OS.get_static_memory_usage() / 1048576], 16, UiKit.DIM)


## This player's health, gun and grenades.
func _own(p: ArenaPlayer, a: ArenaMatch, at_health: Vector2, ax: float, ay: float, touch: bool) -> void:
	_health(p, at_health, 250.0 if touch else 340.0)
	var g := p.current()
	var left := p.ammo[p.gun]
	put(self, Vector2(ax, ay - 16), "Reloading" if p.reloading > 0.0 else "%d / %d" % [left, g.mag], 26 if p.reloading > 0.0 else 38, UiKit.DANGER if left <= g.mag * 0.25 and p.reloading <= 0.0 else UiKit.INK, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	put(self, Vector2(ax, ay - 56), g.name, 20, UiKit.AMBER, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	if a.fixed_gun(a.me) < 0:
		for i in int(Arsenal.FRAG.mag):
			var at := Vector2(ax - 8 - i * 22, ay - 92) if not touch else Vector2(ax + 16 + i * 22, ay - 27)
			var ink := Color(UiKit.INK, 0.95 if i < p.grenades else 0.22)
			draw_circle(at, 7.0, ink)
			draw_rect(Rect2(at + Vector2(-3, -12), Vector2(6, 5)), ink)
		# The smoke is a small canister beside them.
		var can := Vector2(ax - 12 - Arsenal.FRAG.mag * 22, ay - 92) if not touch else Vector2(ax + 20 + Arsenal.FRAG.mag * 22, ay - 27)
		var pale := Color(0.62, 0.86, 0.95, 0.95 if p.smokes > 0 else 0.22)
		draw_rect(Rect2(can + Vector2(-5, -8), Vector2(10, 15)), pale)
		draw_rect(Rect2(can + Vector2(-2, -13), Vector2(4, 4)), pale)
	if p.reloading > 0.0:
		draw_rect(Rect2(ax - 160, ay - 6, 160, 5), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(ax - 160, ay - 6, 160 * (1.0 - p.reloading / g.reload), 5), UiKit.AMBER)


## The first seconds: where this is, what wins, and which side you are on.
func _intro(a: ArenaMatch, x: float, alpha: float) -> void:
	var y := size.y * (0.55 if Settings.is_touch() else 0.33)  # chat is in the way on a touch screen
	draw_rect(Rect2(x - 270, y - 58, 540, 138 if a.teams() and not a.practice() else 106), Color(0.012, 0.016, 0.022, 0.55 * alpha))
	draw_rect(Rect2(x - 270, y - 58, 540, 2), Color(UiKit.AMBER, alpha))
	put(self, Vector2(x, y), ArenaMatch.MAPS[a.config.map].title, 52, Color(UiKit.INK, alpha), HORIZONTAL_ALIGNMENT_CENTER, 800, 0.5)
	put(self, Vector2(x, y + 34), goal_line(a.config), 21, Color(UiKit.INK, alpha * 0.95), HORIZONTAL_ALIGNMENT_CENTER, 900)
	if a.teams() and not a.practice():
		put(self, Vector2(x, y + 64), "Blue bands are your team, red bands are not", 19, Color(FighterBody.BLUE.lightened(0.35), alpha), HORIZONTAL_ALIGNMENT_CENTER, 900, 0.3)


## In Hold out and Showdown: how the rest of the squad is doing.
func _squad(a: ArenaMatch, at: Vector2) -> void:
	var y := at.y
	for uid in a.roster:
		if uid == a.me or a.enemies(a.me, uid) or not a.units.has(uid) or y > at.y + 170.0:
			continue
		var u: Node3D = a.units[uid]
		draw_rect(Rect2(at.x, y, 140, 30), Color(0.012, 0.016, 0.022, 0.5))
		put(self, Vector2(at.x + 8, y + 18), str(a.roster[uid].name) + ("   down" if u.dead else ""), 15, UiKit.DANGER if u.dead else UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, 126)
		draw_rect(Rect2(at.x + 8, y + 23, 124, 3), Color(0, 0, 0, 0.5))
		if not u.dead:
			draw_rect(Rect2(at.x + 8, y + 23, 124.0 * clampf(u.health / Arsenal.HEALTH, 0.0, 1.0), 3), FighterBody.BLUE)
		y += 34.0


static func goal_line(c: Dictionary) -> String:
	match c.mode:
		"practice": return "Practice range. Nobody shoots back"
		"guns": return "Gun game. First through all ten guns wins"
		"waves": return "Hold out together for %d waves" % c.goal
		"rounds": return "Showdown. One life a round, first to %d rounds" % c.goal
		"flags": return "Capture the flag. First to %d" % c.goal
		"zones": return "Zones. Hold them, first to %d points" % c.goal
	return "%s. First to %d takedowns" % [ArenaMatch.MODES[c.mode], c.goal]


## A live grenade close by gets a marker, on the grenade itself or at the edge of the view.
## From inside a cloud nobody sees out, whatever the graphics level.
func _inside_smoke(p: ArenaPlayer, a: ArenaMatch) -> void:
	for s in a.smokes:
		var deep := 1.0 - s.middle().distance_to(p.cam.global_position) / (Smoke.REACH * 0.86)
		if deep > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(s.color() * 0.78, minf(deep * 3.0, 0.9) * s.thickness()))


func _grenades(p: ArenaPlayer, a: ArenaMatch, c: Vector2) -> void:
	if p.dead:
		return
	for g: Grenade in get_tree().get_nodes_in_group("grenade"):
		var d := g.global_position.distance_to(p.global_position)
		if d > 9.0 or not (g.uid == a.me or a.enemies(a.me, g.uid)):
			continue
		var b := Hud._bearing(p.cam, g.global_position)
		var at := c + Vector2(cos(b), sin(b)) * 170.0
		var tone := Color(UiKit.DANGER if d < 6.0 else UiKit.AMBER, 0.95)
		draw_circle(at, 20.0, Color(0, 0, 0, 0.6))
		draw_arc(at, 20.0, 0, TAU, 32, tone, 2.5, true)
		draw_circle(at + Vector2(0, 2), 7.0, tone)
		draw_rect(Rect2(at + Vector2(-3, -10), Vector2(6, 6)), tone)
		draw_line(c + Vector2(cos(b), sin(b)) * 194.0, c + Vector2(cos(b), sin(b)) * 204.0, tone, 4.0)


## Your own health: a cross, the number, and a bar in steps of fifty. Low health reddens the edges of the view.
func _health(p: ArenaPlayer, at: Vector2, w: float) -> void:
	var k := clampf(p.health / p.max_health(), 0.0, 1.0)
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
	var tone := Color(0.42, 0.86, 0.48) if k > 0.6 else UiKit.AMBER if k > 0.3 else UiKit.DANGER
	if k < 0.4 and not p.dead:
		var deep := size.y * 0.22
		var red := Color(0.62, 0.02, 0.01, (0.4 - k) * (0.95 + beat * 0.45))
		var none := Color(red, 0.0)
		for e in [[Vector2.ZERO, Vector2(size.x, 0), Vector2(0, deep)], [Vector2(0, size.y), size, Vector2(0, -deep)], [Vector2.ZERO, Vector2(0, size.y), Vector2(deep, 0)], [Vector2(size.x, 0), size, Vector2(-deep, 0)]]:
			draw_polygon(PackedVector2Array([e[0], e[1], e[1] + e[2], e[0] + e[2]]), PackedColorArray([red, red, none, none]))
	draw_rect(Rect2(at + Vector2(-12, -66), Vector2(w + 24, 76)), Color(0.012, 0.016, 0.022, 0.5))
	draw_rect(Rect2(at + Vector2(9, -54), Vector2(8, 26)), tone)
	draw_rect(Rect2(at + Vector2(0, -45), Vector2(26, 8)), tone)
	put(self, at + Vector2(38, -26), str(ceili(p.health)), 40, UiKit.INK if k > 0.3 else tone, HORIZONTAL_ALIGNMENT_LEFT, 120, 0.45)
	put(self, at + Vector2(116, -28), "/ %d" % p.max_health(), 18, UiKit.DIM)
	var bar := Rect2(at + Vector2(0, -14), Vector2(w, 14))
	draw_rect(bar, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(w * clampf(_lag / p.max_health(), 0.0, 1.0), 14)), Color(1.0, 0.86, 0.78, 0.75))
	draw_rect(Rect2(bar.position, Vector2(w * k, 14)), tone)
	for i in range(1, int(p.max_health() / 50.0)):
		draw_rect(Rect2(bar.position + Vector2(w * i * 50.0 / p.max_health() - 1.0, 0), Vector2(2, 14)), Color(0, 0, 0, 0.55))


func _banner(x: float, head: String, body: String, ink: Color, show_: float) -> void:
	var y := size.y * 0.15
	draw_rect(Rect2(x - 300, y, 600, 56), Color(0.012, 0.016, 0.022, 0.66 * show_))
	draw_rect(Rect2(x - 300, y, 5, 56), Color(ink, show_))
	put(self, Vector2(x, y + 21), head, 16, Color(ink, show_), HORIZONTAL_ALIGNMENT_CENTER, 580)
	put(self, Vector2(x, y + 45), body, 20, Color(UiKit.INK, show_), HORIZONTAL_ALIGNMENT_CENTER, 580)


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
	if a.practice():
		put(self, Vector2(x, y + 24), "Practice range", 24, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, 300, 0.4)
		put(self, Vector2(x, y + 48), "%d down     %d%% on target" % [a.mine.kills, roundi(100.0 * a.mine.hits / maxi(a.mine.shots, 1))], 18, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, 400)
		return
	if a.hold:
		var w := a.hold
		draw_rect(Rect2(x - 95, y, 190, 60), Color(0.012, 0.016, 0.022, 0.5))
		put(self, Vector2(x, y + 24), "Wave %d of %d" % [maxi(w.number, 1), a.config.goal], 24, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, 300, 0.4)
		put(self, Vector2(x, y + 50), ("Next wave in %d" if w.number else "First wave in %d") % ceili(w.rest) if w.rest > 0.0 else "%d left" % w.left, 20, UiKit.AMBER if w.rest > 0.0 else FighterBody.RED.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER, 300, 0.3)
		return
	var t := maxi(ceili(a.rounds.left if a.rounds else a.time_left), 0)
	put(self, Vector2(x, y + 24), "%d:%02d" % [t / 60, t % 60], 26, UiKit.AMBER if a.rounds and a.rounds.resting else UiKit.INK if t > (15 if a.rounds else 30) else UiKit.DANGER, HORIZONTAL_ALIGNMENT_CENTER, 120)
	if not a.roster.has(a.me):
		return
	var both := a.scores()
	for s in [[-1.0, both[0], FighterBody.BLUE], [1.0, both[1], FighterBody.RED]]:
		var w := 150.0
		var left := x + 60.0 if s[0] > 0 else x - 60.0 - w
		put(self, Vector2(x + s[0] * 92.0, y + 28), str(s[1]), 34, s[2], HORIZONTAL_ALIGNMENT_CENTER, 90, 0.4)
		draw_rect(Rect2(left, y + 38, w, 5), Color(0, 0, 0, 0.5))
		var fill := w * clampf(float(s[1]) / a.config.goal, 0.0, 1.0)
		draw_rect(Rect2(left if s[0] > 0 else left + w - fill, y + 38, fill, 5), s[2])
		# One mark for each fighter, filled while they are up.
		if a.rounds:
			var side: int = a.roster[a.me].team if s[0] < 0 else 1 - a.roster[a.me].team
			var up := a.rounds.up(side)
			for i in a.roster.values().filter(func(r): return r.team == side).size():
				draw_circle(Vector2(x + s[0] * (68.0 + i * 15.0), y + 56), 4.5, s[2] if i < up else Color(0, 0, 0, 0.55))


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


## Both flags: how they are doing under the score, and where to go for them.
func _flags(p: ArenaPlayer, a: ArenaMatch, x: float, y: float) -> void:
	var f := a.flags
	var mine: int = a.roster[a.me].team
	for t in 2:
		var tone := a.color_of_team(t)
		var at := Vector2(x + (-46.0 if t == mine else 46.0), y + 14.0)
		_flag_badge(at, tone)
		put(self, at + Vector2(0, 32), "safe" if f.home[t] else "taken" if f.holder[t] else "dropped", 15, UiKit.INK if f.home[t] else UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER, 90)
		if p.dead or f.holder[t] == a.me:
			continue
		_flag_mark(p, f.place(t) + Vector3.UP * 2.9, tone, "")
	if f.holder[1 - mine] == a.me and not p.dead:
		put(self, Vector2(x, y + 74), "You have their flag. Bring it home", 22, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER, 600, 0.35)
		_flag_mark(p, f.homes[mine] + Vector3.UP * 2.9, UiKit.AMBER, "Home  ")


func _flag_mark(p: ArenaPlayer, at: Vector3, tone: Color, word: String) -> void:
	if p.cam.is_position_behind(at):
		return
	var q := p.cam.unproject_position(at)
	_flag_badge(q, tone)
	put(self, q + Vector2(0, 32), "%s%d m" % [word, int(p.global_position.distance_to(at))], 15, Color(UiKit.INK, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 120)


func _flag_badge(at: Vector2, tone: Color) -> void:
	draw_circle(at, 15.0, Color(0, 0, 0, 0.55))
	draw_line(at + Vector2(-5, -9), at + Vector2(-5, 9), tone, 2.0)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-4, -9), at + Vector2(9, -4), at + Vector2(-4, 1)]), tone)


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
	var x := size.x - ins.z if not Settings.is_touch() else ins.x + 350.0
	if p.arena.config.arms != "all":
		return
	var ladder: bool = p.arena.config.mode == "guns"
	for i in Arsenal.GUNS.size():
		if ladder:
			var step: bool = i == p.arena.roster[p.uid].step
			put(self, Vector2(x, y + i * 27.0), "%s   %d" % [Arsenal.gun(Arsenal.index_of(ArenaMatch.LADDER[i])).name, i + 1], 20 if step else 17, Color(UiKit.AMBER if step else UiKit.INK, alpha * (1.0 if step else 0.85)), HORIZONTAL_ALIGNMENT_RIGHT, 300)
			continue
		var on := i == p.gun
		put(self, Vector2(x, y + i * 27.0), "%s   %d" % [Arsenal.GUNS[i].name, (i + 1) % 10], 20 if on else 17, Color(UiKit.AMBER if on else UiKit.INK, alpha * (1.0 if on else 0.85)), HORIZONTAL_ALIGNMENT_RIGHT, 300)


## What the team has pointed out: enemies in red, places in the colour of whoever marked them.
func _calls(p: ArenaPlayer, a: ArenaMatch) -> void:
	for by in a.calls.list:
		var c: Dictionary = a.calls.list[by]
		# A call to where this player stands needs no marker on their own screen.
		if not a.roster.has(by) or by == a.me and p.cam.global_position.distance_to(c.at) < 3.0:
			continue
		var at: Vector3 = c.at + Vector3.UP * (2.35 if c.foe else 0.4)
		var seen := clampf(c.left * 2.0, 0.0, 1.0)
		var tone := Color(FighterBody.RED if c.foe else a.color_of(by), seen)
		var room := Vector2(70, 90)
		var q := p.cam.unproject_position(at)
		if p.cam.is_position_behind(at):
			# Behind you: at the edge, on the side to turn to.
			var side := p.cam.to_local(at).x
			q = Vector2(size.x if side >= 0.0 else 0.0, size.y * 0.5)
		q = q.clamp(room, size - room)
		var shape := PackedVector2Array([q + Vector2(-9, -20), q + Vector2(9, -20), q + Vector2(0, -6)]) if c.foe else PackedVector2Array([q + Vector2(0, -24), q + Vector2(9, -14), q + Vector2(0, -4), q + Vector2(-9, -14)])
		draw_colored_polygon(shape, tone)
		shape.append(shape[0])
		draw_polyline(shape, Color(0, 0, 0, 0.7 * seen), 1.5, true)
		put(self, q + Vector2(0, -30), "%d m" % int(p.global_position.distance_to(c.at)), 15, Color(UiKit.INK, 0.9 * seen), HORIZONTAL_ALIGNMENT_CENTER, 90)
		if not c.foe:
			put(self, q + Vector2(0, 14), "You" if by == a.me else str(a.roster[by].name), 14, tone, HORIZONTAL_ALIGNMENT_CENTER, 140)


## Names float over team-mates always, and over an enemy only while the crosshair is on them.
func _names(p: ArenaPlayer, a: ArenaMatch) -> void:
	_on_foe = false
	if p.dead and not p.watching:
		return  # they would run into the words about who did it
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
			if a.hidden(p.cam.global_position, u.aim_point()):
				continue
			if not u.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			_on_foe = _on_foe or mid.distance_to(size / 2) < maxf(12.0, size.y * 0.45 / maxf(p.cam.global_position.distance_to(u.global_position) * tan(deg_to_rad(p.cam.fov * 0.5)), 0.5) * 0.6)
		put(self, q, "Heavy" if a.heavy(uid) else str(a.roster[uid].name), 16, Color(a.color_of(uid), 0.95 if foe else 0.7), HORIZONTAL_ALIGNMENT_CENTER, 200)
		# How much health is left shows for a moment after you hit someone, never before.
		if _struck.has(uid):
			var seen := clampf(_struck[uid] * 2.0, 0.0, 1.0)
			draw_rect(Rect2(q + Vector2(-33, 7), Vector2(66, 7)), Color(0, 0, 0, 0.65 * seen))
			draw_rect(Rect2(q + Vector2(-32, 8), Vector2(64.0 * clampf(u.health / a.full_health(uid), 0.0, 1.0), 5)), Color(a.color_of(uid), seen))
