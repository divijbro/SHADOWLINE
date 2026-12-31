extends Node
## Plays a match through the real controls, for recording a gameplay video. Aim is smoothed like a hand.
## Run with --write-movie FILE.avi --fixed-fps 30.
## Args: --tool=film --map=arena_yard --guns=2,7 --seconds=10 [--warm=4] [--seed=1] [--time=sunset] [--weather=storm] [--sky-seed=7] [--clock=SECONDS]
## --mode=waves films the end of a fourth wave, with its heavy attacker.
## Prints FILM START with the movie frame at which the useful part begins.

const SPARE := 1000.0

var _held := {}
var _by_me := false


func _ready() -> void:
	var a := Settings.args
	seed(int(a.get("seed", 1)))
	Settings.data.game.tips = false
	await Game.start_match({"map": a.get("map", "arena_yard"), "mode": a.get("mode", "teams"), "fighters": 10, "goal": 60, "minutes": 8, "skill": int(a.get("skill", 1)), "day": 0, "time": a.get("time", "golden"), "weather": a.get("weather", "clear"), "seed": int(a.get("sky-seed", 7))})
	if Game.level.living:
		Game.level.arena.time_left -= float(a.get("clock", 40.0))
		Game.level.living.clock = Game.level.arena.elapsed()
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	var guns: Array = Array(str(a.get("guns", "2")).split(",")).map(func(s): return int(s))
	var seconds := float(a.get("seconds", 10))
	var warm := float(a.get("warm", 4))
	var t := -warm
	var foe: Node3D = null
	var seen := 0.0
	var strafe := 1.0
	var turn := 0.0
	var dt := 1.0 / Engine.physics_ticks_per_second
	var drawn := false
	var shown := Arsenal.HEALTH
	var close := 0.0
	var before := 0
	var told := false
	m.feed.connect(func(k: String, _v: String, _g: int, _h: bool, _c: Array): _by_me = k == m.roster[m.me].name)
	for u in m.units.values():
		if u is Fighter:
			u._rng.seed = int(a.get("seed", 1)) * 100 + u.uid
	if m.hold:
		m.hold.number = Waves.HEAVY_EVERY - 1
		m.hold.rest = 0.1
		await get_tree().create_timer(0.3).timeout
		m.hold._coming = mini(m.hold._coming, 3)
	RenderingServer.render_loop_enabled = false
	p.select(guns[0])
	while t < seconds:
		await get_tree().physics_frame
		t += dt
		# The take must not end early, so the player cannot be taken down while recording.
		# Hits still show on the health bar.
		# Hold out is filmed as it is, so there the player can fall.
		if not m.hold:
			var hit: float = maxf(SPARE - m.health.get(m.me, SPARE), 0.0)
			m.health[m.me] = SPARE
			shown = clampf(shown - hit + 30.0 * dt, 45.0, Arsenal.HEALTH)
			p.health = shown
		elif p.dead or m.over:
			print("FILM FELL at %.1f" % t)
			break
		elif m.hold.heavy and m.units[m.hold.heavy].dead and not told:
			told = true
			print("FILM HEAVY down at %.1f, by me %s" % [t, _by_me])
		if t > -0.4 and not drawn:
			drawn = true
			before = m.roster[m.me].kills
			RenderingServer.render_loop_enabled = true
			print("FILM START ", Engine.get_process_frames())
		var at := clampi(int(maxf(t, 0.0) / seconds * guns.size()), 0, guns.size() - 1)
		if p.gun != guns[at]:
			_hold("focus", false)
			p.select(guns[at])
			seen = 0.0
		# Keep to one enemy while they are in view, otherwise take the nearest one that is.
		if not is_instance_valid(foe) or foe.dead or not _clear(p, foe):
			foe = null
			var best := 1e9
			for uid in m.units:
				var u: Node3D = m.units[uid]
				if u.dead or not m.enemies(m.me, uid) or not _clear(p, u):
					continue
				var d := p.global_position.distance_to(u.global_position)
				if d < best:
					best = d
					foe = u
			seen = 0.0
		var goal := Vector3.INF
		var look: Vector3
		if foe:
			seen += dt
			look = foe.aim_point()
		else:
			goal = _nearest(m, p)
			var path := NavigationServer3D.map_get_path(p.get_world_3d().navigation_map, p.global_position, goal, true)
			goal = path[mini(1, path.size() - 1)] if path else goal
			if path.size() > 2 and p.global_position.distance_to(goal) < 0.8:
				goal = path[2]
			look = goal + Vector3.UP * 1.5
		var to := look - p.cam.global_position
		var want_yaw := atan2(-to.x, -to.z)
		var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
		var off := wrapf(want_yaw - p.yaw, -PI, PI)
		turn = lerpf(turn, clampf(off * 7.0, -3.4, 3.4), 1.0 - exp(-10.0 * dt))
		p.yaw = wrapf(p.yaw + turn * dt, -PI, PI)
		p.pitch = lerpf(p.pitch, want_pitch, 1.0 - exp(-7.0 * dt))
		var near := foe != null and absf(off) < 0.4
		if near and t > 0.0 and to.length() < 22.0:
			close += dt
		var scope: bool = p.current().get("scope", false)
		_hold("focus", near and seen > 0.25 and (scope or to.length() > 6.0))
		var ready := near and absf(off) * to.length() < 0.5 and seen > (1.1 if scope else 0.55)
		if p.current().auto:
			_hold("fire", ready and fmod(seen, 0.9) < 0.6)
		else:
			_hold("fire", ready and fmod(seen, 0.5) < 0.1)
		if randf() < dt * 0.9:
			strafe = -strafe
		_hold("move_forward", foe == null or to.length() > 16.0 and not scope)
		_hold("sprint", foe == null and absf(off) < 0.5)
		_hold("move_left", foe != null and strafe < 0.0 and not scope)
		_hold("move_right", foe != null and strafe > 0.0 and not scope)
		if p.ammo[p.gun] == 0 and p.reloading <= 0.0:
			p.reload()
	print("FILM END close %.1f s, kills %d" % [close, m.roster[m.me].kills - before])
	get_tree().quit()


func _hold(action: String, on: bool) -> void:
	if _held.get(action, false) == on:
		return
	_held[action] = on
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _clear(p: ArenaPlayer, u: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p.cam.global_position, u.aim_point(), 1)
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _nearest(m: ArenaMatch, p: ArenaPlayer) -> Vector3:
	var best := 1e9
	var out := p.global_position
	for uid in m.units:
		var u: Node3D = m.units[uid]
		if not u.dead and m.enemies(m.me, uid) and p.global_position.distance_to(u.global_position) < best:
			best = p.global_position.distance_to(u.global_position)
			out = u.global_position
	return out
