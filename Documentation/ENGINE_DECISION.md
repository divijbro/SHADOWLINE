# Engine decision

**Chosen: Godot 4.7.2.** Unreal Engine 5 can produce better pictures than this game has. Godot was chosen because one developer machine, an Apple M5 MacBook with 16 GB of memory, had to build and test all four platforms, and because the game also had to run on weak devices and virtual machines.

## Comparison
| | Unreal Engine 5 | Unity 6 | Godot 4.7 |
|---|---|---|---|
| **Best visual result** | Highest: Nanite, Lumen, film-quality tools | High, with HDRP on desktop | Good; below both at the top end |
| **8 GB devices** | Possible with heavy scaling down; its headline features are not aimed there | Good with URP | Good; this game peaks at about 0.6 to 0.8 GB on the presets meant for them |
| **Integrated graphics** | Poor with Lumen and Nanite; workable with them off | Good with URP | Good; has a separate OpenGL renderer for old and virtual GPUs |
| **Android** | Supported; large packages, high-end devices favoured | Strong, the most widely used | Supported; prebuilt template, no NDK or Gradle needed |
| **iPadOS** | Supported; Epic lists iPadOS 17 or later for 5.8 | Strong | Supported; exports an Xcode project |
| **macOS packaging** | Supported; Nanite on Apple silicon is still listed as beta | Supported | One command, universal app |
| **Editor memory** | Epic recommends 32 GB on Mac, minimum 16 GB | Unity recommends at least 8 GB, more for large projects | Small; ran comfortably on 16 GB beside Xcode |
| **Scalability** | Excellent on strong hardware, with a high floor | Excellent; two separate pipelines to choose between | Good; three renderers from one project |
| **Build requirements** | Very large install, long shader and C++ builds | Moderate install, account and licence activation | About 200 MB editor plus templates, no account |
| **Complexity** | Highest | Medium | Lowest; scenes and settings are text files that work well in git |
| **Cost** | Royalty above a revenue threshold | Paid tiers above a revenue threshold | Free, MIT licence |

Unreal and Unity figures come from their documentation, listed below. They were not installed or measured here. The other judgements are engineering opinion.

## Why not Unreal
On this Mac, Unreal would sit at Epic's minimum memory, with Nanite in beta. Four-platform packaging from one laptop would have used most of the effort, and virtual machines without modern graphics support would have been left out.

## Why not Unity
Unity 6 with URP was a credible choice, and is stronger on mobile. It needs an account and licence activation, which this project avoided, and its editor is closed source.

## What Godot costs us
- Lower peak realism: no Nanite, no hardware ray tracing in use, no virtual texturing.
- No texture streaming, so texture memory is controlled by resolution and compression instead.
- No thermal API. Mobile presets lower resolution when frames run late, which is what heat causes.
- Consoles need third-party porting.

## Sources
- [Epic: macOS development requirements](https://dev.epicgames.com/documentation/unreal-engine/macos-development-requirements-for-unreal-engine?lang=en-US)
- [Epic: iOS, iPadOS and tvOS development requirements](https://dev.epicgames.com/documentation/unreal-engine/ios-ipados-and-tvos-development-requirements-for-unreal-engine)
- [Unity 6 system requirements](https://docs.unity3d.com/6000.1/Documentation/Manual/system-requirements.html)
- [Godot system requirements](https://docs.godotengine.org/en/4.7/about/system_requirements.html)
