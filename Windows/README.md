# Windows

Builds the shared game for 64-bit Windows on Intel or AMD, and on Arm. The Arm build also suits Windows virtual machines on Apple silicon Macs.

| Folder | Contents |
|---|---|
| `Project/` | Pointer to the shared game, and a preview script |
| `Configuration/` | Export settings for x86_64 and arm64 |
| `UI/` | Interface scale and margins |
| `Platform_Specific/` | Two safe mode launchers and player notes, shipped in each zip |
| `Build/` | `build.sh`, run from a Mac |
| `Tests/` | `check_build.sh` inspects the zips; `run_on_windows.ps1` runs the built-in tests on a Windows PC |

**Status:** exported and inspected on a Mac. **Not yet run on Windows.** Not code-signed.
