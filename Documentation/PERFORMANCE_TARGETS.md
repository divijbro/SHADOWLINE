# Performance targets and results

## Targets
| Device class | Preset | Target |
|---|---|---|
| Minimum specification, 8 GB laptop, older phone | Mobile Low, Desktop Low | 30 fps |
| Capable phone or tablet | Mobile High | 60 fps |
| Capable desktop | Desktop Medium and up | 60 fps or more |

## Version 2.0.0: memory by profile
Measured on 30 December 2026 with `tests/bench.gd` on a cloud computer **without a graphics card**, OpenGL Compatibility renderer, 640 x 360, 30% 3D scale. Memory figures are useful. Frame rates from this machine say nothing about a real GPU, so they are not listed. **No frame rate has been measured for 2.0.0 on any real device**, and the 30 and 60 fps targets are unproven for it.

| Preset | Textures used | Texture memory | All graphics memory | Engine memory | Triangles, indoor test | Triangles, 12 fighters |
|---|---|---|---|---|---|---|
| Mobile Low | Standard | 24 MB | 54 MB | 109 MB | 65 thousand | 336 thousand |
| Desktop Medium | Standard | 283 MB | 315 MB | 110 MB | 403 thousand | 790 thousand |
| Desktop High | High resolution | 586 MB | 615 MB | 110 MB | 1.17 million | not completed |

- Engine memory is what Godot reports for itself. It is not the whole app: the driver, compiled shaders and system libraries come on top.
- Numbers rise with screen resolution, and the Mobile and Forward+ renderers use more than Compatibility.
- Triangle counts were taken just before large scenery was exempted from occlusion culling, so they are now somewhat higher.
- These runs came before the realistic soldiers. Each soldier has about 14,000 triangles up close and 730 far away, and the uniforms add texture memory, so real figures are higher. They have not been measured again.
- The Desktop High run was stopped by its time limit after the indoor test. Desktop Low, Mobile High and Ultra were not run.

To repeat on a real device: `godot --path Mac/Project -- --tool=bench --preset=desktop_medium --out=FILE`.

## Measured results, version 1.0.1 (before the graphics upgrade)
**Machine:** MacBook with Apple M5 (10 CPU cores, 8 GPU cores), 16 GB, macOS 27.3, on battery at 14%. Version 1.0.1 built app, 1920 x 1080 window, 30 December 2026.

| Preset | Renderer | 3D scale | Average fps | Slowest view | 95th percentile frame | GPU memory | Peak app memory |
|---|---|---|---|---|---|---|---|
| Mobile Low | Compatibility | 60% | 561 | 456 fps | 2.3 ms | 127 MB | 580 MB |
| Mobile Low | Mobile | 60% | 948 | 793 fps | 1.4 ms | 184 MB | 519 MB |
| Mobile High | Mobile | 80% | 462 | 290 fps | 3.5 ms | 260 MB | 587 MB |
| Desktop Low | Forward+ | 75% | 276 | 208 fps | 5.2 ms | 285 MB | 630 MB |
| **Desktop Medium** (recommended here) | Forward+ | 77% | 176 | 126 fps | 8.2 ms | 354 MB | 753 MB |
| Desktop High | Forward+ | 100% | 99 | 69 fps | 14.4 ms | 481 MB | 932 MB |
| Desktop Ultra | Forward+ | 100% | 40 | 29 fps | 34.7 ms | 1109 MB | 1671 MB |

On this Mac every preset up to Desktop High meets 60 fps. **Desktop Ultra does not**: it needs a stronger GPU.

Average frame rates came out 1 to 5% lower than the 1.0.0 run earlier the same day. The cause was not investigated: more distant ground is now visible, and the battery was lower.

### Loading
The first-run times were measured on 1.0.0 and not repeated.

| | Time |
|---|---|
| Level load, caches warm | 0.03 to 0.08 s |
| First ever run on a Mac: start, load mission 1 and draw it, Desktop Medium | about 25 s |
| The same, Desktop Ultra | about 48 s |
| The same on later runs | about 5 to 7 s |

The first run is slow because macOS compiles the shaders once. The game says so on screen.

## How it was measured
`Mac/Tests/benchmark.sh` visits eight heavy viewpoints across the four missions, waits for each to settle, then times every frame for two seconds. The frame cap and vertical sync are off.

Limits of these numbers:
- The Mac's screen was locked, so frames were drawn in full but never shown. Real play adds the display's own overhead and is limited by its refresh rate.
- The viewpoints are fixed. The numbers do not capture brief hitches during play.
- No phone, tablet, Windows PC, Intel Mac or 8 GB machine was measured. The mobile presets ran on the Mac's GPU, so those rows say nothing direct about a phone.
