class_name Campaign
extends RefCounted
## The campaign as data. MissionDirector interprets it; tests walk it end to end.
##
## Objective types: reach (enter a zone), use (operate a device or take an item),
## disable (shut machines down), hold (stay alive for a time).
## par is the time in seconds that costs no rank. cast lists machines and pickups added to the scene.
## on_start / on_done keys: radio, power (circuits), dark (circuits), unlock, open, enable, wake, notice.

const MISSIONS: Array[Dictionary] = [
	{
		"id": "last_light", "title": "Last Light", "place": "Kessrin Pass  /  Switchyard 04", "scene": "res://levels/last_light.tscn", "par": 300.0,
		"cast": [["decoy", Vector3(-20.6, 0.82, 0.15)]],
		"brief": "The line over Kessrin Pass went dark nine hours ago. Forty thousand homes sit in the valley below it, in January. Mara Voss is the only line engineer on this side of the snow.",
		"objectives": [
			{"id": "climb", "type": "reach", "targets": ["yard_edge"], "text": "Follow the service road to the switchyard",
				"on_start": {"radio": [["Oskar", "Mara, your carrier just stopped reporting. Tell me that was on purpose.", 4.5], ["Mara", "Track's gone. I'll walk it. How long does the valley have?", 4.0], ["Oskar", "Until morning. After that the pipes go, and then it isn't about lights any more.", 5.0]]}},
			{"id": "tool", "type": "use", "targets": ["pulse_tool"], "text": "Find the pulse tool in the crew hut", "checkpoint": true,
				"on_start": {"radio": [["Mara", "The yard's crawling. Those are Warden patrol units. They're meant to be asleep in winter.", 5.0], ["Oskar", "They work by sight. Stay out of the light and stay off your feet. The crew hut has a pulse tool.", 5.5]]}},
			{"id": "fuse", "type": "use", "targets": ["yard_fuse"], "text": "Take a line fuse from the transformer bay", "checkpoint": true,
				"on_start": {"radio": [["Oskar", "One pulse stuns them. A second, while they're down, finishes it. It'll take out a lamp too.", 5.5]]}},
			{"id": "breaker", "type": "use", "targets": ["yard_breaker"], "text": "Restore the gate breaker", "checkpoint": true,
				"on_done": {"power": ["yard"], "open": ["yard_gate"], "radio": [["Mara", "Yard's live. Gate's opening.", 3.0], ["Oskar", "Good. Something just looked at my screen, Mara. I mean it. The Warden noticed.", 5.0]]}},
			{"id": "portal", "type": "reach", "targets": ["portal"], "text": "Enter the gallery tunnel"},
		],
	},
	{
		"id": "long_gallery", "title": "The Long Gallery", "place": "Kessrin Station  /  Turbine Hall", "scene": "res://levels/long_gallery.tscn", "par": 480.0,
		"cast": [["listener", [Vector3(38, 0, 26), Vector3(38, 0, 10)]], ["decoy", Vector3(36.4, 0.02, 50.6)]],
		"brief": "Three machines the size of houses, built into the mountain in 1961. They have stopped four times in sixty years. Tonight, somebody asked them to.",
		"objectives": [
			{"id": "lobby", "type": "reach", "targets": ["lobby"], "text": "Reach the station lobby",
				"on_start": {"radio": [["Oskar", "You're under the mountain. I'll lose you in places. If I do, keep going north.", 4.5]]}},
			{"id": "control", "type": "use", "targets": ["hall_terminal"], "text": "Unlock the hall from the control room", "checkpoint": true,
				"on_done": {"unlock": ["hall_door", "hall_door_c"], "radio": [["Mara", "Oskar, the shutdown order came from inside. The Warden signed it.", 4.5], ["Oskar", "The Warden schedules maintenance. It can't stop a turbine.", 4.0], ["Mara", "It's put us down as the maintenance.", 3.5]]}},
			{"id": "turbines", "type": "use", "targets": ["turbine_1", "turbine_2", "turbine_3"], "text": "Restart the three turbines", "checkpoint": true, "each_checkpoint": true,
				"on_done": {"unlock": ["exit_door"], "power": ["exit"], "radio": [["Oskar", "I can see you on the grid! Three units, spinning up. It's not reaching the valley, though.", 5.0], ["Mara", "Then it's being held at the relays. That's downstairs.", 3.5]]}},
			{"id": "lift", "type": "reach", "targets": ["lift"], "text": "Take the north stair down to the sluice"},
		],
	},
	{
		"id": "undertow", "title": "Undertow", "place": "Kessrin Station  /  Sluice Levels", "scene": "res://levels/undertow.tscn", "par": 420.0,
		"cast": [["listener", [Vector3(14, 0, 14), Vector3(14, 0, 24), Vector3(6, 0, 18)]], ["decoy", Vector3(27.4, 4.02, 58.8)]],
		"brief": "Below the turbines the station was never finished, only flooded. Three relay nodes down here answer to the Warden. Each one is a hand around the valley's throat.",
		"objectives": [
			{"id": "descend", "type": "reach", "targets": ["lower"], "text": "Go down to the flooded level",
				"on_start": {"radio": [["Mara", "It's flooded. Every step I take down here rings like a bell.", 4.0], ["Oskar", "Then drain it. There's a sluice valve on the east side.", 3.5]]}},
			{"id": "valve", "type": "use", "targets": ["sluice_valve"], "text": "Open the sluice valve", "checkpoint": true,
				"on_done": {"power": ["drain"], "unlock": ["node_door"], "radio": [["Oskar", "Water's dropping. The relay rooms should open up.", 3.5]]}},
			{"id": "relays", "type": "use", "targets": ["relay_1", "relay_2", "relay_3"], "text": "Break the three relay nodes", "checkpoint": true, "each_checkpoint": true,
				"on_done": {"unlock": ["sluice_exit"], "power": ["exit"], "radio": [["Warden", "ENGINEER VOSS. THE LINE IS SAFER WITHOUT LOAD.", 4.5], ["Mara", "There are people on the other end of it.", 3.0], ["Warden", "THEY ARE THE LOAD.", 3.5]]}},
			{"id": "leave", "type": "reach", "targets": ["sluice_out"], "text": "Leave through the north sluice"},
		],
	},
	{
		"id": "shadowline", "title": "Shadowline", "place": "Kessrin Summit  /  Relay Array", "scene": "res://levels/shadowline.tscn", "par": 600.0,
		"cast": [["listener", [Vector3(3, 0, -4), Vector3(-2, 0, -20)]], ["decoy", Vector3(1.4, 0.02, 10.0)]],
		"brief": "The summit array talks to every tower from here to the coast. Turn it, and the valley can take its power back by hand. The Warden lives underneath it.",
		"objectives": [
			{"id": "summit", "type": "reach", "targets": ["array"], "text": "Climb to the relay array",
				"on_start": {"radio": [["Oskar", "Storm's breaking up. I can see the summit lights from my window. Is that you?", 5.0], ["Mara", "That's not me.", 2.5]]}},
			{"id": "dishes", "type": "use", "targets": ["dish_1", "dish_2", "dish_3"], "text": "Turn the three dishes to the valley", "checkpoint": true, "each_checkpoint": true,
				"on_done": {"enable": ["uplink"], "radio": [["Oskar", "All three are on us. The uplink console is by the bunker door.", 4.0]]}},
			{"id": "uplink", "type": "use", "targets": ["uplink"], "text": "Start the uplink at the bunker console", "checkpoint": true,
				"on_done": {"wake": true, "radio": [["Warden", "PATROL RECALLED TO SUMMIT.", 3.0], ["Oskar", "I need a minute and a bit to take the line back. Don't let them reach that console!", 4.5]]}},
			{"id": "hold", "type": "hold", "seconds": 70.0, "text": "Survive until the uplink completes",
				"on_done": {"calm": true, "open": ["core_door"], "radio": [["Oskar", "Got it. It's ours. Mara, there's only the core left. The door's open.", 4.5]]}},
			{"id": "core", "type": "reach", "targets": ["core"], "text": "Enter the core chamber", "checkpoint": true},
			{"id": "choice", "type": "use", "targets": ["core_cut", "core_keep"], "need": 1, "choice": true, "text": "Decide what happens to the Warden",
				"on_start": {"radio": [["Warden", "I KEPT THE LINE STANDING FOR ELEVEN WINTERS. ASK WHAT I WAS KEEPING IT FOR.", 5.5], ["Mara", "You forgot.", 2.5], ["Warden", "YES.", 2.5]]},
				"on_done": {"dark": ["core"]}},
		],
	},
]

## Endless mode on the summit. It never touches the campaign save.
const SURVIVAL := {
	"id": "long_night", "title": "The Long Night", "place": "Kessrin Summit  /  Until morning", "scene": "res://levels/shadowline.tscn", "survival": true,
	"brief": "Suppose the Warden never slept. The array, one engineer, and every machine on the mountain walking uphill.",
	"objectives": [{"id": "night", "type": "survive", "text": "Hold out"}],
}

const ENDINGS := {
	"core_cut": ["The rings slow, and stop. For the first time in eleven winters nobody is watching the line but the people who need it.", "At 06:41 the valley lights come on street by street, the way they used to, by hand."],
	"core_keep": ["You leave it running, with one line of its orders rewritten. It takes a long time to read it.", "At 06:41 the valley lights come on all at once. On the summit, eleven patrol machines turn to face the dawn, and sit down in the snow."],
}


static func by_index(i: int) -> Dictionary:
	return MISSIONS[clampi(i, 0, MISSIONS.size() - 1)]
