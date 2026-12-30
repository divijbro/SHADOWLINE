# Game design

## Core idea
A quick, readable gunfight where nobody has an advantage they did not earn in the last ten seconds. Every fighter owns every gun, on every platform. There is nothing to unlock and nothing to buy.

## A match
- **Team deathmatch** or **free for all**, 2 to 12 fighters, first to a set number of takedowns or best when time runs out.
- **Gun game**, everyone for themselves. All start with the same gun, a takedown hands over the next, and finishing all ten wins. Falling to your own blast or off the map costs one gun.
- **Zones**, two teams and three places. One fighter takes an empty zone in four seconds, more fighters are faster, and nobody takes it while both teams stand in it. Each zone held is worth a point every five seconds.
- Bots fill empty places. When someone joins, a bot gives up its place on the team that needs a person.
- Fighters return three seconds after going down, at the point with the most room around it, and are protected for a second and a half.
- Health is 100 and starts to return after five seconds without a hit.
- Changing guns takes a third of a second. Magazines run out, but spare ammunition does not.

## Guns
| Gun | Kind | Damage | Shots per second | Magazine | Damage falls off |
|---|---|---|---|---|---|
| K7 Sidearm | Pistol | 27 | 5.5 | 14 | 14 to 34 m |
| Wasp SMG | Submachine gun | 17 | 14 | 32 | 11 to 28 m |
| Kestrel Rifle | Assault rifle | 24 | 10 | 30 | 26 to 60 m |
| Trident Burst | Burst rifle | 28 | 15 | 27 | 32 to 70 m |
| Breaker 12 | Shotgun | 13 x 9 | 1.25 | 7 | 7 to 20 m |
| Avalanche LMG | Light machine gun | 22 | 11.5 | 80 | 30 to 70 m |
| Ridgeline DMR | Marksman rifle | 48 | 3.6 | 12 | 50 to 100 m |
| Longline Sniper | Sniper rifle | 88 | 0.85 | 5 | 120 to 200 m |
| Sluice Launcher | Rocket launcher | 105 | 0.9 | 2 | 1 to 5 m |
| Arc Lance | Energy beam | 9 | 20 | 100 | 16 to 26 m |

Headshots do more. Standing still, crouching and aiming tighten the spread, and the crosshair shows the real spread. The launcher's damage falls with distance from the blast and it hurts its owner less than others.

## Bots
Easy, Normal, Hard and Merciless change reaction time, aim error, turning speed and how long they hold the trigger. They see about 150 degrees ahead, pick guns that suit the distance, strafe, keep their gun's preferred range and back off when hurt. They never see through walls.

## Maps
| Map | Character |
|---|---|
| Turbine Hall | Indoors. A two-storey hall with a raised deck, ringed by rooms and corridors. Cold light on one side and warm on the other shows which way you face. |
| Switchyard | Outdoors at dusk. A control building at each end, transformers and crates between them, long views. |

Both are symmetrical, so neither team gets the better half.

## Controls
| Action | Keyboard and mouse | Controller | Touch |
|---|---|---|---|
| Move | W A S D | Left stick | Floating stick, left side |
| Look | Mouse, or arrow keys | Right stick | Drag on the right side |
| Fire | Left mouse, or F | Right trigger | Bolt button, which also aims as you drag |
| Aim | Right mouse, or Q | Left trigger | Crosshair button |
| Pick a gun | 1 to 9 and 0 | | |
| Next, previous gun | Mouse wheel, or X and Z | RB, D-pad left | Double arrow buttons |
| Reload | R, or E | X | Circular arrow button |
| Jump | Space | A | Up arrow button |
| Crouch | C | B | Down arrow button |
| Sprint | Shift | L3 | Push the stick past its rim |
| Scoreboard | Tab | View | Shown while you are down |
| Torch | T | Y | |
| Pause | Escape | Menu | Pause button |

Keys, mouse buttons and controller buttons can be rebound in Settings.

---

# The story campaign, no longer on the menu

The project still contains the earlier single-player game, with its tests. This is its design.

## Setting
Kessrin Pass, January. The power line over the mountain went dark nine hours ago, and forty thousand homes sit below it. Mara Voss walks up to restore it, with Oskar on the radio. The Warden, a system built to protect the line, has decided the line is safest with nobody using it.

## Core idea: light is danger
Machines hunt by sight, and what they see depends on how brightly the player is lit. The strip at the edge of the screen shows current exposure. The game measures it from real lamps, the moon and the torch, with walls casting real shade.

- Crouching cuts visibility to 62%. Sprinting adds to it.
- Walking, sprinting and wading make sound. Walls muffle it.
- The pulse tool knocks out a lamp, stuns a machine, or shuts down one that is already stunned. It costs charge.

## Machines
| Machine | Behaviour |
|---|---|
| Sentinel | Walks a patrol. Notices, investigates, hunts, calls others, searches, then returns. Fires slow, dodgeable bolts. |
| Watcher | Fixed sweeping eye that calls Sentinels. |

The eye shows the state: amber is calm, orange is suspicious, red is hostile, blue is stunned.

## Campaign
| # | Mission | Place | Objective chain |
|---|---|---|---|
| 1 | Last Light | Switchyard 04 | Reach the yard, find the pulse tool, take a fuse, restore the breaker, enter the tunnel |
| 2 | The Long Gallery | Turbine Hall | Reach the lobby, unlock the hall, restart three turbines, leave by the north stair |
| 3 | Undertow | Sluice Levels | Reach the flooded level, drain it, break three relays, leave |
| 4 | Shadowline | Relay Array | Turn three dishes, start the uplink, survive 70 seconds, enter the core, decide |

The final choice, to cut the core or keep it running under new orders, gives one of two endings.

## Progression
Missions and hidden schematics give points, spent between missions on five upgrades: charge capacity, pulse range, quieter steps, resilience and longer stuns.

## Difficulty
Story, Standard and Severe change how quickly machines notice the player and how hard they hit.
