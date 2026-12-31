class_name Radar
extends Control
## A map of the ground around you, turned so that up is where you face. Friends always show. Enemies show
## only for a moment after they fire, so shooting gives you away.

const REACH := 26.0  # metres from the middle to the edge
const HEARD := 1.6

var level: Level
var _ground: ArrayMesh


func bind(l: Level) -> void:
	level = l
	_ground = ground(l)
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE


## The places people can stand, drawn from the bots' own walking map. Higher floors are lighter.
static func ground(l: Level) -> ArrayMesh:
	var found := l.find_children("*", "NavigationRegion3D", true, false)
	if found.is_empty() or found[0].navigation_mesh == null:
		return null
	var nm: NavigationMesh = found[0].navigation_mesh
	var at := nm.get_vertices()
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var low := INF
	var high := -INF
	for v in at:
		low = minf(low, v.y)
		high = maxf(high, v.y)
	var faces := []
	for i in nm.get_polygon_count():
		faces.append(nm.get_polygon(i))
	faces.sort_custom(func(a, b): return at[a[0]].y < at[b[0]].y)
	for f in faces:
		var k: float = (at[f[0]].y - low) / maxf(high - low, 1.0)
		for j in range(1, f.size() - 1):
			for n in [0, j, j + 1]:
				var v: Vector3 = at[f[n]]
				pts.append(Vector2(v.x, v.z))
				cols.append(Color(0.40, 0.46, 0.50, 0.85).lerp(Color(0.80, 0.84, 0.86, 0.9), k))
	if pts.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## Whose surroundings to show: this player's, or those of the teammate they are watching.
func eyes() -> Node3D:
	var p := level.player as ArenaPlayer
	var f: Node3D = level.arena.units.get(p.watching) if p and p.watching and level.arena else null
	return f if is_instance_valid(f) else level.player


## Where a point in the world lies on the radar.
func spot(p: Vector3) -> Vector2:
	var me := eyes()
	var to := Vector2(p.x - me.global_position.x, p.z - me.global_position.z)
	return size * 0.5 + to.rotated(me.yaw) * (size.x * 0.5 / REACH)


func _draw() -> void:
	if not is_instance_valid(level) or level.arena == null or not is_instance_valid(level.player):
		return
	var a := level.arena
	var me := eyes()
	var k := size.x * 0.5 / REACH
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.016, 0.022, 0.62))
	if _ground:
		var turn := Transform2D(me.yaw, Vector2(k, k), 0.0, size * 0.5)
		draw_mesh(_ground, null, turn * Transform2D(0.0, -Vector2(me.global_position.x, me.global_position.z)))
	for i in a.zones.size():
		var c := spot(a.zones[i])
		draw_arc(c, ArenaMatch.ZONE_REACH * k, 0, TAU, 24, a.color_of_team(a.owners[i]), 2.0)
		ArenaHud.put(self, c + Vector2(0, 6), char(65 + i), 16, a.color_of_team(a.owners[i]), HORIZONTAL_ALIGNMENT_CENTER, 40, 0.4)
	if a.flags:
		for t in 2:
			var f := spot(a.flags.place(t))
			var tone := a.color_of_team(t)
			draw_colored_polygon(PackedVector2Array([f + Vector2(0, -12), f + Vector2(10, -8), f + Vector2(0, -4)]), tone)
			draw_line(f, f + Vector2(0, -12), tone, 2.0)
	for s in a.supplies:
		if s.visible:
			var c := spot(s.global_position)
			draw_rect(Rect2(c - Vector2(5, 1.5), Vector2(10, 3)), Color(0.3, 1.0, 0.45))
			draw_rect(Rect2(c - Vector2(1.5, 5), Vector2(3, 10)), Color(0.3, 1.0, 0.45))
	for by in a.calls.list:
		var c: Dictionary = a.calls.list[by]
		if not c.foe:
			var q := (spot(c.at) - size * 0.5).limit_length(size.x * 0.5 - 6.0) + size * 0.5
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -7), q + Vector2(6, 0), q + Vector2(0, 7), q + Vector2(-6, 0)]), a.color_of(by))
	var now := Time.get_ticks_msec() * 0.001
	for uid in a.units:
		var u: Node3D = a.units[uid]
		if uid == a.me or not is_instance_valid(u) or u.dead:
			continue
		var foe := a.enemies(a.me, uid)
		var since: float = now - a.heard.get(uid, -99.0)
		if foe and since > HEARD:
			continue
		var tone := Color(a.color_of(uid) if not foe else FighterBody.RED, 1.0 if not foe else clampf((HEARD - since) * 2.0, 0.0, 1.0))
		var c := spot(u.global_position)
		var edge := (c - size * 0.5)
		if maxf(absf(edge.x), absf(edge.y)) > size.x * 0.5 - 6.0:
			c = size * 0.5 + edge * ((size.x * 0.5 - 6.0) / maxf(absf(edge.x), absf(edge.y)))
		draw_circle(c, 6.0, Color(0, 0, 0, 0.6 * tone.a))
		draw_circle(c, 4.5, tone)
		var lift: float = u.global_position.y - me.global_position.y
		if absf(lift) > 2.0:
			var s := -signf(lift)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 8 * s), c + Vector2(4, 8 * s), c + Vector2(0, 13 * s)]), tone)
	var m := size * 0.5
	draw_colored_polygon(PackedVector2Array([m + Vector2(0, -9), m + Vector2(6.5, 7), m + Vector2(0, 3.5), m + Vector2(-6.5, 7)]), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.25), false, 1.5)
