# iPad

Exports the shared game as an Xcode project. Apple requires you to sign it with your own account before it can run on an iPad.

| Folder | Contents |
|---|---|
| `Project/` | Pointer to the shared game, and a preview script |
| `Configuration/` | Export settings: iPad only, landscape. The team ID is a placeholder |
| `UI/` | Interface scale and margins |
| `Touch_Controls/` | Button layout for the squarer iPad screen, as fractions of the safe area |
| `Platform_Specific/` | Signing steps, shipped with the Xcode project |
| `Build/` | `build.sh`; add `simulator` to also compile an Intel simulator app |
| `Tests/` | `check_project.sh` compiles for iPad hardware without signing |

**Status:** exported, and compiles for iPad hardware unsigned. **Not yet run on an iPad or in the simulator.** See [KNOWN_ISSUES](../Documentation/KNOWN_ISSUES.md).
