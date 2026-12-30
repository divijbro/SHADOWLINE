class_name Machine
extends CharacterBody3D
## Shared behaviour for Warden machines: sight, stun, shutdown and the eye colour.

const CALM := Color(1.0, 0.78, 0.45)
const WARY := Color(1.0, 0.55, 0.08)
const HOSTILE := Color(1.0, 0.09, 0.04)
const STUNNED := Color(0.25, 0.65, 1.0)

@export var id := ""
var detection := 0.0
var dead := false
var stun := 0.0
var body: Node3D
var player: Player
var eye_light: SpotLight3D
var _eye := Color.BLACK
var _see_wait := 0.0
var _seeing := 0.0
var _smoke: Node3D


func _setup(model: String) -> void:
	add_to_group("machine")
	add_to_group("persist")
	collision_layer = 4
	body = Kit.build(model)
	add_child(body)
	_see_wait = randf() * 0.1
	eye_light = SpotLight3D.new()
	eye_light.spot_range = 17.0
	eye_light.spot_angle = 25.0
	eye_light.spot_attenuation = 1.1
	eye_light.light_energy = 3.5
	eye_light.light_volumetric_fog_energy = 2.4
	eye_light.distance_fade_enabled = true
	eye_light.distance_fade_begin = 45.0
	eye_light.rotation.y = PI
	eye(CALM)


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.5


func eye(c: Color) -> void:
	if c == _eye:
		return
	_eye = c
	Kit.set_glow(body, c, 0.0 if c == Color.BLACK else 7.0)
	eye_light.light_color = c
	eye_light.visible = c != Color.BLACK and c != STUNNED


func find_player() -> Player:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	return player


## Runs ten times a second and returns the current detection gain.
func look_for_player(delta: float, from: Vector3, forward: Vector3, alerted: bool) -> float:
	_see_wait -= delta
	if _see_wait > 0.0:
		return _seeing
	_see_wait = 0.1
	_seeing = 0.0
	var p := find_player()
	if p == null or p.state == Player.State.DOWN:
		return 0.0
	var target := p.global_position + Vector3.UP * (0.8 if p.crouched else 1.45)
	var to := target - from
	var rate := Perception.sight_rate(to.length(), rad_to_deg(forward.angle_to(to)), p.visibility(), alerted, int(Settings.data.game.difficulty))
	if rate <= 0.0:
		return 0.0
	var q := PhysicsRayQueryParameters3D.create(from, target, 1)
	if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		_seeing = rate
	return _seeing


## First pulse stuns; a second while stunned shuts the machine down for good.
func pulsed(_from: Vector3) -> void:
	if dead:
		return
	if stun > 0.0:
		shut_down()
		return
	stun = 7.0 + 3.0 * SaveGame.level("hold")
	Audio.play_at("stun", aim_point(), 2.0)
	Effects.sparks(get_parent(), aim_point(), 26)
	eye(STUNNED)
	on_stun()


func shut_down(quiet := false) -> void:
	if dead:
		return
	dead = true
	detection = 0.0
	eye(Color.BLACK)
	collision_layer = 0
	on_shut_down(quiet)
	if not quiet:
		Audio.play_at("shutdown", aim_point(), 3.0)
		Effects.sparks(get_parent(), aim_point(), 40, Color(1.0, 0.7, 0.3))
		_smoke = Effects.smoke(get_parent(), aim_point())
		get_tree().create_timer(14.0).timeout.connect(func():
			if is_instance_valid(_smoke):
				_smoke.queue_free())
		SaveGame.state.stats.disabled = int(SaveGame.state.stats.disabled) + 1
		Events.machine_disabled.emit(id)


func on_stun() -> void:
	pass


func on_shut_down(_quiet: bool) -> void:
	pass


func threat() -> float:
	return 0.0


func save_state() -> Dictionary:
	return {"dead": dead}


func load_state(d: Dictionary) -> void:
	if d.get("dead", false):
		shut_down(true)
