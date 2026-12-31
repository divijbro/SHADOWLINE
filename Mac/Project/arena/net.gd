extends Node
## Connects players on any mix of Mac, iPad, Windows and Android. The host's copy of the game is the
## referee; everyone else sends where they are and what they hit. Every message is plain engine data, the
## same on every platform, so there is nothing to convert between them.
##
## Works by address on one network, or across the internet if the host opens the port. There is no
## matchmaking server.

signal changed
signal refused(why: String)

const PORT := 47810
const FIND_PORT := 47811
const MAX_PLAYERS := 12
const HEADER := "SHADOWLINE"
const SPEECH := 4  # goes up whenever the messages change, so that builds which cannot understand each other say so

var online := false
var config: Dictionary = {}
var waiting: Dictionary = {}  # peer -> [name, look], for players whose level loaded before the host's did
signal chatted(who: String, text: String, tone: Color)
const CHAT_LENGTH := 120
var _talk: Dictionary = {}
var barred := {}  # addresses the host has removed, until the host opens another game
## What this device remembers of a match whose host has gone, until the match goes on. While "line" has names in
## it, this device is still working out who the next host is.
var after := {}
const TURN := 12.0  # seconds that each possible host gets to answer
const TRY := 3.0  # seconds before another attempt
var _again := 0.0
var _through := ""  # the address this device joined
var found: Dictionary = {}  # address -> {name, map, players, seen}
var _call: PacketPeerUDP
var _ear: PacketPeerUDP
var _wait := 0.0
var _joining := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(func(): hello.rpc_id(1, player_name(), speech()))
	multiplayer.connection_failed.connect(func(): _lost("Could not reach that game."))
	multiplayer.server_disconnected.connect(_host_gone)
	multiplayer.peer_connected.connect(func(id: int):
		if online and multiplayer.is_server() and barred.has(_address_of(id)):
			_send_off(id, "The host does not want you back in this game."))
	multiplayer.peer_disconnected.connect(func(id: int):
		waiting.erase(id)
		if is_host() and arena():
			arena().dismiss(id))


static func version() -> String:
	return ProjectSettings.get_setting("application/config/version")


static func speech() -> String:
	return "%s-%d" % [version(), SPEECH]


func player_name() -> String:
	return clean_name(str(Settings.data.game.name))


## Sends a chat message to everyone in the match, or shows it here when nobody else is connected.
func say(raw: String) -> void:
	var text := clean_text(raw)
	if text == "" or arena() == null:
		return
	if is_host():
		_relay(arena().me, text)
	else:
		chat.rpc_id(1, text)


@rpc("any_peer", "call_remote", "reliable", 3)
func chat(raw: String) -> void:
	if not multiplayer.is_server() or arena() == null:
		return
	var uid := arena().uid_of(multiplayer.get_remote_sender_id())
	var text := clean_text(raw)
	if uid <= 0 or text == "" or not may_talk(uid, Time.get_ticks_msec() / 1000.0):
		return
	_relay(uid, text)


func _relay(uid: int, text: String) -> void:
	event.rpc("chat", {"uid": uid, "text": text})


## Five messages in ten seconds is a conversation. More is a flood, and the host drops it.
func may_talk(uid: int, now: float) -> bool:
	var list: Array = _talk.get(uid, []).filter(func(t: float): return now - t < 10.0)
	_talk[uid] = list
	if list.size() >= 5:
		return false
	list.append(now)
	return true


static func clean_text(raw: String) -> String:
	var out := ""
	for c in raw.left(CHAT_LENGTH * 2):
		var u := c.unicode_at(0)
		# Drops control characters and the marks that reverse or hide text.
		if u >= 32 and u != 127 and not (u >= 0x80 and u < 0xA0) and not (u >= 0x200B and u <= 0x200F and u != 0x200D) and not (u >= 0x202A and u <= 0x202E) and not (u >= 0x2066 and u <= 0x2069) and u != 0xFEFF:
			out += c
	return out.strip_edges().left(CHAT_LENGTH)


## Names come from other machines, so they are cut to printable characters and a sane length.
static func clean_name(raw: String) -> String:
	var out := ""
	for c in raw.strip_edges().left(64):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	out = out.strip_edges().left(16)
	return out if out else "Player"


func is_host() -> bool:
	return not online or multiplayer.is_server()


func arena() -> ArenaMatch:
	return Game.level.arena if is_instance_valid(Game.level) else null


func host() -> Error:
	leave()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(PORT, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	online = true
	barred.clear()
	_call = PacketPeerUDP.new()
	_call.set_broadcast_enabled(true)
	_call.set_dest_address("255.255.255.255", FIND_PORT)
	return OK


## An address may end in a port, as in play.example.com:5000, for hosts behind a tunnel or a router with its own number.
static func split_address(raw: String) -> Array:
	var a := raw.strip_edges()
	var cut := a.rfind(":")
	# More than one colon is an IPv6 address, which carries a port only behind square brackets.
	if cut > 0 and (a.count(":") == 1 or a[cut - 1] == "]"):
		var port := a.substr(cut + 1)
		if port.is_valid_int() and int(port) > 0 and int(port) < 65536:
			return [a.left(cut).lstrip("[").rstrip("]"), int(port)]
	return [a.lstrip("[").rstrip("]"), PORT]


func join(address: String) -> Error:
	leave()
	var p := ENetMultiplayerPeer.new()
	var place := split_address(address)
	_through = place[0]
	var err := p.create_client(place[0], place[1])
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	online = true
	_joining = TRY if after else 8.0
	return OK


func leave() -> void:
	online = false
	_joining = 0.0
	_again = 0.0
	waiting.clear()
	_call = null
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _address_of(id: int) -> String:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var who := p.get_peer(id) if p else null
	return who.get_remote_address() if who else ""


## Milliseconds to somebody's device and back, on the host.
func delay_of(id: int) -> int:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var who := p.get_peer(id) if p else null
	return roundi(who.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if who else 0


## The host removes somebody. They hear why, and cannot come back from the same address while this game is open.
func remove(uid: int) -> void:
	if not is_host() or arena() == null or not arena().roster.has(uid):
		return
	var id: int = arena().roster[uid].peer
	if arena().roster[uid].bot or uid == arena().me or id <= 1:
		return
	barred[_address_of(id)] = true
	_send_off(id, "The host removed you from the game.")


## Says why first, and closes the line once that has had time to arrive.
func _send_off(id: int, why: String) -> void:
	refuse.rpc_id(id, why)
	await get_tree().create_timer(0.6).timeout
	if online and multiplayer.is_server() and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)


# --- when the host leaves ------------------------------------------------------------------

## Only addresses on a home network are passed on. Nobody could reach the others from outside, and they are private.
static func near(address_: String) -> bool:
	return address_ == "127.0.0.1" or address_.begins_with("192.168.") or address_.begins_with("10.") or (address_.begins_with("172.") and int(address_.get_slice(".", 1)) in range(16, 32))


## Host only: who could take over, in order. Phones and tablets come last, because they stop when they are put away.
func heirs(roster: Dictionary) -> Array:
	var out := []
	for uid in roster:
		var r: Dictionary = roster[uid]
		if not r.bot and r.peer > 1 and near(_address_of(r.peer)):
			out.append([uid, _address_of(r.peer), r.get("desk", false)])
	# A second copy on the host's own device is the very last, since most others could not reach it.
	var rank := func(h: Array) -> int: return h[0] + (0 if h[2] else 1000000) + (10000000 if h[1] == "127.0.0.1" else 0)
	out.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	return out.slice(0, 3)


## The part of that list this device can use: nothing if it came from outside, where it could reach nobody.
static func usable(list: Array, me: int, through: String) -> Array:
	var same := through in ["127.0.0.1", "localhost"]
	var out := list.filter(func(h): return h[1] != "127.0.0.1" or same)
	return out if same or near(through) or out.any(func(h): return h[0] == me) else []


func _host_gone() -> void:
	var m := arena()
	var line := usable(m.heirs, m.me, _through) if m and not m.over and m.me and not Game.busy() else []
	if line.is_empty():
		_lost("The host left the game.")
		return
	after = m.memory()
	after.line = line
	leave()
	# This copy of the match is finished. The next one starts from what it remembers.
	m.over = true
	_next_heir()


func _next_heir() -> void:
	var heir: Array = after.line[0]
	after.until = Time.get_ticks_msec() + TURN * 1000.0
	if heir[0] != after.me:
		Game.look_for_host(after.roster[heir[0]].name)
		_again = 1.0
		return
	after.line = []
	config = after.config
	if host() != OK:
		_lost("The host left the game.")
		return
	Game.start_match(config)


func _lost(why: String) -> void:
	if after.get("line", []):
		leave()
		if Time.get_ticks_msec() < after.until:
			_again = 0.5
			return
		after.line.pop_front()
		if after.line:
			_next_heir()
			return
		why = "The host left the game."
	after = {}
	var was := Game.mode
	leave()
	refused.emit(why)
	if was not in [Game.Mode.MENU, Game.Mode.BOOT]:
		Game.message = why
		Game.to_menu()


## This device's address on the local network, to read out to friends.
static func address() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10."):
			return a
		if a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32):
			best = a
	return best


# --- finding games -------------------------------------------------------------------------

func listen(on: bool) -> void:
	found.clear()
	_ear = null
	if on:
		var e := PacketPeerUDP.new()
		if e.bind(FIND_PORT) == OK:
			_ear = e


func _process(delta: float) -> void:
	if _again > 0.0:
		_again -= delta
		if _again <= 0.0 and after.get("line", []) and join(after.line[0][1]) != OK:
			_lost("")
	if _joining > 0.0:
		_joining -= delta
		if _joining <= 0.0:
			_lost("No answer from that game.")
	if _call and arena():
		_wait -= delta
		if _wait <= 0.0:
			_wait = 1.0
			_call.put_packet(JSON.stringify([HEADER, version(), player_name(), config.map, arena().humans()]).to_utf8_buffer())
	if _ear:
		var before := found.size()
		while _ear.get_available_packet_count() > 0:
			var text := _ear.get_packet().get_string_from_utf8()
			var d: Variant = JSON.parse_string(text) if text.length() < 400 else null
			if d is Array and d.size() == 5 and str(d[0]) == HEADER:
				found[_ear.get_packet_ip()] = {"version": str(d[1]).left(12), "name": clean_name(str(d[2])), "map": str(d[3]).left(24), "players": int(d[4]), "seen": Time.get_ticks_msec()}
		for a in found.keys():
			if Time.get_ticks_msec() - found[a].seen > 4000:
				found.erase(a)
		if found.size() != before:
			changed.emit()


# --- joining -------------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func hello(who: String, their_version: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if barred.has(_address_of(id)):
		return
	if their_version != speech():
		refuse.rpc_id(id, "The host has another build of the game (%s). Put the same one on both devices." % speech())
		return
	print("player joining: ", clean_name(who))
	begin.rpc_id(id, config)


@rpc("authority", "call_remote", "reliable")
func refuse(why: String) -> void:
	_lost(why.left(120))


@rpc("authority", "call_remote", "reliable")
func begin(c: Dictionary) -> void:
	_joining = 0.0
	if after:
		after.line = []
	config = ArenaMatch.checked(c)
	# A new round can be called while the last one is still loading.
	while Game.busy():
		await get_tree().process_frame
	Game.start_match(config)


@rpc("any_peer", "call_remote", "reliable")
func ready_up(who: String, look: Array, desk: bool) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if barred.has(_address_of(id)):
		return
	# While the host still loads, the match on its screen is the old one.
	if arena() and not Game.busy():
		arena().admit(id, clean_name(who), Wardrobe.checked(look), desk)
	else:
		waiting[id] = [clean_name(who), Wardrobe.checked(look), desk]


# --- during a match ------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func state(s: PackedFloat32Array) -> void:
	if multiplayer.is_server() and arena():
		arena().on_state(multiplayer.get_remote_sender_id(), s)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func snap(s: PackedFloat32Array) -> void:
	if arena():
		arena().on_snap(s)


@rpc("authority", "call_local", "reliable")
func event(kind: String, d: Dictionary) -> void:
	if arena():
		arena().on_event(kind, d)


@rpc("any_peer", "call_remote", "reliable")
func hits(gun: int, list: Array) -> void:
	if multiplayer.is_server() and arena():
		arena().on_hits(multiplayer.get_remote_sender_id(), gun, list)


## Pointing something out to the team.
@rpc("any_peer", "call_remote", "reliable", 3)
func mark(at: Vector3, foe: int) -> void:
	if multiplayer.is_server() and arena():
		var uid := arena().uid_of(multiplayer.get_remote_sender_id())
		if uid > 0:
			arena().calls.make(uid, at, foe, Time.get_ticks_msec() * 0.001)


## A wish for the next map.
@rpc("any_peer", "call_remote", "reliable")
func vote(map: String) -> void:
	if multiplayer.is_server() and arena():
		arena().vote(arena().uid_of(multiplayer.get_remote_sender_id()), map)


## What a shot looked like. Clients tell the host, and the host tells everybody else.
@rpc("any_peer", "call_remote", "unreliable", 2)
func shot(uid: int, gun: int, from: Vector3, ends: PackedVector3Array) -> void:
	if arena() == null or ends.size() > 12 or not from.is_finite():
		return
	if multiplayer.is_server():
		var id := multiplayer.get_remote_sender_id()
		if arena().uid_of(id) != uid:
			return
		for p in multiplayer.get_peers():
			if p != id:
				shot.rpc_id(p, uid, gun, from, ends)
	elif multiplayer.get_remote_sender_id() != 1:
		return
	arena().show_shot(uid, gun, from, ends)
