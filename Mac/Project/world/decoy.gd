class_name Decoy
extends RigidBody3D
## Thrown noisemaker. Once it lands it chirps for a few seconds and draws every machine in earshot.

const CHIRPS := 6
const EVERY := 1.1
const EARSHOT := 17.0
var _left := CHIRPS
var _wait := 0.35
var _air := 0.0
var _landed := false
var _light: OmniLight3D


static func throw(parent: Node, from: Vector3, velocity: Vector3) -> Decoy:
	var d := Decoy.new()
	parent.add_child(d)
	d.global_position = from
	d.linear_velocity = velocity
	d.angular_velocity = Vector3(6, 2, 4)
	d.reset_physics_interpolation()
	return d


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	mass = 0.4
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 1
	linear_damp = 0.2
	angular_damp = 2.0
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.2
	pm.friction = 0.9
	physics_material_override = pm
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.09
	c.shape = s
	add_child(c)
	var m := Kit.build("battery")
	m.position.y = -0.09
	m.scale = Vector3.ONE * 0.75
	Kit.set_glow(m, Color(1.0, 0.62, 0.2), 4.0)
	add_child(m)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.25)
	_light.omni_range = 3.0
	_light.light_energy = 0.0
	add_child(_light)


func _physics_process(delta: float) -> void:
	_light.light_energy = move_toward(_light.light_energy, 0.0, delta * 4.0)
	_air += delta
	if not _landed:
		_landed = get_contact_count() > 0 or _air > 4.0
		return
	# Drag it to a stop, so it does not roll down a mountainside.
	linear_velocity.x = move_toward(linear_velocity.x, 0.0, delta * 6.0)
	linear_velocity.z = move_toward(linear_velocity.z, 0.0, delta * 6.0)
	_wait -= delta
	if _wait > 0.0:
		return
	if _left <= 0:
		Effects.sparks(get_parent(), global_position, 10, Color(1.0, 0.7, 0.3))
		queue_free()
		return
	_left -= 1
	_wait = EVERY
	_light.light_energy = 1.6
	Audio.play_at("decoy", global_position, 2.0, randf_range(0.97, 1.03))
	var heard := false
	for m in get_tree().get_nodes_in_group("machine"):
		if m is Sentinel and not m.dead and not m.asleep and m.stun <= 0.0 and m.mode == Sentinel.Mode.PATROL and m.global_position.distance_to(global_position) < EARSHOT * 0.5:
			heard = true
	Events.noise_made.emit(global_position, EARSHOT)
	if heard:
		Profile.unlock("decoy")
