class_name Rocket
extends Node3D
## Flies the same on every machine, but only the shooter's copy (or the host's, for bots) does damage.

var arena: ArenaMatch
var uid := 0
var gun := 0
var dir := Vector3.FORWARD
var _life := 5.0
var _trail := 0.0


static func launch(m: ArenaMatch, by: int, g: int, from: Vector3, toward: Vector3, _shown: Vector3) -> void:
	var r := Rocket.new()
	r.arena = m
	r.uid = by
	r.gun = g
	r.dir = toward
	m.get_parent().add_child(r)
	r.global_position = from + toward * 0.5
	if absf(toward.y) < 0.99:
		r.look_at(r.global_position + toward)
	r.reset_physics_interpolation()


func _ready() -> void:
	var s := Shapes.Sculpt.new()
	s.bar(Vector3(0, 0, 0.18), Vector3(0, 0, -0.12), 0.035, 0.035, "paint_teal")
	s.bar(Vector3(0, 0, -0.12), Vector3(0, 0, -0.22), 0.035, 0.006, "paint_red")
	s.bar(Vector3(0, 0, 0.18), Vector3(0, 0, 0.24), 0.03, 0.016, "glow")
	var m := MeshInstance3D.new()
	m.mesh = s.done()
	add_child(m)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.3)
	l.light_energy = 2.0
	l.omni_range = 6.0
	add_child(l)


func _physics_process(delta: float) -> void:
	var g := Arsenal.gun(gun)
	_life -= delta
	var to: Vector3 = global_position + dir * g.velocity * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, to, 1 | 2 | 4)
	if arena.units.has(uid):
		q.exclude = [arena.units[uid].get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		_burst(hit.position - dir * 0.08)
	elif _life <= 0.0:
		queue_free()
	else:
		global_position = to
		_trail -= delta
		if _trail <= 0.0:
			_trail = 0.03
			arena.fx.puff(to + dir * -0.3, 0.16)


func _burst(at: Vector3) -> void:
	queue_free()
	arena.fx.blast(at)
	Audio.shot_at("gun_blast", at, 6.0, randf_range(0.94, 1.06))
	var mine: bool = uid == arena.me or (Net.is_host() and arena.roster.has(uid) and arena.roster[uid].bot)
	if not mine:
		return
	var g := Arsenal.gun(gun)
	var claims := []
	for u in arena.units:
		var f: Node3D = arena.units[u]
		if f.dead or not (u == uid or arena.enemies(uid, u)):
			continue
		var mid: Vector3 = f.global_position + Vector3.UP * 0.9
		var amount := Arsenal.blast_at(g, maxf(at.distance_to(mid) - 0.6, 0.0))
		if amount <= 0.0:
			continue
		var wall := PhysicsRayQueryParameters3D.create(at, mid, 1)
		if get_world_3d().direct_space_state.intersect_ray(wall).is_empty():
			# Your own blast hurts, but less, so the launcher stays usable up close.
			claims.append([u, amount * (0.45 if u == uid else 1.0), false])
	for b in arena.fuel:
		var amount := Arsenal.blast_at(g, at.distance_to(b.global_position + Vector3.UP * 0.5))
		if b.full and amount > 0.0:
			claims.append([-b.index - 1, amount, false])
	arena.claim(uid, gun, claims)
