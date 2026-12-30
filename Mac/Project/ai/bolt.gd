class_name Bolt
extends Node3D
## Slow, bright, dodgeable discharge.

const SPEED := 15.0
var dir := Vector3.FORWARD
var life := 2.6
var skip: RID


static func launch(parent: Node, from: Vector3, toward: Vector3, owner_rid: RID) -> void:
	var b := Bolt.new()
	b.dir = toward
	b.skip = owner_rid
	parent.add_child(b)
	b.global_position = from
	b.reset_physics_interpolation()
	Audio.play_at("bolt", from, 3.0)


func _ready() -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.09
	s.height = 0.18
	s.radial_segments = 12
	s.rings = 6
	m.mesh = s
	m.material_override = Kit.glow(Color(1.0, 0.35, 0.1), 9.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.4, 0.15)
	l.light_energy = 2.5
	l.omni_range = 5.0
	add_child(l)


func _physics_process(delta: float) -> void:
	life -= delta
	var to := global_position + dir * SPEED * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, to, 1 | 2)
	q.exclude = [skip]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		if hit.collider is Player:
			hit.collider.hurt(17.0, global_position - dir * 4.0)
		Effects.sparks(get_parent(), hit.position, 14, Color(1.0, 0.5, 0.2))
		queue_free()
		return
	global_position = to
	if life <= 0.0:
		queue_free()
