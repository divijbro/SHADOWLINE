# Repository and builds

```mermaid
flowchart LR
  G["Mac/Project<br/>the game"]
  C["Each platform folder<br/>Configuration, UI, Touch_Controls"]
  S["platforms.py"]
  C --> S
  S -->|"profiles and export presets"| G
  G --> E["Godot export"]
  E --> M["macOS app zip"]
  E --> W["Windows zips"]
  E --> A["Android APK"]
  E --> I["iPad Xcode project"]
  K["Signing key<br/>outside the repository"] --> A
```
