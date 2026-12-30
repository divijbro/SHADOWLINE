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
| `assets/` | Generated textures, models, sound, and hand-written shaders |
| `tools/` | Generators for assets, levels and baked light |
| `tests/` | Automated tests, benchmark and screenshot tools |

## Decisions worth knowing
- **Missions are data.** An objective lists its target ids and effects. A test proves that every id exists in its level.
- **Saves are defensive.** JSON with a SHA-256 checksum, written to a temporary file, verified, then renamed. The previous save is kept as a backup and used if the main file is damaged. Old versions are migrated.
- **Hardware rules are pure functions.** `Hardware.recommend()` takes a description of a machine, so tests cover GPUs we do not own.
- **Light is gameplay.** Exposure is computed from lamps and ray casts on the CPU, so stealth behaves the same on every renderer and preset.
- **Baked light.** Interior bounce light is ray-traced offline into a 3D grid per level and read by the surface shader with one texture sample. It costs almost nothing, so even the lowest preset has it. It covers the two interior missions, and only lamps that never switch.
- **Levels are generated.** `tools/build_levels.gd` places parts, merges static geometry into chunks for culling, adds occluders and bakes navigation.
- **Loading is threaded**, behind a mission briefing.

## Rendering paths
| Renderer | Used on | Graphics API |
|---|---|---|
| Forward+ | macOS, Windows | Metal, Vulkan, Direct3D 12 |
| Mobile | iPad, Android | Metal, Vulkan |
| Compatibility | Fallback, safe mode, most virtual machines | OpenGL 3.3, OpenGL ES 3.0, or ANGLE |
