class_name Perception
extends RefCounted
## Pure sight and hearing rules for Warden machines, kept separate so they can be unit tested.


## Detection gained per second. Zero when the target is outside the cone or too well hidden.
static func sight_rate(distance: float, angle_deg: float, visibility: float, alerted: bool, difficulty: int) -> float:
	var reach := 30.0 if alerted else 24.0
	var half := 65.0 if alerted else 48.0
	if distance > reach or angle_deg > half:
		return 0.0
	var near := pow(1.0 - distance / reach, 1.25)
	var centre := 1.0 - 0.55 * angle_deg / half
	var seen := near * centre * visibility * 3.0
	# Anything within arm's reach is noticed, however dark it is.
	if distance < 2.6:
		seen = maxf(seen, 1.1)
	elif seen < 0.10:
		return 0.0
	return seen * [0.65, 1.0, 1.4][clampi(difficulty, 0, 2)] * (1.7 if alerted else 1.0)


static func hears(distance: float, radius: float, blocked: bool) -> bool:
	return distance <= radius * (0.55 if blocked else 1.0)
