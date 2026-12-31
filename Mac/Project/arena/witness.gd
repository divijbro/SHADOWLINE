class_name Witness
extends RefCounted
## The host's memory of where everybody stood during the last second. A person shoots at what was on their screen a
## moment ago, so a hit is believed if either of the two had a clear view of the other at any time in that second.
## Only shots that went through solid walls all along are refused.

const STEP := 0.1
const KEEP := 10  # places remembered for each fighter, one every STEP seconds

var _trail := {}  # uid -> [[feet, crouched], ...], newest first
var _wait := 0.0
var believed := 0
var refused := 0
var _refused := {}  # [by, to] -> until when the same claim is refused without looking again


func watch(units: Dictionary, delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = STEP
	for uid in _trail.keys():
		if not units.has(uid):
			_trail.erase(uid)
	for uid in units:
		var t: Array = _trail.get_or_add(uid, [])
		t.push_front([units[uid].global_position, units[uid].crouched])
		if t.size() > KEEP:
			t.pop_back()


## Where someone is now, and where they were.
func _places(uid: int, u: Node3D) -> Array:
	var now := [[u.global_position, u.crouched]]
	for p in _trail.get(uid, []):
		if p[0].distance_to(now[-1][0]) > 0.6 or p[1] != now[-1][1]:
			now.append(p)
	return now


## Whether a shot from one could have reached the other.
func clear(by: int, to: int, units: Dictionary) -> bool:
	var now := Time.get_ticks_msec()
	if _refused.get([by, to], 0) > now:
		return false
	if _seen(by, to, units):
		believed += 1
		return true
	refused += 1
	_refused[[by, to]] = now + int(STEP * 1000.0)
	return false


func _seen(by: int, to: int, units: Dictionary) -> bool:
	var space: PhysicsDirectSpaceState3D = units[by].get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var targets := _places(to, units[to])
	for a in _places(by, units[by]):
		var eye: Vector3 = a[0] + Vector3.UP * (1.0 if a[1] else 1.6)
		for b in targets:
			var way: Vector3 = b[0] - a[0]
			var side := Vector3(-way.z, 0.0, way.x).normalized() * 0.3
			for part in [Vector3.UP * (0.75 if b[1] else 1.25), Vector3.UP * (1.05 if b[1] else 1.65), Vector3.UP * 0.3, Vector3.UP * 0.9 + side, Vector3.UP * 0.9 - side]:
				# Leaning round a corner shows an eye before the middle of the body.
				for lean in [Vector3.ZERO, side, -side]:
					q.from = eye + lean
					q.to = b[0] + part
					if space.intersect_ray(q).is_empty():
						return true
	return false
