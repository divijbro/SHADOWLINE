extends Node
## Pictures of matches, guns and the new screens. Args: --tool=arena_shots --out=FOLDER --set=hall|yard|guns|ui|touch|head
## Matches run at normal speed with drawing off, then a few frames are drawn for each picture.

var _out := ""


func _ready() -> void:
	_out = Settings.args.get("out", "user://arena")
	DirAccess.make_dir_recursive_absolute(_out)
	# Needs --fixed-fps 60. Undrawn frames still advance the game clock, so loading and waiting take moments.
	RenderingServer.render_loop_enabled = false
	var set_name: String = Settings.args.get("set", "hall")
	if set_name == "ui":
		await Game.to_menu()
		await _shot("menu")
		Game.show_screen(SettingsPanel.new())
		await _idle(1.0)
		await _shot("settings")
		(Game._screen as SettingsPanel).body.get_parent().scroll_vertical = 620
		await _shot("settings_effects")
		await Game.to_menu()
		(Game._screen as MainMenu)._setup(false)
		await _shot("setup")
		if Settings.args.has("only_setup"):
			get_tree().quit()
			return
		(Game._screen as MainMenu)._join()
		await _shot("join")
		Profile.career.merge({"matches": 31, "wins": 18, "kills": 667, "heads": 142, "streak": 11}, true)
		Profile.guns = {"k7": 4, "wasp": 27, "kestrel": 86, "trident": 210, "breaker": 340}
		(Game._screen as MainMenu)._open(GunsPanel.new())
		await _shot("guns")
	elif set_name == "touch":
		# Run with --touch --platform=ipad
		await Game.start_match({"map": "arena_yard", "mode": "teams", "fighters": 8, "goal": 5})
		await _idle(1.0)
		Net.chatted.emit("Ember", "two on the roof, pushing left", FighterBody.BLUE)
		Net.say("on my way")
		await _shot("touch")
		Game.level.arena.roster[Game.level.arena.me].kills = 4
		await _idle(0.6)
		await _shot("news")
		Input.action_press("scores")
		await _shot("scores")
		Input.action_release("scores")
		Game.level.arena.roster[Game.level.arena.me].kills = 5
		for u in Game.level.arena.roster:
			Game.level.arena._count(u).merge({"best": 3 + u, "heads": u, "far": 30.0 + u * 4.0, "butts": u % 4, "helped": u % 5, "dealt": 700.0 + u * 90.0}, true)
		Game.level.arena._check_end()
		await _idle(0.6)
		await _shot("results")
	elif set_name == "flags":
		Settings.data.game.tips = false
		for map in ["arena_town", "arena_lake"]:
			await Game.start_match({"map": map, "mode": "flags", "fighters": 8, "seed": 7, "day": 0, "time": "midday", "weather": "clear"})
			var fm := Game.level.arena
			var pl := Game.level.player as ArenaPlayer
			await _idle(5.0)
			for u in fm.units.values():
				if u is Fighter:
					u.set_physics_process(false)
			var side: int = fm.roster[fm.me].team
			var base := fm.flags.homes[1 - side]
			var toward := Vector3.FORWARD.rotated(Vector3.UP, fm._open_side(Transform3D(Basis(), base)))
			pl.place(Transform3D(Basis(Vector3.UP, atan2(toward.x, toward.z)), base + toward * 5.0))
			await _idle(0.6)
			await _shot("flag_stand_" + map)
			var mate: int = fm.roster.keys().filter(func(u): return u != fm.me and not fm.enemies(fm.me, u))[0]
			fm.units[mate].global_position = base + toward.normalized() * 1.0
			fm.units[mate].body.rotation.y = pl.yaw
			fm.units[mate].yaw = pl.yaw
			await _idle(0.6)
			await _shot("flag_back_" + map)
	elif set_name == "calls":
		Settings.data.game.tips = false
		await Game.start_match({"map": "arena_town", "mode": "teams", "fighters": 8, "seed": 7, "day": 0, "time": "midday", "weather": "clear"})
		var cm := Game.level.arena
		var pl := Game.level.player as ArenaPlayer
		await _idle(5.0)
		for u in cm.units.values():
			if u is Fighter:
				u.set_physics_process(false)
		var foe: int = cm.roster.keys().filter(func(u): return cm.enemies(cm.me, u))[0]
		var pals: Array = cm.roster.keys().filter(func(u): return u != cm.me and not cm.enemies(cm.me, u))
		cm.units[foe].global_position = pl.global_position + Basis(Vector3.UP, pl.yaw) * Vector3(3.5, 0, -14)
		cm.calls.follow({"by": cm.me, "at": pl.global_position + Basis(Vector3.UP, pl.yaw) * Vector3(-3, 0, -11), "foe": 0})
		cm.calls.follow({"by": pals[0], "at": Vector3.ZERO, "foe": foe})
		cm.calls.follow({"by": pals[1], "at": pl.global_position + Basis(Vector3.UP, pl.yaw) * Vector3(4, 0, 9), "foe": 0})
		await _idle(0.5)
		await _shot("calls")
	elif set_name == "hold":
		Settings.data.game.tips = false
		await Game.start_match({"map": "arena_town", "mode": "waves", "seed": 7, "day": 0, "time": "midday", "weather": "clear"})
		await _idle(1.3)
		await _shot("hold_intro")
		await _idle(9.0)
		await _shot("hold_wave")
		var hm := Game.level.arena
		hm.hold.number = Waves.HEAVY_EVERY
		for u in hm.hold.attackers():
			if hm.health.has(u):
				hm.units[u].set_physics_process(false)
				hm.hold.heavy = u
				hm._spawn(u)
				hm.units[u].set_physics_process(false)
				var pl := hm._level.player
				hm.units[u].global_position = pl.global_position + Basis(Vector3.UP, pl.cam.global_rotation.y) * Vector3(0.9, 0, -4.5)
				for f: Node3D in hm.units.values():
					if f is Fighter and f.uid != u and not hm.attacker(f.uid):
						f.set_physics_process(false)
						f.global_position = hm.units[u].global_position + Basis(Vector3.UP, pl.cam.global_rotation.y) * Vector3(1.2, 0, 0)
						break
				hm.units[u].body.rotation.y = pl.cam.global_rotation.y + 2.8
				break
		await _idle(0.5)
		await _shot("hold_heavy")
		Game.level.arena.hold.held = 5
		Net.event.rpc("over", {"roster": Game.level.arena.roster, "winner": "team1", "awards": {}})
		await _idle(1.0)
		await _shot("hold_end")
		await Game.to_menu()
		Settings.data.game.mode = "waves"
		for q in Game._ui.find_children("*", "MainMenu", true, false) + ([Game._screen] if Game._screen is MainMenu else []):
			q._setup(false)
			break
		await _shot("hold_menu")
	elif set_name == "rounds":
		Settings.data.game.tips = false
		await Game.start_match({"map": "arena_town", "mode": "rounds", "fighters": 8, "seed": 7, "day": 0, "time": "golden", "weather": "clear", "skill": 0})
		await _idle(1.3)
		await _shot("rounds_intro")
		await _idle(6.0)
		var rm := Game.level.arena
		var other: int = rm.roster.keys().filter(func(u): return rm.enemies(rm.me, u))[0]
		rm._safe.erase(rm.me)
		rm.strike(other, rm.me, 999.0, 0, false, Vector3.ZERO)
		await _idle(1.0)
		await _shot("rounds_down")
		await _idle(3.0)
		await _shot("rounds_watch")
		for u in rm.health.keys():
			if rm.enemies(rm.me, u):
				rm.strike(rm.me, u, 999.0, 0, false, Vector3.ZERO)
		await _idle(0.6)
		await _shot("rounds_won")
	elif set_name == "star":
		Settings.data.game.tips = false
		for map: String in ["arena_town", "arena_hall", "arena_yard", "arena_lake", "arena_port"]:
			await Game.start_match({"map": map, "mode": "teams", "fighters": 8, "seed": 7, "day": 0, "time": "golden", "weather": "clear"})
			await _idle(1.0)
			var sm := Game.level.arena
			var who: int = sm.me if map == "arena_town" else sm.roster.keys()[2]
			sm.roster[who].kills = 14
			sm.roster[who].deaths = 5
			Net.event.rpc("over", {"roster": sm.roster, "winner": "team%d" % sm.roster[who].team, "awards": {who: "Sharpshooter, 6 headshots"}})
			await _idle(2.0)
			await _shot("star_" + map)
			if map == "arena_town":
				await _idle(4.0)
				await _shot("star_results")
	elif set_name == "chat":
		Settings.data.game.tips = false
		await Game.start_match({"map": "arena_town", "mode": "teams", "fighters": 8, "seed": 7, "day": 0, "time": "midday", "weather": "clear"})
		await _idle(6.0)
		Net.chatted.emit("Sam", "Need help here", FighterBody.BLUE)
		Game._chat.open()
		await _idle(0.5)
		await _shot("chat_open")
	elif set_name == "vote":
		await Game.start_match({"map": "arena_town", "mode": "teams", "fighters": 12, "seed": 7, "day": 0, "time": "midday", "weather": "clear"})
		var vm := Game.level.arena
		vm._enlist("Sam", 50, false)
		vm._enlist("Priya 07", 51, false)
		vm.delays = {vm.roster.keys()[-1]: 84, vm.roster.keys()[-2]: 23}
		Input.action_press("scores")
		await _shot("delays")
		Input.action_release("scores")
		Game.pause()
		await _idle(0.5)
		(Game._screen as PauseMenu)._people()
		await _shot("people")
		Game.resume()
		Net.event.rpc("over", {"roster": vm.roster, "winner": "team0", "awards": {}})
		await _idle(1.0)
		vm.vote(vm.me, "arena_port")
		await _shot("vote")
	elif set_name == "intro":
		for c: Array in [["arena_town", "teams"], ["arena_lake", "zones"]]:
			await Game.start_match({"map": c[0], "mode": c[1], "fighters": 8, "seed": 7, "day": 0, "time": "midday", "weather": "clear"})
			await _idle(1.3)
			await _shot("intro_" + c[1])
	elif set_name == "smoke":
		Settings.data.game.tips = false
		for c: Array in [["arena_town", "midday"], ["arena_yard", "midday"], ["arena_lake", "night"], ["arena_hall", "midday"]]:
			await Game.start_match({"map": c[0], "mode": "teams", "fighters": 6, "seed": 7, "day": 0, "time": c[1], "weather": "clear"})
			var sm := Game.level.arena
			var sp := Game.level.player as ArenaPlayer
			sm.set_physics_process(false)
			for u in sm.units.values():
				u.stand_by()
			var ahead := Basis(Vector3.UP, sp.yaw) * Vector3.FORWARD
			Game._arena_hud._intro_left = 0.0
			Smoke.spread(sm, sp.global_position + ahead * 8.0)
			sm.smokes[0].age = 0.5
			await _idle(0.02)
			await _shot("smoke_open_" + c[0])
			sm.smokes[0].age = 4.0
			await _shot("smoke_" + c[0])
			if c[0] == "arena_town":
				sm.smokes[0].global_position = sp.global_position + ahead * 1.6
				await _shot("smoke_inside")
	elif set_name == "strike":
		await Game.start_match({"map": "arena_town", "mode": "practice", "fighters": 8, "seed": 7, "day": 0, "time": "midday", "weather": "clear"})
		var p := Game.level.player as ArenaPlayer
		var bots: Array = Game.level.arena.units.values().filter(func(u): return u is Fighter)
		var bot: Fighter = bots.filter(func(u): return (u.uid >> 1) % 2)[0]
		var other: Fighter = bots.filter(func(u): return u != bot and (u.uid >> 1) % 2)[0]
		var at := Basis(Vector3.UP, p.yaw)
		p.pitch = 0.0
		bot.global_position = p.global_position + at * Vector3(0.1, 0, -1.7)
		bot.yaw = p.yaw + PI
		await _idle(1.0)
		p.strike()
		for i in 3:
			await _idle(0.07)
			await _shot("own_%d" % i)
		bot.global_position = p.global_position + at * Vector3(-0.8, 0, -3.4)
		other.global_position = p.global_position + at * Vector3(0.8, 0, -3.4)
		bot.yaw = p.yaw - PI * 0.5
		other.yaw = p.yaw + PI * 0.5
		await _idle(1.0)
		bot.body.strike()
		for i in 3:
			await _idle(0.08)
			await _shot("seen_%d" % i)
	elif set_name == "practice":
		await Game.start_match({"map": "arena_town", "mode": "practice", "fighters": 8, "seed": 7, "day": 0, "time": "midday", "weather": "clear"})
		var p := Game.level.player as ArenaPlayer
		var bot: Fighter = Game.level.arena.units.values().filter(func(u): return u is Fighter and (u.uid >> 1) % 2)[0]
		bot.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0.6, 0, -9.0)
		bot.yaw = p.yaw + PI
		await _idle(1.0)
		for i in 3:
			var to := bot.aim_point() - p.cam.global_position
			p.yaw = atan2(-to.x, -to.z)
			p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
			p.pull()
			await _idle(0.15)
		await _shot("practice")
		Game.level.arena._safe.clear()
		Game.level.arena.health[bot.uid] = 84.0
		Game.level.arena.strike(bot.uid, p.uid, 999.0, 2, true, bot.global_position)
		await _idle(0.9)
		await _shot("fallen")
	else:
		await Game.start_match({"map": "arena_yard" if set_name == "yard" else "arena_hall", "mode": "teams", "fighters": 10, "goal": 60, "minutes": 8, "skill": 1})
		if set_name == "head":
			await _head()
		elif set_name == "guns":
			await _guns()
		else:
			await _match(set_name)
	get_tree().quit()


## Aims real shots at a fighter's head and chest, standing and crouched, and pictures a headshot.
func _head() -> void:
	var p := Game.level.player as ArenaPlayer
	var m := Game.level.arena
	var foe: Fighter
	for u in m.units.values():
		if u is Fighter:
			u.stand_by()
			u.driven = false
			if m.enemies(m.me, u.uid) and foe == null:
				foe = u
	p.invulnerable = true
	p.place(Transform3D(Basis(Vector3.UP, 0.4), Vector3(13, 0.1, 25)))
	await _idle(0.3)
	foe.global_position = p.global_position + Basis(Vector3.UP, 0.4) * Vector3(0, 0, -5.0)
	foe.yaw = 0.4 + PI
	foe.set_physics_process(true)
	foe.show()
	p.select(2)
	for low in [true, false]:
		foe._crouch(low)
		await _idle(1.2)
		print("head height %.2f" % (foe.head_point().y - foe.global_position.y))
		for part in [["chest", foe.aim_point(), false], ["head", foe.head_point(), true]]:
			var from := p.cam.global_position
			var claims: Array = ArenaPlayer.trace(p, m, 2, from, PackedVector3Array([(part[1] - from).normalized()]))[1]
			print("HEAD %s %s: %s" % ["crouched" if low else "standing", part[0], "ok" if claims.size() == 1 and claims[0][2] == part[2] else "FAIL %s" % [claims]])
	var to := foe.head_point() - p.cam.global_position
	p.yaw = atan2(-to.x, -to.z)
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await _idle(0.3)
	m.roster[foe.uid].name = "Ember"
	m.on_event("down", {"uid": foe.uid, "by": m.me, "gun": 2, "head": true, "roster": m.roster})
	p.landed(true, true)
	await _idle(0.15)
	await _shot("headshot")
	foe.dead = false
	foe.health = 110.0
	p.take(82.0, 60.0, foe.global_position)
	p.landed(false, false, 48.0, foe.uid)
	await _idle(0.2)
	await _shot("health")


func _guns() -> void:
	print("match loaded ", Time.get_ticks_msec())
	var p := Game.level.player as ArenaPlayer
	for u in Game.level.arena.units.values():
		if u is Fighter:
			u.stand_by()
	p.invulnerable = true
	p.place(Transform3D(Basis(Vector3.UP, 0.4), Vector3(13, 0.1, 25)))
	if Settings.args.has("aims"):  # every gun while aiming
		Input.action_press("focus")
		for i in Arsenal.GUNS.size():
			p.select(i)
			await _idle(0.8)
			await _shot("aims_%d" % i)
		return
	for i in [] if Settings.args.has("aim") else range(Arsenal.GUNS.size()):
		p.select(i)
		await _idle(0.8)
		await _shot("gun_%d" % i)
	p.select(2)
	Input.action_press("focus")
	await _idle(0.8)
	await _shot("aim_rifle")
	p.select(7)
	await _idle(0.8)
	await _shot("aim_scope")
	Input.parse_input_event(_press("next_gun"))
	await _idle(0.8)
	await _shot("aim_scope_far")
	Input.action_release("focus")
	await _idle(0.5)
	p.select(2)
	for k in [1, 3]:
		Settings.data.game.cross_style = k
		Settings.data.game.cross_color = k
		await _idle(0.5)
		await _shot("crosshair_%d" % k)


func _press(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


## Follows the local fighter's eyes while standing where the action is, then looks at a bot up close.
func _match(name: String) -> void:
	var m := Game.level.arena
	var p := Game.level.player as ArenaPlayer
	var n := 0
	var t := 0.0
	var tries := 0
	p.invulnerable = true
	while n < 3 and t < 240.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if p.dead:
			continue
		for uid in m.units:
			var u: Node3D = m.units[uid]
			if u.dead or not m.enemies(m.me, uid):
				continue
			var from := p.cam.global_position
			var to: Vector3 = u.aim_point() - from
			var q := PhysicsRayQueryParameters3D.create(from, u.aim_point(), 1)
			if to.length() > (32.0 if name == "yard" else 13.0) or not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
			p.yaw = atan2(-to.x, -to.z) + 0.04
			p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
			tries += 1
			if tries % 25 == 24:
				p.select([2, 4, 1, 9][n])
				p._draw_time = 0.0
				await get_tree().physics_frame
				p.pull()
				await _shot("%s_%d" % [name, n])
				n += 1
			break
	var foe: Node3D = null
	for uid in m.units:
		if uid != m.me and not m.units[uid].dead and (foe == null or m.enemies(m.me, uid)):
			foe = m.units[uid]
	if foe:
		var cam := Camera3D.new()
		Game.level.add_child(cam)
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cam.global_position = foe.global_position + Basis(Vector3.UP, foe.yaw) * Vector3(1.1, 1.5, -2.3)
		cam.look_at(foe.global_position + Vector3.UP * 1.1)
		cam.fov = 50.0
		cam.make_current()
		Game._ui.visible = false
		await _shot(name + "_figure")


func _idle(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(id: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, id])
	print("shot ", id)
	RenderingServer.render_loop_enabled = false
