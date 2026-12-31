class_name Callouts
extends RefCounted
## Pointing things out to your team. Marking an enemy in plain sight shows them to team mates for a few seconds,
## and marking a place asks for company there: the nearest bots with nothing better to do go and hold it.

const FOE_TIME := 4.0
const SPOT_TIME := 8.0
const EVERY := 0.8  # seconds between two marks by one player
const REACH := 100.0
const NARROW := 4.0  # degrees from the crosshair that still mean "this enemy"
const PAY := 5
const GOING := 2  # bots that answer a marked place

var list: Dictionary = {}  # uid of who marked -> {at, foe, left}
var _match: ArenaMatch
var _last: Dictionary = {}  # host only: uid -> when they last marked


func _init(m: ArenaMatch) -> void:
	_match = m


## What the crosshair of `p` points at: [where, enemy or 0], or nothing.
func pick(p: ArenaPlayer) -> Array:
	var from := p.cam.global_position
	var ahead := -p.cam.global_basis.z
	var best := 0
	var least := deg_to_rad(NARROW)
	for u in _match.units:
		var f: Node3D = _match.units[u]
		if f.dead or not _match.enemies(p.uid, u):
			continue
		var off := ahead.angle_to(f.aim_point() - from)
		if off < least and _sees(from, f):
			least = off
			best = u
	if best:
		return [_match.units[best].global_position, best]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * REACH, 1))
	return [hit.position, 0] if hit else []


func _sees(from: Vector3, f: Node3D) -> bool:
	return from.distance_to(f.aim_point()) < REACH and not _match.hidden(from, f.aim_point()) and f.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, f.aim_point(), 1)).is_empty()


## Host only. Checks a mark and passes it to the people on the same team, and to the bots.
func make(by: int, at: Vector3, foe: int, now: float) -> bool:
	var m := _match
	if m.over or not m.teams() or not m.units.has(by) or m.units[by].dead or not at.is_finite() or now - _last.get(by, -99.0) < EVERY:
		return false
	var who: Node3D = m.units[by]
	if at.distance_to(who.global_position) > REACH + 5.0:
		return false
	if foe:
		# Only what they can really see, so a changed game cannot point through walls.
		if not m.units.has(foe) or m.units[foe].dead or not m.enemies(by, foe) or not _sees(who.global_position + Vector3.UP * 1.6, m.units[foe]):
			return false
		at = m.units[foe].global_position
	_last[by] = now
	var going := _send(by, at, foe)
	var d := {"by": by, "at": at, "foe": foe, "going": going}
	for uid in m.roster:
		if uid == m.me:
			if m.roster[uid].team == m.roster[by].team:
				m.on_event("mark", d)
		elif not m.roster[uid].bot and m.roster[uid].team == m.roster[by].team:
			Net.event.rpc_id(m.roster[uid].peer, "mark", d)
	return true


## Tells the bots. Returns the first one that sets off, or 0.
func _send(by: int, at: Vector3, foe: int) -> int:
	var near := _match.units.values().filter(func(u): return u is Fighter and u.driven and not u.dead and u.uid != by and not _match.enemies(by, u.uid))
	near.sort_custom(func(a, b): return a.global_position.distance_to(at) < b.global_position.distance_to(at))
	var going := 0
	var sent := 0
	for u: Fighter in near:
		if sent >= (near.size() if foe else GOING):
			break
		if u.told(at, foe != 0):
			sent += 1
			going = going if going else u.uid
	return going


func follow(d: Dictionary) -> void:
	list[d.by] = {"at": d.at, "foe": d.foe, "left": FOE_TIME if d.foe else SPOT_TIME}


func run(delta: float) -> void:
	for by in list.keys():
		var c: Dictionary = list[by]
		c.left -= delta
		if c.foe:
			var f: Node3D = _match.units.get(c.foe)
			if not is_instance_valid(f) or f.dead:
				c.left = 0.0
			else:
				c.at = f.global_position
				_match.heard[c.foe] = Time.get_ticks_msec() * 0.001
		if c.left <= 0.0:
			list.erase(by)


## True while `by` has this enemy marked.
func on(by: int, foe: int) -> bool:
	return list.has(by) and list[by].foe == foe
