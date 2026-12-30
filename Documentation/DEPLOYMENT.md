# Deployment

Builds are published on [GitHub Releases](https://github.com/divijbro/SHADOWLINE/releases), never in git history. Each release lists SHA-256 checksums.

## Making a release
1. Update the version in `Mac/Project/project.godot`, each `Configuration/export_*.cfg`, the build scripts and the [CHANGELOG](CHANGELOG.md). Raise Android's `version/code`.
2. Run the build script and tests for each platform.
3. Merge to `main`, tag it, and attach the files with a `SHA256SUMS.txt`.

## What players will see
| Platform | Without paid signing |
|---|---|
| macOS | Gatekeeper blocks the first launch. The player allows it in System Settings, Privacy & Security. |
| Windows | SmartScreen may warn. More info, then Run anyway. |
| Android | The player must allow installs from that source. |
| iPad | **Cannot be installed.** The Xcode project must be signed first. |

## What needs the owner
None of these were done, because each needs an account, payment or identity check.

| For | Needed |
|---|---|
| macOS without warnings | Apple Developer Program, a Developer ID certificate and notarisation |
| Your own iPad | A free Apple account in Xcode; the app then expires after a few days |
| TestFlight or App Store | Apple Developer Program |
| Windows without warnings | A code signing certificate |
| Google Play | A Play Console account and an App Bundle, which needs Godot's Gradle build |

## Before a store release
The release build includes the automated test tools behind the `--tool` launch option. They are harmless, but can be left out by adding `tests/*` to `exclude_filter`. Final bundle identifiers, age ratings, privacy forms and store pictures are also still to do.
