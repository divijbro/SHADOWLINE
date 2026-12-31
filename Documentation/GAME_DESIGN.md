# Game design

## Core idea
A quick, readable gunfight where nobody has an advantage they did not earn in the last ten seconds. Every fighter owns every gun, on every platform. There is nothing to unlock and nothing to buy.

## A match
- **Team deathmatch** or **free for all**, 2 to 12 fighters, first to a set number of takedowns or best when time runs out.
- **Gun game**, everyone for themselves. All start with the same gun, a takedown hands over the next, and finishing all ten wins. Falling to your own blast or off the map costs one gun.
- **Zones**, two teams and three places. One fighter takes an empty zone in four seconds, more fighters are faster, and nobody takes it while both teams stand in it. Each zone held is worth a point every five seconds.
- **Capture the flag**, two teams, first to 1, 3, 5 or 8 flags. Touch their flag to carry it, and bring it to your own stand to score, even while your own flag is away. Whoever carries it takes 35% less damage, and drops it when taken down. Touching your own dropped flag sends it home, and after 20 seconds it goes by itself. Everyone sees where both flags are. A capture pays 40 coins and a return 10. A third of the bots guard, the rest attack or escort.
- **Showdown**, two teams with one life a round. The last side standing takes the round, or after 90 seconds the side with more people up, then with more health. Five seconds of rest, then everybody starts again at the other end. Whoever joins more than 8 seconds into a round watches until the next.
- **Hold out**, everybody together against waves of bots. Bots fill a squad of four. Wave 1 brings 5 attackers, each wave brings 2 more, and each extra person adds 2. Three come at once in the first wave and up to eight later. They start with 115 health and one bot level below the chosen one, gain 15 health a wave up to 250, and a bot level every three waves. Every fourth wave ends with a heavy attacker: larger, dressed in black, with the Avalanche, 600 health and 200 more for each extra person, slower, and worth 20 more coins. Bots in the squad play one level above the chosen one. A fallen squad member returns after 10 seconds, or when the wave ends. If all are down at once, the match is lost. Each wave held pays 12 coins, and a takedown pays 40% of the usual coins.
- When a match ends, everyone can vote for the next map. The host starts the round, on the map with the most votes. Without votes the same map comes again.
- Bots fill empty places. When someone joins, a bot gives up its place on the team that needs a person.
- Fighters return three seconds after going down, or six in Capture the flag, at the point with the most room around it, and are protected for a second and a half.
- Health is 250 and starts to return after five seconds without a hit.
- Changing guns takes a third of a second. Magazines run out, but spare ammunition does not.

## Guns
| Gun | Kind | Damage | Shots per second | Magazine | Damage falls off |
|---|---|---|---|---|---|
| K7 Sidearm | Pistol | 32 | 5.5 | 14 | 14 to 34 m |
| Wasp SMG | Submachine gun | 17 | 14 | 32 | 11 to 28 m |
| Kestrel Rifle | Assault rifle | 24 | 10 | 30 | 26 to 60 m |
| Trident Burst | Burst rifle | 28 | 15 | 27 | 32 to 70 m |
| Breaker 12 | Shotgun | 15 x 9 | 1.25 | 7 | 7 to 20 m |
| Avalanche LMG | Light machine gun | 22 | 11.5 | 80 | 30 to 70 m |
| Ridgeline DMR | Marksman rifle | 63 | 3.1 | 12 | 50 to 100 m |
| Longline Sniper | Sniper rifle | 130 | 0.85 | 5 | 120 to 200 m |
| Sluice Launcher | Rocket launcher | 135 | 0.9 | 2 | 1 to 5 m |
| Arc Lance | Energy beam | 10 | 20 | 100 | 16 to 26 m |

Every fighter has 250 health, and no single shot takes all of it. Health grows back after five seconds without being hit.

Headshots do more. Standing still, crouching and aiming tighten the spread, and the crosshair shows the real spread. The launcher's damage falls with distance from the blast and it hurts its owner less than others.

## Grenades, sliding, medical kits and radar
- Two grenades each life. They go off after 2.2 seconds, do up to 200 damage and fade out by 7 metres. A marker warns of one nearby. In gun game there are none.
- Pointing out: an enemy under the crosshair and in plain sight shows to team mates, through walls and on the radar, for 4 seconds. If a team mate takes them down, whoever pointed earns 5 coins. A marked place shows for 8 seconds, and the two nearest bots without a fight, a flag or a wound go there. The host checks every mark: nobody can point through a wall, at a team mate or faster than once in 0.8 seconds
- Everyone has one smoke grenade each life, and a medical kit gives it back. The cloud is 3.3 metres wide each way and lasts 11 seconds. It hides people from players, bots, aiming help, name tags and calls alike. Bots throw theirs when badly hurt or when they carry a flag.
- A close strike with the gun in hand does 130 damage within 2.2 metres, so two take down a fighter with full health. It works while reloading and with an empty magazine, makes no noise far away and does not show on the radar. Bots use it too, sooner at higher skill. In gun game it counts as a takedown but does not hand over the next gun.
- Crouching during a sprint starts a short slide.
- A medical kit restores 110 health at once and returns 20 seconds later.
- Red barrels with black and yellow stripes hold fuel. They explode after 45 damage, count as a takedown for whoever shot them, and return after 30 seconds. Blue barrels are only cover.
- The radar shows the map's shape, team mates, and enemies who have just fired.

## Levels and goals
- Coins earned by playing also count towards a level, from 1 to 99, with eight titles. Level 2 needs 120 and each level needs 120 more than the last one did. Reaching a level pays coins. Levels never change health, damage or guns.
- Every match gives each player three goals of their own. Each pays 20 to 40 coins once.

## Awards
When a match ends, up to six fighters get an award for what they did best: longest run in one life, headshots, longest shot, close strikes, assists or damage. Each needs a minimum, nobody gets two, and bots can win them. It pays a player 15 coins.

## Gun mastery
Takedowns are counted for each gun, practice excepted. 10, 40, 120 and 300 give bronze, silver, gold and master, and pay 30, 60, 120 and 250 coins once each. Ranks change nothing about the gun.

## Bots
Easy, Normal, Hard and Merciless change reaction time, aim error, turning speed and how long they hold the trigger. They see about 150 degrees ahead, pick guns that suit the distance, strafe, keep their gun's preferred range and back off when hurt. They never see through walls.

There are four kinds, shared equally between the teams: steady, rusher, marksman and flanker. They like different guns, distances and cover, and flankers most often go round to attack from the side. None of them hits harder or aims better than another. Bots on a team tell each other where enemies are within 26 metres, and run from live grenades.

## Aiming help
Touch and controller players meet people with a mouse, so they get a little help. Within 40 metres, or 60 while aiming, the view turns up to 45% slower over an enemy in plain sight and follows them gently while the player is steering, walking or shooting. It aims for the body, never the head, and never moves by itself. Settings, Controls turns it off.

## Practice range
Opens from the main menu on the chosen map. Half the bots walk about, half stand still, and none shoot. Grenades refill. Each hit shows its damage, the health left and the distance. It pays no coins and counts towards nothing.

## Maps
| Map | Character |
|---|---|
| Old Town | Sunny streets on two levels, with stairways, arches, houses to fight through, balconies, a market and a harbour. The starting choice. |
| Turbine Hall | Indoors. A two-storey brick and steel hall with a raised deck, ringed by rooms and corridors. Tall windows let the sun in. |
| Switchyard | A mountain lodge in the snow. A timber building at each end, transformers, log piles and pines between them, long views. |
| Stillwater | A green valley. Two boathouses, a lake to wade through and a bridge across it. |
| Long Quay | A container port at close quarters. Containers to run through, and a route over the top joined by gangways, with a brick store at the back and a ship along the quay. |

Each map gives both teams the same chances.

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
| Slide | C while sprinting | B while sprinting | Down arrow button while sprinting |
| Throw a grenade | G | LB | Grenade button |
| Throw smoke | H | D-pad down | Cloud button |
| Close strike | V | R3 | Strike button |
| Point out to team | B, middle mouse | D-pad up | Pin button |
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
