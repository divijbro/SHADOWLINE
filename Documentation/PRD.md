# Product requirements

> From version 2.0 SHADOWLINE is a multiplayer shooter, at the owner's request on 30 December 2026: no story mode, bots for now, changeable guns that everyone owns, and play across all platforms. The requirements below describe 1.0. See [GAME_DESIGN](GAME_DESIGN.md) for the current game.

## Product
SHADOWLINE is a single-player, first-person stealth-action game with a short story campaign. The player is a line engineer restoring power to a snowed-in valley while automated patrol machines guard the line. Action is abstract: the only opponents are machines, which are stunned and shut down, and there is no blood or injury.

## Audience
Players who like slow, tense stealth and a complete story in one sitting, on whatever device they own, including ordinary laptops with 8 GB of memory, tablets, phones and virtual machines.

## Requirements for 1.0

| Requirement | Status |
|---|---|
| A campaign playable from start to finish: four missions, two endings | Done; completed by an automated player in the built Mac app |
| Move, sprint, crouch, jump, interact, aim, fire | Done |
| Objectives, checkpoints, save and load, progression | Done |
| Machines that patrol, see, hear, search and hunt using navigation | Done |
| Main menu, New game, Continue, mission select, settings, pause, loading, credits | Done |
| Keyboard and mouse, controller, touch | Done; controller and touch not yet tried by hand on devices |
| Six graphics presets with an automatic recommendation | Done |
| macOS, Windows, Android and iPad from one codebase | Done; see [KNOWN_ISSUES](KNOWN_ISSUES.md) for what was run where |
| Playable in virtual machines | Built and checked through the same renderers; not run inside a virtual machine |

## Out of scope for 1.0
Multiplayer, online accounts, in-app purchases, advertising, analytics, and translations. The game makes no network connections.
