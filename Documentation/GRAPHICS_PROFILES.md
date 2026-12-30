# Graphics profiles

| | Mobile Low | Mobile High | Desktop Low | Desktop Medium | Desktop High | Desktop Ultra |
|---|---|---|---|---|---|---|
| Resolution scale | 60% | 80% | 75% FSR | 77% FSR | 100% | 100% |
| Antialiasing | Off | 2x MSAA | Off | 2x MSAA | 2x MSAA | 4x MSAA |
| Shadow map | 1024 | 2048 | 2048 | 2048 | 4096 | 8192 |
| Sun or moon shadows | No | Yes | Yes | Yes | Yes | Yes |
| Lamps casting shadows | 1 | 2 | 2 | 4 | 6 | 10 |
| Textures | 1K | 1K | 1K | 1K | up to 4K | up to 4K |
| Surface detail | Low | Medium | Medium | Medium | High | High |
| Room reflections (probes) | No | Yes | Yes | Yes | Yes | Yes |
| Depth of field (menu and after a takedown) | No | No | No | Yes | Yes | Yes |
| Sharpening | None | Light | Light | Light | Light | Light |
| Baked bounce light | Yes | Yes | Yes | Yes | Yes | Yes |
| Ambient occlusion | No | No | No | Yes | Yes | Yes |
| Volumetric haze | No | No | No | Yes | Yes | Yes |
| Screen-space reflections | No | No | No | No | Yes | Yes |
| Real-time global illumination | No | No | No | No | No | Yes |
| Detail distance | 55% | 80% | 80% | 100% | 125% | 160% |
| Particles | 30% | 60% | 50% | 100% | 100% | 150% |
| Frame rate cap | 30 | 60 | None | None | None | None |
| Adaptive resolution | On | On | Off | Off | Off | Off |

Baked light covers the interior levels, including Turbine Hall. Every preset can be chosen on any machine.

| Platform | Presets meant for it |
|---|---|
| Mac | Desktop Medium on M-series, High on Pro, Ultra on Max and Ultra |
| iPad | Mobile High, or Mobile Low on older models |
| Windows, integrated graphics | Desktop Low |
| Windows, graphics card | Desktop Medium, High or Ultra |
| Android | Mobile Low or Mobile High |

## High-resolution mode
**Settings, Graphics, Textures** has two choices: Standard (1K), and High resolution (up to 4K). Each set is stored separately and only the one in use is loaded, so machines with 8 GB never pay for the other. Someone with a stronger laptop, tablet or phone can switch it on by itself, without changing the rest of the preset. The memory each one uses is in [PERFORMANCE_TARGETS](PERFORMANCE_TARGETS.md).

## Effects that can be set one by one
Each of these is "From preset" until the player changes it: textures, surface detail, shadows, antialiasing (FXAA, MSAA, TAA), reflections, bloom, ambient occlusion, bounced light, volumetric haze, depth of field, motion blur, sharpening and film grain. Resolution scale, frame rate limit, adaptive resolution, field of view and brightness are separate too. Effects the current renderer cannot draw are not listed.

Motion blur is off in every preset, and leaves the middle of the view sharp. Depth of field never runs during play.

## How a preset is recommended
The rules are in `Mac/Project/core/hardware.gd`.

1. A virtual or software GPU always gets Mobile Low at 40% resolution.
2. Phones and tablets get Mobile High with a modern graphics API, six or more cores and about 6 GB of memory. Otherwise Mobile Low.
3. Computers are ranked by GPU family first. Then a low core count, little memory or an old graphics API can only lower the result.

Memory alone never decides. A strong GPU with 4 GB of memory is held at Desktop Low, and 64 GB of memory does not lift an integrated GPU.

| Example | Recommended |
|---|---|
| Apple M1 with 8 GB, Apple M5 | Desktop Medium |
| Apple M3 Max, RTX 4090 | Desktop Ultra |
| GTX 1650 | Desktop Medium |
| Intel UHD 620, Intel Iris Xe | Desktop Low |
| Any GPU through OpenGL | Desktop Low |
| VMware, VirtualBox, Parallels, llvmpipe | Mobile Low at 40% |

These examples are automated tests of the rules, not runs on that hardware.

## Virtual machines
Safe mode combines the OpenGL renderer, Mobile Low and 40% resolution. Start it from the launcher beside the game or from Settings, Graphics. More help is in [PLATFORM_REQUIREMENTS](PLATFORM_REQUIREMENTS.md#virtual-machines).

## What each renderer can do
| | Forward+ | Mobile | Compatibility |
|---|---|---|---|
| Photographed surfaces, snow and sky | Yes | Yes | Yes |
| Baked light with soft reflections | Yes | Yes | Yes |
| Reflection probes | Yes | Yes | Yes |
| Depth of field, FXAA | Yes | Yes | No |
| Ambient occlusion, screen reflections, volumetric haze, real-time bounce light, TAA | Yes | No | No |

Godot has no contact-shadow setting. Ambient occlusion does that job where it runs.

## Techniques in use
- Surfaces are lit physically from albedo, normal, roughness, metal and occlusion maps, built from CC0 photographs ([list](THIRD_PARTY_ASSETS.md))
- Shader levels of detail: Low skips the extra samples, Medium breaks up tiling, High adds close-up grain and one step of parallax
- Swaying trees, driven by gusts that cross the valley
- Mesh levels of detail, distance culling and baked occluders
- GPU texture compression with mipmaps: BC on desktop, ETC2 on mobile
- Threaded level loading behind the briefing screen
- Adaptive resolution when frames run late, standing in for the thermal API Godot does not have
- There is no texture streaming in Godot 4.7. Texture memory is held down by size and compression.
