extends Node
## Short staged shots of single features, for a demo video. Everything shown is the real game: only the
## camera path, the targets' places and the clock are arranged.
## Run with --write-movie FILE.avi --fixed-fps 30. Args: --tool=demo --shot=day|water|scope|guns|hall|locker
## Prints FILM START with the movie frame at which the useful part begins.

const START := {
	"day": {"map": "arena_lake", "time": "morning", "weather": "cloudy"},
	"water": {"map": "arena_lake", "time": "golden", "weather": "clear"},
	"scope": {"map": "arena_yard", "time": "golden", "weather": "clear"},
	"guns": {"map": "arena_lake", "time": "morning", "weather": "clear"},
	"hall": {"map": "arena_hall", "time": "midday", "weather": "clear"},
}
const DT := 1.0 / 60.0
var _t := 0.0
var _p: ArenaPlayer
var _m: ArenaMatch


func _ready() -> void:
	var shot: String = Settings.args.get("shot", "day")
	RenderingServer.render_loop_enabled = false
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
	await get_tree().physics_frame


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
	foe._to = Vector3(1.0, 0.1, -14.0)
	foe.global_position = foe._to
	foe._to_yaw = PI + 0.5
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
	_put(Vector3(-22.5, 0.6, -9.0), -80, 1)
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
