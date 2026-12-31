class_name Arsenal
extends RefCounted
## Every gun in the game. All of them belong to every fighter from the first second of a match, on
## every platform, so the only thing that separates two players is how they play.
##
## damage is per pellet. rate is shots per second. spread is in degrees. near/far bound the damage falloff,
## which ends at `low` times full damage. rise is the upward kick in degrees per shot.

const GUNS: Array[Dictionary] = [
	{"id": "k7", "name": "K7 Sidearm", "kind": "Pistol", "damage": 32.0, "rate": 5.5, "auto": false, "mag": 14, "reload": 1.15, "spread": 1.1, "aim_spread": 0.25, "bloom": 0.7, "rise": 0.9, "near": 14.0, "far": 34.0, "low": 0.5, "zoom": 12.0, "head": 1.8, "speed": 1.06, "best": 12.0, "sound": "gun_pistol"},
	{"id": "wasp", "name": "Wasp SMG", "kind": "Submachine gun", "damage": 17.0, "rate": 14.0, "auto": true, "mag": 32, "reload": 1.6, "spread": 2.1, "aim_spread": 0.9, "bloom": 0.32, "rise": 0.38, "near": 11.0, "far": 28.0, "low": 0.45, "zoom": 12.0, "head": 1.4, "speed": 1.05, "best": 9.0, "sound": "gun_smg"},
	{"id": "kestrel", "name": "Kestrel Rifle", "kind": "Assault rifle", "damage": 24.0, "rate": 10.0, "auto": true, "mag": 30, "reload": 1.9, "spread": 1.7, "aim_spread": 0.3, "bloom": 0.3, "rise": 0.52, "near": 26.0, "far": 60.0, "low": 0.65, "zoom": 22.0, "head": 1.5, "speed": 1.0, "best": 22.0, "sound": "gun_rifle"},
	{"id": "trident", "name": "Trident Burst", "kind": "Burst rifle", "damage": 28.0, "rate": 15.0, "auto": false, "burst": 3, "gap": 0.32, "mag": 27, "reload": 1.9, "spread": 1.5, "aim_spread": 0.15, "bloom": 0.22, "rise": 0.5, "near": 32.0, "far": 70.0, "low": 0.7, "zoom": 28.0, "head": 1.5, "speed": 0.99, "best": 28.0, "sound": "gun_rifle"},
	{"id": "breaker", "name": "Breaker 12", "kind": "Shotgun", "damage": 15.0, "pellets": 9, "rate": 1.25, "auto": false, "mag": 7, "reload": 2.3, "spread": 4.0, "aim_spread": 3.0, "bloom": 0.0, "rise": 3.2, "near": 7.0, "far": 20.0, "low": 0.2, "zoom": 8.0, "head": 1.25, "speed": 1.0, "best": 5.0, "sound": "gun_shotgun"},
	{"id": "avalanche", "name": "Avalanche LMG", "kind": "Light machine gun", "damage": 22.0, "rate": 11.5, "auto": true, "mag": 80, "reload": 3.6, "spread": 2.7, "aim_spread": 0.65, "bloom": 0.16, "rise": 0.42, "near": 30.0, "far": 70.0, "low": 0.7, "zoom": 18.0, "head": 1.4, "speed": 0.86, "best": 24.0, "sound": "gun_lmg"},
	{"id": "ridgeline", "name": "Ridgeline DMR", "kind": "Marksman rifle", "damage": 63.0, "rate": 3.1, "auto": false, "mag": 12, "reload": 2.0, "spread": 2.0, "aim_spread": 0.05, "bloom": 0.9, "rise": 1.7, "near": 50.0, "far": 100.0, "low": 0.85, "zoom": 42.0, "scope": true, "head": 2.1, "speed": 0.96, "best": 38.0, "sound": "gun_dmr"},
	{"id": "longline", "name": "Longline Sniper", "kind": "Sniper rifle", "damage": 130.0, "rate": 0.85, "auto": false, "mag": 5, "reload": 2.7, "spread": 5.0, "aim_spread": 0.0, "bloom": 0.0, "rise": 4.2, "near": 120.0, "far": 200.0, "low": 1.0, "zoom": 60.0, "scope": true, "head": 1.7, "speed": 0.92, "best": 55.0, "sound": "gun_sniper"},
	{"id": "sluice", "name": "Sluice Launcher", "kind": "Rocket launcher", "damage": 135.0, "rate": 0.9, "auto": false, "mag": 2, "reload": 2.9, "spread": 0.8, "aim_spread": 0.2, "bloom": 0.0, "rise": 3.0, "near": 1.0, "far": 5.0, "low": 0.25, "zoom": 10.0, "head": 1.0, "speed": 0.88, "best": 16.0, "projectile": true, "velocity": 34.0, "sound": "gun_rocket"},
	{"id": "pulse", "name": "Arc Lance", "kind": "Energy beam", "damage": 10.0, "rate": 20.0, "auto": true, "mag": 100, "reload": 2.2, "spread": 0.3, "aim_spread": 0.1, "bloom": 0.0, "rise": 0.05, "near": 16.0, "far": 26.0, "low": 0.5, "zoom": 10.0, "head": 1.2, "speed": 0.97, "best": 14.0, "beam": true, "sound": "gun_beam"},
]
## Everyone carries two of these besides the guns. Its number is far from the guns' own, so a gun list never shows it.
const FRAG_ID := 100
const FRAG := {"id": "frag", "name": "Grenade", "kind": "Grenade", "damage": 200.0, "rate": 1.0, "auto": false, "mag": 2, "near": 1.6, "far": 7.0, "low": 0.15, "head": 1.0, "projectile": true, "fuse": 2.2, "velocity": 17.0, "sound": "gun_swap"}
const FUEL_ID := 101
const FUEL := {"id": "fuel", "name": "Fuel barrel", "kind": "Barrel", "damage": 230.0, "rate": 1.0, "auto": false, "mag": 1, "near": 2.0, "far": 7.5, "low": 0.15, "head": 1.0, "projectile": true, "sound": "gun_swap"}
## A blow with the gun in hand, for enemies within arm's reach. Two of them take down a fighter with full health.
const BUTT_ID := 102
const BUTT := {"id": "butt", "name": "Close strike", "kind": "Close strike", "damage": 130.0, "rate": 1.25, "auto": false, "mag": 1, "near": 3.0, "far": 4.0, "low": 1.0, "head": 1.0, "reach": 2.2, "sound": "jump"}
## Everyone carries one of these too. It does no damage: it hides whoever is behind it.
const SMOKE_ID := 103
const SMOKE := {"id": "smoke", "name": "Smoke", "kind": "Grenade", "damage": 0.0, "rate": 1.0, "auto": false, "mag": 1, "near": 1.0, "far": 2.0, "low": 0.0, "head": 1.0, "projectile": true, "smoke": true, "fuse": 1.0, "velocity": 14.0, "sound": "gun_swap"}
const REACH := 200.0
## What every fighter starts with. More than any gun can take in one pull of the trigger, headshots included.
const HEALTH := 250.0


static func index_of(id: String) -> int:
	for i in GUNS.size():
		if GUNS[i].id == id:
			return i
	return -1


static func gun(i: int) -> Dictionary:
	return FRAG if i == FRAG_ID else FUEL if i == FUEL_ID else BUTT if i == BUTT_ID else SMOKE if i == SMOKE_ID else GUNS[posmod(i, GUNS.size())]


## Damage for one pellet or beam tick at a distance.
static func damage_at(g: Dictionary, d: float, head := false) -> float:
	var k: float = lerpf(1.0, g.low, clampf((d - g.near) / maxf(g.far - g.near, 0.01), 0.0, 1.0))
	return g.damage * k * (g.head if head else 1.0)


## Blast damage falls off with distance and never reaches past the radius.
static func blast_at(g: Dictionary, d: float) -> float:
	return 0.0 if d >= g.far else damage_at(g, d)


## The most one trigger pull can do. The host rejects claims above this.
static func ceiling(g: Dictionary) -> float:
	return g.damage * g.get("pellets", 1) * g.head


## Seconds of firing to kill a fighter with full health at a distance, without reloads or misses.
static func time_to_kill(g: Dictionary, d: float) -> float:
	var hit: float = damage_at(g, d) * g.get("pellets", 1)
	var shots := ceili(HEALTH / hit)
	var burst: int = g.get("burst", 1)
	return (shots - 1) / g.rate + (floori((shots - 1.0) / burst) * g.get("gap", 0.0) if burst > 1 else 0.0)


## Directions for one trigger pull. Seeded by the caller's generator, so tests can repeat them.
static func scatter(basis: Basis, degrees: float, count: int, rng: RandomNumberGenerator) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in count:
		var r := deg_to_rad(degrees) * sqrt(rng.randf())
		var a := rng.randf() * TAU
		out.append((basis * Vector3(cos(a) * tan(r), sin(a) * tan(r), -1.0)).normalized())
	return out
