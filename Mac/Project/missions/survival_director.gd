class_name SurvivalDirector
extends MissionDirector
## The Long Night: waves of machines walk up from the edge of the summit until the player goes down.

const EDGE: Array[Vector3] = [Vector3(21.5, 0, 5.5), Vector3(-22, 0, 7), Vector3(20.6, 0, -9.6), Vector3(-20, 0, -21), Vector3(13, 0, -31), Vector3(-4, 0, -31), Vector3(2, 0, 8), Vector3(-21, 0, -9)]
const SUPPLY: Array[Vector3] = [Vector3(-4.2, 0.05, -11.2), Vector3(3.2, 0.05, -15), Vector3(11.0, 0.05, 0.5), Vector3(-9.4, 0.05, 3.4), Vector3(4.6, 0.05, -26)]
const REST := 9.0

var wave := 0
var kills := 0
var score := 0
var _rest := 5.0
var _wave_time := 0.0
var _supply := 0


## Sentinels and Listeners in a wave. Machines gather faster than they can be shut down one by one.
static func roster(n: int) -> Vector2i:
	return Vector2i(mini(1 + n / 2 + n / 4, 7), mini(n / 3, 3))


static func points(n: int, kill_count: int) -> int:
	return n * 100 + kill_count * 25


func begin(m: Dictionary, _checkpoint: Dictionary = {}) -> void:
	mission = m
	index = 0
	for x in get_tree().get_nodes_in_group("machine"):
		x.queue_free()
	for x in get_tree().get_nodes_in_group("interactive"):
		if x is Pickup:
			x.queue_free()
	Events.machine_disabled.connect(func(_id: String):
		kills += 1
		score = points(wave, kills))
	_radio.append(["Oskar", "They're coming up from every side. Lamps out, keep moving. I'll drop what I can.", 5.0])
	_announce()


func save_checkpoint(_fresh: bool) -> void:
	pass


func _announce() -> void:
	Events.objective_changed.emit("Hold out until morning", "Wave %d    %d points" % [wave, score] if wave else "Get ready")


func alive() -> int:
	var n := 0
	for m in get_tree().get_nodes_in_group("machine"):
		if not m.dead and not m.is_queued_for_deletion():
			n += 1
	return n


func _process(delta: float) -> void:
	super(delta)
	var p := _player()
	if p == null or p.state == Player.State.DOWN:
		return
	if _rest > 0.0:
		_rest -= delta
		if _rest <= 0.0:
			_next_wave(p)
		return
	_wave_time += delta
	# Stragglers do not hold the night up for ever.
	if alive() == 0 or _wave_time > 75.0:
		_rest = REST
		_wave_time = 0.0
		if wave in [5, 10]:
			Profile.unlock("wave_%d" % wave)
		_resupply()
		Audio.play("checkpoint", -4.0)
		Events.notice.emit("Wave %d survived. Supplies on the ground." % wave)


func _next_wave(p: Player) -> void:
	wave += 1
	_wave_time = 0.0
	score = points(wave, kills)
	for m in get_tree().get_nodes_in_group("machine"):
		if m.dead:
			m.queue_free()
	var from := EDGE.duplicate()
	from.sort_custom(func(a, b): return a.distance_to(p.global_position) > b.distance_to(p.global_position))
	var r := roster(wave)
	for i in r.x + r.y:
		var at: Vector3 = from[i % 6] + Vector3(randf_range(-0.8, 0.8), 0.1, randf_range(-0.8, 0.8)) * (1.0 if i < 6 else 2.5)
		var m: Sentinel = Listener.new() if i >= r.x else Sentinel.new()
		m.id = "%s_w%d_%d" % ["listener" if i >= r.x else "sentinel", wave, i]
		m.position = at
		m.route = PackedVector3Array([at, Vector3(0, 0, -10), from[(i + 3) % from.size()]])
		get_parent().add_child(m)
		m.reset_physics_interpolation()
		m.investigate(p.global_position)
	Audio.play("alert", -8.0, 0.7)
	_announce()


func _resupply() -> void:
	var kinds := ["battery", "battery", "medkit" if wave % 2 == 0 else "decoy"]
	for k in kinds:
		var x := Pickup.new()
		x.kind = k
		x.position = SUPPLY[_supply % SUPPLY.size()] + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
		_supply += 1
		get_parent().add_child(x)
