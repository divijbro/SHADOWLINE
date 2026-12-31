extends Node
## Plays a real match between bots, with the local player also run by simple rules, and checks the rules held.
## Args: --tool=arena [--map=arena_hall] [--mode=teams] [--seconds=60] [--skill=2]
## With --host or --join=ADDRESS it checks a connection between two running copies instead.
## --end=SECONDS makes the host end the match then, and the guest vote for the map of the next one.
## --leaves makes the host go after its --seconds, in the middle of the match.
## --heir=NAME makes a guest expect the host to leave, and checks that the match goes on with NAME as host.

var _fails: Array[String] = []


func _ready() -> void:
	var a := Settings.args
	SaveGame.path = "user://arena_test.save"
	var c := ArenaMatch.checked({"map": a.get("map", "arena_hall"), "mode": a.get("mode", "teams"), "arms": a.get("arms", "all"), "fighters": int(a.get("fighters", 8)), "goal": int(a.get("goal", 200)), "waves": int(a.get("waves", 8)), "flags": int(a.get("flags", 10)), "rounds": int(a.get("rounds", 12)), "minutes": 30, "skill": int(a.get("skill", 2)), "time": "sunset", "day": 12, "weather": "changing", "seed": 4242})
	if a.has("heir"):
		await _outlive(a)
		return
	if a.has("join"):
		Settings.data.game.name = "Guest"
		Profile.worn = {"outfit": "woodland", "finish": "cobalt"}
		await get_tree().create_timer(3.0).timeout
		_check(Net.join(a.join) == OK, "client opened")
		while not Game.in_match() or Game.mode != Game.Mode.PLAYING:
			await get_tree().process_frame
	else:
		Settings.data.game.name = "Host"
		Profile.worn = {"outfit": "olive", "finish": "sand"}
		Net.config = c
		if a.has("host"):
			_check(Net.host() == OK, "host opened")
		await Game.start_match(c)
	var m := Game.level.arena
	if a.has("plan"):  # which side of the bots attacks together: 0, 1, both or none
		Assault.sides = [a.plan in ["0", "both"], a.plan in ["1", "both"]]
	var p := Game.level.player as ArenaPlayer
	var feed := []
	m.feed.connect(func(k: String, v: String, g: int, _h: bool, _c: Array): feed.append([k, v, g]))
	var heard := []
	var side_by_side := 0.0
	var pace := {}  # uid -> velocity in the last step, to see how evenly people move
	var uneven := 0.0
	var steps := 0
	Net.chatted.connect(func(who: String, text: String, _tone: Color): heard.append(who + ": " + text))
	var seconds := float(a.get("seconds", 60))
	var t := 0.0
	var still := {}
	var walked := {}
	var last := {}
	var fired := {}
	var worst_y := 0.0
	var upstairs := 0.0
	var alive := 0.001
	var together := 0.0
	var next := 0.0
	var claims := 0
	var moved := 0.0
	var most := 0
	var spoke := false
	var pointed := 0.0
	var marks := 0
	var clouds := {}
	while t < seconds and not m.over:
		await get_tree().physics_frame
		# A host waits a moment, because someone who has just joined may still be loading.
		together = together + get_physics_process_delta_time() if m.humans() > 1 else 0.0
		if not spoke and t > 4.0 and (together > 5.0 or a.has("join") or not a.has("host")):
			spoke = true
			Net.say("hello from " + Settings.data.game.name)
		var dt := 1.0 / Engine.physics_ticks_per_second
		t += dt
		if a.has("end") and a.has("host") and t > float(a.end):
			Net.event.rpc("over", {"roster": m.roster, "winner": "draw", "awards": {}})
		most = maxi(most, m.humans())
		for cloud in m.smokes:
			clouds[cloud.get_instance_id()] = true
		marks += int(m.calls.list.has(m.me))
		for uid in m.units:
			var u: Node3D = m.units[uid]
			if not is_instance_valid(u) or u.dead:
				last.erase(uid)
				continue
			worst_y = minf(worst_y, u.global_position.y)
			if uid != m.me:
				upstairs += dt if u.global_position.y > 2.3 else 0.0
				alive += dt
				if m.teams() and m.units.values().any(func(o): return o != u and not o.dead and not m.enemies(uid, o.uid) and o.global_position.distance_to(u.global_position) < 9.0):
					side_by_side += dt
			if last.has(uid):
				var d: float = Vector2(u.global_position.x - last[uid].x, u.global_position.z - last[uid].z).length()
				if u is Fighter and not u.driven:
					var v: Vector3 = (u.global_position - last[uid]) / dt
					if v.length() > 1.0 and v.length() < 12.0 and pace.has(uid):
						uneven += v.distance_to(pace[uid])
						steps += 1
					pace[uid] = v
				walked[uid] = walked.get(uid, 0.0) + (d if d < 1.0 else 0.0)
				still[uid] = still.get(uid, 0.0) + dt if d < 0.002 else 0.0
			last[uid] = u.global_position
			fired[u.gun] = true
		# A guest also walks to and fro, so that the host has somebody from another device to watch.
		if a.has("join"):
			p.touch_move = Vector2.ZERO if fmod(t, 6.0) < 2.0 else Vector2.from_angle(floorf(t / 2.0) * 2.1) * 0.8
		# The local fighter stands its ground, turns to whoever is in view and uses every gun in turn.
		next -= dt
		# On a large map a quiet corner can stay quiet, so it moves to another starting place until it meets someone.
		if claims == 0 and t > moved + 8.0 and not p.dead and not m.zones:
			moved = t
			p.place(Game.level.spawns[int(t) % Game.level.spawns.size()])
		if not p.dead and m.units.has(m.me):
			for uid in m.units:
				var u: Node3D = m.units[uid]
				if not u.dead and m.enemies(m.me, uid):
					var from := p.cam.global_position
					var q := PhysicsRayQueryParameters3D.create(from, u.aim_point(), 1)
					if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
						var to: Vector3 = u.aim_point() - from
						p.yaw = atan2(-to.x, -to.z)
						p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
						if t > pointed + 0.4:
							pointed = t
							m.mark(p)
						if p._next_shot <= 0.0 and p.reloading <= 0.0 and p.ammo[p.gun] > 0:
							p.pull()
							claims += 1
						break
			if next <= 0.0:
				next = 2.0
				p.select(p.gun + 1)
				_check(p._model.mesh != null, "gun %d has a model" % p.gun)
	# This host only came to leave. The guests check what follows.
	if a.has("leaves"):
		var met := m.humans()
		print("ARENA %s" % ("PASS" if met == 3 else "FAIL, only %d people came" % met))
		Net.leave()
		get_tree().quit(0 if met == 3 else 1)
		return
	var sky := Game.level.living
	print("SKY %d %.3f %.3f %.3f %.3f" % [sky.plan.seed, m.elapsed(), sky.clock, Climate.at(sky.plan, m.elapsed()).hour, sky.state.cover])
	_check(sky.plan.seed == 4242 and sky.plan.time == "sunset", "the host's sky plan is in use")
	_check(absf(sky.clock - m.elapsed()) < 0.35, "the sky keeps the match clock (%.2f s apart)" % (sky.clock - m.elapsed()))
	_check(m.earned >= m.roster[m.me].kills * (4 if m.hold else Wardrobe.PAY.kill), "every takedown paid coins")
	var kills := 0
	var deaths := 0
	for r in m.roster.values():
		kills += r.kills
		deaths += r.deaths
	if m.over:
		print("OVER %s, awards %s" % [m.winner, m.awards])
	print("after %.0f s: %d fighters, %d kills, %d deaths, %d of 10 guns seen, player fired %d, lowest %.2f m" % [t, m.roster.size(), kills, deaths, fired.size(), claims, worst_y])
	if m.teams():
		print("bots spent %d%% of their time within 9 m of someone on their side" % roundi(100.0 * side_by_side / maxf(alive, 0.01)))
	print("%d smoke clouds" % clouds.size())
	print("bots spent %d%% of their time above 2.3 m" % roundi(100.0 * upstairs / alive))
	if m._witness.believed + m._witness.refused > 0:
		print("shots from other devices: %d believed, %d refused" % [m._witness.believed, m._witness.refused])
	if steps:
		_check(steps > 200 and uneven / steps < 1.2, "people from other devices move evenly")
		print("measured over %d steps" % steps)
		print("people from other devices changed speed by %.2f m/s from one step to the next" % (uneven / steps))
	for uid in m.ranking():
		print("  %-8s team %d  %d / %d  walked %.0f m  still %.1f s" % [m.roster[uid].name, m.roster[uid].team, m.roster[uid].kills, m.roster[uid].deaths, walked.get(uid, 0.0), still.get(uid, 0.0)])
		if m.roster[uid].bot and still.has(uid) and not a.has("host") and not m.attacker(uid) and not m.rounds:
			_check(walked.get(uid, 0.0) > minf(t, seconds) * 0.7, "%s moved around" % m.roster[uid].name)
	# Someone who leaves, or a bot whose place is taken, takes their deaths with them. So totals match only when nobody joins.
	_check(m.roster.size() == c.fighters or a.has("join"), "every place filled")
	_check(kills > 0 and (deaths >= kills or a.has("host") or a.has("join")), "people were taken down and counted")
	_check(worst_y > -8.0, "nobody fell out of the map")
	_check(m.units.size() == m.roster.size(), "everyone has a body")
	_check(heard.has("%s: hello from %s" % [m.roster[m.me].name, m.roster[m.me].name]), "own chat message shown")
	# Whoever meets hardly anybody has nothing to point at.
	if m.teams() and claims > 12:
		_check(marks > 0, "enemies were pointed out to the team")
	if a.has("host") or a.has("join"):
		_check(heard.has("Host: hello from Host") if a.has("join") else heard.has("Guest: hello from Guest"), "the other person's chat message arrived")
		print("connection times: %s" % m.delays)
		_check(m.delays.size() == 1 and m.delays.values()[0] >= int(a.get("least", 0)), "the connection time is measured and shared")
		_check(most == 2, "two people in the match")
		_check(m.roster[m.me].name == ("Guest" if a.has("join") else "Host"), "each knows who they are")
		_check(p.health >= 0.0 and claims > 0, "both could fight")
		var other: Array = m.roster.keys().filter(func(u): return u != m.me and not m.roster[u].bot)
		if other:
			_check(m.roster[other[0]].kills + m.roster[other[0]].deaths > 0 or m.heard.has(other[0]), "the other person took part")
			_check(m.roster[other[0]].look == ([1, 1] if a.has("join") else [3, 4]), "the other person's skins arrived")
	if c.mode == "zones" and not a.has("join"):
		print("ZONES owners %s, points %s" % [m.owners, m.points])
		_check(m.points[0] + m.points[1] > 0, "bots took zones and scored")
	if m.flags:
		print("FLAGS points %s, holders %s, %s" % [m.points, m.flags.holder, m.flags.seen])
		if not a.has("join") and seconds > 100.0:
			_check(m.flags.seen.get("taken", 0) > 0, "somebody took a flag")
	if m.assault:
		print("ASSAULTS %s, scores %d %d" % [m.assault.made, m.team_score(0), m.team_score(1)])
	if m.rounds:
		print("ROUNDS number %d, won %s, %.0f s left" % [m.rounds.number, m.points, m.rounds.left])
		_check(seconds < 100.0 or m.rounds.number > 1 and m.points[0] + m.points[1] > 0, "rounds came and went")
	if m.hold:
		print("HOLD wave %d, held %d, left %d" % [m.hold.number, m.hold.held, m.hold.left])
		_check(m.hold.number > 0, "waves came")
	if c.mode == "guns" and not a.has("join"):
		_check(m.standing(m.ranking()[0]) > 1, "fighters moved through the guns")
	if m.over and (a.has("end") or a.has("join")):
		await _next_round(m, a.has("join"))
	print("ARENA %s" % ("PASS" if _fails.is_empty() else "FAIL"))
	for f in _fails:
		print("  FAIL ", f)
	Net.leave()
	get_tree().quit(0 if _fails.is_empty() else 1)


func _outlive(a: Dictionary) -> void:
	Settings.data.game.name = a.name
	await get_tree().create_timer(float(a.get("wait", 3))).timeout
	Net.join(a.join)
	while not (Game.in_match() and Game.mode == Game.Mode.PLAYING and Game.level.arena.me):
		await get_tree().process_frame
	var m := Game.level.arena
	print("in the first match as %s" % m.roster[m.me].name)
	var before := {}
	while is_instance_valid(m) and not m.over:
		before = {"roster": m.roster.duplicate(true), "time": m.time_left, "sum": m.team_score(0) + m.team_score(1), "team": m.roster[m.me].team}
		m.earned = maxi(m.earned, 7)
		await get_tree().process_frame
	print("the host has gone, %.0f s left, %d points" % [before.time, before.sum])
	var wait := 45.0
	while wait > 0.0 and not (Game.in_match() and Game.mode == Game.Mode.PLAYING and Game.level.arena != m and Game.level.arena.me):
		await get_tree().process_frame
		wait -= get_process_delta_time()
	_check(wait > 0.0, "the match went on")
	if wait > 0.0:
		print("back after %.1f s" % (45.0 - wait))
		var n := Game.level.arena
		await get_tree().create_timer(float(a.get("seconds", 15))).timeout
		var i: Dictionary = n.roster[n.me]
		print("HEIR %s, %d people, %.0f s left, %d points, %s" % [Net.is_host(), n.humans(), n.time_left, n.team_score(0) + n.team_score(1), n.roster.values().map(func(r): return "%s %d %d" % [r.name, r.team, r.kills])])
		_check(Net.is_host() == (a.heir == a.name) and Net.online, "the right player is the host")
		_check(n.humans() == int(a.get("people", 2)), "everybody else is back in it")
		_check(i.name == a.name and i.team == before.team, "with the same name and team")
		_check(n.time_left <= before.time and n.time_left > before.time - 60.0, "the clock went on")
		_check(n.team_score(0) + n.team_score(1) >= before.sum, "the score was kept")
		_check(n.earned >= 7, "and one's own coins")
		_check(n.roster.size() == before.roster.size() and n.units.size() == n.roster.size(), "every place is filled")
		# The last to go lets the others finish their own checks.
		if Net.is_host():
			await get_tree().create_timer(12.0).timeout
	print("ARENA %s" % ("PASS" if _fails.is_empty() else "FAIL"))
	for f in _fails:
		print("  FAIL ", f)
	Net.leave()
	get_tree().quit(0 if _fails.is_empty() else 1)


## The guest votes for another map, and both of them end up there.
func _next_round(m: ArenaMatch, guest: bool) -> void:
	if guest:
		await get_tree().create_timer(1.0).timeout
		(Game._screen as MatchScreen)._vote("arena_port")
	await get_tree().create_timer(2.5 if guest else 4.0).timeout
	_check(m.votes_for("arena_port") == 1 and m.next_map() == "arena_port", "the guest's vote reached everybody")
	if not guest:
		(Game._screen as MatchScreen)._again()
	var wait := 40.0
	while wait > 0.0 and not (Game.in_match() and Game.mode == Game.Mode.PLAYING and Game.level.arena != m):
		await get_tree().process_frame
		wait -= get_process_delta_time()
	_check(Game.in_match() and Game.level.arena.config.map == "arena_port", "the next round is on the map that was voted for")
	# Long enough for the other side to arrive too.
	await get_tree().create_timer(6.0).timeout
	_check(Game.level.arena.humans() == 2, "and both are in it")
	if guest:
		var why := []
		Net.refused.connect(func(w: String): why.append(w))
		await get_tree().create_timer(9.0).timeout
		_check(why.size() == 1 and "removed" in why[0] and not Net.online, "being removed ends the game here, with the reason: %s" % [why])
		Net.join(Settings.args.join)
		await get_tree().create_timer(5.0).timeout
		_check(why.size() == 2 and "back" in why[1], "and coming back is refused: %s" % [why])
	else:
		await get_tree().create_timer(3.0).timeout
		var a := Game.level.arena
		for u in a.roster.keys():
			if u != a.me and not a.roster[u].bot:
				Net.remove(u)
		await get_tree().create_timer(4.0).timeout
		_check(a.humans() == 1 and a.roster.size() == a.config.fighters, "the host can remove a person, and a bot takes the place")
		await get_tree().create_timer(9.0).timeout


func _check(ok: bool, what: String) -> void:
	if not ok and what not in _fails:
		_fails.append(what)
