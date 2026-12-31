class_name StarTurn
extends Node3D
## The best fighter of a match that has just ended, standing in the open while the camera swings slowly past.
## It stays behind the results afterwards.

const FAR := 2.7
const CLEAR := 3.4  # metres that have to be free on the camera's side

var body: FighterBody
var cam := Camera3D.new()
var _face := 0.0
var _age := 0.0


## Where to stand and which way to look: somewhere open, in the sun if possible, and facing it.
## `clear` says how far one can see from a point in a direction, up to a distance.
static func place(from: Array[Vector3], sun: Vector3, clear: Callable) -> Array:
	var best := [from[0], 0.0]
	var most := -INF
	var level_sun := Vector3(sun.x, 0, sun.z).normalized()
	for p in from:
		var lit := 12.0 if sun and clear.call(p + Vector3.UP * 1.3, sun, 30.0) >= 30.0 else 0.0
		for k in 12:
			var face := TAU * k / 12.0
			var room := INF
			for turn: float in [-0.6, 0.0, 0.6]:
				for high: float in [0.5, 1.3]:
					room = minf(room, clear.call(p + Vector3.UP * high, Basis(Vector3.UP, face + turn) * Vector3.FORWARD, CLEAR))
			var ahead := Basis(Vector3.UP, face) * Vector3.FORWARD
			var score := minf(room, CLEAR) * 10.0 + lit + ahead.dot(level_sun) * 3.0
			# Something to see behind them, rather than a wall.
			if room >= CLEAR:
				score += clear.call(p + Vector3.UP * 1.7, -ahead, 30.0) * 0.4
			if score > most:
				most = score
				best = [p, face]
	return best


func _init(m: ArenaMatch, uid: int) -> void:
	var level := m._level
	var u: Node3D = m.units[uid]
	var from: Array[Vector3] = []
	for s in level.spawns:
		from.append(s.origin)
	var toward := level._sun.global_basis.z if level._sun and level._sun.visible else Vector3.ZERO
	var world := level.get_world_3d().direct_space_state
	var spot := place(from, toward, func(p: Vector3, way: Vector3, far: float) -> float:
		var hit := world.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + way * far, 1))
		return p.distance_to(hit.position) if hit else far)
	position = spot[0]
	_face = spot[1]
	var mark := Node3D.new()
	mark.rotation.y = _face
	body = FighterBody.new(m.color_of(uid), uid, m.roster[uid].get("look", [0, 0]))
	mark.add_child(body)
	add_child(mark)
	body.ready.connect(func():
		body.carry(u.gun)
		body.posing = true
		body._low = 1.0)
	cam.fov = 38.0
	cam.near = 0.05
	cam.far = 420.0
	add_child(cam)
	# A soft light from beside the camera, so that a face can be seen indoors and at night.
	var key := OmniLight3D.new()
	key.position = Basis(Vector3.UP, _face + 0.7) * Vector3(0, 2.3, -2.2)
	key.omni_range = 5.0
	key.light_energy = 1.1
	key.light_color = Color(1.0, 0.95, 0.88)
	key.light_specular = 0.3
	key.shadow_enabled = false
	add_child(key)
	for other in m.units.values():
		if other is Fighter:
			other.hide()
	level.player.set_tool_shown(false)


func _ready() -> void:
	_process(0.0)
	cam.make_current()


func _process(delta: float) -> void:
	_age += delta
	var swing := _face + 0.45 - 0.75 * (1.0 - exp(-_age * 0.35))
	var out := Basis(Vector3.UP, swing) * Vector3.FORWARD
	cam.position = out * FAR + Vector3.UP * 1.45
	# A little to the side, which leaves room for the words.
	cam.look_at_from_position(global_position + cam.position, global_position + Vector3.UP * 1.18 + out.cross(Vector3.UP) * 0.42)
