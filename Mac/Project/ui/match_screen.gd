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
	m.add_child(v)
	var a := Game.level.arena
	v.add_child(UiKit.text("Draw" if a.winner == "draw" else "Victory" if a.did_win() else "Defeat", 72, UiKit.INK, 0.45, 2))
	if a.teams():
		var mine: int = a.roster[a.me].team if a.roster.has(a.me) else 0
		v.add_child(UiKit.text("Your team %d     Their team %d" % [a.team_score(mine), a.team_score(1 - mine)], 24, UiKit.AMBER))
	var did := a.mine
	var parts := ["Accuracy %d%%" % roundi(100.0 * did.hits / did.shots) if did.shots else "No shots", "Damage dealt %d" % did.dealt, "Damage taken %d" % did.taken, "Headshots %d" % did.heads, "Best streak %d" % did.streak]
	v.add_child(UiKit.text("     ".join(parts), 20, UiKit.INK))
	if a.levels:
		v.add_child(UiKit.text("You reached level %d" % a.levels, 26, UiKit.AMBER, 0.3))
	v.add_child(Career.badge(640))
	v.add_child(UiKit.text("You earned %d coins.  You have %d." % [a.earned, Profile.coins], 20, UiKit.DIM))
	v.add_child(UiKit.rule(UiKit.AMBER, 2))
	var table := Control.new()
	table.custom_minimum_size = Vector2(640, 34.0 * (a.roster.size() + 1))
	table.draw.connect(func(): ArenaHud.draw_scores(table, a, Vector2.ZERO, 640.0))
	v.add_child(table)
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
