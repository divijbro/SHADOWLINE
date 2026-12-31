# Testing strategy

Run everything with `Mac/Tests/run_tests.sh`. To test a built app instead of the project:

```bash
APP="$PWD/Mac/Build/output/app/SHADOWLINE.app/Contents/MacOS/SHADOWLINE" Mac/Tests/run_tests.sh
```

## What runs
| Test | What it proves |
|---|---|
| `unit` | 2,963 checks: the sky, sun, weather and how far each weather lets a fighter see, that every machine gets the same sky, graphics profiles, gun data and models, match rules, spawn points, refusal of impossible or malformed network messages, saves, damaged files and backups, migration, progression, settings, launch options, hardware rules, virtual GPU detection, mouse and stick maths, sight and hearing, combat, going down and retrying, pause, touch layouts, that every mission target exists in its level, and that outdoor ground stays within sensible heights |
| `playthrough` (one per mission) | A bot walks each mission from start to end with the real controller, navigation and interaction ray, reloads from a checkpoint half way, and must finish. Mission 4 must reach the ending. |
| `arena` (one per map) | A 90-second match between bots and an automated player. Bots must keep moving, takedowns must be counted, and nobody may leave the map |
| `menus` | Real key and mouse events go through the pause menu, settings and photo mode, and leave the match |
| `arena --host` and `--join` | Two copies of the game connect over the network and fight in one match. They do it again through `tools/bad_line.py`, which delays messages by 60 to 90 ms each way and loses 3% of them |
| `arena --leaves` and `--heir` | The host leaves in the middle of a match between three copies. The right one takes over, the third joins it, and names, teams, scores and the clock are kept |
| `render_check` | Draws two views of every level and fails if one is blank, too dark or blown out. Runs on Forward+, Mobile, Compatibility with no sound device, and Compatibility through ANGLE, at different window shapes. |
| `platforms.py check` | The game's copies of the platform profiles match the platform folders |
| `Windows/Tests/check_build.sh` | Contents and architecture of both zips |
| `Android/Tests/check_apk.sh` | Signature, architectures, permissions, alignment |
| `iPad/Tests/check_project.sh` | The Xcode project compiles for iPad hardware, unsigned |

The tests live inside the game, so they run in the shipped builds too. `Windows/Tests/run_on_windows.ps1` does that on Windows, and has not been run yet.

## Results for 2.0.0
Run on Linux in a cloud container with no graphics card, on 30 December 2026:
- All 2,963 unit checks, from the project (31 December).
- A bot match on each of the five maps, and the four old mission playthroughs.
- One match between two connected copies on the same machine, with the same time of day and weather on both.
- A match between three copies whose host left, also when its process was stopped at once, in teams, Hold out and Capture the flag.
- Pictures of all times of day and weathers, looked at by eye on software OpenGL. A smaller set was looked at on the Forward+ and Mobile renderers through a software Vulkan driver.
- Windows and macOS test builds were exported. The Windows game data was then played on Linux for a short bot match on two maps. The macOS app passed one match without a window on an Apple M5.
- The Windows program ran under Wine 9.0 on Linux on 30 December 2026, with `WINEDLLOVERRIDES=dinput8=` because Wine's own `dinput8` crashed it at the start. It passed a bot match, hosted a match for a Linux copy and joined one, both without a window, and drew six menu screens with a software OpenGL driver. A first try as guest failed one count because of a mistake in the check. With that corrected, a build of commit 3d59688 passed as guest.
- **Nothing has been run on real Windows, Android or iPad.**

## Results for 1.0.1
| Platform | Built | Checked without running | Run |
|---|---|---|---|
| macOS, Apple silicon | Yes | Yes | **Yes: all automated tests, on one Apple M5 Mac** |
| macOS, Intel | Yes, universal app | Yes | No |
| Windows x86_64 and arm64 | Yes | Yes | No |
| Android | Yes, signed APK | Yes | No device or emulator |
| iPad | Yes, Xcode project | Yes, compiles for hardware | No device. Simulator: not run, see [KNOWN_ISSUES](KNOWN_ISSUES.md) |
| Virtual machine | Same builds | OpenGL path tested on real hardware | No |

Both outdoor missions were also checked by eye through a full circle from two places each, on Desktop Medium, High and Ultra.

### Software rendering on Linux
A separate run on 30 December 2026 used the 1.0.0 project, not a packaged build, with Godot 4.7.2 for Linux in a cloud container with 4 CPU cores and no GPU. It reported that all 243 unit checks and all four mission playthroughs passed, and that the picture check passed for all eight views in safe mode at 803 x 417 on Mesa llvmpipe, a software OpenGL driver. This shows that software rendering works. It did not measure frame rate, and it is not a test of the Windows or Mac download inside a desktop virtual machine.

## What automated tests do not cover
- The bot cannot be hurt and takes the direct route. It proves missions can be finished, not that they are fun or fairly balanced. No person has yet played the campaign from start to finish.
- Controllers and touch are tested as logic, not by hand.
- The Mac's screen was locked throughout, so pictures were checked from captured frames.
- Falling back when a graphics API is missing is an engine feature, and is checked only as configuration. Each renderer was tested by selecting it.
