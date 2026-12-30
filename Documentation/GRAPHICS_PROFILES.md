# Graphics profiles

| | Mobile Low | Mobile High | Desktop Low | Desktop Medium | Desktop High | Desktop Ultra |
|---|---|---|---|---|---|---|
| Resolution scale | 60% | 80% | 75% FSR | 77% FSR | 100% | 100% |
| Antialiasing | Off | 2x MSAA | Off | 2x MSAA | 2x MSAA | 4x MSAA |
| Shadow map | 1024 | 2048 | 2048 | 2048 | 4096 | 8192 |
| Sun or moon shadows | No | Yes | Yes | Yes | Yes | Yes |
| Lamps casting shadows | 1 | 2 | 2 | 4 | 6 | 10 |
| Baked bounce light | Yes | Yes | Yes | Yes | Yes | Yes |
| Ambient occlusion | No | No | No | Yes | Yes | Yes |
| Volumetric haze | No | No | No | Yes | Yes | Yes |
| Screen-space reflections | No | No | No | No | Yes | Yes |
| Real-time global illumination | No | No | No | No | No | Yes |
| Detail distance | 55% | 80% | 80% | 100% | 125% | 160% |
| Particles | 30% | 60% | 50% | 100% | 100% | 150% |
| Frame rate cap | 30 | 60 | None | None | None | None |
| Adaptive resolution | On | On | Off | Off | Off | Off |

Baked light covers the two interior missions. Every preset can be chosen on any machine, and resolution scale, frame cap, adaptive resolution, field of view and brightness can be changed separately.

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

## Techniques in use
- Mesh levels of detail, distance culling and baked occluders
- GPU texture compression with mipmaps: BC on desktop, ETC2 on mobile
- Threaded level loading behind the briefing screen
- Adaptive resolution when frames run late, standing in for the thermal API Godot does not have
- There is no texture streaming in Godot 4.7. Texture memory is held down by size and compression.
