class_name Listener
extends Sentinel
## Blind machine with an acoustic dish. Light means nothing to it; every sound does.
## It hunts the last thing it heard, so silence loses it and a decoy fools it.

const GAIN := 1.8
var _ear := Vector3.ZERO
var _ear_age := 99.0
var _dish: Node3D


func _ready() -> void:
	super()
	eye_light.spot_range = 5.0
	eye_light.light_energy = 1.2
	# The dish from the summit array, scaled down, takes the place of the eye.
	for c in _head.get_children():
		if c is MeshInstance3D:
			c.visible = false
	if _head is MeshInstance3D:
		_head.mesh = ArrayMesh.new()
	_dish = Node3D.new()
	for part in Kit.manifest()["dish"].parts:
		if part.name == "head":
			var m := MeshInstance3D.new()
			m.mesh = load(part.mesh)
			_dish.add_child(m)
	_dish.scale = Vector3.ONE * 0.19
	_dish.position = Vector3(0, 0.12, 0.05)
	_head.add_child(_dish)
	_hum.pitch_scale = 0.62


func prey() -> Vector3:
	return _ear if _ear_age < 90.0 else super()


func _hear(at: Vector3, radius: float) -> void:
	if dead or asleep or stun > 0.0:
		return
	var d := global_position.distance_to(at)
	var reach := radius * GAIN
	if d > reach:
		return
	var q := PhysicsRayQueryParameters3D.create(aim_point(), at + Vector3.UP, 1)
	if not Perception.hears(d, reach, not get_world_3d().direct_space_state.intersect_ray(q).is_empty()):
		return
	_ear = at
	_ear_age = 0.0
	detection = minf(detection + 0.22 + 0.5 * (1.0 - d / reach), 1.0)
	if mode != Mode.HUNT and detection < 1.0:
		investigate(at)


func sense(delta: float, _alerted: bool) -> float:
	_ear_age += delta
	var p := find_player()
	if p and p.state != Player.State.DOWN and global_position.distance_to(p.global_position) < 1.7:
		# Close enough to feel breath on the dish.
		_ear = p.global_position
		_ear_age = 0.0
		return 1.4
	return 0.05 if _ear_age < 1.4 else 0.0


func _animate(delta: float) -> void:
	super(delta)
	# A slow, searching roll that quickens when it has something.
	_dish.rotation.z += delta * (3.0 if _ear_age < 1.5 else 0.5)
