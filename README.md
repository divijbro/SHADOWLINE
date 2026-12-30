# SHADOWLINE

A fast first-person arena shooter. Ten guns, all unlocked for everyone from the first second. Fight bots on your own, or play with friends in the same match across Mac, iPad, Windows and Android.

![A match in the Switchyard](Documentation/SCREENSHOTS/match_switchyard.jpg)

| | |
|---|---|
| ![Turbine Hall](Documentation/SCREENSHOTS/match_turbine_hall.jpg) | ![A fighter](Documentation/SCREENSHOTS/match_fighter.jpg) |
| ![Ridgeline marksman rifle](Documentation/SCREENSHOTS/match_marksman_rifle.jpg) | ![Touch controls](Documentation/SCREENSHOTS/match_touch_controls.jpg) |

*Captured from the game with software OpenGL, on a machine with no graphics card.*

## Play
Download from [Releases](https://github.com/divijbro/SHADOWLINE/releases). Version 2.0.0, described here, has not been built yet: the downloads there are the earlier story game.

| Platform | File | Tested |
|---|---|---|
| macOS | `SHADOWLINE-2.0.0-macOS.zip` | 2.0.0 not yet built |
| Windows | `SHADOWLINE-2.0.0-Windows-x86_64.zip`, or `arm64` | 2.0.0 not yet built |
| Android | `SHADOWLINE-2.0.0-Android.apk` | 2.0.0 not yet built |
| iPad | `SHADOWLINE-2.0.0-iPad-Xcode.zip` | 2.0.0 not yet built. You must sign it in Xcode |

The builds are not signed by Apple or Microsoft, so expect a warning on first launch. Each download explains what to do. The first launch also takes longer while graphics are prepared.

**Virtual machine or graphics trouble?** Use the `Safe Mode` launcher in the Mac and Windows downloads. See [virtual machines](Documentation/PLATFORM_REQUIREMENTS.md#virtual-machines).

## Features
- Ten guns with nothing to unlock, changed at any moment: pistol, submachine gun, two rifles, shotgun, machine gun, marksman rifle, sniper, rocket launcher and energy beam
- Team deathmatch, free for all, gun game and zones, for up to 12 fighters
- Bots at four skill levels, which fill every empty place
- Four maps: Old Town with its streets and stairways, Turbine Hall indoors, Switchyard in the snow, and Stillwater, a green valley with a lake
- 250 health with a clear bar, medical kits, grenades, sliding and a radar
- Day and night, and weather from clear skies to thunderstorms, the same for everyone in the match
- Matches shared between Mac, iPad, Windows and Android, on one network or by address
- Keyboard and mouse, controller or touch
- Seven graphics profiles, chosen automatically for your hardware
- No account, advertising or tracking

Playing over the internet needs the host to open UDP port 47810 on their router. There is no matchmaking server yet. See [KNOWN_ISSUES](Documentation/KNOWN_ISSUES.md).

## Repository
| Folder | Contents |
|---|---|
| [`Mac/`](Mac) | macOS files, and the shared game in `Mac/Project` |
| [`iPad/`](iPad), [`Windows/`](Windows), [`Android/`](Android) | What differs on each platform: settings, layouts, build scripts, tests |
| [`Documentation/`](Documentation) | Design, architecture, performance, testing and builds |

There is one game, built four ways. Start with [TECHNICAL_ARCHITECTURE](Documentation/TECHNICAL_ARCHITECTURE.md) and [BUILD_INSTRUCTIONS](Documentation/BUILD_INSTRUCTIONS.md). Made with Godot 4.7.2; [ENGINE_DECISION](Documentation/ENGINE_DECISION.md) says why.

## Licence
All rights reserved. You may view this repository and play the released builds for personal, non-commercial use. Third-party components keep their own licences. See [LICENSE](LICENSE).
