# Build instructions

Builds are made on a Mac. Results go to `<Platform>/Build/output`, which git ignores.

## Tools
| Tool | Needed for |
|---|---|
| [Godot 4.7.2 stable](https://godotengine.org/download) and its export templates | Everything |
| Python 3 | Everything |
| JDK 17, Android build-tools and platform-tools | Android |
| Xcode | iPad |
| Blender 5.2, NumPy, Pillow | Only to regenerate art and sound |

Set `GODOT` if it is not in `/Applications/Godot.app`. Android reads `JAVA_HOME` and `ANDROID_HOME`. The iPad script uses `/Applications/Xcode.app` through `DEVELOPER_DIR`, so `xcode-select` does not need to change.

## Run from source
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path Mac/Project --import
```
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path Mac/Project
```

## Build
| Platform | Command | Result |
|---|---|---|
| macOS | `Mac/Build/build.sh` | Universal app, zipped |
| Windows | `Windows/Build/build.sh` | One zip each for x86_64 and arm64 |
| Android | `Android/Build/make_key.sh` once, then `Android/Build/build.sh` | Signed APK |
| iPad | `iPad/Build/build.sh` | Xcode project, zipped |

Each script checks that the platform profiles are current, writes `export_presets.cfg`, exports, and refuses a build that contains your user name, a private key or an access token.

After changing `UI/profile.json` or `Touch_Controls/layout.json`:
```bash
python3 Mac/Project/tools/platforms.py sync
```

## Android signing key
`make_key.sh` creates the key in `~/SHADOWLINE-signing`, outside the repository. **Back that folder up.** Android accepts an update only if it is signed with the same key, and a lost key cannot be recovered. Set `SHADOWLINE_SIGNING` to use another folder.

## Regenerate content
Only needed after changing the generators in `Mac/Project/tools`. Run each through `res://tools/run.tscn`:

| Step | Tool |
|---|---|
| Textures, sound, models | `tools/assets/make_textures.py`, `make_audio.py`, `make_models.py` (the last inside Blender) |
| Soldiers and scanned objects | `tools/assets/people.py ROCKETBOX_FOLDER`, `tools/assets/props.py DOWNLOAD_FOLDER` (both need `pip install bpy pillow`) |
| Meshes | `run.tscn -- build_kit` |
| Levels | `run.tscn -- build_levels` |
| Baked light, after every level change | `run.tscn -- bake_light` |
