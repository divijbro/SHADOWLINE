extends Node
## Plays every mission from start to finish with the real player controller, navigation,
## interaction ray and mission logic. The bot cannot be hurt; combat has its own tests.
## Args: --tool=playthrough [--only=N]. Exit code 0 only if every mission completes.

var _fails: Array[String] = []
var _log: Array[String] = []


func _ready() -> void:
	SaveGame.path = "user://playthrough_%s.save" % Settings.args.get("only", "all")
	SaveGame.begin()
	SaveGame.state.unlocked = 3
	for i in Campaign.MISSIONS.size():
		if Settings.args.has("only") and int(Settings.args.only) != i + 1:
			continue
		await _mission(i)
	for l in _log:
		print(l)
	if Settings.args.get("only", "4") == "4":
		await get_tree().create_timer(9.0).timeout
		_check(Game.mode == Game.Mode.ENDING, "ending screen shown")
		_check(SaveGame.state.ending in Campaign.ENDINGS, "ending recorded")
	print("PLAYTHROUGH %s" % ("PASS" if _fails.is_empty() else "FAIL"))
	for f in _fails:
		print("  FAIL ", f)
	SaveGame.erase()
	get_tree().quit(0 if _fails.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _mission(i: int) -> void:
	await Game.start_mission(i)
	var id: String = Game.mission.id
	var clock := 0.0
	var stuck := 0.0
	var last := Vector3.ZERO
	var reloaded := false
	var path := PackedVector3Array()
	var step := 0
	var wait := 0.0
	var locks := ""
	var map_rid := RID()
	var pulses := 0
	var walked := 0.0
	_take_over()
	while clock < 420.0:
		await get_tree().physics_frame
		var dt := 1.0 / Engine.physics_ticks_per_second
		clock += dt
		if Game.mode != Game.Mode.PLAYING:
			break
		var p := Game.level.player
		var d := Game.level.director
		# Reload from the checkpoint once, half way, exactly as Continue does.
		if not reloaded and d.index == 2:
			reloaded = true
			var at := d.index
			SaveGame.read()
			await Game.continue_game()
			_take_over()
			_check(Game.level.director.index == at, "%s: checkpoint restores objective" % id)
			path = PackedVector3Array()
			locks = ""
			continue
		var moved := p.global_position.distance_to(last)
		last = p.global_position
		walked += moved if moved < 1.0 else 0.0
		p.charge = p.max_charge()
		var now := _locks()
		if now != locks or not map_rid.is_valid():
			locks = now
			_bake(p)
			map_rid = p.get_world_3d().navigation_map
			path = PackedVector3Array()
			for w in 3:
				await get_tree().physics_frame
		wait -= dt
		p._cool = maxf(p._cool, 0.0)
		for m in get_tree().get_nodes_in_group("machine"):
			if p.armed and p._cool <= 0.0 and not m.dead and m.detection > 0.6 and m.aim_point().distance_to(p.cam.global_position) < 11.0:
				_aim(p, m.aim_point())
				p._place_camera(0.1)
				p.fire()
				pulses += 1
				break
		if wait > 0.0:
			p.bot_move = Vector3.ZERO
			continue
		var target := _target(p, d)
		if target == null:
			p.bot_move = Vector3.ZERO
			continue
		var goal := target.global_position
		if path.is_empty():
			var near := goal
			if target is Interactive:
				near += target.global_basis.z * (2.2 if target.model == "dish" else 1.1) if target is Device else Vector3.ZERO
			path = NavigationServer3D.map_get_path(map_rid, p.global_position, near, true)
			step = 1
			if path.size() < 2:
				path = PackedVector3Array([p.global_position, near])
		if target is Interactive and p.global_position.distance_to(goal) < 3.4:
			var item := _in_reach(p, target)
			if item:
				p.bot_move = Vector3.ZERO
				if target.usable(p):
					wait = target.hold + 0.1
					target.use(p)
					path = PackedVector3Array()
				continue
		if step >= path.size():
			path = PackedVector3Array()
			if stuck > 1.5:
				path = PackedVector3Array([p.global_position, goal])
				step = 1
		else:
			var to := path[step] - p.global_position
			to.y = 0.0
			if to.length() < 0.35:
				step += 1
			else:
				p.bot_move = to.normalized()
				_aim(p, p.global_position + to.normalized() * 4.0 + Vector3.UP * 1.6)
		for n in get_tree().get_nodes_in_group("interactive"):
			if n is Door and not n.open and not n.locked and n.model != "gate" and n.global_position.distance_to(p.global_position) < 1.7:
				n.use(p)
		stuck = stuck + dt if moved < 0.012 else maxf(stuck - dt, 0.0)
		if stuck > 3.0:
			path = PackedVector3Array()
			p.global_position += Vector3(randf_range(-0.3, 0.3), 0.05, randf_range(-0.3, 0.3))
		if stuck > 12.0:
			_check(false, "%s: stuck at %s on objective %s" % [id, p.global_position.snappedf(0.1), d.current().id])
			break
	if clock >= 420.0:
		var q := Game.level.player.global_position
		_check(false, "%s: timed out at %s on %s, targets %s" % [id, q.snappedf(0.1), Game.level.director.current().id, Game.level.director.remaining_targets()])
	var won: bool = id in SaveGame.state.completed
	_check(won, "%s: completed" % id)
	_check(reloaded, "%s: checkpoint reload exercised" % id)
	_log.append("mission %d %s: %s in %.0f s game time, %.0f m walked, %d pulses, reload ok %s" % [i + 1, id, "complete" if won else "NOT complete", clock, walked, pulses, reloaded])
	if won and i < 3 and not Settings.args.has("only"):
		await get_tree().create_timer(4.0).timeout


func _take_over() -> void:
	var p := Game.level.player
	p.bot = true
	p.invulnerable = true


func _aim(p: Player, at: Vector3) -> void:
	var v := at - p.cam.global_position
	p.yaw = atan2(-v.x, -v.z)
	p.pitch = atan2(v.y, Vector2(v.x, v.z).length())


## The item must be hit by the same ray the player uses, or it does not count as reachable.
func _in_reach(p: Player, item: Interactive) -> bool:
	for h in [0.2, 0.6, 1.0, 1.2, 1.5, 1.9]:
		_aim(p, item.global_position + Vector3.UP * h)
		p._place_camera(0.016)
		var hit := p.aim_ray(2.7, 1 | 8)
		if hit:
			var c: Object = hit.collider
			if c.has_meta("owner_item"):
				c = c.get_meta("owner_item")
			if c == item:
				return true
	return false


func _target(p: Player, d: MissionDirector) -> Node3D:
	var ids := d.remaining_targets()
	var best: Node3D = null
	for g in ["interactive", "zone"]:
		for n in get_tree().get_nodes_in_group(g):
			if n.id in ids and (best == null or n.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
				best = n
	return best


func _locks() -> String:
	var out := ""
	for n in get_tree().get_nodes_in_group("interactive"):
		if n is Door and n.locked:
			out += str(n.name) + ","
	return out


## Navigation with locked doors treated as walls, so the bot must take the intended route.
func _bake(_p: Player) -> void:
	var region: NavigationRegion3D = Game.level.find_children("Navigation*", "NavigationRegion3D", false, false)[0]
	var nm: NavigationMesh = region.navigation_mesh.duplicate()
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nm.geometry_source_group_name = "nav_static"
	var geo := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, geo, Game.level)
	for n in get_tree().get_nodes_in_group("interactive"):
		if n is Door and n.locked:
			var w := 3.3 if n.model == "gate" else 1.1
			var pts := PackedVector3Array()
			for c in [Vector3(-w, 0, -0.4), Vector3(w, 0, -0.4), Vector3(w, 0, 0.4), Vector3(-w, 0, 0.4)]:
				pts.append(n.global_transform * c)
			geo.add_projected_obstruction(pts, n.global_position.y - 0.5, 3.0, true)
	NavigationServer3D.bake_from_source_geometry_data(nm, geo)
	region.navigation_mesh = nm
