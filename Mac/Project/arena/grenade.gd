class_name Grenade
extends Rocket
## A thrown grenade. It bounces the same way on every machine, and like a rocket only the thrower's copy
## (or the host's, for bots) does damage.

const GRAVITY := 14.0
const RADIUS := 0.06

var velocity := Vector3.ZERO
var _fuse := 2.2
var _spin := Vector3(7.0, 3.0, 5.0)
var _glow: MeshInstance3D
var _rest := 0.0


static func throw(m: ArenaMatch, by: int, from: Vector3, speed: Vector3, kind := Arsenal.FRAG_ID) -> void:
	var g := Grenade.new()
	g.arena = m
	g.uid = by
	g.gun = kind
	g.velocity = speed.limit_length(30.0)
	g._fuse = Arsenal.gun(kind).fuse
	m.get_parent().add_child(g)
	g.global_position = from
	g.reset_physics_interpolation()


func _ready() -> void:
	var smoke := gun == Arsenal.SMOKE_ID
	# Bots run from what is in this group, and the screen warns of it.
	if not smoke:
		add_to_group("grenade")
	var shell := "paint_teal" if smoke else "armor"
	var s := Shapes.Sculpt.new()
	s.bar(Vector3(0, -0.045, 0), Vector3(0, 0.045, 0), 0.036, 0.036, shell)
	s.bar(Vector3(0, 0.045, 0), Vector3(0, 0.065, 0), 0.036, 0.018, "armor")
	s.bar(Vector3(0, -0.065, 0), Vector3(0, -0.045, 0), 0.018, 0.036, "armor")
	s.bar(Vector3(0, 0.06, 0), Vector3(0, 0.095, 0), 0.014, 0.014, "metal_bare")
	s.bar(Vector3(0.02, 0.09, 0), Vector3(0.045, 0.0, 0), 0.007, 0.007, "metal_bare")
	var m := MeshInstance3D.new()
	m.mesh = s.done()
	add_child(m)
	_glow = MeshInstance3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.022
	dot.height = 0.044
	dot.radial_segments = 8
	dot.rings = 4
	_glow.mesh = dot
	_glow.position.y = 0.105
	_glow.material_override = Kit.glow(Color(0.7, 0.9, 1.0) if smoke else Color(1.0, 0.18, 0.08), 6.0)
	add_child(_glow)


func _physics_process(delta: float) -> void:
	_fuse -= delta
	# The light blinks faster as time runs out.
	_glow.visible = fmod(_fuse, 0.12 if _fuse < 0.8 else 0.36) < 0.09
	if _fuse <= 0.0 and gun == Arsenal.SMOKE_ID:
		queue_free()
		Smoke.spread(arena, global_position)
		Audio.play_at("valve", global_position, -4.0, 1.5)
		return
	if _fuse <= 0.0:
		_burst(global_position + Vector3.UP * 0.1)
		return
	if _rest > 0.3:
		return
	velocity.y -= GRAVITY * delta
	var to := global_position + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, to + velocity.normalized() * RADIUS, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		var n: Vector3 = hit.normal
		if velocity.length() > 2.0:
			Audio.play_at("step_metal_0", hit.position, -14.0, 1.7)
		global_position = hit.position + n * RADIUS
		velocity = velocity.bounce(n) * Vector3.ONE * 0.42
		if n.y > 0.6 and velocity.length() < 1.2:
			velocity = Vector3.ZERO
			_rest += delta * 10.0
	else:
		global_position = to
		_rest = 0.0
	rotation += _spin * delta * minf(velocity.length() * 0.2, 1.0)
