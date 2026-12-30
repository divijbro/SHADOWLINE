extends Node
## Clicks through the pause menu with real mouse and key events, the way a player does.
## Args: --tool=menus [--map=arena_hall]

var _bad := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	await Game.start_match({"map": Settings.args.get("map", "arena_hall"), "fighters": 4, "mode": "teams"})
	await _wait(0.6)
	await _key(KEY_ESCAPE)
	_check(Game.mode == Game.Mode.PAUSED and get_tree().paused, "Escape pauses the match")
	await _press("Resume")
	_check(Game.mode == Game.Mode.PLAYING and not get_tree().paused, "Resume goes back to the match")
	await _key(KEY_ESCAPE)
	await _press("Settings")
	_check(_panels() == 1, "Settings opens")
	await _press("Back")
	_check(_panels() == 0 and Game.mode == Game.Mode.PAUSED, "Back returns to the pause menu")
	await _press("Settings")
	await _key(KEY_ESCAPE)
	_check(_panels() == 0 and Game.mode == Game.Mode.PAUSED, "Escape closes Settings only")
	await _key(KEY_ESCAPE)
	_check(Game.mode == Game.Mode.PLAYING, "Escape resumes")
	await _key(KEY_ESCAPE)
	await _press("Photo mode")
	_check(Game.mode == Game.Mode.PHOTO, "Photo mode opens")
	await _key(KEY_ESCAPE)
	_check(Game.mode == Game.Mode.PAUSED, "Escape leaves photo mode")
	await _press("Leave the match")
	await _wait(3.0)
	_check(Game.mode == Game.Mode.MENU and not get_tree().paused, "Leave the match goes to the menu")
	print("MENUS ", "PASS" if _bad == 0 else "FAIL %d" % _bad)
	get_tree().quit(1 if _bad else 0)


func _check(ok: bool, what: String) -> void:
	print("  ", "ok    " if ok else "FAIL  ", what)
	_bad += 0 if ok else 1


func _panels() -> int:
	return Game._ui.find_children("*", "SettingsPanel", true, false).size()


func _press(text: String) -> void:
	var found: Button
	for b: Button in Game._ui.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			found = b
	if found == null:
		_check(false, "there is a button called " + text)
		return
	var at := get_viewport().get_screen_transform() * found.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	Input.parse_input_event(move)
	await _wait(0.1)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await _wait(0.1)
	await _wait(0.4)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.05)
	await _wait(0.4)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout
