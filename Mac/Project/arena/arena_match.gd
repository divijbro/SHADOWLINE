class_name ArenaMatch
extends Node
## One match: who is in it, the score, spawning, damage and the clock. The host runs the rules and
## clients follow. A match against bots alone is a hosted match with nobody connected, so both use this code.

signal feed(killer: String, victim: String, gun: int, head: bool, colors: Array)

const MODES := {"teams": "Team deathmatch", "solo": "Free for all"}
const MAPS := {
	"arena_hall": {"title": "Turbine Hall", "place": "Indoors. Two decks, long corridors, short tempers"},
	"arena_yard": {"title": "Switchyard", "place": "Outdoors. Snow, steel and long sight lines"},
	"arena_lake": {"title": "Stillwater", "place": "Outdoors. A green valley, a boathouse and a lake you can wade"},
}
const SKILLS: Array[String] = ["Easy", "Normal", "Hard", "Merciless"]
const BOT_NAMES: Array[String] = ["Moss", "Tarn", "Kite", "Ember", "Flint", "Juno", "Rook", "Sable", "Birch", "Vesper", "Cinder", "Wren"]
const DEFAULT := {"map": "arena_hall", "mode": "teams", "fighters": 8, "goal": 40, "minutes": 8, "skill": 1, "time": "golden", "day": 24, "weather": "changing", "seed": 1}
const RESPAWN := 3.0
const SEND := 0.05
const FIELDS := 8

var config: Dictionary = DEFAULT.duplicate()
var roster: Dictionary = {}  # uid -> {name, team, kills, deaths, streak, bot, peer}
var units: Dictionary = {}  # uid -> ArenaPlayer or Fighter
var health: Dictionary = {}  # host only
var time_left := 480.0
var over := false
var winner := ""
var me := 0
var earned := 0  # coins this device's player made in this match
var fx: GunFx
var _next := 1
var _due: Dictionary = {}  # uid -> seconds until respawn
var _calm: Dictionary = {}  # uid -> seconds since last hurt
var _safe: Dictionary = {}  # uid -> seconds of spawn protection
var _budget: Dictionary = {}  # uid -> damage a client may still claim
var _send := 0.0
var _level: Level


## Settings from a menu or another machine, forced into range.
static func checked(c: Dictionary) -> Dictionary:
	var out := DEFAULT.duplicate()
	if str(c.get("map", "")) in MAPS:
		out.map = str(c.map)
	if str(c.get("mode", "")) in MODES:
		out.mode = str(c.mode)
	out.fighters = clampi(int(c.get("fighters", 8)), 2, Net.MAX_PLAYERS)
	out.goal = clampi(int(c.get("goal", 40)), 5, 200)
	out.minutes = clampi(int(c.get("minutes", 8)), 1, 30)
	out.skill = clampi(int(c.get("skill", 1)), 0, SKILLS.size() - 1)
	out.merge(Climate.plan(c), true)
	return out


func begin(level: Level, c: Dictionary) -> void:
	_level = level
	config = checked(c)
	time_left = config.minutes * 60.0
	fx = GunFx.new()
	level.add_child(fx)
	if Net.is_host():
		me = _enlist(Net.player_name(), 1, false, Profile.look())
		for i in config.fighters - 1:
			_add_bot()
		for id in Net.waiting:
			admit(id, Net.waiting[id][0], Net.waiting[id][1])
		Net.waiting.clear()
		_sync_units()
		for uid in roster:
			_spawn(uid)
	else:
		level.player.stand_by()
		Net.ready_up.rpc_id(1, Net.player_name(), Profile.look())


## Seconds since the match began, by the host's clock. The sky and the weather follow it.
func elapsed() -> float:
	return maxf(config.minutes * 60.0 - time_left, 0.0)


func teams() -> bool:
	return config.mode == "teams"


func humans() -> int:
	return roster.values().filter(func(r): return not r.bot).size()


func uid_of(peer: int) -> int:
	for uid in roster:
		if not roster[uid].bot and roster[uid].peer == peer:
			return uid
	return 0


func enemies(a: int, b: int) -> bool:
	if a == b or not roster.has(a) or not roster.has(b):
		return false
	return not teams() or roster[a].team != roster[b].team


func color_of(uid: int) -> Color:
	if uid == me:
		return FighterBody.BLUE
	return FighterBody.RED if enemies(me, uid) else FighterBody.BLUE


func team_score(t: int) -> int:
	var n := 0
	for r in roster.values():
		if r.team == t:
			n += r.kills
	return n


## Fighters from best to worst.
func ranking() -> Array:
	var ids := roster.keys()
	ids.sort_custom(func(a, b):
		if roster[a].kills != roster[b].kills:
			return roster[a].kills > roster[b].kills
		return roster[a].deaths < roster[b].deaths if roster[a].deaths != roster[b].deaths else a < b)
	return ids


# --- roster, host side ---------------------------------------------------------------------

func _enlist(who: String, peer: int, bot: bool, look := [0, 0]) -> int:
	var uid := _next
	_next += 1
	var count := [0, 0]
	for r in roster.values():
		count[r.team] += 1
	roster[uid] = {"name": who, "team": 0 if count[0] <= count[1] else 1, "kills": 0, "deaths": 0, "streak": 0, "bot": bot, "peer": peer, "look": Wardrobe.checked(look)}
	return uid


func _add_bot() -> void:
	var taken := roster.values().map(func(r): return r.name)
	for n in BOT_NAMES:
		if n not in taken:
			# Most bots wear plain kit, so bought things stay special.
			_enlist(n, 0, true, [randi_range(0, 4) if randf() < 0.6 else 0, randi_range(0, 3) if randf() < 0.4 else 0])
			return


## A person joined: they take a bot's place, on the team that needs them.
func admit(peer: int, who: String, look := [0, 0]) -> void:
	if uid_of(peer) or roster.size() >= Net.MAX_PLAYERS and roster.values().all(func(r): return not r.bot):
		return
	var bots := roster.keys().filter(func(u): return roster[u].bot)
	if bots and roster.size() >= config.fighters:
		var count := [0, 0]
		for r in roster.values():
			count[r.team] += 0 if r.bot else 1
		var thin := 0 if count[0] < count[1] else 1
		bots.sort_custom(func(a, b): return int(roster[a].team == thin) > int(roster[b].team == thin))
		_drop(bots[0])
	var uid := _enlist(who, peer, false, look)
	_share()
	Net.event.rpc_id(peer, "welcome", {"uid": uid, "config": config, "time": time_left})
	for u in units:
		if u != uid and not units[u].dead:
			Net.event.rpc_id(peer, "spawn", {"uid": u, "at": units[u].global_position, "yaw": units[u].yaw, "gun": units[u].gun})
	_spawn(uid)


func dismiss(peer: int) -> void:
	var uid := uid_of(peer)
	if uid == 0:
		return
	_drop(uid)
	if roster.size() < config.fighters:
		_add_bot()
	_share()
	for u in roster:
		if not health.has(u) and not _due.has(u):
			_spawn(u)


func _drop(uid: int) -> void:
	roster.erase(uid)
	for d in [health, _due, _calm, _safe, _budget]:
		d.erase(uid)


func _share() -> void:
	Net.event.rpc("roster", {"roster": roster})


func _sync_units() -> void:
	for uid in units.keys():
		if not roster.has(uid):
			if units[uid] is Fighter:
				units[uid].queue_free()
			units.erase(uid)
	for uid in roster:
		if units.has(uid):
			continue
		if uid == me:
			units[uid] = _level.player
			_level.player.arena = self
			_level.player.uid = uid
		elif me:
			var f := Fighter.new()
			f.arena = self
			f.uid = uid
			f.driven = Net.is_host() and roster[uid].bot
			f.skill = config.skill
			f.name = "Fighter_%d" % uid
			units[uid] = f
			_level.add_child(f)


# --- rules, host side ----------------------------------------------------------------------

func _spawn(uid: int) -> void:
	var at: Transform3D = _pick_spawn(uid)
	health[uid] = 100.0
	_calm[uid] = 0.0
	_safe[uid] = 1.5
	_due.erase(uid)
	Net.event.rpc("spawn", {"uid": uid, "at": at.origin, "yaw": at.basis.get_euler().y, "gun": -1})


## The spawn point with the most room around it, counting enemies most and leaning towards friends.
func _pick_spawn(uid: int) -> Transform3D:
	var best := Transform3D.IDENTITY
	var best_score := -INF
	for s in _level.spawns:
		var p: Vector3 = s.origin
		var near := 60.0
		var friends := 60.0
		for u in units:
			if u == uid or units[u].dead or not is_instance_valid(units[u]):
				continue
			var d: float = units[u].global_position.distance_to(p)
			if d < 1.6:
				near = -40.0
			elif enemies(uid, u):
				near = minf(near, d)
			else:
				friends = minf(friends, d)
		var score := near - friends * 0.25 + randf() * 5.0
		if score > best_score:
			best_score = score
			best = s
	return best


## Damage from a hit the host accepts.
func strike(from_uid: int, to_uid: int, amount: float, gun: int, head: bool, from: Vector3) -> void:
	if over or not health.has(to_uid) or _safe.get(to_uid, 0.0) > 0.0 or amount <= 0.0:
		return
	if from_uid != to_uid and not enemies(from_uid, to_uid):
		return
	health[to_uid] -= amount
	_calm[to_uid] = 0.0
	Net.event.rpc("hurt", {"uid": to_uid, "by": from_uid, "hp": maxf(health[to_uid], 0.0), "amount": amount, "from": from, "head": head})
	if health[to_uid] > 0.0:
		return
	health.erase(to_uid)
	_due[to_uid] = RESPAWN
	roster[to_uid].deaths += 1
	roster[to_uid].streak = 0
	if from_uid != to_uid and roster.has(from_uid):
		roster[from_uid].kills += 1
		roster[from_uid].streak += 1
	else:
		roster[to_uid].kills = maxi(roster[to_uid].kills - 1, 0)
	Net.event.rpc("down", {"uid": to_uid, "by": from_uid, "gun": gun, "head": head, "roster": roster})
	_check_end()


func _check_end() -> void:
	var top := maxi(team_score(0), team_score(1)) if teams() else 0
	if not teams():
		for r in roster.values():
			top = maxi(top, r.kills)
	if top >= config.goal or time_left <= 0.0:
		Net.event.rpc("over", {"roster": roster, "winner": _verdict()})


func _verdict() -> String:
	if teams():
		var a := team_score(0)
		var b := team_score(1)
		return "draw" if a == b else "team0" if a > b else "team1"
	var r := ranking()
	return "draw" if r.size() > 1 and roster[r[0]].kills == roster[r[1]].kills else "uid%d" % r[0]


func did_win() -> bool:
	return winner == "uid%d" % me or (roster.has(me) and winner == "team%d" % roster[me].team)


## Hits claimed by a client. The host checks who, whom, how much and how often before believing them.
func on_hits(peer: int, gun: int, list: Array) -> void:
	var by := uid_of(peer)
	if by == 0 or not units.has(by) or gun < 0 or gun >= Arsenal.GUNS.size() or list.size() > 12:
		return
	var g := Arsenal.gun(gun)
	for h in list:
		if not (h is Array and h.size() == 3 and h[0] is int and (h[1] is float or h[1] is int) and h[2] is bool):
			return
		var to: int = h[0]
		var amount := float(h[1])
		if not units.has(to) or not is_finite(amount) or amount <= 0.0 or amount > Arsenal.ceiling(g) + 0.5:
			continue
		if amount > _budget.get(by, 0.0) or (units[by].dead and not g.get("projectile", false)):
			continue
		_budget[by] -= amount
		strike(by, to, amount, gun, h[2], units[by].global_position)


func on_state(peer: int, s: PackedFloat32Array) -> void:
	var uid := uid_of(peer)
	if uid == 0 or s.size() != FIELDS - 1 or not units.has(uid):
		return
	for v in s:
		if not is_finite(v):
			return
	if units[uid] is Fighter:
		units[uid].follow(Vector3(s[0], s[1], s[2]), s[3], s[4], int(s[5]), int(s[6]))


# --- both sides ----------------------------------------------------------------------------

func on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"welcome":
			me = d.uid
			time_left = d.time
			if _level.living:
				_level.living.follow(elapsed())
			_sync_units()
		"roster":
			roster = d.roster
			_sync_units()
		"spawn":
			if units.has(d.uid):
				units[d.uid].rise(d.at, d.yaw, d.gun)
		"hurt":
			if units.has(d.uid):
				units[d.uid].take(d.hp, d.amount, d.from)
			if d.by == me and d.uid != me and _level.player:
				_level.player.landed(d.head, d.hp <= 0.0)
		"down":
			roster = d.roster
			if units.has(d.uid):
				units[d.uid].drop()
			var self_made: bool = d.by == d.uid or not roster.has(d.by)
			feed.emit("" if self_made else roster[d.by].name, roster[d.uid].name if roster.has(d.uid) else "", d.gun, d.head, [color_of(d.by), color_of(d.uid)])
			if d.by == me and d.uid != me:
				var pay := Wardrobe.reward(d.head, roster[me].streak)
				_earn(pay)
				Events.notice.emit("%s %s     +%d coins" % ["Headshot on" if d.head else "You took down", roster[d.uid].name, pay])
			elif d.uid == me and not self_made:
				Events.notice.emit("%s got you with the %s" % [roster[d.by].name, Arsenal.gun(d.gun).name])
		"chat":
			if roster.has(d.uid):
				Net.chatted.emit(str(roster[d.uid].name), Net.clean_text(str(d.text)), color_of(d.uid))
		"over":
			roster = d.roster
			winner = d.winner
			over = true
			_earn(Wardrobe.PAY.finish + (Wardrobe.PAY.win if did_win() else 0))
			for u in units.values():
				u.stand_by()
			Game.match_over()


func _earn(n: int) -> void:
	earned += n
	Profile.earn(n)


func on_snap(s: PackedFloat32Array) -> void:
	if s.is_empty() or (s.size() - 1) % (FIELDS + 1) != 0:
		return
	time_left = s[0]
	if _level.living:
		_level.living.follow(elapsed())
	for i in range(1, s.size(), FIELDS + 1):
		var uid := int(s[i])
		if not units.has(uid):
			continue
		var u: Node3D = units[uid]
		if uid == me:
			if not u.dead:
				u.health = s[i + 8]
		else:
			u.follow(Vector3(s[i + 1], s[i + 2], s[i + 3]), s[i + 4], s[i + 5], int(s[i + 6]), int(s[i + 7]))


static func pack(u: Node3D) -> PackedFloat32Array:
	var p := u.global_position
	var flags := (1 if u.crouched else 0) | (2 if not u.grounded() else 0) | (4 if u.dead else 0)
	return PackedFloat32Array([p.x, p.y, p.z, u.yaw, u.pitch, flags, u.gun])


## Called by whoever pulled the trigger, for their own shots.
func fired(uid: int, gun: int, from: Vector3, ends: PackedVector3Array, claims: Array) -> void:
	show_shot(uid, gun, from, ends)
	if Net.online:
		if Net.is_host():
			Net.shot.rpc(uid, gun, from, ends)
		else:
			Net.shot.rpc_id(1, uid, gun, from, ends)
	claim(uid, gun, claims)


func claim(uid: int, gun: int, claims: Array) -> void:
	if claims.is_empty():
		return
	if Net.is_host():
		for c in claims:
			strike(uid, c[0], c[1], gun, c[2], units[uid].global_position if units.has(uid) else Vector3.ZERO)
	else:
		Net.hits.rpc_id(1, gun, claims)


func show_shot(uid: int, gun: int, from: Vector3, ends: PackedVector3Array) -> void:
	if not units.has(uid) or not fx:
		return
	var g := Arsenal.gun(gun)
	var u: Node3D = units[uid]
	var start: Vector3 = u.muzzle()
	if g.get("projectile", false):
		if ends:
			Rocket.launch(self, uid, gun, from, (ends[0] - from).normalized(), start)
	else:
		fx.shots(start, ends, g)
		if _level.living:
			for e in ends:
				if start.y > _level.water_y and e.y < _level.water_y:
					_level.living.ring(start.lerp(e, (start.y - _level.water_y) / (start.y - e.y)), 0.9)
	if uid != me:
		u.body.shot()
		Audio.play_at(g.sound, start, -3.0 if not g.get("beam", false) else -9.0, randf_range(0.96, 1.04))


func _physics_process(delta: float) -> void:
	if over or _level == null:
		return
	if Net.is_host():
		time_left -= delta
		if _level.living:
			_level.living.target = elapsed()
		if time_left <= 0.0:
			_check_end()
			return
		for uid in _due.keys():
			_due[uid] -= delta
			if _due[uid] <= 0.0:
				_spawn(uid)
		for uid in health:
			_safe[uid] = maxf(_safe.get(uid, 0.0) - delta, 0.0)
			_calm[uid] = _calm.get(uid, 0.0) + delta
			if _calm[uid] > 5.0 and health[uid] < 100.0:
				health[uid] = minf(health[uid] + 22.0 * delta, 100.0)
				units[uid].health = health[uid]
			# Enough for any gun's honest output plus a burst of delayed packets, and no more.
			_budget[uid] = minf(_budget.get(uid, 500.0) + 330.0 * delta, 500.0)
	if not Net.online:
		return
	_send -= delta
	if _send > 0.0:
		return
	_send = SEND
	if Net.is_host():
		var s := PackedFloat32Array([time_left])
		for uid in units:
			s.append(uid)
			s.append_array(pack(units[uid]))
			s.append(health.get(uid, 0.0))
		Net.snap.rpc(s)
	elif me:
		Net.state.rpc_id(1, pack(_level.player))
