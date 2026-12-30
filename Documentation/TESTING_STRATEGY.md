# Testing strategy

Run everything with `Mac/Tests/run_tests.sh`. To test a built app instead of the project:

```bash
APP="$PWD/Mac/Build/output/app/SHADOWLINE.app/Contents/MacOS/SHADOWLINE" Mac/Tests/run_tests.sh
```

## What runs
| Test | What it proves |
|---|---|
| `unit` | 243 checks: saves, damaged files and backups, migration, progression, settings, launch options, hardware rules, virtual GPU detection, mouse and stick maths, sight and hearing, combat, going down and retrying, pause, touch layouts, and that every mission target exists in its level |
| `playthrough` (one per mission) | A bot walks each mission from start to end with the real controller, navigation and interaction ray, reloads from a checkpoint half way, and must finish. Mission 4 must reach the ending. |
| `render_check` | Draws two views of every level and fails if one is blank, too dark or blown out. Runs on Forward+, Mobile, Compatibility with no sound device, and Compatibility through ANGLE, at different window shapes. |
| `platforms.py check` | The game's copies of the platform profiles match the platform folders |
| `Windows/Tests/check_build.sh` | Contents and architecture of both zips |
| `Android/Tests/check_apk.sh` | Signature, architectures, permissions, alignment |
| `iPad/Tests/check_project.sh` | The Xcode project compiles for iPad hardware, unsigned |

The tests live inside the game, so they run in the shipped builds too. `Windows/Tests/run_on_windows.ps1` does that on Windows, and has not been run yet.

## Results for 1.0.0
| Platform | Built | Checked without running | Run |
|---|---|---|---|
| macOS, Apple silicon | Yes | Yes | **Yes: all automated tests, on one Apple M5 Mac** |
| macOS, Intel | Yes, universal app | Yes | No |
| Windows x86_64 and arm64 | Yes | Yes | No |
| Android | Yes, signed APK | Yes | No device or emulator |
| iPad | Yes, Xcode project | Yes, compiles for hardware | No device. Simulator: not run, see [KNOWN_ISSUES](KNOWN_ISSUES.md) |
| Virtual machine | Same builds | OpenGL path tested on real hardware | No |

## What automated tests do not cover
- The bot cannot be hurt and takes the direct route. It proves missions can be finished, not that they are fun or fairly balanced. No person has yet played the campaign from start to finish.
- Controllers and touch are tested as logic, not by hand.
- The Mac's screen was locked throughout, so pictures were checked from captured frames.
- Falling back when a graphics API is missing is an engine feature, and is checked only as configuration. Each renderer was tested by selecting it.
