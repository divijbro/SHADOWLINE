class_name Fighter
extends CharacterBody3D
## Everyone in a match except the local player. On the host, bots think here. Everywhere else, and for
## other people, it follows the positions that arrive over the network.

## Per skill level: seconds to react, aim error in degrees, turn speed, share of time spent shooting, sight.
const SKILL: Array[Dictionary] = [
	{"react": 0.75, "error": 5.0, "turn": 3.2, "burst": 0.45, "sight": 42.0, "strafe": 0.35},
	{"react": 0.45, "error": 3.0, "turn": 5.0, "burst": 0.62, "sight": 55.0, "strafe": 0.7},
	{"react": 0.28, "error": 1.8, "turn": 7.5, "burst": 0.78, "sight": 70.0, "strafe": 0.95},
	{"react": 0.16, "error": 1.0, "turn": 11.0, "burst": 0.92, "sight": 90.0, "strafe": 1.0},
]

## How a bot likes to fight. None hits harder or aims better: they only choose differently.
## flank: chance to go round an enemy instead of straight at them. keep: how far off it stays.
## hide: how readily it takes cover. likes: guns it picks more often.
const KINDS: Array[Dictionary] = [
	{"id": "steady", "flank": 0.35, "keep": 1.0, "hide": 1.0, "likes": ["kestrel", "avalanche"]},
	{"id": "rusher", "flank": 0.2, "keep": 0.7, "hide": 0.8, "likes": ["wasp", "breaker", "pulse"]},
	{"id": "marksman", "flank": 0.1, "keep": 1.35, "hide": 1.2, "likes": ["ridgeline", "longline", "trident"]},
	{"id": "flanker", "flank": 0.6, "keep": 1.0, "hide": 1.1, "likes": ["kestrel", "wasp", "k7"]},
]

const CALL := 26.0  # metres a call to team mates carries

var arena: ArenaMatch
var uid := 0
var driven := false
var skill := 1
var dead := true
var health := Arsenal.HEALTH
var full := Arsenal.HEALTH
var heavy := false  # see Waves
var _nades := 2
var _smokes := 1
var _smoke_wait := 0.0
var _mark: Fuel  # a barrel worth shooting instead of the enemy beside it
var _mark_wait := 0.0
var _hit_from := Vector3.ZERO
var _nade_wait := 2.0
var yaw := 0.0
var pitch := 0.0
var gun := 2
var crouched := false
var body: FighterBody
var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _air := false
# Following
var _glide := Glide.new()
var _clock := 0.0
var _fresh := true
# Thinking
var _agent: NavigationAgent3D
var _foe := 0
var _order := Vector3.ZERO  # a place a player asked this bot to hold
var _order_left := 0.0
var _seen := 0.0
var _unseen := 99.0
var _last_seen := Vector3.ZERO
var _look_wait := 0.0
var _think := 0.0
var _cool := 0.0
var _butt := 0.0  # seconds until it can strike at arm's reach again
var _ammo := 30
var _reload := 0.0
var _trigger := 0.0
var _strafe := 1.0
var _strafe_wait := 0.0
var _error := Vector2.ZERO
var _error_to := Vector2.ZERO
var _error_wait := 0.0
var _swap := 0.0
var _stuck := 0.0
var _step := 0.0
var _goal := Vector3.ZERO
var _cover := Vector3.INF  # where this bot is hiding, or INF
var _post := Vector3.INF  # the middle of a zone worth staying in
var _hold := 0.0  # seconds left behind cover
var _hide_wait := 0.0
var _scare := 0.0  # seconds until it next looks for grenades
var _flee := Vector3.ZERO
var _kind: Dictionary = KINDS[0]
var _via := Vector3.INF  # a place off to the side of an enemy, on the way round, or INF
var _via_left := 0.0
var _flank_wait := 0.0  # seconds until it may think about going round again
var _ear := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("fighter")
	add_to_group("actor")
	collision_layer = 0
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.36
	_capsule.height = 1.8
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = 0.9
	add_child(_shape)
	body = FighterBody.new(arena.color_of(uid), uid, arena.roster[uid].get("look", [0, 0]))
	add_child(body)
	body.visible = false
	_rng.randomize()
	if driven:
		_kind = kind_for(uid)
		_agent = NavigationAgent3D.new()
		_agent.path_desired_distance = 0.6
		_agent.target_desired_distance = 1.2
		_agent.path_max_distance = 3.0
		add_child(_agent)


## Neighbouring numbers are on opposite teams, so both sides get the same mix.
static func kind_for(id: int) -> Dictionary:
	return KINDS[(id >> 1) % KINDS.size()]


func grounded() -> bool:
	return not _air


func muzzle() -> Vector3:
	return body.muzzle()


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (0.75 if crouched else 1.25)


func head_point() -> Vector3:
	return body.head_point()


func eye_point() -> Vector3:
	return global_position + Vector3.UP * (1.0 if crouched else 1.6)


func stand_by() -> void:
	set_physics_process(false)
	body.speed = Vector2.ZERO


func rise(at: Vector3, face: float, with_gun: int) -> void:
	dead = false
	full = arena.full_health(uid)
	if arena.heavy(uid) != heavy:
		heavy = not heavy
		body.scale = Vector3.ONE * (1.16 if heavy else 1.0)
		body.wear([6, 5] if heavy else arena.roster[uid].get("look", [0, 0]))
	health = full
	velocity = Vector3.ZERO
	global_position = at
	yaw = face
	pitch = 0.0
	_glide.clear()
	_fresh = true
	_crouch(false)
	collision_layer = 4
	body.visible = true
	body.fall(false)
	body.rotation.y = yaw
	reset_physics_interpolation()
	if with_gun >= 0:
		_carry(with_gun)
	_nades = 2
	_smokes = 1
	if driven:
		_foe = 0
		_order_left = 0.0
		_unseen = 99.0
		_cover = Vector3.INF
		_via = Vector3.INF
		_flank_wait = _rng.randf_range(0.0, 2.0)
		_hold = 0.0
		_goal = at
		_choose_gun(randf_range(8.0, 40.0))


func take(hp: float, _amount: float, from: Vector3) -> void:
	health = hp
	_hit_from = from
	if driven and _foe == 0:
		_last_seen = from
		_unseen = 0.0
		_goal = from


## A shot nearby. A bot with nobody in sight may turn and go to look.
func hear(at: Vector3) -> void:
	if not driven or dead or _unseen < 3.0 or _ear > 0.0 or _hold > 0.0:
		return
	var d := global_position.distance_to(at)
	if d > 30.0:
		return
	_ear = 3.0
	if _rng.randf() < [0.2, 0.4, 0.6, 0.8][skill]:
		_last_seen = at + Vector3(_rng.randfn(), 0, _rng.randfn()) * d * 0.08
		_unseen = 1.0


func drop(with := -1) -> void:
	dead = true
	health = 0.0
	collision_layer = 0
	velocity = Vector3.ZERO
	body.speed = Vector2.ZERO
	var push := global_position - _hit_from
	push.y = 0.0
	push = push.normalized()
	var hard := 1.0 if with in [Arsenal.FRAG_ID, Arsenal.FUEL_ID] or with >= 0 and with < Arsenal.GUNS.size() and Arsenal.gun(with).get("projectile", false) else 0.0
	# Nobody is thrown through a wall.
	var way := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, global_position + Vector3.UP * 0.9 + push * 2.6, 1)
	if hard > 0.0 and is_inside_tree() and not get_world_3d().direct_space_state.intersect_ray(way).is_empty():
		hard = 0.15
	body.fall(true, push.rotated(Vector3.UP, -body.rotation.y), hard)
	Audio.play_at("land", global_position, -2.0, 0.8)
	var t := create_tween()
	t.tween_interval(minf(arena.respawn() if arena else ArenaMatch.RESPAWN, 4.0) - 0.4)
	t.tween_callback(func():
		if dead:
			body.visible = false)


func _carry(i: int) -> void:
	i = clampi(i, 0, Arsenal.GUNS.size() - 1)
	if i != gun or body._gun_index != i:
		gun = i
		body.carry(i)


## A gun game handed out the next gun.
func rearm() -> void:
	if driven and not dead:
		_choose_gun(10.0)


func _crouch(on: bool) -> void:
	if on != crouched:
		crouched = on
		_capsule.height = 1.46 if on else 1.8
		_shape.position.y = _capsule.height / 2


## Positions from the network, and the sender's time when they were true.
func follow(at: Vector3, face: float, look: float, flags: int, with_gun: int, when: float) -> void:
	# A place from before they came back would drag them to where they fell.
	if driven or dead or flags & 4 != 0:
		return
	if _fresh or at.distance_to(global_position) > 8.0:
		_glide.clear()
		global_position = at
		reset_physics_interpolation()
		_fresh = false
	_glide.push(when, _clock, at, face, clampf(look, -1.5, 1.5))
	_crouch(flags & 1 != 0)
	_air = flags & 2 != 0
	_carry(with_gun)


func _physics_process(delta: float) -> void:
	_clock += delta
	if dead:
		return
	var before := global_position
	if driven:
		_drive(delta)
	else:
		var now := _glide.show(_clock, delta)
		if now:
			global_position = now[0]
			yaw = now[1]
			pitch = now[2]
	var v := (global_position - before) / delta
	var local := Basis(Vector3.UP, -yaw) * Vector3(v.x, 0, v.z)
	body.speed = body.speed.lerp(Vector2(local.x, -local.z).limit_length(9.0), 1.0 - exp(-12.0 * delta))
	body.crouch = 1.0 if crouched else 0.0
	body.airborne = _air
	body.pitch = pitch
	body.rotation.y = yaw
	_step += Vector2(v.x, v.z).length() * delta
	if _step > 2.3 and not _air:
		_step = 0.0
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.5, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		Audio.step(str(hit.collider.get_meta("surface", "concrete")) if hit else "concrete", global_position, -9.0)


# --- bots ----------------------------------------------------------------------------------

func _drive(delta: float) -> void:
	var s := SKILL[skill]
	if arena.practice():
		# A target: it keeps its head up, and every other one stays where it started.
		_unseen = 99.0
		_aim(delta, s, null)
		if (uid >> 1) % 2 == 0:
			_walk(delta, s, null)
		return
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.12 + _rng.randf() * 0.05
		_look_around(s)
	_unseen += delta
	_ear -= delta
	_hide_wait -= delta
	_hold = maxf(_hold - delta, 0.0)
	var foe: Node3D = arena.units.get(_foe)
	if foe and foe.dead:
		_foe = 0
		foe = null
	var visible_now := foe != null and _unseen < 0.25
	_seen = _seen + delta if visible_now else 0.0
	_aim(delta, s, foe if visible_now else null)
	_shoot(delta, s, foe if visible_now else null)
	if foe == null or not visible_now:
		_throw(delta)
	else:
		_cloak(delta, foe)
	_walk(delta, s, foe if visible_now else null)


## Finds the nearest enemy in front with a clear line, and keeps the current one unless another is much closer.
func _look_around(s: Dictionary) -> void:
	var space := get_world_3d().direct_space_state
	var ahead := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var best := 0
	# Fog, rain and darkness hide people from bots as much as from players.
	var best_d: float = s.sight
	var sky: LivingSky = arena._level.living
	if sky and not sky.level.indoor:
		best_d = minf(best_d, Climate.sight(sky.state))
	for u in arena.units:
		var f: Node3D = arena.units[u]
		if f.dead or not arena.enemies(uid, u):
			continue
		var to: Vector3 = f.aim_point() - eye_point()
		var d := to.length() * (0.7 if u == _foe else 1.0)
		# About 150 degrees of vision, plus hearing for anyone right behind.
		if d > best_d or (ahead.dot(to.normalized()) < 0.25 and to.length() > 5.0 and u != _foe):
			continue
		var q := PhysicsRayQueryParameters3D.create(eye_point(), f.aim_point(), 1)
		if space.intersect_ray(q).is_empty() and not arena.hidden(eye_point(), f.aim_point()):
			best = u
			best_d = d
	if best:
		if best != _foe:
			_seen = 0.0
			_call_out(arena.units[best].global_position)
		_foe = best
		_unseen = 0.0
		_last_seen = arena.units[best].global_position


## Tells team mates nearby where an enemy is. Those with nothing better to do come and help, by skill.
func _call_out(at: Vector3) -> void:
	if not arena.teams():
		return
	for u in arena.units.values():
		if u is Fighter and u != self and u.driven and not u.dead and not arena.enemies(uid, u.uid) and u.global_position.distance_to(global_position) < CALL:
			u.called(at)


## A team mate saw someone. It is hearsay, so the place is only roughly right.
func called(at: Vector3) -> void:
	if _unseen < 4.0 or _hold > 0.0 or _ear > 0.0 or health < full * 0.45:
		return
	_ear = 3.0
	if _rng.randf() < [0.15, 0.4, 0.6, 0.75][skill]:
		_last_seen = at + Vector3(_rng.randfn(), 0, _rng.randfn()) * 1.5
		_unseen = 1.0


## A player pointed out an enemy, or a place to hold. Returns whether this bot goes there.
func told(at: Vector3, foe: bool) -> bool:
	if _hold > 0.0 or heavy or _foe or health < full * 0.35 or (arena.flags and (arena.flags.carrying(uid) or arena.flags.guards(uid))):
		return false
	if foe:
		if at.distance_to(global_position) > CALL * 1.5:
			return false
		_last_seen = at
		_unseen = 0.5
	else:
		_order = _nearest(at)
		_order_left = 12.0
		_via = Vector3.INF
		_goal = _order
		_think = 0.0
	return true


## Nobody to fight and in good shape.
func idle() -> bool:
	return _foe == 0 and _unseen > 3.0 and _hold <= 0.0 and _cover == Vector3.INF and health > full * 0.4


func order(at: Vector3, long: float) -> void:
	_order = _nearest(at)
	_order_left = long
	_via = Vector3.INF
	_goal = _order
	_think = 0.0


## The point on the way to a place that lies this far before it.
func short_of(at: Vector3, before: float) -> Vector3:
	var path := NavigationServer3D.map_get_path(_agent.get_navigation_map(), global_position, at, true)
	for i in range(path.size() - 1, 0, -1):
		var step := path[i].distance_to(path[i - 1])
		if step >= before:
			return path[i].move_toward(path[i - 1], before)
		before -= step
	return global_position


func _aim(delta: float, s: Dictionary, foe: Node3D) -> void:
	_error_wait -= delta
	if _error_wait <= 0.0:
		_error_wait = _rng.randf_range(0.25, 0.6)
		_error_to = Vector2(_rng.randfn(), _rng.randfn() * 0.7) * float(s.error)
	_error = _error.lerp(_error_to, 1.0 - exp(-6.0 * delta))
	var want_yaw := yaw
	var want_pitch := 0.0
	if foe:
		var g := Arsenal.gun(gun)
		var at: Vector3 = _mark.global_position + Vector3.UP * 0.5 if _use_mark(delta, foe) else foe.aim_point()
		if g.get("projectile", false):
			at = foe.global_position + Vector3.UP * 0.2 + foe.velocity * (eye_point().distance_to(at) / g.velocity) * 0.8
		var to := at - eye_point()
		# Aim settles the longer the target stays in view.
		var e := _error * lerpf(1.6, 0.7, clampf(_seen / 1.2, 0.0, 1.0))
		want_yaw = atan2(-to.x, -to.z) + deg_to_rad(e.x)
		want_pitch = atan2(to.y, Vector2(to.x, to.z).length()) + deg_to_rad(e.y)
	elif _unseen < 3.0:
		var to := _last_seen - global_position
		want_yaw = atan2(-to.x, -to.z)
	elif Vector2(velocity.x, velocity.z).length() > 0.5:
		want_yaw = atan2(-velocity.x, -velocity.z) + sin(Time.get_ticks_msec() * 0.0011 + uid) * 0.5
	yaw = rotate_toward(yaw, want_yaw, float(s.turn) * delta)
	pitch = lerpf(pitch, want_pitch, 1.0 - exp(-float(s.turn) * 1.5 * delta))


## Sometimes shoots the fuel barrel an enemy is standing beside, when it is far enough from this bot.
func _use_mark(delta: float, foe: Node3D) -> bool:
	if _mark and (not _mark.full or _mark.global_position.distance_to(foe.global_position) > 3.4):
		_mark = null
	_mark_wait -= delta
	if _mark_wait <= 0.0:
		_mark_wait = 1.0
		_mark = null
		if Arsenal.gun(gun).get("projectile", false) or _rng.randf() > [0.0, 0.25, 0.5, 0.75][skill]:
			return false
		for b: Fuel in arena.fuel:
			if b.full and b.global_position.distance_to(foe.global_position) < 2.8 and b.global_position.distance_to(global_position) > 7.5:
				var q := PhysicsRayQueryParameters3D.create(eye_point(), b.global_position + Vector3.UP * 0.5, 1)
				if get_world_3d().direct_space_state.intersect_ray(q).get("collider") == b:
					_mark = b
					break
	return _mark != null


## Puts smoke between itself and an enemy, to get away when badly hurt or to bring a flag home.
func _cloak(delta: float, foe: Node3D) -> void:
	_smoke_wait -= delta
	if _smokes <= 0 or _smoke_wait > 0.0 or foe == null or heavy or arena.fixed_gun(uid) >= 0:
		return
	var carries: bool = arena.flags != null and arena.flags.carrying(uid)
	if not carries and health > full * 0.4:
		return
	_smoke_wait = 2.0
	var to := foe.global_position - global_position
	if to.length() < 6.0 or _rng.randf() > [0.1, 0.3, 0.5, 0.65][skill]:
		return
	_smokes -= 1
	var from := eye_point()
	var ahead := Vector3(to.x, 0, to.z).normalized()
	arena.fired(uid, Arsenal.SMOKE_ID, from + ahead * 0.4, PackedVector3Array([from + ahead * 0.4 + ahead * 5.0 + Vector3.UP * 1.0]), [])


## Throws a grenade at the place an enemy was last seen, over whatever they hid behind.
func _throw(delta: float) -> void:
	_nade_wait -= delta
	if _nades <= 0 or _nade_wait > 0.0 or _unseen < 0.7 or _unseen > 3.0 or arena.fixed_gun(uid) >= 0:
		return
	_nade_wait = _rng.randf_range(1.0, 3.0)
	var to := _last_seen + Vector3(_rng.randfn(), 0, _rng.randfn()) * 1.2 - eye_point()
	var d := Vector2(to.x, to.z).length()
	if d < 7.0 or d > 24.0 or _rng.randf() > [0.15, 0.3, 0.45, 0.6][skill]:
		return
	var lift := deg_to_rad(38.0)
	var drop := maxf(d * tan(lift) - to.y, 1.0)
	var v := sqrt(Grenade.GRAVITY * d * d / (2.0 * cos(lift) * cos(lift) * drop))
	var flat := Vector3(to.x, 0, to.z).normalized()
	# Not into a wall or a low ceiling, which would send it straight back.
	var out := flat * cos(lift) + Vector3.UP * sin(lift)
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye_point(), eye_point() + out * 5.0, 1)).is_empty():
		return
	_nades -= 1
	_cool = 0.6
	arena.fired(uid, Arsenal.FRAG_ID, eye_point() + flat * 0.4, PackedVector3Array([eye_point() + flat * 0.4 + (flat * cos(lift) + Vector3.UP * sin(lift)) * v]), [])


func _shoot(delta: float, s: Dictionary, foe: Node3D) -> void:
	_cool -= delta
	_swap -= delta
	_trigger -= delta
	var g := Arsenal.gun(gun)
	_butt -= delta
	if foe and _butt <= 0.0 and _seen > s.react and foe.global_position.distance_to(global_position) < 1.9:
		# Better players notice sooner that a blow is quicker than another shot.
		_butt = _rng.randf_range(0.85, 1.3) + [1.6, 0.8, 0.3, 0.0][skill]
		var claim := ArenaPlayer.reach_for(self, arena, eye_point(), Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD)
		if claim:
			_cool = maxf(_cool, 0.4)
			arena.fired(uid, Arsenal.BUTT_ID, eye_point(), PackedVector3Array(), claim)
			return
	if _reload > 0.0:
		_reload -= delta
		if _reload <= 0.0:
			_ammo = g.mag
		return
	if _ammo <= 0 or (foe == null and _unseen > 2.0 and _ammo < g.mag * 0.5):
		_reload = g.reload
		Audio.play_at("gun_reload", global_position, -12.0)
		return
	if foe == null:
		_mark = null
		return
	var to: Vector3 = (_mark.global_position + Vector3.UP * 0.5 if _mark else foe.aim_point()) - eye_point()
	if _swap <= 0.0:
		_choose_gun(to.length())
		return
	if _seen < s.react or _cool > 0.0:
		return
	# Shoots in bursts: `burst` is the share of the time the trigger is held.
	if _trigger < -0.9 * (1.0 - s.burst):
		_trigger = 0.9 * float(s.burst)
	if g.auto and _trigger < 0.0:
		return
	var aim := Basis.from_euler(Vector3(pitch, yaw, 0))
	if rad_to_deg((-aim.z).angle_to(to)) > 4.0 + 40.0 / maxf(to.length(), 1.0):
		return
	_cool = 1.0 / g.rate + (0.0 if g.auto else _rng.randf_range(0.05, 0.30))
	if g.get("burst", 0) and _ammo % int(g.burst) != 1:
		_cool = 1.0 / g.rate
	_ammo -= 1
	var out := ArenaPlayer.trace(self, arena, gun, eye_point(), Arsenal.scatter(aim, lerpf(g.aim_spread, g.spread, 0.35), g.get("pellets", 1), _rng))
	arena.fired(uid, gun, eye_point(), out[0], out[1])


## Any gun can come out, but the ones that suit the distance come out more often.
func _choose_gun(d: float) -> void:
	var must := arena.fixed_gun(uid)
	if heavy and must < 0:
		must = Arsenal.index_of("avalanche")
	if must >= 0:
		_swap = 60.0
		if must != gun or body._gun_index != must:
			_carry(must)
			_ammo = Arsenal.gun(must).mag
			_reload = 0.0
			_cool = 0.5
		return
	var best := gun
	var best_score := -INF
	for i in Arsenal.GUNS.size():
		var score: float = -absf(log(maxf(d, 2.0) / Arsenal.GUNS[i].best)) + _rng.randf() * 1.6
		if Arsenal.GUNS[i].get("projectile", false):
			score -= 0.7
		if Arsenal.GUNS[i].id in _kind.likes:
			score += 0.6
		if score > best_score:
			best_score = score
			best = i
	_swap = _rng.randf_range(7.0, 14.0)
	_cool = 0.35
	if best != gun or body._gun_index != best:
		_carry(best)
		_ammo = Arsenal.gun(best).mag


func _walk(delta: float, s: Dictionary, foe: Node3D) -> void:
	velocity.y -= 15.0 * delta
	_think -= delta
	_order_left -= delta
	_strafe_wait -= delta
	if _strafe_wait <= 0.0:
		_strafe_wait = _rng.randf_range(0.5, 1.5)
		_strafe = [-1.0, 1.0, 0.0][_rng.randi() % 3] if _rng.randf() < s.strafe else 0.0
	var speed := 5.2
	var want := Vector3.ZERO
	if _hold <= 0.0:
		_cover = Vector3.INF
	if _think <= 0.0:
		_think = 0.4
		if foe and _hide_wait <= 0.0 and _cover == Vector3.INF and (_reload > 0.8 or health < full * 0.4):
			_hide_wait = 4.0
			if not heavy and _rng.randf() < [0.25, 0.5, 0.75, 0.9][skill] * float(_kind.hide):
				_cover = _find_cover(foe.eye_point() if foe is Fighter else foe.cam.global_position)
				if _cover != Vector3.INF:
					_hold = 3.0 if health < full * 0.4 else _reload + 0.6
		_via_left -= 0.4
		_flank_wait -= 0.4
		if _via != Vector3.INF and (_via_left <= 0.0 or _cover != Vector3.INF or _stuck > 1.0 or _via.distance_to(global_position) < 2.0 or (foe and foe.global_position.distance_to(global_position) < (3.0 if arena.flags else 8.0))):
			_via = Vector3.INF
		elif _via == Vector3.INF and _flank_wait <= 0.0 and (foe or _unseen < 5.0):
			_flank_wait = 5.0
			if _rng.randf() < float(_kind.flank) * [0.3, 0.7, 1.0, 1.0][skill]:
				_via = way_round(foe.global_position if foe else _last_seen)
				_via_left = 7.0
		# Whoever carries the flag runs for home, and shoots on the way.
		if arena.flags and arena.flags.carrying(uid):
			_cover = Vector3.INF
			_via = _nearest(arena.flags.homes[arena.roster[uid].team])
			_via_left = 1.0
		elif arena.flags and foe and _via == Vector3.INF and _cover == Vector3.INF and not arena.flags.guards(uid) and _rng.randf() < 0.8:
			# Winning fights does not win this. Most keep going for the flag and shoot on the way.
			_via = _nearest(arena.flags.errand(uid, _rng))
			_via_left = 5.0
		_post = _zone_here()
		if _post != Vector3.INF:
			_via = Vector3.INF
		if _cover != Vector3.INF:
			_goal = _cover
		elif _post != Vector3.INF:
			_goal = _post
		elif _via != Vector3.INF:
			_goal = _via
		elif foe:
			_goal = foe.global_position
		elif _unseen < (2.0 if arena.flags and not arena.flags.guards(uid) else 6.0):
			_goal = _last_seen
		elif _order_left > 0.0 and _post == Vector3.INF:
			_goal = _order
			if _order.distance_to(global_position) < 2.5:
				_order_left = minf(_order_left, 4.0)
		elif _agent.is_navigation_finished() or _stuck > 1.0 or _goal.distance_to(global_position) < (0.9 if arena.flags else 2.0) or (arena.flags and _rng.randf() < 0.2):
			_goal = _wander()
		if _cover == Vector3.INF and health < full * 0.45 and (foe == null or health < full * 0.2):
			var kit := arena.near_supply(global_position, 30.0)
			if kit != Vector3.INF:
				_goal = kit
		_agent.target_position = _goal
	if not _agent.is_navigation_finished():
		want = _agent.get_next_path_position() - global_position
		want.y = 0.0
		want = want.normalized()
	if _cover != Vector3.INF:
		# Straight to cover, then low and still until it is safe.
		_crouch(foe == null and _agent.is_navigation_finished())
	elif foe and _via != Vector3.INF:
		# Keeps going round, and shoots on the way.
		speed = 5.6
		_crouch(false)
	elif foe and _post != Vector3.INF:
		# Fights from inside the zone instead of chasing, and keeps moving about in it.
		speed = 4.0
		var side := (foe.global_position - global_position).normalized().cross(Vector3.UP) * _strafe
		var back := _post - global_position
		back.y = 0.0
		want = (side + back * 0.35).limit_length(1.0)
		_crouch(false)
	elif foe:
		speed = 4.0
		var to := foe.global_position - global_position
		to.y = 0.0
		var d := to.length()
		var keep: float = clampf(Arsenal.gun(gun).best * 0.7 * float(_kind.keep), 3.5, 34.0)
		var side := to.normalized().cross(Vector3.UP) * _strafe
		if d < keep * 0.6 or (health < full * 0.3 and d < 25.0):
			want = -to.normalized() * 0.8 + side
		elif d < keep * 1.3:
			want = side
		else:
			want = want + side * 0.6
		want = want.limit_length(1.0)
		_crouch(s.strafe > 0.8 and _strafe == 0.0 and d > 14.0)
	else:
		_crouch(false)
	_scare -= delta
	if _scare <= 0.0:
		_scare = [0.7, 0.45, 0.3, 0.2][skill]
		_flee = _from_grenade()
	if _flee != Vector3.ZERO:
		want = _flee
		speed = 5.6
		_crouch(false)
	if crouched:
		speed = 2.0
	if heavy:
		speed *= 0.75
	velocity.x = lerpf(velocity.x, want.x * speed, 1.0 - exp(-9.0 * delta))
	velocity.z = lerpf(velocity.z, want.z * speed, 1.0 - exp(-9.0 * delta))
	# Hop when something low, such as a door sill, is in the way. Judged by the ground really covered,
	# because the velocity asked for is never small while the fighter is pushing.
	if _stuck > 0.3 and is_on_floor():
		velocity.y = 5.4
	var before := global_position
	move_and_slide()
	var went := Vector2(global_position.x - before.x, global_position.z - before.z).length() / delta
	_stuck = _stuck + delta if want.length() > 0.3 and went < 0.6 else 0.0
	_air = not is_on_floor()
	if global_position.y < -30.0:
		arena.strike(uid, uid, 999.0, gun, false, global_position)


## Which way to run from a live grenade close by, or zero. Bots notice one about as fast as they notice people.
func _from_grenade() -> Vector3:
	for g: Grenade in get_tree().get_nodes_in_group("grenade"):
		if not (g.uid == uid or arena.enemies(uid, g.uid)) or absf(g.global_position.y - global_position.y) > 2.5:
			continue
		var away := global_position - g.global_position
		away.y = 0.0
		if away.length() > 6.5:
			continue
		away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
		# Straight away if there is room, otherwise off to whichever side is open.
		var space := get_world_3d().direct_space_state
		for turn: float in [0.0, 0.9, -0.9, 1.6, -1.6]:
			var way := away.rotated(Vector3.UP, turn)
			var from := global_position + Vector3.UP * 0.7
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 3.0, 1)).is_empty():
				return way
		return away
	return Vector3.ZERO


## The nearest reachable spot within nine metres that the enemy cannot see, or INF.
func _find_cover(threat: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_d := 1e9
	for i in 12:
		var turn := TAU * (i + _rng.randf()) / 12.0
		var at := _nearest(global_position + Vector3(cos(turn), 0, sin(turn)) * _rng.randf_range(2.5, 9.0))
		var d := at.distance_to(global_position)
		if d > 10.0 or absf(at.y - global_position.y) > 1.5 or d + 1.0 > best_d:
			continue
		var q := PhysicsRayQueryParameters3D.create(threat, at + Vector3.UP * 1.0, 1)
		if not space.intersect_ray(q).is_empty():
			best = at
			best_d = d
	return best


## A spot to the side of `at` with a walkable route that does not lead past it, or INF.
func way_round(at: Vector3) -> Vector3:
	var to := at - global_position
	to.y = 0.0
	var d := to.length()
	if d < 12.0 or d > 45.0:
		return Vector3.INF
	var side := to.normalized().cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
	for turn: float in [1.0, -1.0]:
		var spot := _nearest(at + side * turn * clampf(d * 0.6, 7.0, 13.0))
		if spot.distance_to(at) < 5.0 or absf(spot.y - at.y) > 4.0:
			continue
		var path := NavigationServer3D.map_get_path(_agent.get_navigation_map(), global_position, spot, true)
		if path.size() < 2 or path[-1].distance_to(spot) > 1.5:
			continue
		var length := 0.0
		var nearest := INF
		for i in range(1, path.size()):
			length += path[i - 1].distance_to(path[i])
			nearest = minf(nearest, Geometry3D.get_closest_point_to_segment(at, path[i - 1], path[i]).distance_to(at))
		if length < d * 2.2 and nearest > 4.5:
			return spot
	return Vector3.INF


## Heads for where the fight probably is: a random enemy's area, or a random spawn point.
func _wander() -> Vector3:
	if arena.flags and _rng.randf() < 0.95:
		return _nearest(arena.flags.errand(uid, _rng))
	if arena.zones and _rng.randf() < 0.85:
		return _nearest(_zone_to_take() + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)))
	# In a team, someone usually keeps a person company instead of roaming alone.
	if arena.teams() and not arena.practice() and not arena.attacker(uid) and _rng.randf() < (0.6 if arena.hold else 0.3):
		for u in arena.units:
			if u != uid and not arena.roster[u].bot and not arena.enemies(uid, u) and not arena.units[u].dead:
				return _nearest(arena.units[u].global_position + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6)))
	var foes := arena.units.keys().filter(func(u): return arena.enemies(uid, u) and not arena.units[u].dead)
	var at: Vector3
	if foes and _rng.randf() < (1.0 if arena.attacker(uid) else (0.7 if arena.rounds.left > Rounds.HURRY else 1.0) if arena.rounds else 0.55):
		at = arena.units[foes[_rng.randi() % foes.size()]].global_position + Vector3(_rng.randf_range(-9, 9), 0, _rng.randf_range(-9, 9))
	elif _rng.randf() < 0.6 and arena._level.supplies:
		# Medical kits stand where it is worth going: galleries, roofs and the middle of things.
		at = arena._level.supplies[_rng.randi() % arena._level.supplies.size()]
	else:
		at = arena._level.spawns[_rng.randi() % arena._level.spawns.size()].origin
	return _nearest(at)


## The middle of the zone this bot stands in, while its team still has to take it.
func _zone_here() -> Vector3:
	for i in arena.zones.size():
		if arena.owners[i] != arena.roster[uid].team and arena.in_zone(i, self):
			return arena.zones[i]
	return Vector3.INF


## The closest zone the other side holds or nobody does, with some doubt so bots spread out.
func _zone_to_take() -> Vector3:
	var side: int = arena.roster[uid].team
	var best := arena.zones[_rng.randi() % arena.zones.size()]
	var best_d := INF
	for i in arena.zones.size():
		var d := arena.zones[i].distance_to(global_position) * _rng.randf_range(0.6, 1.4)
		if arena.owners[i] != side and d < best_d:
			best_d = d
			best = arena.zones[i]
	return best


func _nearest(at: Vector3) -> Vector3:
	var map := _agent.get_navigation_map()
	# The map needs a frame or two after loading before it can answer.
	return NavigationServer3D.map_get_closest_point(map, at) if NavigationServer3D.map_get_iteration_id(map) > 0 else at
