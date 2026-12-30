# Changelog

## 1.0.1, 30 December 2026
- Fixed a hard diagonal edge across the sky in mission 1. The slope that closes the valley had no height limit and rose about 1,900 m at the edge of the map, hiding part of the sky. Mission 4 had the same fault, and cut edges on its horizon.
- Added a test that keeps the ground within sensible heights.
- The source archive now includes the Android build scripts, which were missing from 1.0.0.

## 1.0.0, 30 December 2026
First release.

- Four-mission campaign with two endings, checkpoints, upgrades and three difficulty levels
- Sentinel and Watcher machines that react to light and sound
- Keyboard and mouse, controller and touch controls, with a full keyboard-only option
- Six graphics presets with automatic recommendation
- OpenGL fallback, safe mode and absolute mouse mode for virtual machines
- Baked bounce light in both interior missions
- Builds for macOS, Windows (x86_64 and arm64) and Android, and an Xcode project for iPad

Fixed before release: restarting from a checkpoint in the pause menu did nothing; a double click could start two loads; the first launch showed a black screen while shaders compiled.
