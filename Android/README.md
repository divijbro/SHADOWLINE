# Android

Builds the shared game as one signed APK for 64-bit phones and tablets.

| Folder | Contents |
|---|---|
| `Project/` | Pointer to the shared game, and a preview script |
| `Configuration/` | Export settings: arm64 and x86_64, landscape, network and vibration permissions only |
| `UI/` | Interface scale and margins |
| `Touch_Controls/` | Button layout for wide phone screens, as fractions of the safe area |
| `Platform_Specific/` | Installation notes |
| `Build/` | `make_key.sh`, once, then `build.sh` |
| `Tests/` | `check_apk.sh`; add `install` to run it on a connected device |

The signing key lives outside the repository. See [BUILD_INSTRUCTIONS](../Documentation/BUILD_INSTRUCTIONS.md#android-signing-key).

**Status:** built, signed and inspected. **Not yet run on a device or emulator.**
