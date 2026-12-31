class_name ArenaMatch
extends Node
## One match: who is in it, the score, spawning, damage and the clock. The host runs the rules and
## clients follow. A match against bots alone is a hosted match with nobody connected, so both use this code.

signal voted
signal feed(killer: String, victim: String, gun: int, head: bool, colors: Array)

const MODES := {"teams": "Team deathmatch", "solo": "Free for all", "guns": "Gun game", "zones": "Zones", "flags": "Capture the flag", "rounds": "Showdown", "waves": "Hold out", "practice": "Practice range"}
const HINTS := {
	"teams": "Two teams. Every takedown is a point.",
	"solo": "Everyone for themselves. Every takedown is a point.",
	"guns": "Everyone starts with the same gun. Each takedown hands you the next, and finishing all ten wins.",
	"zones": "Two teams, three zones. Stand in one to take it. Every zone you hold scores a point each five seconds.",
	"flags": "Two teams, one flag each. Take theirs, carry it to where yours stands, and touch yours to return it when it was dropped.",
	"rounds": "Two teams, one life each. The last side standing takes the round, then everybody is back for the next.",
	"waves": "You, your friends and bots on one side, against waves of attackers that grow. If the whole squad is down at once, it is over.",
	"practice": "Bots walk about or stand still and never shoot back. Each hit shows its damage and distance. No coins are earned.",
}
## The order guns come in during a gun game: forgiving ones first, demanding ones last.
## Damage that earns an assist when someone else finishes the job. Health is 250.
const ASSIST := 80.0
const LADDER: Array[String] = ["kestrel", "wasp", "avalanche", "breaker", "trident", "pulse", "sluice", "ridgeline", "longline", "k7"]
## Which guns a match allows. An empty id allows them all.
const ARMS := {"all": ["All ten guns", ""], "rifles": ["Rifles only", "kestrel"], "snipers": ["Snipers only", "longline"], "shotguns": ["Shotguns only", "breaker"], "pistols": ["Pistols only", "k7"], "rockets": ["Rockets only", "sluice"]}
const ZONE_REACH := 5.0  # metres from the middle
const ZONE_TAKE := 4.0  # seconds for one fighter to take an empty zone
const ZONE_PAY := 5.0  # seconds of holding a zone for one point
const NOBODY := -1
## centre: the middle zone, about as far from one end as from the other.
const MAPS := {
	"arena_town": {"title": "Old Town", "place": "Outdoors. A sunlit port with a market square, stairways and houses to fight through", "centre": Vector3(0, 1.2, 8.8)},
	"arena_hall": {"title": "Turbine Hall", "place": "Indoors. Two decks, long corridors, short tempers", "centre": Vector3(24, 4, 18)},
	"arena_yard": {"title": "Switchyard", "place": "Outdoors. Snow, steel and long sight lines", "centre": Vector3(0, 0.11, -3.4)},
	"arena_lake": {"title": "Stillwater", "place": "Outdoors. A green valley, a boathouse and a lake you can wade", "centre": Vector3(0, 0.51, 18)},
	"arena_port": {"title": "Long Quay", "place": "Outdoors. A container port at close quarters, with a way over the top", "centre": Vector3(0, 0, 5.5)},
}
const SKILLS: Array[String] = ["Easy", "Normal", "Hard", "Merciless"]
const BOT_NAMES: Array[String] = ["Moss", "Tarn", "Kite", "Ember", "Flint", "Juno", "Rook", "Sable", "Birch", "Vesper", "Cinder", "Wren"]
const DEFAULT := {"map": "arena_hall", "mode": "teams", "arms": "all", "fighters": 8, "goal": 40, "waves": 8, "flags": 3, "rounds": 5, "minutes": 8, "skill": 1, "time": "golden", "day": 24, "weather": "changing", "seed": 1}
const RESPAWN := 3.0
const FLAG_RESPAWN := 6.0  # winning a fight must open the way to their flag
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
var daily_pay := 0  # what winning the match of the day added
var levels := 0  # the level reached during this match, or 0
## What this device's player did, for the final screen.
var mine := {"shots": 0, "hits": 0, "dealt": 0.0, "taken": 0.0, "heads": 0, "streak": 0, "kills": 0, "assists": 0, "doubles": 0, "far": 0, "frags": 0, "kits": 0, "kinds": {}, "slides": 0, "barrels": 0, "zones": 0, "flags": 0}
var goals: Array[Dictionary] = []
var awards := {}  # uid -> words, once the match is over
var _tally := {}  # host only: uid -> counts for the awards
var fallen := {}  # who took this device's player down last: by, gun, head, left (their health), far
var fx: GunFx
var zones: Array[Vector3] = []
var owners: Array = []  # per zone: NOBODY, 0 or 1
var grip: Array = []  # per zone: -1 is fully team 0, 1 is fully team 1
var points: Array = [0, 0]
var _held_for: Array = [0.0, 0.0]
var _tell := 0.0
var hold: Waves  # only in Hold out
var assault: Assault  # only where taking people down is what counts
var rounds: Rounds  # only in Showdown
var flags: Flags  # only in Capture the flag
var _rings: Array[ZoneRing] = []
var supplies: Array[Supply] = []
var _supply_due: Array[float] = []  # host only: seconds until each comes back
var fuel: Array[Fuel] = []
var smokes: Array[Smoke] = []
var calls := Callouts.new(self)
var heard: Dictionary = {}  # uid -> when they last fired, for the radar
var _run := 0  # takedowns in quick succession
var _run_at := -99.0
var _next := 1
var _due: Dictionary = {}  # uid -> seconds until respawn
var _calm: Dictionary = {}  # uid -> seconds since last hurt
## Host only: who hurt whom in this life, for assists. uid hurt -> {uid who did it: damage}.
var _hurt_by: Dictionary = {}
var _safe: Dictionary = {}  # uid -> seconds of spawn protection
var delays := {}  # uid -> milliseconds from their device to the host's and back
var _measure := 0.0
var votes := {}  # uid -> the map they would like next, once the match is over
var heirs: Array = []  # who takes over if the host leaves: uid, address, whether it is a computer
var _witness := Witness.new()
var _budget: Dictionary = {}  # uid -> damage a client may still claim
var _send := 0.0
var _struck := {}  # uid -> when their last close strike reached the host
var _refill := 4.0  # practice only: seconds until grenades are topped up
var _level: Level


## Settings from a menu or another machine, forced into range.
static func checked(c: Dictionary) -> Dictionary:
	var out := DEFAULT.duplicate()
	if str(c.get("map", "")) in MAPS:
		out.map = str(c.map)
	if str(c.get("mode", "")) in MODES:
		out.mode = str(c.mode)
	if str(c.get("arms", "")) in ARMS:
		out.arms = str(c.arms)
	out.fighters = clampi(int(c.get("fighters", 8)), 2, Net.MAX_PLAYERS)
	out.goal = clampi(int(c.get("goal", 40)), 5, 200)
	out.minutes = clampi(int(c.get("minutes", 8)), 1, 30)
	out.skill = clampi(int(c.get("skill", 1)), 0, SKILLS.size() - 1)
	if out.mode == "guns":
		out.goal = LADDER.size()
		out.arms = "all"
	out.waves = clampi(int(c.get("waves", 8)), 1, 20)
	out.flags = clampi(int(c.get("flags", 3)), 1, 10)
	if out.mode == "flags":
		out.goal = out.flags
	out.rounds = clampi(int(c.get("rounds", 5)), 1, 12)
	if out.mode == "rounds":
		out.goal = out.rounds
		out.minutes = 30  # each round has a clock of its own
	if out.mode == "waves":
		out.goal = out.waves
		out.fighters = Net.MAX_PLAYERS
		out.minutes = 30
	if out.mode == "practice":
		out.minutes = 30
	if int(c.get("daily", 0)) > 0:
		out.daily = int(c.daily)  # only what the winner is paid depends on it
	out.merge(Climate.plan(c), true)
	return out


## What the loading screen says about a match.
static func brief(c: Dictionary) -> String:
	if c.mode in ["guns", "practice", "waves"]:
		return HINTS[c.mode]
	if c.arms != "all":
		return "%s, first to %d. %s." % [MODES[c.mode], c.goal, ARMS[c.arms][0]]
	if c.mode in ["zones", "flags", "rounds"]:
		return "%s First to %d. All ten guns are yours from the start." % [HINTS[c.mode], c.goal]
	return "%s, first to %d. All ten guns are yours from the start: change whenever you like." % [MODES[c.mode], c.goal]


func begin(level: Level, c: Dictionary) -> void:
	_level = level
	config = checked(c)
	time_left = config.minutes * 60.0
	# Each device picks its own, so players in one match have different goals.
	goals = Challenges.pick(config.mode, config.arms, int(c.get("seed", 0)) + hash(Net.player_name()))
	fx = GunFx.new()
	level.add_child(fx)
	fx.felt.connect(func(k: float):
		if is_instance_valid(level.player):
			level.player.shake(k))
	if config.mode == "waves":
		hold = Waves.new(self)
	if config.mode in ["teams", "rounds"]:
		assault = Assault.new(self)
	if config.mode == "rounds":
		rounds = Rounds.new(self)
	if config.mode == "flags":
		flags = Flags.new(self, level)
	if config.mode == "zones":
		zones = zone_places(level.spawns, MAPS[config.map].centre)
		for i in zones.size():
			owners.append(NOBODY)
			grip.append(0.0)
			var ring := ZoneRing.new()
			ring.position = zones[i]
			level.add_child(ring)
			_rings.append(ring)
	for p in level.supplies:
		var s := Supply.new()
		s.position = p
		level.add_child(s)
		supplies.append(s)
		_supply_due.append(0.0)
	for at: Vector3 in Fuel.PLACES.get(config.map, []):
		var b := Fuel.new()
		b.index = fuel.size()
		b.position = at
		b.rotation.y = fuel.size() * 1.3
		level.add_child(b)
		fuel.append(b)
	var past := Net.after
	Net.after = {}
	if past:
		mine = past.mine
		earned = past.earned
		levels = past.levels
		goals = past.goals
		if hold:
			hold.recall(past.held)
	if Net.is_host():
		if past:
			_carry_on(past)
		else:
			me = _enlist(Net.player_name(), 1, false, Profile.look())
			for i in config.fighters - 1:
				_add_bot()
		for id in Net.waiting:
			admit(id, Net.waiting[id][0], Net.waiting[id][1], Net.waiting[id][2])
		Net.waiting.clear()
		_sync_units()
		if rounds:
			rounds.number = past.get("held", 0)
			rounds.begin()
		else:
			for uid in roster:
				if not attacker(uid):
					_spawn(uid)
	else:
		level.player.stand_by()
		Net.ready_up.rpc_id(1, past.get("name", Net.player_name()), Profile.look(), not OS.has_feature("mobile"))
	if past:
		var words := "The host left. You are the host now" if Net.is_host() else "The host left. The match goes on"
		get_tree().create_timer(3.0).timeout.connect(func(): Events.notice.emit(words))


## Seconds since the match began, by the host's clock. The sky and the weather follow it.
func elapsed() -> float:
	return maxf(config.minutes * 60.0 - time_left, 0.0)


func teams() -> bool:
	return config.mode in ["teams", "zones", "flags", "rounds", "practice", "waves"]


## Seconds until someone who went down comes back.
func respawn() -> float:
	return Waves.BACK if hold else FLAG_RESPAWN if flags else RESPAWN


## A place to try the guns: people on one side, bots that never shoot on the other, nothing to win.
func practice() -> bool:
	return config.mode == "practice"


## In Hold out, the bots that come in waves.
func attacker(uid: int) -> bool:
	return hold != null and roster.has(uid) and roster[uid].team == 1


## The big one that ends every fourth wave.
func heavy(uid: int) -> bool:
	return hold != null and uid != 0 and hold.heavy == uid


func full_health(uid: int) -> float:
	if heavy(uid):
		return Waves.heavy_health(humans())
	return Waves.health(hold.number) if attacker(uid) else Arsenal.HEALTH


## The fighters a table should list, best first.
func listed() -> Array:
	return ranking().filter(func(u): return not attacker(u))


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


## Where a fighter stands against the goal in a match without teams.
func standing(uid: int) -> int:
	return roster[uid].step if config.mode == "guns" else roster[uid].kills


## The gun this fighter has to use, or -1 when the choice is theirs.
func fixed_gun(uid: int) -> int:
	if not roster.has(uid):
		return -1
	if config.mode != "guns":
		return Arsenal.index_of(ARMS[config.arms][1]) if config.arms != "all" else -1
	return Arsenal.index_of(LADDER[clampi(roster[uid].step, 0, LADDER.size() - 1)])


## Three clear places far from each other, worked out from the spawn points so every device agrees.
static func zone_places(from: Array[Transform3D], centre := Vector3.ZERO) -> Array[Vector3]:
	var ends := [Vector3.ZERO, Vector3.ZERO]
	var far := -1.0
	for a in from:
		for b in from:
			var d := a.origin.distance_to(b.origin)
			if d > far + 0.01:
				far = d
				ends = [a.origin, b.origin]
	return [ends[0], centre, ends[1]]


## Whether smoke hides one point from another.
func hidden(from: Vector3, to: Vector3) -> bool:
	var deep := 0.0
	for s in smokes:
		deep += s.between(from, to)
	return deep > Smoke.DEEP


func in_zone(i: int, u: Node3D) -> bool:
	var d: Vector3 = u.global_position - zones[i]
	return Vector2(d.x, d.z).length() < ZONE_REACH and absf(d.y) < 2.5


func color_of_team(t: int) -> Color:
	if t == NOBODY or not roster.has(me):
		return Color(0.80, 0.83, 0.86)
	return FighterBody.BLUE if roster[me].team == t else FighterBody.RED


func team_score(t: int) -> int:
	if config.mode in ["zones", "flags", "rounds"]:
		return points[t]
	if hold:
		return hold.held if t == 0 else hold.left
	var n: int = points[t]
	for r in roster.values():
		if r.team == t:
			n += r.kills
	return n


## Fighters from best to worst.
## This device's side first, then the best of the others.
func scores() -> Array[int]:
	if not roster.has(me):
		return [0, 0]
	if teams():
		return [team_score(roster[me].team), team_score(1 - roster[me].team)]
	var best := 0
	for u in roster:
		if u != me:
			best = maxi(best, standing(u))
	return [standing(me), best]


func ranking() -> Array:
	var ids := roster.keys()
	ids.sort_custom(func(a, b):
		if standing(a) != standing(b):
			return standing(a) > standing(b)
		if roster[a].kills != roster[b].kills:
			return roster[a].kills > roster[b].kills
		return roster[a].deaths < roster[b].deaths if roster[a].deaths != roster[b].deaths else a < b)
	return ids


# --- roster, host side ---------------------------------------------------------------------

func _enlist(who: String, peer: int, bot: bool, look := [0, 0]) -> int:
	var uid := _next
	_next += 1
	# Two people may have picked the same name, and everybody has to be told apart.
	var plain := who
	var again := 2
	while roster.values().any(func(r): return str(r.name).to_lower() == who.to_lower()):
		who = "%s %d" % [plain.left(13), again]
		again += 1
	var count := [0, 0]
	for r in roster.values():
		count[r.team] += 1
	roster[uid] = {"name": who, "team": int(bot and count[0] >= Waves.SQUAD) if hold else int(bot) if practice() else 0 if count[0] <= count[1] else 1, "kills": 0, "step": 0, "deaths": 0, "streak": 0, "bot": bot, "peer": peer, "look": Wardrobe.checked(look)}
	return uid


## What a new host needs to go on with this match, and what everybody else keeps of their own.
func memory() -> Dictionary:
	return {"config": config, "time": time_left, "roster": roster.duplicate(true), "points": points.duplicate(), "owners": owners.duplicate(), "grip": grip.duplicate(),
		"held": hold.held if hold else rounds.number if rounds else 0, "me": me, "name": roster[me].name, "mine": mine, "earned": earned, "levels": levels, "goals": goals}


## The new host starts from what it remembers. Bots keep the places of the other people until they are back.
func _carry_on(past: Dictionary) -> void:
	me = past.me
	time_left = past.time
	points = past.points
	if past.owners.size() == zones.size():
		owners = past.owners
		grip = past.grip
	roster = past.roster
	for i in _rings.size():
		_rings[i].tint(color_of_team(owners[i]))
	for uid in roster:
		_next = maxi(_next, uid + 1)
		var r: Dictionary = roster[uid]
		r.streak = 0
		r.peer = int(uid == me)
		if uid != me and not r.bot:
			r.seat = r.name
			r.name = _bot_name()
			r.bot = true


func _bot_name() -> String:
	var taken := roster.values().map(func(r): return r.name)
	for n in BOT_NAMES:
		if n not in taken:
			return n
	return "Bot"


func _inherit(uid: int, from: Dictionary) -> void:
	for k in ["team", "kills", "deaths", "step"]:
		roster[uid][k] = from[k]


func _add_bot() -> void:
	# Most bots wear plain kit, so bought things stay special.
	_enlist(_bot_name(), 0, true, [randi_range(0, 4) if randf() < 0.6 else 0, randi_range(0, 3) if randf() < 0.4 else 0])


## A person joined: they take a bot's place, on the team that needs them.
func admit(peer: int, who: String, look := [0, 0], desk := false) -> void:
	if uid_of(peer) or roster.size() >= Net.MAX_PLAYERS and roster.values().all(func(r): return not r.bot):
		return
	var bots := roster.keys().filter(func(u): return roster[u].bot)
	# Somebody who was here before gets back what a bot kept for them.
	var kept := {}
	for u in bots:
		if str(roster[u].get("seat", "")).to_lower() == who.to_lower():
			kept = roster[u].duplicate()
			roster[u].kills = 0  # so that they do not count twice
			_drop(u)
			break
	if kept.is_empty() and bots and roster.size() >= config.fighters:
		var count := [0, 0]
		for r in roster.values():
			count[r.team] += 0 if r.bot else 1
		var thin := 0 if hold or count[0] < count[1] else 1
		bots.sort_custom(func(a, b): return int(roster[a].team == thin) > int(roster[b].team == thin))
		# In Hold out some places always stay with the attackers, so the match grows instead.
		if not hold or not attacker(bots[0]) or hold.attackers().size() > Waves.LEAST:
			_drop(bots[0])
	var uid := _enlist(who, peer, false, look)
	roster[uid].desk = desk
	if kept:
		_inherit(uid, kept)
	_share()
	Net.event.rpc_id(peer, "welcome", {"uid": uid, "config": config, "time": time_left})
	if hold:
		Net.event.rpc_id(peer, "wave", hold.state())
	if rounds:
		Net.event.rpc_id(peer, "round", rounds.state())
	if flags:
		Net.event.rpc_id(peer, "flags", flags.state())
	for u in units:
		if u != uid and not units[u].dead:
			Net.event.rpc_id(peer, "spawn", {"uid": u, "at": units[u].global_position, "yaw": units[u].yaw, "gun": units[u].gun})
	if rounds == null or rounds.open():
		_spawn(uid)


func dismiss(peer: int) -> void:
	var uid := uid_of(peer)
	if uid == 0:
		return
	var was: Dictionary = roster[uid]
	var seat: bool = roster.size() <= config.fighters
	if seat and not hold:
		points = points.duplicate()
		if config.mode == "teams":
			points[was.team] -= was.kills  # the bot goes on with them
	_drop(uid)
	if seat:
		_add_bot()
		if not hold:
			_inherit(_next - 1, was)
			roster[_next - 1].seat = was.name
	_share()
	for u in roster:
		if not health.has(u) and not _due.has(u) and not attacker(u) and (rounds == null or rounds.open()):
			_spawn(u)


func _drop(uid: int) -> void:
	# What somebody won for the team stays with the team.
	if config.mode == "teams" and roster[uid].kills:
		points = points.duplicate()
		points[roster[uid].team] += roster[uid].kills
	roster.erase(uid)
	for d in [health, _due, _calm, _safe, _budget, _hurt_by]:
		d.erase(uid)


func _share() -> void:
	Net.event.rpc("roster", {"roster": roster, "points": points, "heirs": Net.heirs(roster) if Net.online else []})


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
			f.skill = Waves.squad_skill(config.skill) if hold and not attacker(uid) else config.skill
			f.name = "Fighter_%d" % uid
			units[uid] = f
			_level.add_child(f)


# --- rules, host side ----------------------------------------------------------------------

func _spawn(uid: int) -> void:
	var at: Transform3D = _pick_spawn(uid)
	health[uid] = full_health(uid)
	if attacker(uid):
		units[uid].skill = Waves.skill(config.skill, hold.number)
	_hurt_by.erase(uid)
	_calm[uid] = 0.0
	_safe[uid] = 1.5
	_due.erase(uid)
	Net.event.rpc("spawn", {"uid": uid, "at": at.origin, "yaw": _open_side(at), "gun": -1})


## The way to face at a starting place: as built, unless that is into a wall. Then the most open side.
func _open_side(at: Transform3D) -> float:
	var yaw := at.basis.get_euler().y
	var space := _level.get_world_3d().direct_space_state
	var room := func(y: float) -> float:
		var least := 40.0
		for off: float in [-0.25, 0.0, 0.25]:
			var from := at.origin + Vector3.UP * 1.5
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.FORWARD.rotated(Vector3.UP, y + off) * 40.0, 1))
			if hit:
				least = minf(least, from.distance_to(hit.position))
		return least
	var best: float = room.call(yaw)
	if best > 6.0:
		return yaw
	for k in range(1, 16):
		var y := at.basis.get_euler().y + k * TAU / 16.0
		var r: float = room.call(y)
		if r > best + 0.5:
			best = r
			yaw = y
	return yaw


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
		if hold:
			# The squad stays together. Attackers come from several sides.
			score = minf(near, 30.0) + randf() * 30.0 if attacker(uid) else near - friends
		if rounds and roster.has(uid):
			score = randf() * 10.0 - rounds.end_of(roster[uid].team).distance_to(p) - (100.0 if near < 0.0 else 0.0)
		if flags and roster.has(uid):
			# On your own side, but not on top of the flag.
			var base := flags.homes[roster[uid].team]
			score = minf(near, 25.0) - base.distance_to(p) * 0.6 + randf() * 20.0 - (200.0 if base.distance_to(p) < 4.0 else 0.0)
		# Nobody starts inside a zone, which would hand it over for free.
		if zones.any(func(z): return z.distance_to(p) < ZONE_REACH + 1.0):
			score -= 200.0
		if score > best_score:
			best_score = score
			best = s
	return best


## Damage from a hit the host accepts.
func strike(from_uid: int, to_uid: int, amount: float, gun: int, head: bool, from: Vector3) -> void:
	if over or not health.has(to_uid) or _safe.get(to_uid, 0.0) > 0.0 or amount <= 0.0:
		return
	if from_uid != to_uid and not enemies(from_uid, to_uid) or rounds and rounds.resting:
		return
	if flags and flags.carrying(to_uid):
		amount *= Flags.TOUGH
	var share: Dictionary = _hurt_by.get_or_add(to_uid, {})
	share[from_uid] = share.get(from_uid, 0.0) + minf(amount, health[to_uid])
	if from_uid != to_uid:
		_count(from_uid).dealt += minf(amount, health[to_uid])
	health[to_uid] -= amount
	_calm[to_uid] = 0.0
	Net.event.rpc("hurt", {"uid": to_uid, "by": from_uid, "hp": maxf(health[to_uid], 0.0), "amount": amount, "from": from, "head": head})
	if health[to_uid] > 0.0:
		return
	health.erase(to_uid)
	if not attacker(to_uid) and rounds == null:
		_due[to_uid] = respawn()
	roster[to_uid].deaths += 1
	roster[to_uid].streak = 0
	if from_uid != to_uid and roster.has(from_uid):
		roster[from_uid].kills += 1
		roster[from_uid].streak += 1
		var did := _count(from_uid)
		did.best = maxi(did.best, roster[from_uid].streak)
		did.heads += int(head)
		did.butts += int(gun == Arsenal.BUTT_ID)
		if units.has(from_uid) and units.has(to_uid) and gun >= 0 and gun < Arsenal.GUNS.size():
			did.far = maxf(did.far, units[from_uid].global_position.distance_to(units[to_uid].global_position))
		if config.mode == "guns" and gun == fixed_gun(from_uid):
			roster[from_uid].step += 1
	else:
		roster[to_uid].step = maxi(roster[to_uid].step - 1, 0)
		roster[to_uid].kills = maxi(roster[to_uid].kills - 1, 0)
	var helped := share.keys().filter(func(u): return u != from_uid and u != to_uid and share[u] >= ASSIST)
	for u in helped:
		_count(u).helped += 1
	Net.event.rpc("down", {"uid": to_uid, "by": from_uid, "gun": gun, "head": head, "helped": helped, "left": health.get(from_uid, 0.0), "roster": roster})
	_check_end()


func _count(uid: int) -> Dictionary:
	return _tally.get_or_add(uid, Awards.NEW.duplicate())


func _check_end() -> void:
	if hold:
		if hold.held >= config.goal or hold.up(0) == 0 or time_left <= 0.0:
			Net.event.rpc("over", {"roster": roster, "winner": "team0" if hold.held >= config.goal else "team1", "awards": Awards.give(_tally, listed())})
		return
	var top := maxi(team_score(0), team_score(1)) if teams() else 0
	if not teams():
		for uid in roster:
			top = maxi(top, standing(uid))
	if (top >= config.goal and not practice()) or time_left <= 0.0:
		Net.event.rpc("over", {"roster": roster, "winner": _verdict(), "awards": {} if practice() else Awards.give(_tally, ranking())})


func _verdict() -> String:
	if teams():
		var a := team_score(0)
		var b := team_score(1)
		return "draw" if a == b else "team0" if a > b else "team1"
	var r := ranking()
	return "draw" if r.size() > 1 and standing(r[0]) == standing(r[1]) else "uid%d" % r[0]


## The player of the match: the best of the winning side. 0 when nobody earned it.
func star() -> int:
	if practice():
		return 0
	var best := listed().filter(func(u): return units.has(u) and (hold != null or not teams() or winner == "draw" or winner == "team%d" % roster[u].team))
	return best[0] if best and roster[best[0]].kills > 0 else 0


func did_win() -> bool:
	return winner == "uid%d" % me or (roster.has(me) and winner == "team%d" % roster[me].team)


## Hits claimed by a client. The host checks who, whom, how much and how often before believing them.
func on_hits(peer: int, gun: int, list: Array) -> void:
	var by := uid_of(peer)
	if by == 0 or not units.has(by) or ((gun < 0 or gun >= Arsenal.GUNS.size()) and gun not in [Arsenal.FRAG_ID, Arsenal.BUTT_ID]) or list.size() > 24:
		return
	if gun == Arsenal.BUTT_ID:
		var now := Time.get_ticks_msec()
		if list.size() > 1 or now - int(_struck.get(by, -9999)) < 500:
			return
		_struck[by] = now
	# In a gun game only the gun in hand counts, or the one before it for shots already on their way.
	if fixed_gun(by) >= 0 and gun != Arsenal.BUTT_ID and gun != fixed_gun(by) and gun != Arsenal.index_of(LADDER[maxi(roster[by].step - 1, 0)] if config.mode == "guns" else ARMS[config.arms][1]):
		return
	var g := Arsenal.gun(gun)
	for h in list:
		if not (h is Array and h.size() == 3 and h[0] is int and (h[1] is float or h[1] is int) and h[2] is bool):
			return
		var to: int = h[0]
		var amount := float(h[1])
		if not (units.has(to) or is_fuel(to)) or not is_finite(amount) or amount <= 0.0 or amount > Arsenal.ceiling(g) + 0.5:
			continue
		if amount > _budget.get(by, 0.0) or (units[by].dead and not g.get("projectile", false)):
			continue
		# Arm's reach, with room for how far two people move while the message travels.
		if gun == Arsenal.BUTT_ID and (is_fuel(to) or units[by].global_position.distance_to(units[to].global_position) > 4.5):
			continue
		_budget[by] -= amount
		# Rockets and grenades reach round corners, and are checked where they burst.
		if not is_fuel(to) and gun != Arsenal.FRAG_ID and not g.get("projectile", false) and not _witness.clear(by, to, units):
			continue
		if is_fuel(to):
			hit_fuel(by, to, amount)
		else:
			strike(by, to, amount, gun, h[2], units[by].global_position)


func on_state(peer: int, s: PackedFloat32Array) -> void:
	var uid := uid_of(peer)
	if uid == 0 or s.size() != FIELDS or not units.has(uid):
		return
	for v in s:
		if not is_finite(v):
			return
	if units[uid] is Fighter:
		units[uid].follow(Vector3(s[0], s[1], s[2]), s[3], s[4], int(s[5]), int(s[6]), s[7])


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
			points = d.points
			heirs = d.heirs
			_sync_units()
		"spawn":
			if units.has(d.uid):
				units[d.uid].rise(d.at, d.yaw, d.gun)
		"hurt":
			if units.has(d.uid):
				units[d.uid].take(d.hp, d.amount, d.from)
			if d.uid == me:
				mine.taken += d.amount
			elif d.by == me:
				mine.dealt += d.amount
				_goals()
			if d.by == me and d.uid != me and _level.player:
				_level.player.landed(d.head, d.hp <= 0.0, d.amount, d.uid)
		"down":
			roster = d.roster
			if d.uid == me:
				fallen = {}
			if units.has(d.uid):
				units[d.uid].drop(d.gun)
			if config.mode == "guns" and units.has(d.by):
				units[d.by].rearm()
			var self_made: bool = d.by == d.uid or not roster.has(d.by)
			if calls.on(me, d.uid) and d.by != me and not enemies(me, d.by):
				_earn(0 if practice() else Callouts.PAY)
				Events.notice.emit("%s took down the enemy you pointed out     +%d coins" % [roster[d.by].name, Callouts.PAY])
			feed.emit("" if self_made else roster[d.by].name, roster[d.uid].name if roster.has(d.uid) else "", d.gun, d.head, [color_of(d.by), color_of(d.uid)])
			if d.by == me and d.uid != me:
				_streak()
				mine.heads += int(d.head)
				mine.streak = maxi(mine.streak, roster[me].streak)
				mine.kills += 1
				mine.frags += int(d.gun == Arsenal.FRAG_ID)
				mine.barrels += int(d.gun == Arsenal.FUEL_ID)
				if d.gun < Arsenal.GUNS.size():
					mine.kinds[d.gun] = true
				if units.has(me) and units.has(d.uid):
					mine.far += int(units[me].global_position.distance_to(units[d.uid].global_position) > 25.0)
				if _level.player:
					mine.slides += int((_level.player as ArenaPlayer).slid_lately())
				if not practice():
					Profile.career.kills += 1
					Profile.career.heads += int(d.head)
					Profile.career.streak = maxi(Profile.career.streak, roster[me].streak)
					if d.gun >= 0 and d.gun < Arsenal.GUNS.size():
						var rank := Profile.practised(Arsenal.GUNS[d.gun].id)
						if rank:
							var got: Array = Career.MASTERY[rank - 1]
							_earn(got[2])
							Events.goal.emit("%s with the %s" % [got[1], Arsenal.GUNS[d.gun].name], got[2])
				var pay := Wardrobe.reward(d.head, roster[me].streak)
				if hold:
					pay = ceili(pay * 0.4)  # there are many of them, and they are weaker
					if heavy(d.uid):
						pay += Waves.HEAVY_PAY
				_earn(pay)
				_goals()
				Events.notice.emit("%s %s" % ["Headshot on" if d.head else "You took down", roster[d.uid].name] + ("" if practice() else "     +%d coins" % pay))
			elif me in d.get("helped", []):
				mine.assists += 1
				_earn(Wardrobe.PAY.assist)
				Events.notice.emit("Assist on %s" % roster[d.uid].name + ("" if practice() else "     +%d coins" % Wardrobe.PAY.assist))
			elif d.uid == me and not self_made:
				var by: Node3D = units.get(d.by)
				fallen = {"by": d.by, "gun": d.gun, "head": d.head, "left": float(d.get("left", 0.0)), "far": by.global_position.distance_to(units[me].global_position) if by and units.has(me) else -1.0}
		"zones":
			_follow_zones(d)
		"flags":
			if flags:
				flags.follow(d)
		"round":
			if rounds:
				rounds.follow(d)
		"wave":
			if hold:
				hold.follow(d)
		"fuel":
			if d.i >= 0 and d.i < fuel.size():
				fuel[d.i].stand(d.up)
				if not d.up and fx:
					fx.blast(fuel[d.i].global_position + Vector3.UP * 0.6)
					Audio.shot_at("gun_blast", fuel[d.i].global_position, 8.0, randf_range(0.80, 0.90))
		"supply":
			if d.i >= 0 and d.i < supplies.size():
				supplies[d.i].visible = d.uid == 0
				if d.uid == me and _level.player:
					_level.player.stock_up()
					mine.kits += 1
					_goals()
				if d.uid:
					Audio.play_at("pickup", supplies[d.i].global_position, -4.0)
		"mark":
			if units.has(d.by):
				calls.follow(d)
				Audio.play("notice", -10.0, 1.5 if d.foe else 1.25)
				if d.by == me and roster.has(d.going):
					Events.notice.emit("%s is on the way" % roster[d.going].name)
		"chat":
			if roster.has(d.uid):
				Net.chatted.emit(str(roster[d.uid].name), Net.clean_text(str(d.text)), color_of(d.uid))
		"delays":
			delays = d.delays if d.get("delays") is Dictionary else {}
		"votes":
			votes = d.votes if d.get("votes") is Dictionary else {}
			voted.emit()
		"over":
			roster = d.roster
			winner = d.winner
			awards = Awards.checked(d.get("awards"), roster)
			over = true
			if not practice():
				Profile.career.matches += 1
				Profile.career.wins += int(did_win())
			_earn(Wardrobe.PAY.finish + (Wardrobe.PAY.win if did_win() else 0) + (Wardrobe.PAY.award if awards.has(me) else 0))
			if did_win() and not Net.online and config.get("daily", 0) == Daily.today():
				daily_pay = Profile.win_daily(config.daily)
				if daily_pay:
					_earn(daily_pay)
			for u in units.values():
				u.stand_by()
			Game.match_over()


## A wish for the next map, on the host. Asking for the same map again takes the wish back.
func vote(uid: int, map: String) -> void:
	if not over or not MAPS.has(map) or not roster.has(uid) or roster[uid].bot:
		return
	var now := votes.duplicate()
	if now.get(uid, "") == map:
		now.erase(uid)
	else:
		now[uid] = map
	Net.event.rpc("votes", {"votes": now})


## How many of the people still here want a map.
func votes_for(map: String) -> int:
	return votes.keys().filter(func(u): return roster.has(u) and votes[u] == map).size()


## The map most people want, or the one just played. When two are level, the one listed after it comes first.
func next_map() -> String:
	var all := MAPS.keys()
	var best: String = config.map
	var most := 0
	for i in all.size():
		var map: String = all[(all.find(config.map) + 1 + i) % all.size()]
		if votes_for(map) > most:
			most = votes_for(map)
			best = map
	return best


## Calls out takedowns that follow each other within four seconds.
func _streak() -> void:
	var now := Time.get_ticks_msec() * 0.001
	_run = _run + 1 if now - _run_at < 4.0 else 1
	_run_at = now
	if _run > 1:
		mine.doubles += 1
		Events.streak.emit(["Double", "Triple", "Quadruple", "Unstoppable"][mini(_run - 2, 3)])


## In a list of hits, barrels have the numbers -1, -2 and so on. Fighters are always above zero.
func is_fuel(id: int) -> bool:
	return id < 0 and -id <= fuel.size()


## Host only.
func hit_fuel(by: int, id: int, amount: float) -> void:
	if not is_fuel(id):
		return
	var b := fuel[-id - 1]
	if over or not b.full or amount <= 0.0:
		return
	b.left -= amount
	if b.left > 0.0:
		return
	b.due = Fuel.AGAIN
	Net.event.rpc("fuel", {"i": b.index, "up": false})
	var at := b.global_position + Vector3.UP * 0.6
	var space := _level.get_world_3d().direct_space_state
	for uid in health.keys():
		if not units.has(uid) or not (uid == by or enemies(by, uid)):
			continue
		var mid: Vector3 = units[uid].global_position + Vector3.UP * 0.9
		var hurt := Arsenal.blast_at(Arsenal.FUEL, maxf(at.distance_to(mid) - 0.6, 0.0))
		var wall := PhysicsRayQueryParameters3D.create(at, mid, 1)
		wall.exclude = [b.get_rid()]
		if hurt > 0.0 and space.intersect_ray(wall).is_empty():
			strike(by, uid, hurt * (0.6 if uid == by else 1.0), Arsenal.FUEL_ID, false, at)
	for other in fuel:
		if other.full and other != b and other.global_position.distance_to(b.global_position) < 5.0:
			get_tree().create_timer(0.18).timeout.connect(func(): hit_fuel(by, -other.index - 1, Fuel.STRENGTH))


## Host only: puts a new barrel where one blew up, once nobody stands there.
func _run_fuel(delta: float) -> void:
	for b in fuel:
		if b.full:
			continue
		b.due -= delta
		if b.due <= 0.0 and not units.values().any(func(u: Node3D) -> bool: return u.global_position.distance_to(b.global_position) < 1.5):
			Net.event.rpc("fuel", {"i": b.index, "up": true})


## Host only: hands out medical kits to anyone hurt who walks over one.
func _run_supplies(delta: float) -> void:
	for i in supplies.size():
		if _supply_due[i] > 0.0:
			_supply_due[i] -= delta
			if _supply_due[i] <= 0.0:
				Net.event.rpc("supply", {"i": i, "uid": 0})
			continue
		for uid in health:
			if units.has(uid) and health[uid] < full_health(uid) * 0.96 and supplies[i].near(units[uid]):
				health[uid] = minf(health[uid] + Supply.HEAL, full_health(uid))
				units[uid].health = health[uid]
				_supply_due[i] = Supply.AGAIN
				Net.event.rpc("supply", {"i": i, "uid": uid})
				break


## The closest medical kit still there, or Vector3.INF.
func near_supply(p: Vector3, within := 40.0) -> Vector3:
	var best := Vector3.INF
	for s in supplies:
		if s.visible and s.global_position.distance_to(p) < within:
			within = s.global_position.distance_to(p)
			best = s.global_position
	return best


## The state of the zones as the host sees it.
func _follow_zones(d: Dictionary) -> void:
	if d.owners.size() != zones.size():
		return
	var side: int = roster[me].team if roster.has(me) else NOBODY
	for i in zones.size():
		if d.owners[i] != owners[i] and side != NOBODY:
			var letter := char(65 + i)
			if d.owners[i] == side:
				var helped: bool = units.has(me) and not units[me].dead and in_zone(i, units[me])
				if helped:
					_earn(Wardrobe.PAY.zone)
					mine.zones += 1
					_goals()
				Events.notice.emit("Zone %s is yours%s" % [letter, "     +%d coins" % Wardrobe.PAY.zone if helped else ""])
				Audio.play("checkpoint", -8.0)
			elif owners[i] == side:
				Events.notice.emit("You lost zone %s" % letter)
	owners = d.owners
	grip = d.grip
	points = d.points
	for i in _rings.size():
		_rings[i].tint(color_of_team(owners[i]))


## Host only: who is standing where, who that gives each zone to, and what holding them is worth.
func _run_zones(delta: float) -> void:
	var was := owners.duplicate()
	var now := owners.duplicate()
	var hold := grip.duplicate()
	for i in zones.size():
		var count := [0, 0]
		for uid in units:
			if roster.has(uid) and not units[uid].dead and in_zone(i, units[uid]):
				count[roster[uid].team] += 1
		var full := 0.0 if now[i] == NOBODY else -1.0 if now[i] == 0 else 1.0
		if count[0] == 0 and count[1] == 0:
			hold[i] = move_toward(hold[i], full, delta / ZONE_TAKE * 0.5)
		elif count[0] == 0 or count[1] == 0:
			var t := 0 if count[0] else 1
			var to := -1.0 if t == 0 else 1.0
			hold[i] = move_toward(hold[i], to, delta / ZONE_TAKE * (1.0 + 0.5 * (mini(count[t], 3) - 1)))
			if hold[i] == to:
				now[i] = t
			elif now[i] == 1 - t and hold[i] * to >= 0.0:
				now[i] = NOBODY
	var sum := points.duplicate()
	for t in 2:
		_held_for[t] += delta * now.count(t)
		while _held_for[t] >= ZONE_PAY:
			_held_for[t] -= ZONE_PAY
			sum[t] += 1
	var scored: bool = sum != points
	_tell -= delta
	grip = hold
	if now != was or scored or _tell <= 0.0:
		_tell = 0.25
		Net.event.rpc("zones", {"owners": now, "grip": hold, "points": sum})
	if scored:
		_check_end()


func _goals() -> void:
	if over:
		return
	for c in Challenges.reached(goals, mine):
		_earn(c.pay)
		Events.goal.emit(Challenges.text(c), c.pay)


func _earn(n: int) -> void:
	if practice():
		return
	earned += n
	var got := Profile.play(n)
	if got:
		levels = got
		earned += Career.bonus(got)
		Events.streak.emit("Level %d" % got)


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
			u.follow(Vector3(s[i + 1], s[i + 2], s[i + 3]), s[i + 4], s[i + 5], int(s[i + 6]), int(s[i + 7]), elapsed())


static func pack(u: Node3D) -> PackedFloat32Array:
	var p := u.global_position
	var flags := (1 if u.crouched else 0) | (2 if not u.grounded() else 0) | (4 if u.dead else 0)
	return PackedFloat32Array([p.x, p.y, p.z, u.yaw, u.pitch, flags, u.gun])


## Called by whoever pulled the trigger, for their own shots.
func fired(uid: int, gun: int, from: Vector3, ends: PackedVector3Array, claims: Array) -> void:
	if uid == me and gun not in [Arsenal.FRAG_ID, Arsenal.BUTT_ID, Arsenal.SMOKE_ID] and not Arsenal.gun(gun).get("projectile", false):
		mine.shots += 1
		mine.hits += int(not claims.is_empty())
	show_shot(uid, gun, from, ends)
	if Net.online:
		if Net.is_host():
			Net.shot.rpc(uid, gun, from, ends)
		else:
			Net.shot.rpc_id(1, uid, gun, from, ends)
	claim(uid, gun, claims)


## Points out whatever the player is looking at.
func mark(p: ArenaPlayer) -> void:
	var what := calls.pick(p) if teams() and not over else []
	if what.is_empty():
		return
	if Net.is_host():
		calls.make(p.uid, what[0], what[1], Time.get_ticks_msec() * 0.001)
	else:
		Net.mark.rpc_id(1, what[0], what[1])


## Asks the team to come to where this player stands.
func call_over() -> void:
	var p := _level.player as ArenaPlayer
	if over or not teams() or p == null or p.dead:
		return
	if Net.is_host():
		calls.make(p.uid, p.global_position, 0, Time.get_ticks_msec() * 0.001)
	else:
		Net.mark.rpc_id(1, p.global_position, 0)


func claim(uid: int, gun: int, claims: Array) -> void:
	if claims.is_empty():
		return
	if Net.is_host():
		for c in claims:
			if is_fuel(c[0]):
				hit_fuel(uid, c[0], c[1])
				continue
			strike(uid, c[0], c[1], gun, c[2], units[uid].global_position if units.has(uid) else Vector3.ZERO)
	else:
		Net.hits.rpc_id(1, gun, claims)


func show_shot(uid: int, gun: int, from: Vector3, ends: PackedVector3Array) -> void:
	if not units.has(uid) or not fx:
		return
	var g := Arsenal.gun(gun)
	var u: Node3D = units[uid]
	if gun == Arsenal.BUTT_ID:
		# Quiet: nobody hears it from afar and it does not show on the radar.
		if uid != me:
			u.body.strike()
			Audio.play_at("jump", u.global_position + Vector3.UP, -4.0, randf_range(1.2, 1.3))
		return
	var start: Vector3 = u.muzzle()
	heard[uid] = Time.get_ticks_msec() * 0.001
	if Net.is_host():
		for other in units:
			if units[other] is Fighter and enemies(uid, other):
				units[other].hear(from)
	if g.has("fuse"):
		if ends:
			Grenade.throw(self, uid, from, ends[0] - from, gun)
	elif g.get("projectile", false):
		if ends:
			Rocket.launch(self, uid, gun, from, (ends[0] - from).normalized(), start)
	else:
		fx.shots(start, ends, g)
		if _level.living:
			for e in ends:
				if start.y > _level.water_y and e.y < _level.water_y:
					_level.living.ring(start.lerp(e, (start.y - _level.water_y) / (start.y - e.y)), 0.9)
	if uid != me:
		if not g.has("fuse"):
			u.body.shot()
		Audio.shot_at(g.sound, start, -3.0 if not g.get("beam", false) else -9.0, randf_range(0.96, 1.04))


func _physics_process(delta: float) -> void:
	if over or _level == null:
		return
	calls.run(delta)
	if practice() and _level.player:
		_refill -= delta
		if _refill <= 0.0:
			_refill = 4.0
			(_level.player as ArenaPlayer).grenades = int(Arsenal.FRAG.mag)
			(_level.player as ArenaPlayer).smokes = int(Arsenal.SMOKE.mag)
	if Net.is_host():
		time_left -= delta
		if _level.living:
			_level.living.target = elapsed()
		if time_left <= 0.0:
			_check_end()
			return
		if hold:
			hold.run(delta)
			if over:
				return
		if rounds:
			rounds.run(delta)
			if over:
				return
		if assault:
			assault.run(delta)
		_run_supplies(delta)
		_run_fuel(delta)
		if flags:
			flags.run(delta)
			if over:
				return
		if zones:
			_run_zones(delta)
			if over:
				return
		for uid in _due.keys():
			_due[uid] -= delta
			if _due[uid] <= 0.0:
				_spawn(uid)
		_witness.watch(units, delta)
		for uid in health:
			_safe[uid] = maxf(_safe.get(uid, 0.0) - delta, 0.0)
			_calm[uid] = _calm.get(uid, 0.0) + delta
			if _calm[uid] > 5.0 and health[uid] < full_health(uid):
				health[uid] = minf(health[uid] + 45.0 * delta, full_health(uid))
				units[uid].health = health[uid]
			# Enough for any gun's honest output plus a burst of delayed packets, and no more.
			_budget[uid] = minf(_budget.get(uid, 500.0) + 330.0 * delta, 500.0)
	elif rounds:
		rounds.left = maxf(rounds.left - delta, 0.0)
	elif hold and hold.rest > 0.0:
		hold.rest = maxf(hold.rest - delta, 0.01)  # until the host says that the wave has begun
	if not Net.online:
		return
	_send -= delta
	if _send > 0.0:
		return
	_send = SEND
	if Net.is_host():
		_measure -= SEND
		if _measure <= 0.0:
			_measure = 3.0
			var now := {}
			for uid in roster:
				if not roster[uid].bot and roster[uid].peer > 1:
					now[uid] = Net.delay_of(roster[uid].peer)
			if now:
				Net.event.rpc("delays", {"delays": now})
		var s := PackedFloat32Array([time_left])
		for uid in units:
			s.append(uid)
			s.append_array(pack(units[uid]))
			s.append(health.get(uid, 0.0))
		Net.snap.rpc(s)
	elif me:
		var s := pack(_level.player)
		s.append(_level.player.clock)
		Net.state.rpc_id(1, s)
