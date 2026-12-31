class_name ArenaPlayer
extends Player
## The local player in a match. Movement and look come from Player; this adds the guns.

signal hit_marker(head: bool, kill: bool, amount: float, uid: int)

const HEAD := 0.17  # radius in metres, helmet included

var arena: ArenaMatch
var uid := 0
var dead := true
var watching := 0  # in Showdown, the teammate the view follows once down
var _out := 0.0  # seconds since going down there
var _seat := Vector2.ZERO
var clock := 0.0  # seconds of play, sent along so that others can show even movement
var gun := 2
var ammo: Array[int] = []
var reloading := 0.0
var bloom := 0.0
var _burst := 0
var _next_shot := 0.0
var _draw_time := 0.0
var _held := false
var _tap := 0.0
var _climb := 0.0
var scope_step := 0
var grenades := 2
var smokes := 1
var _helped: Node3D  # the enemy the aiming help is about, or null
var _help := 0.0  # how close the crosshair is to them, 0 to 1
var _help_wait := 0.0
var _looked := 0.0  # seconds left in which the player counts as steering
var _throw_wait := 0.0
var _strike_wait := 0.0
var strikes := 0  # thrown so far, landed or not
var _model: MeshInstance3D
var _gloves: OwnHands
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	add_to_group("fighter")
	can_slide = true
	armed = true
	collision_layer = 2
	for c in _tool.get_children():
		c.queue_free()
	_model = MeshInstance3D.new()
	_gloves = OwnHands.new()
	_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tool.add_child(_model)
	_tool.add_child(_gloves)
	_muzzle.light_color = Color(1.0, 0.75, 0.42)
	_muzzle.omni_range = 5.0
	for g in Arsenal.GUNS:
		ammo.append(g.mag)
	select(int(Settings.data.game.gun))


## Fingers and sticks are slower than a mouse. Over an enemy in plain sight the view turns slower, and while the
## player is steering, walking or shooting it follows them a little. It goes for the body, never the head, and
## it never moves on its own.
func helps() -> bool:
	return Settings.data.controls.aim_help and (Settings.is_touch() or Settings.last_device == "pad") and not bot


func _look(by: Vector2) -> void:
	if by != Vector2.ZERO:
		_looked = 0.15
	super(by * (1.0 - 0.45 * _help))


func _find_help() -> void:
	_helped = null
	_help = 0.0
	if not helps() or dead or arena == null or not controls_on:
		return
	var from := cam.global_position
	var ahead := -cam.global_basis.z
	var reach := 60.0 if aiming else 40.0
	var sky: LivingSky = arena._level.living
	if sky and not sky.level.indoor:
		reach = minf(reach, Climate.sight(sky.state))
	for u in arena.units:
		var f: Node3D = arena.units[u]
		if f.dead or not arena.enemies(uid, u):
			continue
		var to: Vector3 = f.aim_point() - from
		var d := to.length()
		if d > reach or d < 1.0:
			continue
		# As wide as a person at that distance, and a little more.
		var near := 1.0 - ahead.angle_to(to) / (atan(0.75 / d) + deg_to_rad(1.8))
		if near > _help and not arena.hidden(from, f.aim_point()) and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, f.aim_point(), 1)).is_empty():
			_help = near
			_helped = f


func _follow_help(delta: float) -> void:
	_looked -= delta
	if _helped == null or not is_instance_valid(_helped) or _helped.dead:
		_help = 0.0
		return
	var busy := _looked > 0.0 or _held or Vector2(velocity.x, velocity.z).length() > 1.0
	if not busy:
		return
	var to: Vector3 = _helped.aim_point() - cam.global_position
	var k := (1.0 - exp(-2.4 * delta)) * minf(_help * 1.5, 1.0)
	var most := 0.9 * delta
	yaw = wrapf(yaw + clampf(wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI) * k, -most, most), -PI, PI)
	pitch += clampf((atan2(to.y, Vector2(to.x, to.z).length()) - pitch) * k * 0.5, -most, most)


func max_health() -> float:
	return Arsenal.HEALTH


func current() -> Dictionary:
	return Arsenal.gun(gun)


func select(i: int) -> void:
	i = posmod(i, Arsenal.GUNS.size())
	var must := arena.fixed_gun(uid) if arena else -1
	if must >= 0:
		i = must
	if i == gun and _model.mesh:
		return
	gun = i
	reloading = 0.0
	_burst = 0
	_draw_time = 0.32
	_model.mesh = GunModel.get_gun(i).mesh
	Wardrobe.paint(_model, Profile.look()[1])
	_gloves.carry(i)
	var g := current()
	# Aiming brings the stock back past the eye. Held any further out, it would fill the lower half of the view.
	var back: float = -_model.mesh.get_aabb().position.z * 0.82
	aim_rest = Vector3(GunModel.get_gun(i).get("side", 0.0), -GunModel.get_gun(i).sight * 0.82, -clampf(0.40 - back, 0.18, 0.30))
	aim_cut = GunModel.get_gun(i).get("cut", 0.04)
	scope_step = 0
	aim_zoom = zoom_for(g, scope_step)
	_aim_latch = false
	# Long guns sit closer, so the stock is at the shoulder and out of the picture.
	# The top of every gun sits at much the same height, whatever its shape.
	var low: float = -0.105 - GunModel.get_gun(i).sight * 0.6
	hip_rest = Vector3(0.17, low - 0.03, -0.46) if g.id == "k7" else Vector3(0.175, low, -0.31)
	pace = g.speed
	_tool.position.y -= 0.22
	Audio.play("gun_swap", -8.0, randf_range(0.95, 1.05), "Effects")
	if must < 0 and not Settings.args.has("tool"):
		Settings.data.game.gun = i


## A gun game handed out the next gun.
func rearm() -> void:
	select(gun)
	ammo[gun] = current().mag


func grounded() -> bool:
	return is_on_floor()


## How far the view narrows when aiming. Scopes show the same picture whatever field of view the
## player chose, and have a second step at twice the power.
static func zoom_for(g: Dictionary, step: int) -> float:
	var wide: float = Settings.data.graphics.view
	if g.get("scope", false):
		return wide - (78.0 - g.zoom) / (1.0 + step)
	return minf(g.zoom * 0.78, wide * 0.5)


func scoped() -> bool:
	return aiming and current().get("scope", false) and cam.fov < Settings.data.graphics.view * 0.62


## True once the sights have come up to the eye.
func sighted() -> bool:
	return aiming and reloading <= 0.0 and cam.fov < Settings.data.graphics.view - aim_zoom * 0.7


func magnification() -> float:
	return tan(deg_to_rad(30.0)) / tan(deg_to_rad(maxf(cam.fov, 1.0) * 0.5))


func _step_scope(by: int) -> void:
	var to := clampi(scope_step + by, 0, 1)
	if to != scope_step:
		scope_step = to
		Audio.play("ui_hover", -10.0)


func muzzle() -> Vector3:
	return _model.global_transform * (GunModel.get_gun(gun).muzzle as Vector3)


func aim_point() -> Vector3:
	return global_position + Vector3.UP * (0.75 if crouched else 1.25)


func head_point() -> Vector3:
	return cam.global_position


func stand_by() -> void:
	controls_on = false
	_held = false


func rise(at: Vector3, face: float, _gun: int) -> void:
	dead = false
	state = State.IDLE
	health = Arsenal.HEALTH
	_set_crouch(false)
	place(Transform3D(Basis(Vector3.UP, face), at))
	for i in ammo.size():
		ammo[i] = Arsenal.gun(i).mag
	select(gun)
	reloading = 0.0
	grenades = 0 if arena and arena.fixed_gun(uid) >= 0 else int(Arsenal.FRAG.mag)
	smokes = 0 if arena and arena.fixed_gun(uid) >= 0 else int(Arsenal.SMOKE.mag)
	collision_layer = 2
	controls_on = Game.mode == Game.Mode.PLAYING or Game.mode == Game.Mode.LOADING
	set_tool_shown(true)


func take(hp: float, amount: float, from: Vector3) -> void:
	health = hp
	_shake = maxf(_shake, clampf(amount / 60.0, 0.15, 0.6))
	Audio.play("hurt", -5.0, randf_range(0.95, 1.1), "Effects")
	Audio.buzz(0.8, 0.16)
	Events.player_hurt.emit(amount, from)


func drop(_with := -1) -> void:
	dead = true
	health = 0.0
	state = State.DOWN
	_aim_latch = false
	collision_layer = 0
	set_tool_shown(false)


func landed(head: bool, kill: bool, amount := 0.0, whom := 0) -> void:
	hit_marker.emit(head, kill, amount, whom)
	Audio.play("gun_kill" if kill else "gun_hit", -4.0, 1.0, "Effects")
	if head:
		Audio.play("gun_head", -3.0, 1.0, "Effects")


## Falls and leaving the map are the only harm that does not come from a gun.
func hurt(amount: float, _from: Vector3) -> void:
	if dead or arena == null:
		return
	arena.claim(uid, gun, [[uid, minf(amount, Arsenal.ceiling(current())), false]])


func fire() -> void:
	pass


## Throws a grenade the way you look, a little upwards.
func throw_decoy() -> void:
	if grenades > 0 and _toss(Arsenal.FRAG_ID):
		grenades -= 1


func throw_smoke() -> void:
	if smokes > 0 and _toss(Arsenal.SMOKE_ID):
		smokes -= 1


func _toss(kind: int) -> bool:
	if dead or arena == null or arena.over or _throw_wait > 0.0:
		return false
	_throw_wait = 0.8
	_next_shot = maxf(_next_shot, 0.45)
	_kick = 1.2
	var ahead := -cam.global_basis.z
	var from := cam.global_position + ahead * 0.35 + cam.global_basis.x * 0.15
	var speed: Vector3 = ahead * float(Arsenal.gun(kind).velocity) + Vector3.UP * 3.2 + Vector3(velocity.x, 0, velocity.z) * 0.5
	Audio.play("jump", -4.0, 1.5, "Effects")
	arena.fired(uid, kind, from, PackedVector3Array([from + speed]), [])
	return true


## A blow with the gun in hand. It works while reloading, and with an empty magazine.
func strike() -> void:
	if dead or arena == null or arena.over or _strike_wait > 0.0:
		return
	_strike_wait = 1.0 / float(Arsenal.BUTT.rate)
	strikes += 1
	_next_shot = maxf(_next_shot, 0.4)
	_burst = 0
	_kick = 0.8
	Audio.buzz(0.4, 0.08)
	Audio.play("jump", -3.0, 1.25, "Effects")
	arena.fired(uid, Arsenal.BUTT_ID, cam.global_position, PackedVector3Array(), reach_for(self, arena, cam.global_position, -cam.global_basis.z))


## The claim for a close strike: the nearest enemy in front, within reach, with nothing solid between.
static func reach_for(who: Node3D, m: ArenaMatch, from: Vector3, ahead: Vector3) -> Array:
	var best := []
	var least: float = Arsenal.BUTT.reach
	for u in m.units:
		var f: Node3D = m.units[u]
		if f.dead or not m.enemies(who.uid, u):
			continue
		# To the nearest part of them, so crouching or a step up does not spoil it.
		var at: Vector3 = f.global_position
		at.y = clampf(from.y, at.y + 0.3, f.head_point().y)
		var to := at - from
		if to.length() < least and ahead.angle_to(to) < deg_to_rad(40.0) and who.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, 1)).is_empty():
			least = to.length()
			best = [[u, float(Arsenal.BUTT.damage), false]]
	return best


## A medical kit also hands back one grenade, and the smoke.
func stock_up() -> void:
	if arena.fixed_gun(uid) < 0:
		grenades = mini(grenades + 1, int(Arsenal.FRAG.mag))
		smokes = int(Arsenal.SMOKE.mag)
	Audio.play("power_up", -10.0, 1.4, "Effects")
	Events.notice.emit("Medical kit")


func _interaction(_delta: float) -> void:
	pass


func reload() -> void:
	if reloading <= 0.0 and ammo[gun] < current().mag and not dead:
		reloading = current().reload
		_burst = 0
		Audio.play("gun_reload", -5.0, 1.9 / float(current().reload) * 0.5 + 0.5, "Effects")


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not controls_on or dead or bot:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.physical_keycode - KEY_1
		if n >= 0 and n < 9:
			select(n)
		elif event.physical_keycode == KEY_0:
			select(9)
	# While looking through a scope, the gun-change buttons and the wheel change its power instead.
	if scoped() and (event.is_action_pressed("next_gun") or event.is_action_pressed("prev_gun")):
		var wheel_up: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_UP
		var wheel_down: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_DOWN
		if wheel_up or wheel_down:
			_step_scope(1 if wheel_up else -1)
		else:
			_step_scope(1 if scope_step == 0 else -1)
		return
	if event.is_action_pressed("next_gun"):
		select(gun + 1)
	elif event.is_action_pressed("prev_gun"):
		select(gun - 1)


func spread() -> float:
	var g := current()
	var s: float = g.aim_spread if aiming else g.spread
	s += bloom * (0.55 if aiming else 1.0)
	if not is_on_floor():
		s += 2.5
	elif not aiming:
		s += clampf(Vector2(velocity.x, velocity.z).length() / SPRINT, 0.0, 1.0) * 1.3
	return s * (0.75 if crouched else 1.0)


func _physics_process(delta: float) -> void:
	super(delta)
	clock += delta
	_help_wait -= delta
	if _help_wait <= 0.0:
		_help_wait = 0.06
		_find_help()
	_next_shot -= delta
	_draw_time -= delta
	_throw_wait -= delta
	_strike_wait -= delta
	bloom = move_toward(bloom, 0.0, delta * 5.5)
	if dead or arena == null or bot:
		return
	var g := current()
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			ammo[gun] = g.mag
	var down := controls_on and Input.is_action_pressed("fire")
	if controls_on and (Input.is_action_just_pressed("reload") or Input.is_action_just_pressed("interact")):
		reload()
	if controls_on and Input.is_action_just_pressed("mark"):
		arena.mark(self)
	if controls_on and Input.is_action_just_pressed("smoke"):
		throw_smoke()
	if controls_on and Input.is_action_just_pressed("strike"):
		strike()
	if down and not _held:
		_tap = 0.18
	_tap -= delta
	_held = down
	# A click during the last moments of a cooldown still counts, so fast tapping never drops shots.
	var want: bool = down if g.auto else _tap > 0.0
	if (want or _burst > 0) and _next_shot <= 0.0 and _draw_time <= 0.0 and reloading <= 0.0:
		if ammo[gun] <= 0:
			_burst = 0
			reload()
		else:
			_tap = 0.0
			pull()


## One trigger pull: rays from the eye, so what is under the crosshair is what gets hit.
func pull() -> void:
	var g := current()
	ammo[gun] -= 1
	_next_shot = 1.0 / g.rate
	if g.has("burst"):
		_burst = (g.burst if _burst == 0 else _burst) - 1
		if _burst == 0 or ammo[gun] <= 0:
			_burst = 0
			_next_shot = g.gap
	var from := cam.global_position
	var dirs := Arsenal.scatter(cam.global_basis, spread(), g.get("pellets", 1), _rng)
	var out := trace(self, arena, gun, from, dirs)
	bloom = minf(bloom + g.bloom, 4.0)
	_kick = clampf(0.35 + g.rise * 0.28, 0.0, 1.5) * (0.6 if aiming else 1.0)
	_shake = maxf(_shake, clampf(g.rise * 0.05, 0.0, 0.2))
	var up: float = deg_to_rad(g.rise) * (0.7 if crouched else 1.0) * (0.8 if aiming else 1.0)
	pitch = clampf(pitch + up, -1.45, 1.45)
	yaw = wrapf(yaw + up * randf_range(-0.35, 0.35), -PI, PI)
	_climb = minf(_climb + up * 0.55, 0.2)
	_muzzle.light_color = Color(0.4, 0.8, 1.0) if g.get("beam", false) else Color(1.0, 0.75, 0.42)
	_muzzle.light_energy = 0.7 if g.get("beam", false) else 1.6
	Audio.play(g.sound, -7.0 if not g.get("beam", false) else -14.0, randf_range(0.97, 1.03), "Effects")
	Audio.buzz(clampf(0.2 + g.rise * 0.2, 0.0, 1.0), 0.06)
	arena.fired(uid, gun, from, out[0], out[1])
	if ammo[gun] <= 0:
		reload()


## Casts a trigger pull into the world. Returns [end points, claims], one claim per fighter hit.
static func trace(who: CollisionObject3D, m: ArenaMatch, gun_i: int, from: Vector3, dirs: PackedVector3Array) -> Array:
	var g := Arsenal.gun(gun_i)
	var ends := PackedVector3Array()
	var sum := {}
	var space := who.get_world_3d().direct_space_state
	for d in dirs:
		if g.get("projectile", false):
			ends.append(from + d * 50.0)
			continue
		var q := PhysicsRayQueryParameters3D.create(from, from + d * Arsenal.REACH, 1 | 2 | 4)
		q.exclude = [who.get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			ends.append(from + d * Arsenal.REACH)
			continue
		ends.append(hit.position)
		var c: Object = hit.collider
		if c is Fuel:
			var id: int = -c.index - 1
			sum[id] = [id, sum.get(id, [id, 0.0, false])[1] + Arsenal.damage_at(g, from.distance_to(hit.position)), false]
		elif (c is Fighter or c is ArenaPlayer) and m.enemies(who.uid, c.uid):
			var head := is_head(from, d, c.head_point())
			var a := Arsenal.damage_at(g, from.distance_to(hit.position), head)
			var was: Array = sum.get(c.uid, [c.uid, 0.0, false])
			sum[c.uid] = [c.uid, was[1] + a, was[2] or head]
	return [ends, sum.values()]


## True when a shot passes through the head itself, not just at head height.
static func is_head(from: Vector3, dir: Vector3, at: Vector3) -> bool:
	var along := (at - from).dot(dir)
	return along > 0.0 and at.distance_to(from + dir * along) < HEAD


## Out of the round: after a moment the view goes to somebody on the same side who is still up, from behind them.
## Fire goes on to the next one.
func _watch(delta: float) -> void:
	_out = _out + delta if dead and arena and arena.rounds and uid else 0.0
	if _out < 2.5:
		watching = 0
		return
	var up := arena.units.keys().filter(func(u): return u != uid and arena.roster.has(u) and arena.roster[u].team == arena.roster[uid].team and is_instance_valid(arena.units[u]) and not arena.units[u].dead)
	if up.is_empty():
		watching = 0
		return
	up.sort()
	var fresh := watching not in up
	if fresh:
		watching = up[0]
	elif Game.mode == Game.Mode.PLAYING and Input.is_action_just_pressed("fire"):
		watching = up[(up.find(watching) + 1) % up.size()]
		fresh = true
	var f: Fighter = arena.units[watching]
	_seat = Vector2(f.yaw, f.pitch) if fresh else Vector2(lerp_angle(_seat.x, f.yaw, 1.0 - exp(-7.0 * delta)), lerpf(_seat.y, f.pitch, 1.0 - exp(-7.0 * delta)))
	var b := Basis.from_euler(Vector3(_seat.y * 0.6 - 0.10, _seat.x, 0.0))
	var over: Vector3 = f.get_global_transform_interpolated().origin + Vector3.UP * 1.7
	var to := over + b * Vector3(0.45, 0.1, 2.5)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(over, to, 1))
	cam.global_transform = Transform3D(b, over.lerp(to, clampf(over.distance_to(hit.position) / over.distance_to(to) - 0.1, 0.0, 1.0)) if hit else to)


func _process(delta: float) -> void:
	_follow_help(delta)
	# Once down, the view turns to whoever did it.
	if dead and arena and arena.fallen and is_instance_valid(arena.units.get(arena.fallen.by)):
		var by: Node3D = arena.units[arena.fallen.by]
		if not by.dead:
			var to: Vector3 = by.aim_point() - cam.global_position
			var k := 1.0 - exp(-5.0 * delta)
			yaw = lerp_angle(yaw, atan2(-to.x, -to.z), k)
			pitch = lerpf(pitch, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 1.2), k)
	aim_zoom = zoom_for(current(), scope_step)
	super(delta)
	_watch(delta)
	# Recoil settles back most of the way once the trigger is released.
	if _climb > 0.0 and _next_shot < 0.05:
		var back := minf(_climb, delta * (0.10 + _climb * 6.0))
		_climb -= back
		pitch -= back
	if reloading > 0.0:
		var t: float = 1.0 - reloading / current().reload
		var dip := sin(clampf(t, 0.0, 1.0) * PI)
		_tool.rotation.x += dip * 0.55
		_tool.rotation.z += dip * 0.35
		_tool.position.y -= dip * delta * 2.2
	# A strike drives the gun forward and across, quickly out and slower back.
	var jab := clampf(1.0 - (1.0 / float(Arsenal.BUTT.rate) - _strike_wait) / 0.38, 0.0, 1.0)
	jab = sin(jab * jab * PI) if _strike_wait > 0.0 else 0.0
	for n: Node3D in [_model, _gloves]:
		n.position = Vector3(0.12, 0.05, 0.36) * jab
		n.rotation = Vector3(-0.15, 0.55, 0.35) * jab
	_model.visible = not scoped()
	_gloves.visible = not scoped()
