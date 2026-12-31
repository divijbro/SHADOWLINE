class_name Glide
extends RefCounted
## Smooth movement for somebody whose places arrive over the network, twenty times a second and never quite evenly.
## Each place carries the time it was true. Showing them a moment late leaves room to pass from one to the next at
## an even pace, and that moment grows on a shaky connection and shrinks again on a good one.

const EVERY := 0.05  # the sender's pace, in seconds
const GUESS := 0.12  # how long to carry on in the same direction when nothing arrives
const WORST := 0.25  # the longest wait a shaky connection can cause

var _seen := []  # [when, at, yaw, pitch], oldest first
var _apart := INF  # our clock minus theirs, for the packets that came quickest
var _shake := 0.0  # how much later than that others come
var _wait := EVERY * 1.4


func clear() -> void:
	_seen.clear()


func push(when: float, now: float, at: Vector3, yaw: float, pitch: float) -> void:
	var late := now - when
	if absf(late - _apart) > 1.5:
		# Another match, or a long silence.
		_seen.clear()
		_apart = late
		_shake = 0.0
	elif _seen and when <= _seen[-1][0]:
		return
	_apart = minf(late, _apart + 0.0002)
	_shake = clampf(maxf(late - _apart, _shake * 0.985), 0.0, WORST)
	_seen.append([when, at, yaw, pitch])
	if _seen.size() > 14:
		_seen.pop_front()


## Where they are to be shown now, as [at, yaw, pitch], or nothing before the first place has come.
func show(now: float, delta: float) -> Array:
	if _seen.is_empty():
		return []
	# The wait changes by at most a tenth of the time that passes, so nobody visibly speeds up or slows down.
	_wait = move_toward(_wait, EVERY * 1.2 + _shake, delta * 0.1)
	var t := now - _apart - _wait
	while _seen.size() > 2 and _seen[1][0] <= t:
		_seen.pop_front()
	var a: Array = _seen[0]
	if _seen.size() < 2 or t <= a[0]:
		return [a[1], a[2], a[3]]
	var b: Array = _seen[1]
	var k := minf((t - a[0]) / (b[0] - a[0]), 1.0 + GUESS / (b[0] - a[0]))
	var turn := minf(k, 1.0)
	return [a[1].lerp(b[1], k), lerp_angle(a[2], b[2], turn), lerpf(a[3], b[3], turn)]
