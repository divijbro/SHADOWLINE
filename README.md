# SHADOWLINE

A first-person stealth-action game about one engineer, a dead power line, and the machines that guard it. Light gives you away. Stay in the dark, knock out the lamps, and bring the valley back before morning.

![The switchyard at Kessrin Pass](Documentation/SCREENSHOTS/last_light_switchyard.jpg)

| | |
|---|---|
| ![Turbine hall](Documentation/SCREENSHOTS/long_gallery_turbine_hall.jpg) | ![Summit array](Documentation/SCREENSHOTS/shadowline_array.jpg) |
| ![Flooded sluice](Documentation/SCREENSHOTS/undertow_sluice.jpg) | ![The core](Documentation/SCREENSHOTS/shadowline_core.jpg) |

*Captured from the game on Desktop Ultra.*

## Play
Download from [Releases](https://github.com/divijbro/SHADOWLINE/releases).

| Platform | File | Tested |
|---|---|---|
| macOS | `SHADOWLINE-1.0.1-macOS.zip` | Yes, on an Apple M5 Mac |
| Windows | `SHADOWLINE-1.0.1-Windows-x86_64.zip`, or `arm64` | Built, not yet run |
| Android | `SHADOWLINE-1.0.1-Android.apk` | Built and signed, not yet run |
| iPad | `SHADOWLINE-1.0.1-iPad-Xcode.zip` | Compiles; you must sign it in Xcode |

The builds are not signed by Apple or Microsoft, so expect a warning on first launch. Each download explains what to do. The first launch also takes longer while graphics are prepared.

**Virtual machine or graphics trouble?** Use the `Safe Mode` launcher in the Mac and Windows downloads. See [virtual machines](Documentation/PLATFORM_REQUIREMENTS.md#virtual-machines).

## Features
- Four missions with checkpoints, upgrades and two endings
- Stealth driven by real light and sound
- Keyboard and mouse, controller, touch, or keyboard alone
- Six graphics presets, chosen automatically for your hardware
- No account, internet connection, advertising or tracking

## Repository
| Folder | Contents |
|---|---|
| [`Mac/`](Mac) | macOS files, and the shared game in `Mac/Project` |
| [`iPad/`](iPad), [`Windows/`](Windows), [`Android/`](Android) | What differs on each platform: settings, layouts, build scripts, tests |
| [`Documentation/`](Documentation) | Design, architecture, performance, testing and builds |

There is one game, built four ways. Start with [TECHNICAL_ARCHITECTURE](Documentation/TECHNICAL_ARCHITECTURE.md) and [BUILD_INSTRUCTIONS](Documentation/BUILD_INSTRUCTIONS.md). Made with Godot 4.7.2; [ENGINE_DECISION](Documentation/ENGINE_DECISION.md) says why.

## Licence
All rights reserved. You may view this repository and play the released builds for personal, non-commercial use. Third-party components keep their own licences. See [LICENSE](LICENSE).
