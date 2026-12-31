# SHADOWLINE

A fast first-person arena shooter. Ten guns, all unlocked for everyone from the first second. Fight bots on your own, or play with friends in the same match across Mac, iPad, Windows and Android.

![A fight in Old Town](Documentation/SCREENSHOTS/match_old_town.jpg)

| | |
|---|---|
| ![The square of Old Town](Documentation/SCREENSHOTS/town_square.jpg) | ![A fuel barrel goes up](Documentation/SCREENSHOTS/match_fuel_barrel.jpg) |
| ![Turbine Hall](Documentation/SCREENSHOTS/match_turbine_hall.jpg) | ![Through the sniper scope at Switchyard](Documentation/SCREENSHOTS/match_switchyard.jpg) |
| ![Stillwater in the morning](Documentation/SCREENSHOTS/stillwater.jpg) | ![The heavy attacker of a fourth wave in Hold out](Documentation/SCREENSHOTS/hold_out.jpg) |
| ![Crates on the harbour wall of Old Town](Documentation/SCREENSHOTS/town_harbour.jpg) | ![Inside the lodge at Switchyard](Documentation/SCREENSHOTS/lodge.jpg) |
| ![Carrying a flag in Old Town](Documentation/SCREENSHOTS/capture_the_flag.jpg) | ![Long Quay, the container port](Documentation/SCREENSHOTS/long_quay.jpg) |
| ![Watching a teammate in Showdown](Documentation/SCREENSHOTS/showdown.jpg) | ![The player of the match](Documentation/SCREENSHOTS/player_of_the_match.jpg) |

*Captured from the game with software OpenGL, on a machine with no graphics card.*

## Play
Download from [Releases](https://github.com/divijbro/SHADOWLINE/releases). Version 2.0.0, described here, is not published yet: the downloads there are the earlier story game.

| Platform | File | Tested |
|---|---|---|
| macOS | `SHADOWLINE-2.0.0-macOS.zip` | Test build starts on an Apple M5 and passes an automated match, without a window. Not played by a person yet |
| Windows | `SHADOWLINE-2.0.0-Windows-x86_64.zip`, or `arm64` | x86_64 test build made. It plays matches under Wine on Linux, and has never run on real Windows |
| Android | `SHADOWLINE-2.0.0-Android.apk` | Test build made, never run on a device |
| iPad | `SHADOWLINE-2.0.0-iPad-Xcode.zip` | 2.0.0 not yet built. You must sign it in Xcode |

The builds are not signed by Apple or Microsoft, so expect a warning on first launch. Each download explains what to do. The first launch also takes longer while graphics are prepared.

**Virtual machine or graphics trouble?** Use the `Safe Mode` launcher in the Mac and Windows downloads. See [virtual machines](Documentation/PLATFORM_REQUIREMENTS.md#virtual-machines).

## Features
- Ten guns with nothing to unlock, changed at any moment: pistol, submachine gun, two rifles, shotgun, machine gun, marksman rifle, sniper, rocket launcher and energy beam
- Team deathmatch, free for all, gun game, zones, capture the flag, Showdown (one life a round) and Hold out (everyone together against waves of bots), for up to 12 fighters
- Bots at four skill levels, which fill every empty place, work as a team and attack from the side
- A practice range with targets that never shoot back
- Five maps: Old Town with its streets and stairways, Turbine Hall indoors, Switchyard in the snow, Stillwater, a green valley with a lake, and Long Quay, a container port
- 250 health with a clear bar, medical kits, grenades, fuel barrels, sliding and a radar
- Gun rules such as snipers only, three goals in every match, player levels, mastery ranks for each gun, and a locker of uniforms and gun finishes bought with coins you earn by playing
- Day and night, and weather from clear skies to thunderstorms, the same for everyone in the match
- Matches shared between Mac, iPad, Windows and Android, on one network or by address
- Keyboard and mouse, controller or touch, with gentle aiming help for the last two
- Seven graphics profiles, chosen automatically for your hardware
- No account, advertising or tracking

Playing over the internet needs the host to open UDP port 47810 on their router, or a UDP tunnel. Friends can type its address with the port, such as `play.example.com:5000`. There is no matchmaking server yet. See [KNOWN_ISSUES](Documentation/KNOWN_ISSUES.md).

## Repository
| Folder | Contents |
|---|---|
| [`Mac/`](Mac) | macOS files, and the shared game in `Mac/Project` |
| [`iPad/`](iPad), [`Windows/`](Windows), [`Android/`](Android) | What differs on each platform: settings, layouts, build scripts, tests |
| [`Documentation/`](Documentation) | Design, architecture, performance, testing and builds |

There is one game, built four ways. Start with [TECHNICAL_ARCHITECTURE](Documentation/TECHNICAL_ARCHITECTURE.md) and [BUILD_INSTRUCTIONS](Documentation/BUILD_INSTRUCTIONS.md). Made with Godot 4.7.2; [ENGINE_DECISION](Documentation/ENGINE_DECISION.md) says why.

## Licence
All rights reserved. You may view this repository and play the released builds for personal, non-commercial use. Third-party components keep their own licences. See [LICENSE](LICENSE).
