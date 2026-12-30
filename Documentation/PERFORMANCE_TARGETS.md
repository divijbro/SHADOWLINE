# Performance targets and results

## Targets
| Device class | Preset | Target |
|---|---|---|
| Minimum specification, 8 GB laptop, older phone | Mobile Low, Desktop Low | 30 fps |
| Capable phone or tablet | Mobile High | 60 fps |
| Capable desktop | Desktop Medium and up | 60 fps or more |

## Version 2.0.0: memory by profile
Measured on 30 December 2026 with `tests/bench.gd` on a cloud computer **without a graphics card**, OpenGL Compatibility renderer, 640 x 360, 30% 3D scale. Memory figures are useful. Frame rates from this machine say nothing about a real GPU, so they are not listed. **No frame rate has been measured for 2.0.0 on any real device**, and the 30 and 60 fps targets are unproven for it.

| Preset | Textures used | Peak texture memory | Peak graphics memory | Engine memory | Triangles in the two maps, objects and buildings only |
|---|---|---|---|---|---|
| Mobile Low | Standard | 97 MB | 141 MB | 111 MB | 73 to 83 thousand at the lowest detail |
| Desktop Medium | Standard | 133 MB | 176 MB | 112 MB | 306 to 369 thousand at full detail |

- These runs include the realistic soldiers and the scanned objects.
- Triangle totals leave out soldiers (about 14,000 each up close, 730 far away), terrain and trees, and shadows draw objects again.
- Desktop Medium made up to 3,400 draw calls outdoors on this machine. That is the first thing to check on a weak computer.
- Engine memory is what Godot reports for itself. The driver, compiled shaders and system libraries come on top.
- Numbers rise with screen resolution, and the Mobile and Forward+ renderers use more than Compatibility.
- Desktop High used 615 MB of graphics memory before the soldiers and scanned objects were added. It has not been measured since. Desktop Low, Mobile High and Ultra were not run.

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
