# macOS

This folder also holds the shared game, in [`Project`](Project), which every platform builds from.

| Folder | Contents |
|---|---|
| `Project/` | The game |
| `Configuration/` | macOS export settings: universal app, ad-hoc signed |
| `UI/` | Interface scale and margins |
| `Platform_Specific/` | Safe mode launcher and first-launch notes, shipped with the app |
| `Build/` | `build.sh`, and `common.sh`, which every platform's script uses |
| `Tests/` | `run_tests.sh` for all automated tests, `benchmark.sh` for performance |

**Status:** built, tested and measured on an Apple M5 Mac. Not run on an Intel Mac. Not notarised.
