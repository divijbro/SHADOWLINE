# Technical architecture

Engine: Godot 4.7.2 stable, GDScript, Jolt physics. Diagrams are in [ARCHITECTURE_DIAGRAMS](ARCHITECTURE_DIAGRAMS/README.md).

## One game, four platform folders
The game exists once, in [`Mac/Project`](../Mac/Project). Each platform folder holds only what differs, and scripts join the two. Nothing is duplicated by hand and there are no symbolic links.

| In each platform folder | Used for |
|---|---|
| `Project/` | Mac: the game itself. Others: a note pointing to it |
| `Configuration/export_*.cfg` | Export settings, combined into Godot's `export_presets.cfg` at build time |
| `UI/profile.json` | Interface scale and margins |
| `Touch_Controls/layout.json` | Button positions (iPad and Android) |
| `Platform_Specific/` | Launchers and player notes shipped with the build |
| `Build/` | Build scripts. Results go to `Build/output`, which git ignores |
| `Tests/` | Checks for that platform |

`Mac/Project/tools/platforms.py sync` copies the profiles and layouts into `Mac/Project/platform/*.json`, which the game reads. Builds and tests fail if those copies are out of date.

## Inside the game project
| Folder | Contents |
|---|---|
| `core/` | Autoloads: event bus, settings, hardware detection, saves, audio, and `Game`, which owns screens and loading |
| `player/` | First-person controller, exposure, tool |
| `ai/` | Sentinel, Watcher, shared machine behaviour, and `perception.gd`, the sight and hearing rules |
| `missions/` | `campaign.gd`, the campaign as data, and the director that interprets it |
| `world/` | Doors, devices, lamps, water, effects, level lighting |
| `ui/` | Every screen, the HUD and touch controls |
| `levels/` | Generated scenes |
| `assets/` | Textures from CC0 photographs, generated models and sound, and hand-written shaders. `textures_hd` holds the high-resolution set |
| `tools/` | Generators for assets, levels and baked light |
| `tests/` | Automated tests, benchmark and screenshot tools |

## Matches
`arena/` holds everything a match needs.

| File | Job |
|---|---|
| `arsenal.gd` | Every gun as data, and the damage arithmetic |
| `arena_match.gd` | Who is playing, spawning, damage, score and clock |
| `arena_player.gd` | The local player: guns on top of the shared movement |
| `fighter.gd` | Bots on the host, and everyone else's figure everywhere |
| `announcer.gd` | Calls out lead changes, match point and the last minute, from each player's side |
| `net.gd` | Hosting, joining and every network message |
| `gun_model.gd`, `shapes.gd` | Guns built from parts in code |
| `wardrobe.gd` | Uniforms, gun finishes, their prices in coins, and what earns coins |
| `fighter_body.gd`, `human_rig.gd`, `own_hands.gd` | Soldiers: motion capture for legs and back, worked-out arms that reach for the gun |
| `gun_fx.gd`, `rocket.gd` | Tracers, marks, smoke, blasts |

A match against bots is a hosted match with nobody connected, so there is one set of rules. The host sends positions 20 times a second, about 36 bytes per fighter, and reliable messages for spawns, damage and takedowns. Players move themselves and report what they hit. The host checks who, whom, how much and how often before accepting it, and treats every incoming value as untrusted.

ENet carries the messages over UDP port 47810. It behaves the same on every platform Godot exports to, which is what makes mixed matches possible. Everyone must have the same version of the game.

## Sky and weather
| File | Job |
|---|---|
| `world/climate.gd` | Pure arithmetic: a plan (time of day, speed, weather, seed) and a match time give the whole state of the sky |
| `world/living_sky.gd` | Draws that state: light, sky, fog, rain, snow, water, lamps, wildlife and sound |
| `world/lake_water.gd`, `world/flag_pole.gd` | Open water with a shore, and flags |
| `shaders/weather.gdshaderinc` | What rain, puddles and cloud shadows do to every surface |
| `shaders/air.gdshader` | Rain, snow, dust and leaves as one mesh each, moved on the GPU |

**How it stays the same for everyone.** The host picks the plan and sends it once, when a player joins. The match clock is already in every position update. Everything else is worked out from those two, including the order of the weather and each lightning strike, so the sky adds no network traffic. A guest's clock eases towards the host's and jumps only when more than 1.5 seconds out.

**Roofs.** At the start of a match the game looks straight down on the map and stores the highest solid thing in each half metre. Rain, snow, splashes and wetness stop at that height, on every renderer.

**Cost.** The sky's colours change every 0.75 seconds, because each change makes the engine blur its reflection again. What moves every frame (sun, clouds, stars) reaches the shader another way that does not trigger that.

**Light by day and night.** One directional light is the sun by day and the moon by night. Two would double the cost of shadows. Outdoor lamps switch on at dusk, and in storms.

**Water.** The mesh stores the depth of the ground below it, so shallows, colour and foam need no depth buffer. All profiles reflect the sky and a painted version of the hills. Medium and up also trace the picture on screen for bridges and trees.

## Decisions worth knowing
- **Missions are data.** An objective lists its target ids and effects. A test proves that every id exists in its level.
- **Saves are defensive.** JSON with a SHA-256 checksum, written to a temporary file, verified, then renamed. The previous save is kept as a backup and used if the main file is damaged. Old versions are migrated.
- **Hardware rules are pure functions.** `Hardware.recommend()` takes a description of a machine, so tests cover GPUs we do not own.
- **Light is gameplay.** Exposure is computed from lamps and ray casts on the CPU, so stealth behaves the same on every renderer and preset.
- **Baked light.** Interior bounce light is ray-traced offline into a 3D grid per level and read by the surface shader with one texture sample. It costs almost nothing, so even the lowest preset has it. It covers the interior levels, and only lamps that never switch.
- **Levels are generated.** `tools/build_levels.gd` places parts, merges static geometry into chunks for culling, adds occluders and bakes navigation.
- **Loading is threaded**, behind a mission briefing.

## Graphics settings and memory
- **Presets are tables.** `core/settings.gd` holds one dictionary per preset. Anything the player sets by hand is laid over it in `_apply_choices`.
- **Two texture sets.** Materials point at the 1K files. `Kit.use_hd` swaps the same materials to `textures_hd` when the setting asks for it, and drops the references to the other set.
- **Light by height of the sun.** `world/climate.gd` holds six sets of colours, sun strength and exposure. The unit test `climate never jumps` limits how far any of them may move in half a second, so a stronger sun needs slower weather: a change now takes 40 seconds.
- **Shader level of detail.** The global shader value `surface_detail` (0 to 2) switches the costly parts of the surface and terrain shaders.
- **Objects that move** use `Kit.carried`, which fixes texture and wear to the object. World-anchored wear would slide across a walking fighter.
- **Reflection probes** are placed per room by the level builder and captured once.
- **Fighter movement** is worked out from speed, aim and stance alone, so the network sends no animation. Legs and back blend standing, walking and running motion capture. Two-bone corrections then keep feet on the ground in a crouch and hands on the gun. Twelve soldiers took 0.9 ms of processor time a frame on the cloud computer used for development.
- **One soldier** is one mesh, one material and about 14,000 triangles, with four lower levels of detail.
- **When the host leaves.** The host keeps everybody told who could take over: people on its local network, computers before phones. When the line breaks, each device works through that list in the same order. The first starts the match again from what it remembers (scores, zones, waves held, clock), and the others join it, trying each candidate for twelve seconds. Bots keep the places and scores of the others until they are back. Addresses from outside the local network are never passed on.
- **Chat** goes to the host, which checks the sender, cleans the text, limits it to five messages in ten seconds and passes it on.

## Rendering paths
| Renderer | Used on | Graphics API |
|---|---|---|
| Forward+ | macOS, Windows | Metal, Vulkan, Direct3D 12 |
| Mobile | iPad, Android | Metal, Vulkan |
| Compatibility | Fallback, safe mode, most virtual machines | OpenGL 3.3, OpenGL ES 3.0, or ANGLE |
