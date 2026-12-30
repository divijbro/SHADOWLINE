class_name GunModel
extends RefCounted
## Builds each gun from parts. The muzzle points along +Z, up is +Y and the origin is the top of the grip.

static var _made: Array = []


## {mesh, muzzle, sight, hold}: the model, where shots leave, the height of the sights and the support hand.
static func get_gun(i: int) -> Dictionary:
	if _made.is_empty():
		for g in Arsenal.GUNS:
			_made.append(_build(g.id))
	return _made[posmod(i, _made.size())]


static func instance(i: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = get_gun(i).mesh
	return m


static func _grip(s: Shapes.Sculpt, z := 0.0) -> void:
	s.box(Vector3(0.036, 0.115, 0.05), Vector3(0, -0.075, z - 0.012), "rubber", Vector3(0.28, 0, 0))
	# Trigger and guard
	s.bar(Vector3(0, -0.02, z + 0.03), Vector3(0, -0.055, z + 0.045), 0.004, 0.004, "metal_bare", 8)
	s.bar(Vector3(0, -0.062, z + 0.012), Vector3(0, -0.062, z + 0.075), 0.005, 0.005, "metal_dark", 8)
	s.bar(Vector3(0, -0.062, z + 0.075), Vector3(0, -0.018, z + 0.085), 0.005, 0.005, "metal_dark", 8)


static func _rail(s: Shapes.Sculpt, y: float, z0: float, z1: float) -> void:
	var n := int((z1 - z0) / 0.022)
	for i in n:
		s.box(Vector3(0.022, 0.009, 0.012), Vector3(0, y, z0 + (i + 0.5) * 0.022), "metal_dark", Vector3.ZERO, 0.1)


static func _stock(s: Shapes.Sculpt, z: float, mat: String) -> void:
	s.box(Vector3(0.036, 0.05, 0.16), Vector3(0, -0.005, z - 0.07), mat)
	s.box(Vector3(0.04, 0.12, 0.05), Vector3(0, -0.035, z - 0.17), mat)
	s.box(Vector3(0.042, 0.125, 0.018), Vector3(0, -0.035, z - 0.202), "rubber")


static func _dot_sight(s: Shapes.Sculpt, y: float, z: float) -> float:
	s.box(Vector3(0.034, 0.014, 0.06), Vector3(0, y + 0.007, z), "metal_dark")
	for x in [-0.018, 0.018]:
		s.box(Vector3(0.005, 0.042, 0.03), Vector3(x, y + 0.034, z + 0.01), "metal_dark")
	s.box(Vector3(0.041, 0.005, 0.03), Vector3(0, y + 0.056, z + 0.01), "metal_dark")
	s.ball(0.0016, Vector3(0, y + 0.034, z + 0.024), "glow")
	return y + 0.034


static func _scope(s: Shapes.Sculpt, y: float, z: float, long: float, r: float) -> float:
	for o in [-0.3, 0.3]:
		s.box(Vector3(0.022, 0.035, 0.018), Vector3(0, y + 0.012, z + o * long), "metal_dark")
	var c := y + 0.03 + r
	s.bar(Vector3(0, c, z - long * 0.5), Vector3(0, c, z + long * 0.5), r * 0.72, r * 0.72, "metal_dark", 18)
	s.bar(Vector3(0, c, z + long * 0.34), Vector3(0, c, z + long * 0.62), r * 0.78, r * 1.1, "metal_dark", 18)
	s.bar(Vector3(0, c, z - long * 0.56), Vector3(0, c, z - long * 0.38), r, r * 0.8, "metal_dark", 18)
	s.bar(Vector3(0, c, z + long * 0.60), Vector3(0, c, z + long * 0.625), r * 0.95, r * 0.95, "glow", 18)
	s.bar(Vector3(0, c, z), Vector3(0, c + r * 1.5, z), 0.011, 0.011, "metal_dark", 12)
	return c


static func _iron(s: Shapes.Sculpt, y: float, back: float, front: float) -> float:
	for x in [-0.009, 0.009]:
		s.box(Vector3(0.006, 0.014, 0.008), Vector3(x, y + 0.007, back), "metal_dark", Vector3.ZERO, 0.1)
	s.box(Vector3(0.004, 0.015, 0.008), Vector3(0, y + 0.0075, front), "metal_dark", Vector3.ZERO, 0.1)
	s.ball(0.0024, Vector3(0, y + 0.012, front - 0.005), "glow")
	return y + 0.015


static func _build(id: String) -> Dictionary:
	var s := Shapes.Sculpt.new()
	var sight := 0.05
	var muzzle := 0.4
	var hold := Vector3(0.0, -0.03, 0.26)
	match id:
		"k7":
			_grip(s)
			s.box(Vector3(0.032, 0.03, 0.19), Vector3(0, -0.008, 0.065), "metal_dark")
			s.box(Vector3(0.034, 0.036, 0.215), Vector3(0, 0.024, 0.06), "metal_bare")
			for i in 5:
				s.box(Vector3(0.036, 0.026, 0.004), Vector3(0, 0.026, -0.036 + i * 0.009), "metal_dark", Vector3.ZERO, 0.1)
			s.bar(Vector3(0, 0.022, 0.15), Vector3(0, 0.022, 0.185), 0.011, 0.011, "metal_dark")
			s.box(Vector3(0.012, 0.004, 0.06), Vector3(0.012, 0.043, 0.06), "paint_orange")
			sight = _iron(s, 0.042, -0.035, 0.155)
			muzzle = 0.19
			hold = Vector3(-0.012, -0.075, 0.018)
		"wasp":
			_grip(s)
			s.box(Vector3(0.044, 0.066, 0.25), Vector3(0, 0.016, 0.075), "paint_yellow")
			s.box(Vector3(0.04, 0.05, 0.12), Vector3(0, 0.012, 0.25), "metal_dark")
			s.bar(Vector3(0, 0.018, 0.3), Vector3(0, 0.018, 0.40), 0.015, 0.015, "metal_dark")
			s.box(Vector3(0.026, 0.19, 0.036), Vector3(0, -0.10, 0.125), "metal_dark", Vector3(-0.12, 0, 0))
			s.bar(Vector3(0.016, 0.02, -0.04), Vector3(0.016, 0.0, -0.22), 0.006, 0.006, "metal_bare", 8)
			s.bar(Vector3(-0.016, 0.02, -0.04), Vector3(-0.016, 0.0, -0.22), 0.006, 0.006, "metal_bare", 8)
			s.box(Vector3(0.042, 0.10, 0.014), Vector3(0, -0.02, -0.225), "rubber")
			_rail(s, 0.054, -0.02, 0.18)
			sight = _dot_sight(s, 0.058, 0.05)
			muzzle = 0.41
			hold = Vector3(0, -0.02, 0.26)
		"kestrel", "trident":
			var coat := "paint_teal" if id == "kestrel" else "paint_grey"
			_grip(s)
			s.box(Vector3(0.044, 0.072, 0.24), Vector3(0, 0.012, 0.07), "metal_dark")
			s.box(Vector3(0.05, 0.056, 0.24), Vector3(0, 0.016, 0.31), coat)
			for i in 5:
				for x in [-0.0255, 0.0255]:
					s.box(Vector3(0.004, 0.014, 0.028), Vector3(x, 0.018, 0.225 + i * 0.042), "metal_dark", Vector3.ZERO, 0.4)
			s.bar(Vector3(0, 0.018, 0.42), Vector3(0, 0.018, 0.56), 0.011, 0.011, "metal_bare")
			s.bar(Vector3(0, 0.018, 0.54), Vector3(0, 0.018, 0.60), 0.017, 0.017, "metal_dark")
			for i in 4:
				s.box(Vector3(0.028, 0.034, 0.052), Vector3(0, -0.055 - i * 0.034, 0.125 + i * i * 0.0035), coat if i == 3 else "metal_dark", Vector3(-0.08 * i, 0, 0), 0.12)
			_stock(s, -0.04, coat)
			_rail(s, 0.052, -0.03, 0.42)
			if id == "trident":
				for x in [-0.018, 0.018]:
					s.bar(Vector3(x, -0.008, 0.40), Vector3(x, -0.008, 0.55), 0.008, 0.008, "metal_bare")
				sight = _scope(s, 0.056, 0.06, 0.13, 0.02)
			else:
				sight = _dot_sight(s, 0.056, 0.05)
			muzzle = 0.61
			hold = Vector3(0, -0.018, 0.33)
		"breaker":
			_grip(s)
			s.box(Vector3(0.05, 0.075, 0.24), Vector3(0, 0.01, 0.07), "metal_dark")
			s.box(Vector3(0.052, 0.03, 0.12), Vector3(0, 0.0, 0.07), "paint_red")
			s.bar(Vector3(0, 0.03, 0.18), Vector3(0, 0.03, 0.62), 0.016, 0.016, "metal_dark")
			s.bar(Vector3(0, -0.006, 0.18), Vector3(0, -0.006, 0.56), 0.014, 0.014, "metal_bare")
			s.box(Vector3(0.056, 0.046, 0.16), Vector3(0, -0.008, 0.36), "rubber", Vector3.ZERO, 0.4)
			for i in 5:
				s.box(Vector3(0.059, 0.049, 0.008), Vector3(0, -0.008, 0.305 + i * 0.027), "metal_dark", Vector3.ZERO, 0.4)
				s.bar(Vector3(0.034, 0.015, 0.02 + i * 0.024), Vector3(0.034, 0.055, 0.02 + i * 0.024), 0.009, 0.009, "paint_red", 10)
			_stock(s, -0.04, "rubber")
			sight = _iron(s, 0.046, 0.0, 0.6)
			muzzle = 0.63
			hold = Vector3(0, -0.035, 0.36)
		"avalanche":
			_grip(s)
			s.box(Vector3(0.062, 0.092, 0.32), Vector3(0, 0.014, 0.10), "paint_grey")
			s.box(Vector3(0.058, 0.05, 0.16), Vector3(0, 0.012, 0.33), "metal_dark")
			s.bar(Vector3(0, 0.024, 0.36), Vector3(0, 0.024, 0.68), 0.017, 0.015, "metal_dark")
			for i in 9:
				s.bar(Vector3(0, 0.024, 0.43 + i * 0.022), Vector3(0, 0.024, 0.437 + i * 0.022), 0.024, 0.024, "metal_bare")
			s.bar(Vector3(0, 0.024, 0.66), Vector3(0, 0.024, 0.72), 0.022, 0.026, "metal_dark")
			s.box(Vector3(0.10, 0.115, 0.13), Vector3(0.01, -0.10, 0.14), "paint_yellow")
			for i in 5:
				s.bar(Vector3(0.035 + i * 0.006, -0.03 + i * 0.012, 0.115), Vector3(0.035 + i * 0.006, -0.03 + i * 0.012, 0.165), 0.006, 0.004, "copper", 8)
			for x in [-1.0, 1.0]:
				s.bar(Vector3(x * 0.014, -0.01, 0.42), Vector3(x * 0.035, -0.03, 0.62), 0.007, 0.006, "metal_bare", 8)
			_stock(s, -0.06, "metal_dark")
			_rail(s, 0.063, 0.0, 0.22)
			sight = _dot_sight(s, 0.067, 0.09)
			muzzle = 0.73
			hold = Vector3(0, -0.02, 0.33)
		"ridgeline", "longline":
			var long := id == "longline"
			var coat := "paint_white" if long else "paint_orange"
			_grip(s)
			s.box(Vector3(0.046, 0.068, 0.30), Vector3(0, 0.008, 0.08), coat)
			s.box(Vector3(0.042, 0.04, 0.22), Vector3(0, 0.002, 0.33), coat)
			var end := 0.92 if long else 0.70
			s.bar(Vector3(0, 0.026, 0.2), Vector3(0, 0.026, end), 0.015 if long else 0.013, 0.012, "metal_dark")
			s.box(Vector3(0.036, 0.03, 0.07), Vector3(0, 0.026, end), "metal_dark")
			s.box(Vector3(0.028, 0.08, 0.07), Vector3(0, -0.06, 0.14), "metal_dark", Vector3(-0.06, 0, 0))
			_stock(s, -0.05, coat)
			s.box(Vector3(0.03, 0.03, 0.11), Vector3(0, 0.03, -0.14), "rubber")
			s.bar(Vector3(0.02, 0.02, 0.0), Vector3(0.062, 0.006, 0.0), 0.005, 0.005, "metal_bare", 8)
			s.ball(0.011, Vector3(0.066, 0.005, 0.0), "metal_bare")
			if long:
				for x in [-1.0, 1.0]:
					s.bar(Vector3(x * 0.014, -0.015, 0.44), Vector3(x * 0.03, -0.02, 0.62), 0.006, 0.005, "metal_bare", 8)
			sight = _scope(s, 0.044, 0.08, 0.30 if long else 0.20, 0.027 if long else 0.022)
			muzzle = end + 0.04
			hold = Vector3(0, -0.022, 0.32)
		"sluice":
			_grip(s, 0.05)
			_grip(s, 0.27)
			s.bar(Vector3(0, 0.055, -0.34), Vector3(0, 0.055, 0.50), 0.052, 0.052, "paint_teal", 20)
			for z in [-0.34, -0.12, 0.18, 0.47]:
				s.bar(Vector3(0, 0.055, z), Vector3(0, 0.055, z + 0.035), 0.058, 0.058, "metal_dark", 20)
			s.bar(Vector3(0, 0.055, -0.42), Vector3(0, 0.055, -0.34), 0.072, 0.05, "metal_dark", 20)
			s.bar(Vector3(0, 0.055, 0.50), Vector3(0, 0.055, 0.51), 0.044, 0.044, "rubber", 20)
			s.bar(Vector3(0, 0.055, 0.505), Vector3(0, 0.055, 0.55), 0.034, 0.004, "paint_red", 16)
			s.box(Vector3(0.02, 0.06, 0.09), Vector3(-0.065, 0.10, 0.08), "metal_dark")
			s.box(Vector3(0.012, 0.004, 0.3), Vector3(0, 0.108, 0.02), "paint_yellow")
			sight = _dot_sight(s, 0.108, 0.1)
			muzzle = 0.56
			hold = Vector3(0, -0.075, 0.258)
		_:
			_grip(s)
			s.box(Vector3(0.056, 0.078, 0.28), Vector3(0, 0.014, 0.08), "paint_white")
			s.box(Vector3(0.06, 0.02, 0.18), Vector3(0, 0.02, 0.08), "glow")
			s.bar(Vector3(0, 0.016, 0.2), Vector3(0, 0.016, 0.50), 0.013, 0.013, "glow")
			for i in 7:
				s.bar(Vector3(0, 0.016, 0.24 + i * 0.036), Vector3(0, 0.016, 0.252 + i * 0.036), 0.034, 0.034, "copper", 20)
			for a in 3:
				var o := Vector3(cos(a * TAU / 3 + PI / 2), sin(a * TAU / 3 + PI / 2), 0) * 0.036
				s.bar(Vector3(0, 0.016, 0.22) + o, Vector3(0, 0.016, 0.50) + o, 0.005, 0.005, "metal_dark", 8)
				s.bar(Vector3(0, 0.016, 0.50) + o, Vector3(0, 0.016, 0.60) + o * 0.4, 0.006, 0.002, "metal_bare", 8)
			s.bar(Vector3(0, -0.06, 0.14), Vector3(0, -0.13, 0.14), 0.026, 0.026, "glow", 16)
			s.bar(Vector3(0, -0.03, 0.14), Vector3(0, -0.065, 0.14), 0.030, 0.030, "metal_dark", 16)
			_stock(s, -0.05, "metal_dark")
			sight = _dot_sight(s, 0.054, 0.03)
			muzzle = 0.6
			hold = Vector3(0, -0.02, 0.30)
	return {"mesh": s.done(), "muzzle": Vector3(0, 0.02 if id != "sluice" else 0.055, muzzle), "sight": sight, "hold": hold}


## First-person gloves and sleeves for a gun, in the same space as its model.
static func hands(i: int) -> ArrayMesh:
	var hold: Vector3 = get_gun(i).hold
	var s := Shapes.Sculpt.new()
	_hand(s, Vector3(0, -0.075, -0.012), Vector3(-0.13, -0.24, -0.42), 1.0)
	_hand(s, hold, hold + Vector3(0.20, -0.24, -0.52), -1.0)
	return s.done()


static func _hand(s: Shapes.Sculpt, at: Vector3, elbow: Vector3, side: float) -> void:
	# Palm beside the grip, fingers wrapped around the front.
	s.box(Vector3(0.036, 0.09, 0.075), at + Vector3(-side * 0.028, 0.0, -0.012), "fabric", Vector3(0.28, 0, 0), 0.5)
	for f in 4:
		var y := 0.034 - f * 0.024
		s.bar(at + Vector3(-side * 0.034, y, 0.022), at + Vector3(side * 0.004, y - 0.002, 0.046), 0.012, 0.011, "fabric", 8)
		s.bar(at + Vector3(side * 0.004, y - 0.002, 0.046), at + Vector3(side * 0.028, y - 0.004, 0.018), 0.011, 0.009, "fabric", 8)
	s.bar(at + Vector3(-side * 0.02, 0.045, -0.02), at + Vector3(side * 0.024, 0.052, 0.018), 0.012, 0.010, "fabric", 8)
	var wrist := at + Vector3(-side * 0.036, -0.03, -0.05)
	s.bar(wrist, elbow, 0.036, 0.056, "fabric", 14)
	s.bar(wrist.lerp(elbow, 0.10), wrist.lerp(elbow, 0.22), 0.048, 0.050, "metal_dark", 14)
