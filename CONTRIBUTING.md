# Contributing

This project is all rights reserved, so please open an issue before writing any code. By sending a change you agree that it may be used in the game.

## Reporting a problem
Include your device, operating system, the graphics preset, and the hardware line at the bottom of Settings, Graphics. Say whether safe mode helps.

## Working on the code
1. Set up the tools in [BUILD_INSTRUCTIONS](Documentation/BUILD_INSTRUCTIONS.md).
2. Branch from `main`. It should always build and pass its tests.
3. Change the shared game in `Mac/Project`. Change platform profiles in their own folders, then run `python3 Mac/Project/tools/platforms.py sync`.
4. Run `Mac/Tests/run_tests.sh`. It must end with `ALL TESTS PASS`.
5. Open a pull request that says what changed and how you tested it.

## Rules
- Never commit signing keys, passwords, `export_presets.cfg`, `export_credentials.cfg` or anything from `Build/output`.
- Use only original assets or ones with a licence that allows it, and record that in [LICENSE](LICENSE).
- Do not claim a platform works unless the game ran on it.
- Keep the top level as it is: four platform folders, `Documentation`, and the four files beside them.
