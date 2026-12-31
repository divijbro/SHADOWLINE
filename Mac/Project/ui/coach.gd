class_name Coach
extends RefCounted
## Short tips in the first matches. Each one waits for a moment when it helps, goes away once the player
## has done it, and never returns after that.

const SHOW := 9.0
const REST := 5.0
## In the order they matter. `keys` are the actions named in the text, `touch` is the text for touch screens.
const TIPS := [
	{"id": "move", "after": 1.0, "text": "%s %s %s %s to move, %s to sprint", "keys": ["move_forward", "move_left", "move_back", "move_right", "sprint"], "pad": "Left stick to move, %s to sprint", "pad_keys": ["sprint"], "touch": "Drag on the left to move and on the right to look"},
	{"id": "aim", "after": 6.0, "text": "Hold %s to look down the sights", "keys": ["focus"], "touch": "The sight button looks down the sights"},
	{"id": "guns", "after": 12.0, "text": "All ten guns are yours: number keys, or %s", "keys": ["next_gun"], "pad": "All ten guns are yours: %s for the next one", "pad_keys": ["next_gun"], "touch": "All ten guns are yours: the arrows change guns"},
	{"id": "kit", "after": 0.0, "text": "Hurt? Green crosses on the radar are medical kits", "keys": []},
	{"id": "barrel", "after": 20.0, "text": "Red barrels explode. Shoot one when an enemy is beside it", "keys": []},
	{"id": "mark", "after": 16.0, "text": "%s points out an enemy, or a place your team should hold", "keys": ["mark"], "touch": "The pin button points out an enemy, or a place your team should hold"},
	{"id": "frag", "after": 25.0, "text": "%s throws a grenade over cover", "keys": ["decoy"], "touch": "The grenade button throws one over cover"},
	{"id": "smoke", "after": 30.0, "text": "%s throws smoke. Nobody sees through it, bots included", "keys": ["smoke"], "touch": "The cloud button throws smoke. Nobody sees through it, bots included"},
	{"id": "strike", "after": 0.0, "text": "%s strikes with your gun up close, even while reloading", "keys": ["strike"], "touch": "The strike button hits with your gun up close"},
	{"id": "slide", "after": 35.0, "text": "Press %s while sprinting to slide", "keys": ["crouch"], "touch": "Press crouch while sprinting to slide"},
	{"id": "goals", "after": 50.0, "text": "%s shows the score and your three goals", "keys": ["scores"], "touch": "Your three goals are in the pause menu"},
]

var text := ""
var alpha := 0.0
var _at := {}  # the tip on screen
var _left := 0.0
var _rest := 0.0
var _time := 0.0
var _from := Vector3.INF
var _gun := -1


func reset() -> void:
	text = ""
	alpha = 0.0
	_at = {}
	_time = 0.0
	_rest = 0.0
	_from = Vector3.INF
	_gun = -1


func run(delta: float, p: ArenaPlayer, m: ArenaMatch) -> void:
	if not Settings.data.game.tips or p.dead or m.over:
		alpha = 0.0
		return
	_time += delta
	if _from == Vector3.INF:
		_from = p.global_position
		_gun = p.gun
	# Doing something unasked counts too: nobody needs a tip for what they already do.
	for t in TIPS:
		if t.id not in Profile.tips and _done(t.id, p, m):
			Profile.learned(t.id)
			if _at.get("id", "") == t.id:
				_left = minf(_left, 0.6)
	if _at:
		_left -= delta
		alpha = clampf(minf(_left * 2.0, (SHOW - _left) * 4.0), 0.0, 1.0)
		if _left <= 0.0:
			Profile.learned(_at.id)
			_at = {}
			alpha = 0.0
			_rest = REST
		return
	_rest -= delta
	if _rest > 0.0:
		return
	for t in TIPS:
		if t.id not in Profile.tips and _time >= t.after and _helps(t.id, p, m):
			_at = t
			_left = SHOW
			text = words(t)
			return


static func words(t: Dictionary) -> String:
	if Settings.is_touch() and t.has("touch"):
		return t.touch
	var pad: bool = Settings.last_device == "pad" and t.has("pad")
	var keys: Array = t.pad_keys if pad else t.keys
	return (t.pad if pad else t.text) % keys.map(Settings.binding_text)


func _done(id: String, p: ArenaPlayer, m: ArenaMatch) -> bool:
	match id:
		"move": return _time > 1.5 and p.state == Player.State.SPRINT and p.global_position.distance_to(_from) > 6.0
		"aim": return p.sighted() or p.scoped()
		"guns": return _gun >= 0 and p.gun != _gun and m.fixed_gun(p.uid) < 0
		"kit": return m.mine.kits > 0
		"barrel": return m.mine.barrels > 0
		"frag": return m.fixed_gun(p.uid) < 0 and p.grenades < int(Arsenal.FRAG.mag)
		"slide": return p.slide > 0.0
		"smoke": return m.fixed_gun(p.uid) < 0 and p.smokes < int(Arsenal.SMOKE.mag)
		"mark": return m.calls.list.has(p.uid)
		"strike": return p.strikes > 0
		"goals": return Input.is_action_pressed("scores")
	return false


func _helps(id: String, p: ArenaPlayer, m: ArenaMatch) -> bool:
	match id:
		"guns": return m.fixed_gun(p.uid) < 0
		"kit": return p.health < p.max_health() * 0.55
		"barrel": return m.fuel.any(func(b): return b.full and b.global_position.distance_to(p.global_position) < 16.0 and p.cam.is_position_in_frustum(b.global_position))
		"mark": return m.teams() and not m.practice()
		"frag": return p.grenades > 0
		"smoke": return p.smokes > 0 and p.health < p.max_health() * 0.8
		"strike": return m.units.values().any(func(u): return not u.dead and m.enemies(p.uid, u.uid) and u.global_position.distance_to(p.global_position) < 4.0 and p.cam.is_position_in_frustum(u.aim_point()))
		"goals": return not m.goals.is_empty()
	return true
