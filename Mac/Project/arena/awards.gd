class_name Awards
extends RefCounted
## What each fighter was best at, shown beside their name on the final table. The host keeps count and decides.

const NEW := {"heads": 0, "best": 0, "dealt": 0.0, "far": 0.0, "helped": 0, "butts": 0}
## In order. Each goes to the highest count that reaches `need`, and nobody gets two.
const ALL := [
	{"id": "best", "text": "Unstoppable, %d in one life", "need": 4},
	{"id": "heads", "text": "Sharpshooter, %d headshots", "need": 3},
	{"id": "far", "text": "Long shot, %d m", "need": 35},
	{"id": "butts", "text": "Close combat, %d with a strike", "need": 2},
	{"id": "helped", "text": "Team player, %d assists", "need": 2},
	{"id": "dealt", "text": "Hard hitter, %d damage", "need": 800},
]


## uid -> the words of their award. `tally` is uid -> counts, `order` the final ranking, which settles ties.
static func give(tally: Dictionary, order: Array) -> Dictionary:
	var out := {}
	for a: Dictionary in ALL:
		var top := 0
		var most: float = a.need
		for uid in order:
			var n: float = tally.get(uid, NEW)[a.id]
			if uid not in out and (n > most or n == most and top == 0):
				top = uid
				most = n
		if top:
			out[top] = a.text % roundi(most)
	return out


## Awards as sent by a host, with anything odd left out.
static func checked(v: Variant, roster: Dictionary) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for uid in v:
			if uid is int and roster.has(uid) and v[uid] is String:
				out[uid] = Net.clean_text(v[uid]).left(40)
	return out
