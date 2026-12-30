class_name MatchScreen
extends Control
## Final standings.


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
	v.custom_minimum_size.x = 640
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 48)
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
	table.custom_minimum_size = Vector2(640, 34.0 * (a.listed().size() + 1))
	table.draw.connect(func(): ArenaHud.draw_scores(table, a, Vector2.ZERO, 640.0))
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
	own.add_child(UiKit.text("You earned %d coins.  You have %d." % [a.earned, Profile.coins], 20, UiKit.DIM))
	v.add_child(UiKit.gap(14))
	var first: Button
	if Net.is_host():
		first = UiKit.button("Play again", _again.bind(false))
		v.add_child(first)
		v.add_child(UiKit.button("Next map", _again.bind(true)))
	else:
		v.add_child(UiKit.text("Waiting for the host to start another round", 20, UiKit.DIM))
	var out := UiKit.button("Leave", func(): Game.to_menu())
	v.add_child(out)
	(first if first else out).grab_focus.call_deferred()


func _again(next: bool) -> void:
	var c: Dictionary = Game.level.arena.config.duplicate()
	if next:
		var maps := ArenaMatch.MAPS.keys()
		c.map = maps[(maps.find(c.map) + 1) % maps.size()]
	c.seed = randi() & 0x7fffffff
	Net.config = c
	if Net.online:
		Net.begin.rpc(c)
	Game.start_match(c)
