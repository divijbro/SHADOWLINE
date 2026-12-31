extends Node
## Global signal bus. Systems talk through here so none of them holds a reference to another.

signal objective_changed(text: String, detail: String)
signal mission_completed(id: String)
signal checkpoint_reached(id: String)
signal game_saved(ok: bool)
signal radio(speaker: String, text: String, seconds: float)
signal notice(text: String)
signal streak(text: String)
signal goal(text: String, coins: int)
signal noise_made(position: Vector3, radius: float)
signal interacted(id: String)
signal machine_disabled(id: String)
signal objective_done(id: String)
signal spotted
signal area_entered(id: String)
signal player_down
signal player_hurt(amount: float, from: Vector3)
signal alert_level(value: float)
signal circuit_changed(circuit: String, on: bool)
signal settings_changed
