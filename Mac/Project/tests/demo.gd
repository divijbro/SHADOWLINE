extends Node
## Short staged shots of single features, for a demo video. Everything shown is the real game: only the
## camera path, the targets' places and the clock are arranged.
## Run with --write-movie FILE.avi --fixed-fps 30. Args: --tool=demo --shot=town|fight|frag|strike|kit|day|water|scope|guns|hall|locker
## Prints FILM START with the movie frame at which the useful part begins.

const START := {
	"town": {"map": "arena_town", "time": "morning", "weather": "clear"},
	"fight": {"map": "arena_town", "time": "midday", "weather": "clear"},
	"frag": {"map": "arena_town", "time": "midday", "weather": "clear"},
	"fuel": {"map": "arena_town", "time": "midday", "weather": "clear"},
	"strike": {"map": "arena_town", "time": "midday", "weather": "clear"},
	"kit": {"map": "arena_town", "time": "golden", "weather": "clear"},
	"day": {"map": "arena_lake", "time": "morning", "weather": "cloudy"},
	"water": {"map": "arena_lake", "time": "golden", "weather": "clear"},
	"scope": {"map": "arena_yard", "time": "golden", "weather": "clear"},
	"guns": {"map": "arena_town", "time": "golden", "weather": "clear"},
	"smoke": {"map": "arena_town", "time": "morning", "weather": "clear"},
	"port": {"map": "arena_port", "time": "golden", "weather": "clear"},
	"yard": {"map": "arena_yard", "time": "morning", "weather": "clear"},
	"windows": {"map": "arena_hall", "time": "golden", "weather": "clear"},
	"vote": {"map": "arena_town", "time": "golden", "weather": "clear"},
	"hall": {"map": "arena_hall", "time": "midday", "weather": "clear"},
}
const DT := 1.0 / 60.0
var _t := 0.0
var _p: ArenaPlayer
var _m: ArenaMatch
var _spots := {}  # fighter -> [place, yaw], told to them every step as if it came over the network


func _ready() -> void:
	var shot: String = Settings.args.get("shot", "day")
	RenderingServer.render_loop_enabled = false
	Settings.data.game.tips = false
	if shot == "locker":
		await _locker()
		get_tree().quit()
		return
	var c: Dictionary = START[shot].duplicate()
	c.merge({"mode": "teams", "fighters": 4, "goal": 60, "minutes": 8, "day": 0, "seed": 7})
	await Game.start_match(c)
	_m = Game.level.arena
	_p = Game.level.player as ArenaPlayer
	_p.invulnerable = true
	for u in _m.units.values():
		if u is Fighter:
			u.stand_by()
			u.driven = false
	_m.time_left = 440.0
	Game.level.living.clock = 40.0
	await call("_" + shot)
	print("FILM END")
	get_tree().quit()


func _put(at: Vector3, yaw: float, pitch: float) -> void:
	_p.place(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at))
	_p.yaw = deg_to_rad(yaw)
	_p.pitch = deg_to_rad(pitch)


func _roll() -> void:
	await _wait(1.0)
	RenderingServer.render_loop_enabled = true
	await _wait(0.4)
	print("FILM START ", Engine.get_process_frames())


func _wait(s: float) -> void:
	for i in int(s / DT):
		await get_tree().physics_frame


## One physics step. With --still only a few moments are drawn, to check a shot quickly.
func _step(i: int) -> void:
	if Settings.args.has("still"):
		RenderingServer.render_loop_enabled = i % 30 < 6
	for f in _spots:
		if not f.dead:
			f.follow(_spots[f][0], _spots[f][1], 0.0, 0, f.gun, f._clock)
	await get_tree().physics_frame


func _stand(f: Fighter, at: Vector3, face: float) -> void:
	f._glide.clear()
	f.global_position = at
	f.yaw = face
	f.reset_physics_interpolation()
	_spots[f] = [at, face]


## Enemies placed for a shot, facing the player.
func _foes(places: Array) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for u in _m.units.values():
		if u is Fighter and _m.enemies(_m.me, u.uid) and out.size() < places.size():
			var at: Vector3 = places[out.size()]
			u.dead = false
			_stand(u, at, atan2(at.x - _p.global_position.x, at.z - _p.global_position.z))
			u.set_physics_process(true)
			u.show()
			_m.health[u.uid] = Arsenal.HEALTH
			_m._safe[u.uid] = 0.0
			out.append(u)
	return out


func _look_at(to: Vector3, ease_in: float) -> void:
	var d := to - _p.cam.global_position
	_p.yaw = lerp_angle(_p.yaw, atan2(-d.x, -d.z), ease_in)
	_p.pitch = lerpf(_p.pitch, atan2(d.y, Vector2(d.x, d.z).length()), ease_in)


## Takes everyone else out of the way of a shot.
func _alone() -> void:
	for u in _m.units.values():
		if u is Fighter:
			u.set_physics_process(false)
			u.hide()
			u.global_position = Vector3(0, -60, 0)


## Down a street at a run, then a slide.
func _town() -> void:
	_alone()
	_put(Vector3(-30, 1.25, 23.0), -3, 2)
	_p.select(1)
	await _roll()
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 190:
		if i == 84:
			Input.action_press("crouch")
		if i == 88:
			Input.action_release("crouch")
		await _step(i)
	Input.action_release("sprint")
	Input.action_release("move_forward")


## Two enemies one after the other: damage numbers, their health bars and the call-out.
func _fight() -> void:
	_put(Vector3(-9.4, 1.25, 20.5), -14, 0)
	_p.select(2)
	var foes := _foes([Vector3(-7.6, 1.2, 13.4), Vector3(-10.2, 1.2, 12.0)])
	await _roll()
	Input.action_press("focus")
	for i in 210:
		var foe: Fighter = foes[0] if not foes[0].dead else foes[1]
		for k in 2:
			_spots[foes[k]][0].x += (0.9 if (i / 50 + k) % 2 == 0 else -0.9) * DT
		if not foe.dead:
			_look_at(foe.aim_point(), 0.14)
		if foe.dead:
			Input.action_release("fire")
			Input.action_release("focus")
		elif i > 22:
			Input.action_press("fire")
		await _step(i)


## One grenade for two enemies.
func _frag() -> void:
	_put(Vector3(5.5, 1.25, 23.6), 90, -10)
	_p.select(2)
	var foes := _foes([Vector3(-7.2, 1.2, 22.6), Vector3(-9.2, 1.2, 23.9)])
	for f in foes:
		_m.health[f.uid] = 150.0  # already hurt, as after a burst
	var spot: Vector3 = (_spots[foes[0]][0] + _spots[foes[1]][0]) * 0.5
	await _roll()
	for i in 210:
		_look_at(spot + Vector3.UP * 1.0, 0.1)
		if i == 6:
			_p.throw_decoy()
		await _step(i)


## Two blows with the gun in hand.
func _strike() -> void:
	_put(Vector3(5.5, 1.25, 23.6), 90, -4)
	_p.select(2)
	var foe := _foes([Vector3(3.9, 1.2, 23.75)])[0]
	await _roll()
	for i in 130:
		if not foe.dead:
			_look_at(foe.global_position + Vector3.UP * 1.35, 0.1)
		if i in [14, 64]:
			_p.strike()
		await _step(i)


## One burst into a fuel barrel, two enemies beside it.
func _fuel() -> void:
	_put(Vector3(1.9, 1.25, 23.0), -65, -2)
	_p.select(2)
	var red: Fuel = _m.fuel[5]
	var foes := _foes([red.global_position + Vector3(1.7, 0, 0.7), red.global_position + Vector3(0.6, 0, 1.9)])
	for f in foes:
		_m.health[f.uid] = 150.0
	await _roll()
	Input.action_press("focus")
	for i in 190:
		_look_at(red.global_position + Vector3.UP * (0.5 if i < 60 else 1.0), 0.12)
		if red.full and i > 34:
			Input.action_press("fire")
		else:
			Input.action_release("fire")
		if i == 90:
			Input.action_release("focus")
		await _step(i)


## Hurt, onto a medical kit, and the bar fills.
func _kit() -> void:
	_alone()
	_put(Vector3(0.2, 4.25, -19.0), 180, -2)
	_p.select(6)
	_m.health[_m.me] = 70.0
	_p.health = 70.0
	await _roll()
	Input.action_press("move_forward")
	for i in 130:
		if _m.health[_m.me] < 80.0:
			_m._calm[_m.me] = 0.0
		if i == 95:
			Input.action_release("move_forward")
		await _step(i)


## A whole day in three seconds.
func _day() -> void:
	_put(Vector3(-6, 1.04, -6.0), 16, 3)
	var living := Game.level.living
	await _roll()
	living.plan.day = 0.07
	living.clock = 0.0
	for i in 180:
		_m.time_left = 480.0 - i * DT
		living.clock = i * DT
		living._painted = -100.0
		_p.yaw += deg_to_rad(4.0) * DT
		await _step(i)


## Into the lake, a burst at the water, then under it.
func _water() -> void:
	_put(Vector3(1.2, -0.7, -10.4), 20, -9)
	_p.select(2)
	await _roll()
	Input.action_press("move_forward")
	for i in 160:
		if i == 40:
			Input.action_press("fire")
		if i == 72:
			Input.action_release("fire")
		if i == 96:
			_p._set_crouch(true)
		_p.pitch = lerpf(_p.pitch, deg_to_rad(-9.0 if i < 90 else 3.0), 0.06)
		await _step(i)


## Two scope steps and a real shot to the head.
func _scope() -> void:
	var foe: Fighter
	for u in _m.units.values():
		if u is Fighter and _m.enemies(_m.me, u.uid):
			foe = u
			break
	_put(Vector3(0, 0.3, 24), 0, 0)
	_p.select(7)
	foe.dead = false
	_m.health[foe.uid] = 200.0  # already hurt
	_m._safe[foe.uid] = 0.0
	_stand(foe, Vector3(0.4, 0.1, 3.0), PI + 0.5)
	foe.set_physics_process(true)
	foe.show()
	await _roll()
	for i in 185:
		var to := foe.head_point() - _p.cam.global_position
		var ease_in := 0.03 if i < 40 else 0.12
		_p.yaw = lerp_angle(_p.yaw, atan2(-to.x, -to.z), ease_in)
		_p.pitch = lerpf(_p.pitch, atan2(to.y, Vector2(to.x, to.z).length()), ease_in)
		if i == 24:
			Input.action_press("focus")
		if i == 70:
			_p._step_scope(1)
			_p.aim_zoom = ArenaPlayer.zoom_for(_p.current(), _p.scope_step)
		if i == 112:
			Input.action_press("fire")
		if i == 116:
			Input.action_release("fire")
		if i == 150:
			Input.action_release("focus")
		await _step(i)


## All ten guns, one after another.
func _guns() -> void:
	_alone()
	_put(Vector3(0, 4.25, -20), 180, 3)
	_p.select(0)
	await _roll()
	for i in 150:
		if i % 15 == 0:
			_p.select(i / 15)
		if i % 15 == 9 and i / 15 != 8:
			Input.action_press("fire")
		if i % 15 == 12:
			Input.action_release("fire")
		await _step(i)


func _hall() -> void:
	_put(Vector3(21.0, 4.1, 17.4), 200, 6)
	_p.select(3)
	await _roll()
	for i in 125:
		_p.yaw -= deg_to_rad(9.0) * DT
		await _step(i)


## Smoke between you and two enemies, and round the side of it.
func _smoke() -> void:
	_put(Vector3(5.5, 1.25, 23.6), 90, 0)
	_p.select(2)
	var foes := _foes([Vector3(-4.6, 1.2, 22.6), Vector3(-5.8, 1.2, 24.2)])
	await _roll()
	for i in 230:
		_look_at((foes[0].global_position + foes[1].global_position) * 0.5 + Vector3.UP * (1.2 if i > 60 else -1.6 if i > 24 else 1.2), 0.08)
		if i == 48:
			_p.throw_smoke()
		await _step(i)


## Along the quay towards the crane and the ship.
func _port() -> void:
	_alone()
	_put(Vector3(-30, 0.2, 17.0), -80, 6)
	_p.select(3)
	await _roll()
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 210:
		_p.yaw += deg_to_rad(8.0) * DT
		await _step(i)
	Input.action_release("sprint")
	Input.action_release("move_forward")


func _yard() -> void:
	_alone()
	_put(Vector3(-22, 0.2, -6), -90, 0)
	_p.select(6)
	await _roll()
	Input.action_press("move_forward")
	for i in 150:
		if i == 62:
			Input.action_release("move_forward")
		_p.yaw += deg_to_rad(14.0) * DT
		await _step(i)
	Input.action_release("move_forward")


func _windows() -> void:
	_alone()
	_put(Vector3(21.0, 4.1, 17.4), 214, 6)
	_p.select(3)
	await _roll()
	for i in 150:
		_p.yaw -= deg_to_rad(10.0) * DT
		await _step(i)


## The end of a match, and a vote for the next map.
func _vote() -> void:
	_put(Vector3(0, 4.25, -20), 180, 3)
	for u in _m.roster:
		_m.roster[u].kills = 7 + u if _m.enemies(_m.me, u) else 14 + u
	await _roll()
	for i in 20:
		await _step(i)
	Net.event.rpc("over", {"roster": _m.roster, "winner": "team%d" % _m.roster[_m.me].team, "awards": {}})
	for i in 130:
		if i == 60:
			(Game._screen as MatchScreen)._vote("arena_port")
		await _step(i)


## Buying nothing, trying on much. The coins are for show; this profile is never saved.
func _locker() -> void:
	await Game.to_menu()
	Profile.coins = 640
	var panel := LockerPanel.new()
	Game._ui.add_child(panel)
	panel._turn = 0.2
	await _roll()
	for i in 6:
		panel._doll.wear([[0, 0], [2, 1], [4, 3], [6, 4], [8, 6], [9, 7]][i])
		await _wait(0.35)
