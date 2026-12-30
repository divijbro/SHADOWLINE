# Performance targets and results

## Targets
| Device class | Preset | Target |
|---|---|---|
| Minimum specification, 8 GB laptop, older phone | Mobile Low, Desktop Low | 30 fps |
| Capable phone or tablet | Mobile High | 60 fps |
| Capable desktop | Desktop Medium and up | 60 fps or more |

## Measured results
**Machine:** MacBook with Apple M5 (10 CPU cores, 8 GPU cores), 16 GB, macOS 27.3, on battery. Version 1.0.0 built app, 1920 x 1080 window, 30 December 2026.

| Preset | Renderer | 3D scale | Average fps | Slowest view | 95th percentile frame | GPU memory | Peak app memory |
|---|---|---|---|---|---|---|---|
| Mobile Low | Compatibility | 60% | 571 | 456 fps | 2.3 ms | 127 MB | 589 MB |
| Mobile Low | Mobile | 60% | 969 | 810 fps | 1.3 ms | 231 MB | 571 MB |
| Mobile High | Mobile | 80% | 474 | 299 fps | 3.4 ms | 330 MB | 686 MB |
| Desktop Low | Forward+ | 75% | 285 | 206 fps | 5.0 ms | 337 MB | 692 MB |
| **Desktop Medium** (recommended here) | Forward+ | 77% | 178 | 125 fps | 8.3 ms | 399 MB | 805 MB |
| Desktop High | Forward+ | 100% | 104 | 72 fps | 14.1 ms | 596 MB | 1025 MB |
| Desktop Ultra | Forward+ | 100% | 42 | 29 fps | 33.2 ms | 1193 MB | 1895 MB |

On this Mac every preset up to Desktop High meets 60 fps. **Desktop Ultra does not**: it needs a stronger GPU.

### Loading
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
