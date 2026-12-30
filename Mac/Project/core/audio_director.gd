extends Node
## Buses, pooled effects, layered music that follows the alert level, and ambience beds.

const DIR := "res://assets/audio/"
var _cache: Dictionary = {}
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool: Array[AudioStreamPlayer] = []
var _music: Dictionary = {}
var _beds: Dictionary = {}
var _want := ""
var _tension := 0.0
var _next3d := 0
var _next := 0


func _enter_tree() -> void:
	for n in ["Music", "Effects", "Ambience", "Interface"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.8
	AudioServer.add_bus_effect(0, lim)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 20:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Effects"
		p.unit_size = 5.0
		p.max_distance = 45.0
		p.attenuation_filter_cutoff_hz = 6000.0
		add_child(p)
		_pool3d.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for k in ["calm", "tension", "finale"]:
		_music[k] = _loop_player("music_" + k, "Music")
	Events.alert_level.connect(func(v: float): _tension = v)
	Settings.apply()


func stream(id: String) -> AudioStream:
	if not _cache.has(id):
		var path := DIR + id + ".wav"
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]


func looped(id: String) -> AudioStream:
	var s := stream(id) as AudioStreamWAV
	if s == null:
		return null
	if s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s


func _loop_player(id: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = looped(id)
	p.bus = bus
	p.volume_db = -60.0
	add_child(p)
	return p


func play(id: String, volume := 0.0, pitch := 1.0, bus := "Interface") -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream(id)
	p.volume_db = volume
	p.pitch_scale = pitch
	p.bus = bus
	p.play()


func play_at(id: String, pos: Vector3, volume := 0.0, pitch := 1.0) -> void:
	var p := _pool3d[_next3d]
	_next3d = (_next3d + 1) % _pool3d.size()
	p.stream = stream(id)
	p.global_position = pos
	p.reset_physics_interpolation()
	p.volume_db = volume
	p.pitch_scale = pitch
	p.play()


func step(surface: String, pos: Vector3, volume: float) -> void:
	play_at("step_%s_%d" % [surface, randi() % 4], pos, volume, randf_range(0.92, 1.08))


func music(id: String) -> void:
	_want = id


func ambience(ids: Array) -> void:
	for k in _beds.keys():
		if k not in ids:
			var old: AudioStreamPlayer = _beds[k]
			_beds.erase(k)
			var t := create_tween()
			t.tween_property(old, "volume_db", -60.0, 1.5)
			t.tween_callback(old.queue_free)
	for id in ids:
		if not _beds.has(id):
			var p := _loop_player(id, "Ambience")
			_beds[id] = p
			p.play()
			create_tween().tween_property(p, "volume_db", -4.0, 2.0)


func _process(delta: float) -> void:
	for k in _music:
		var p: AudioStreamPlayer = _music[k]
		var on := 0.0
		if k == _want:
			on = 1.0
		if k == "tension" and _want == "calm":
			on = clampf(_tension, 0.0, 1.0)
		elif k == "calm" and _want == "calm":
			on = 1.0 - clampf(_tension, 0.0, 1.0) * 0.6
		var target := linear_to_db(maxf(on * 0.8, 0.001))
		p.volume_db = move_toward(p.volume_db, target, delta * (40.0 if target > p.volume_db else 18.0))
		if on > 0.0 and not p.playing and p.stream:
			p.play()
		elif on <= 0.0 and p.volume_db < -55.0 and p.playing:
			p.stop()


func buzz(strength: float, seconds: float) -> void:
	if not Settings.data.controls.vibration:
		return
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, strength * 0.5, strength, seconds)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(int(seconds * 160.0), strength)
