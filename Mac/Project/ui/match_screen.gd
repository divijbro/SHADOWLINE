class_name MatchScreen
extends Control
## Final standings, and a vote on where to play next.

var _start: Button
var _cards := {}  # map -> its card


func _ready() -> void:
	UiKit.full(self)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.015, 0.02, 0.82)
	add_child(UiKit.full(bg))
	var m := UiKit.margins(self)
	add_child(m)
	var v := UiKit.column(5)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# The goals need 565 and the maps 200. The standings take what is left on this screen.
	var edge := UiKit.insets(self)
	var wide := clampf(get_viewport_rect().size.x - edge.x - edge.z - 565 - 200 - 80, 400, 640)
	v.custom_minimum_size.x = wide
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 40)
	m.add_child(both)
	both.add_child(v)
	# What this player did sits beside the standings, so twelve fighters still fit on a small screen.
	var own := UiKit.column(8)
	own.alignment = BoxContainer.ALIGNMENT_CENTER
	both.add_child(own)
	var a := Game.level.arena
	v.add_child(UiKit.text("Practice over" if a.practice() else "Draw" if a.winner == "draw" else "Victory" if a.did_win() else "Defeat", 72, UiKit.INK, 0.45, 2))
	if a.hold:
		v.add_child(UiKit.text("You held %d of %d waves" % [a.hold.held, a.config.goal], 24, UiKit.AMBER))
	elif a.teams() and not a.practice():
		var mine: int = a.roster[a.me].team if a.roster.has(a.me) else 0
		v.add_child(UiKit.text("Your team %d     Their team %d" % [a.team_score(mine), a.team_score(1 - mine)], 24, UiKit.AMBER))
	v.add_child(UiKit.rule(UiKit.AMBER, 2))
	var table := Control.new()
	table.custom_minimum_size = Vector2(wide, 34.0 * (a.listed().size() + 1))
	table.draw.connect(func(): ArenaHud.draw_scores(table, a, Vector2.ZERO, wide))
	v.add_child(table)
	var did := a.mine
	own.add_child(UiKit.text("Your match", 24, UiKit.INK, 0.3))
	for row in [["Accuracy", "%d%%" % roundi(100.0 * did.hits / did.shots) if did.shots else "No shots"], ["Damage dealt", "%d" % did.dealt], ["Damage taken", "%d" % did.taken], ["Headshot takedowns", "%d" % did.heads], ["Assists", "%d" % did.assists], ["Most in one life", "%d" % did.streak]]:
		var line := HBoxContainer.new()
		line.custom_minimum_size.x = 420
		var name_ := UiKit.text(row[0], 20, UiKit.DIM)
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_)
		line.add_child(UiKit.text(row[1], 20, UiKit.INK, 0.2))
		own.add_child(line)
	own.add_child(UiKit.gap(8))
	if a.goals:
		own.add_child(UiKit.text("Goals", 24, UiKit.INK, 0.3))
		own.add_child(Challenges.rows(a.goals, a.mine))
	own.add_child(UiKit.gap(8))
	if a.levels:
		own.add_child(UiKit.text("You reached level %d" % a.levels, 26, UiKit.AMBER, 0.3))
	own.add_child(Career.badge(420))
	if a.daily_pay:
		own.add_child(UiKit.text("Match of the day won: %d extra coins" % a.daily_pay, 22, UiKit.AMBER, 0.3))
	own.add_child(UiKit.text("You earned %d coins.  You have %d." % [a.earned, Profile.coins], 20, UiKit.DIM))
	v.add_child(UiKit.gap(14))
	var first: Button
	if Net.is_host():
		first = UiKit.button("Play again", _again)
		_start = first
		v.add_child(first)
	else:
		v.add_child(UiKit.text("Vote for the next map. The host starts the round.", 20, UiKit.DIM))
	var out := UiKit.button("Leave", func(): Game.to_menu())
	v.add_child(out)
	(first if first else out).grab_focus.call_deferred()
	both.add_child(_maps())
	a.voted.connect(_count)
	_count()


## One card for every map. Pressing one votes for it, and with nobody else about that decides.
func _maps() -> Control:
	var col := UiKit.column(8)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(UiKit.text("Next map", 24, UiKit.INK, 0.3))
	for map: String in ArenaMatch.MAPS:
		var b := UiKit.button("", _vote.bind(map), 22)
		b.custom_minimum_size = Vector2(200, 84)
		b.clip_contents = true
		var view := TextureRect.new()
		view.texture = load("res://assets/loading/%s.webp" % map)
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		view.modulate = Color(0.62, 0.64, 0.68)
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.show_behind_parent = true
		b.add_child(UiKit.full(view))
		var name_ := UiKit.shadowed(UiKit.text(ArenaMatch.MAPS[map].title, 21, UiKit.INK, 0.35))
		name_.position = Vector2(12, 50)
		b.add_child(name_)
		var tally := UiKit.shadowed(UiKit.text("", 19, UiKit.AMBER, 0.4))
		tally.position = Vector2(12, 6)
		b.add_child(tally)
		b.focus_entered.connect(func(): view.modulate = Color.WHITE)
		b.focus_exited.connect(func(): view.modulate = Color(0.62, 0.64, 0.68))
		_cards[map] = tally
		col.add_child(b)
	return col


func _vote(map: String) -> void:
	if Net.is_host():
		Game.level.arena.vote(Game.level.arena.me, map)
	else:
		Net.vote.rpc_id(1, map)


func _count() -> void:
	var a := Game.level.arena
	for map in _cards:
		var n := a.votes_for(map)
		var own: bool = a.votes.get(a.me, "") == map
		_cards[map].text = "" if n == 0 else "Your choice" if own and a.humans() < 2 else "%d %s%s" % [n, "vote" if n == 1 else "votes", ", yours too" if own and n > 1 else ", yours" if own else ""]
	if _start:
		_start.text = "Play again" if a.next_map() == a.config.map else "Play %s" % ArenaMatch.MAPS[a.next_map()].title


func _again() -> void:
	var c: Dictionary = Game.level.arena.config.duplicate()
	c.map = Game.level.arena.next_map()
	c.seed = randi() & 0x7fffffff
	if c.map != Game.level.arena.config.map:
		c.erase("daily")  # another map is another match
	Net.config = c
	if Net.online:
		Net.begin.rpc(c)
	Game.start_match(c)
