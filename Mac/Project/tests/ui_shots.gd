extends Node
## Saves a picture of every screen. Args: --tool=ui_shots --out=FOLDER [--platform=ipad --touch]

var _out := ""


func _ready() -> void:
	add_child(Offscreen.new())
	_out = Settings.args.get("out", "user://ui")
	DirAccess.make_dir_recursive_absolute(_out)
	SaveGame.path = "user://ui_shots.save"
	SaveGame.begin()
	SaveGame.state.points = 4
	await Game.to_menu()
	await _shot("menu")
	Game.show_screen(SettingsPanel.new())
	await _shot("settings")
	await Game.start_mission(1)
	Game.level.player.invulnerable = true
	Game.level.player.armed = true
	await get_tree().create_timer(1.0).timeout
	await _shot("play")
	Game.pause()
	await _shot("pause")
	Game.resume()
	Game.show_screen(DownScreen.new())
	await _shot("down")
	var ls := LoadingScreen.new()
	ls.mission = Game.mission
	ls.progress = 0.6
	Game.show_screen(ls)
	await _shot("loading")
	var d := DebriefScreen.new()
	d.mission = Campaign.by_index(0)
	Game.show_screen(d)
	await _shot("debrief")
	SaveGame.state.ending = "core_keep"
	Game.show_screen(EndingScreen.new())
	await get_tree().create_timer(3.0).timeout
	await _shot("ending")
	Game.clear_screen()
	Game._fade.modulate.a = 1.0
	Game._fade.color.a = 1.0
	Game._note.visible = true
	await _shot("preparing")
	SaveGame.erase()
	get_tree().quit()


func _shot(id: String) -> void:
	await get_tree().create_timer(0.9).timeout
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, id])
