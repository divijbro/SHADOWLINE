# Performance targets and results

## Targets
| Device class | Preset | Target |
|---|---|---|
| Minimum specification, 8 GB laptop, older phone | Mobile Low, Desktop Low | 30 fps |
| Capable phone or tablet | Mobile Medium, Mobile High | 60 fps |
| Capable desktop | Desktop Medium and up | 60 fps or more |

## Version 2.0.0 on a real computer
MacBook Air with Apple M5, 16 GB, 1920 x 1080, 31 December 2026. A real match with eight fighters, midday, cloudy, six starting views on each map, drawn without a window at a fixed resolution. Vertical sync and putting the picture on the screen are not included. Average frames per second, with the slowest view in brackets where it was noted:

| Map | Low | Medium | High |
|---|---|---|---|
| Old Town | 207 | 148 (143) | 92 (89) |
| Turbine Hall | 180 | 140 (130) | 85 (79) |
| Switchyard | 161 | 113 (108) | 70 (67) |
| Stillwater | 165 | 113 (105) | 67 (61) |

Medium and High were measured on commit 64a2bda, Low earlier, on fb88c36.

Low draws at 75% of the resolution and Medium at 77%, High at 100%. Graphics memory: 571 to 589 MB on Medium, 973 to 1,016 MB on High.

**This computer has no fan and slows down under steady load.** So the resolution now drops a little when frames run late. Stillwater on High for 100 seconds:

| | Average | Slowest second |
|---|---|---|
| Automatic resolution, as players get it | 65 | 52, at 92 to 100% of the resolution |
| Fixed resolution, run straight after on the already hot computer | 56 | 43 |

The second run started hotter, so not all of the gap comes from the resolution.

A whole 8-minute match on Stillwater, High, 1080p, 8 fighters, automatic resolution, without a window, at 4c0e6c4: **66 frames a second on average, slowest second 48**. 95% of frames took 17.9 ms or less, 99% took 20.6 ms or less, and the longest took 43 ms. 65 of the 480 seconds were under 60.

| Minute | Average | Slowest second | Mean resolution |
|---|---|---|---|
| 1 | 69 | 62 | 1.00 |
| 2 | 70 | 60 | 1.00 |
| 3 | 64 | 56 | 1.00 |
| 4 | 61 | 48 | 0.92 |
| 5 | 65 | 53 | 0.90 |
| 6 | 63 | 52 | 0.88 |
| 7 | 69 | 56 | 0.84 |
| 8 | 68 | 54 | 0.82 |

The same match held at 60 frames a second averaged 59.7. 437 of the 480 seconds reached 60, 4 fell under 50, and the slowest was 45. The dips came in the minutes when the resolution was changing, because it rose again too early on the hot computer.

From 80dbc0d on, it waits longer before trying a size that was too much. The same match then averaged 59.8, never fell under 50, and changed resolution 7 times instead of 24. The slowest second was 53. 57 seconds were just under 60, compared with 43 before. The computer probably started a little cooler this time, so not all of the gain is certain.

The furnished rooms in the same version cost no measurable speed. Averages on Medium and High: Switchyard 113 and 71, Stillwater 114 and 65, Old Town 151 and 93, Turbine Hall 159 and 87. The Medium figure for Turbine Hall is too high, because one view was probably not showing the same picture.

Matches used to start below full resolution, at 0.92, because the slow frames of loading counted. From 1eeeb74 on they do not. Measured on 902d5c1 on Stillwater, High, held at 60: 1.00 in each of the first 60 seconds, 60.0 on average, slowest second 59. Frames arrived unevenly, 95% within 22.4 ms, with the engine's own limit and no vertical sync. With a window and vertical sync this has not been measured.

A whole 8-minute match on Switchyard with 82da28e, High, held at 60: 59.9 on average, slowest second 52, 20 of 480 seconds under 60. The resolution stayed at 1.00 for the first six minutes and then changed four times, never below 0.90. 
Hold out, the first two minutes with a78ff2b, held at 60: 60.0 on average on Old Town and Switchyard, on both High and Medium, slowest second 59, resolution unchanged. Attackers come a few at a time, so 4 to 8 fighters were standing.
Hold out for 8 minutes with 990f67f on Stillwater, High, 1080p, held at 60, after a five-minute rest: 59.8 on average, slowest second 52, 99 of 100 frames within 23 ms. Waves 1 to 6 held 60.0 at full resolution. Waves 7 to 9 averaged 59.7, 59.4 and 59.1, with the resolution at 0.92 at times and up to 11 fighters standing. The squad could not fall in this run, so it measures speed and not difficulty.

Long Quay with 7d3270c, 8 minutes, High, 1080p, 8 fighters, held at 60, automatic resolution on: 60.0 on average, slowest second 59, full resolution throughout, 1,004 MB of graphics memory. Fixed views without a limit, on High and Medium: Long Quay 109 and 178, Old Town 111 and 186, Stillwater 75 and 115.

The wooden crates cost nothing measurable either. Averages from 80dbc0d to 6f5e773 on Medium and High: Old Town 151 to 147 and 93 to 93, Switchyard 113 to 112 and 71 to 70, Stillwater 114 to 116 and 65 to 65, Turbine Hall 159 to 158 and 87 to 87. No change is larger than 3%. Turbine Hall got its own wooden crates later, and those have not been measured. High used about 1 GB of graphics memory on the outdoor maps, Medium about 600 MB.

**Nothing has been measured on an 8 GB computer with a weak graphics card, a PC, a phone or a tablet.**

## Lighter maps
Draw calls in one frame, counted by `tests/bench.gd` in Old Town's main view at midday:

| Profile | Before | After |
|---|---|---|
| Mobile Low | 1,677 | 475 |
| Desktop Medium | 5,398 | 1,100 |

Over all twenty scenes the most is now 470 (balcony) on Mobile Low, where it was 1,003 without Old Town, and 2,090 (fog) on Desktop Medium, where it was 3,358.

- Each lamp that casts shadows draws its surroundings again, up to six times. By day outdoors nobody can see that, so lamps cast no shadows then. At night and indoors the nearest few still do.
- Materials with little geometry share wide squares of the map instead of one mesh every 12 to 16 metres. Each shared mesh is kept within reach of seven lamps at most, because the lighter renderers light a mesh with eight.
- Far trees share wide squares too.
- Shadows of buildings and props come from separate meshes that carry no materials (`_caster` in `tools/level_builder.gd`). A shadow does not show what a thing is made of, so one draw replaces one for every material, in every shadow map. Main view of each map at midday, same method:

| Map | High before | High after | Medium before | Medium after |
|---|---|---|---|---|
| Old Town | 1,725 | 708 | 1,131 | 603 |
| Long Quay | 791 | 384 | 607 | 343 |
| Stillwater | 1,294 | 711, then 518 | not counted | 549, then 435 |

The second figure for Stillwater is with boxes around groups of trees and rocks that fit them. The loose ones before were drawn into every shadow map.

On the MacBook Air (M5, 1080p, windowless, old and new measured in turn) this changed the frame rate by less than run-to-run noise in seven of eight views: between -1.9% and +3.2%. The processor's part of a frame fell in all eight, at best from 2.39 to 1.27 ms, but on High the graphics chip is what limits that machine. It should matter more where the processor is slow, which has not been measured. Graphics memory rose by 7 to 8 MB.

Pictures of four maps from before and after differ in fewer than 3 pixels in 10,000.
- `--tool=bench --list` shows what each kind of object costs in a view. `tools/weigh_level.gd` counts what a map holds.

## Version 2.0.0: seventeen scenes on every profile
Measured on 30 December 2026 with `tests/bench.gd` (`--tool=bench`) on a cloud computer **without a graphics card**, drawing in software: OpenGL Compatibility renderer, 640 x 360, 50% 3D scale. These numbers are from before the lighter maps. The times below only compare one profile with another. A real graphics card is hundreds of times faster and has different weak spots.

### Memory, work and loading
| Profile | Scenes run | Peak graphics memory | Engine memory | Most draw calls | Most triangles | Longest load, software |
|---|---|---|---|---|---|---|
| Mobile Low | 17 of 17 | 148 MB | 118 MB | 1,003 | 0.7 million | 19 s |
| Mobile Medium | 17 of 17 | 181 MB | 119 MB | 1,604 | 1.1 million | 25 s |
| Mobile High | 17 of 17 | 184 MB | 119 MB | 2,169 | 1.7 million | 68 s |
| Desktop Low | 17 of 17 | 182 MB | 119 MB | 2,234 | 1.6 million | 56 s |
| Desktop Medium | 17 of 17 | 185 MB | 120 MB | 3,358 | 2.9 million | 61 s |
| Desktop High | 3 of 17 | 647 MB | 118 MB | 5,244 | 3.5 million | 275 s |
| Desktop Ultra | 0 of 17 | not measured | not measured | not measured | not measured | not measured |

### Median time for one frame, in milliseconds, software drawing
| Scene | Mobile Low | Mobile Medium | Mobile High | Desktop Low | Desktop Medium | Desktop High |
|---|---|---|---|---|---|---|
| day | 174 | 344 | 1,026 | 1,207 | 1,448 | 9,527 |
| sunset | 107 | 351 | 608 | 894 | 944 | 15,742 |
| night | 202 | 407 | 918 | 1,201 | 2,497 | 16,887 |
| rain | 169 | 275 | 740 | 1,255 | 1,735 | not run |
| storm | 173 | 416 | 878 | 1,381 | 6,416 | not run |
| fog | 277 | 350 | 2,808 | 1,500 | 2,282 | not run |
| water | 68 | 159 | 253 | 491 | 366 | not run |
| underwater | 60 | 101 | 183 | 319 | 300 | not run |
| vegetation | 92 | 316 | 972 | 1,478 | 1,171 | not run |
| outdoor | 121 | 229 | 693 | 949 | 1,062 | not run |
| shadows | 143 | 249 | 638 | 1,191 | 812 | not run |
| indoor | 56 | 75 | 193 | 242 | 498 | not run |
| lighting | 87 | 72 | 296 | 286 | 418 | not run |
| materials | 94 | 106 | 297 | 363 | 567 | not run |
| transparent | 74 | 110 | 324 | 394 | 337 | not run |
| particles | 86 | 105 | 273 | 456 | 472 | not run |
| characters | 128 | 120 | 416 | 546 | 765 | not run |

- High was stopped after three scenes and Ultra never finished one, because each frame took 10 seconds or more without a graphics card.
- Several runs shared the machine, so differences below about a third mean nothing. Frame evenness was recorded but is not listed: most uneven runs were the first frames compiling shaders.
- Draw calls and triangles include shadow passes. Fighters and foliage move, so counts vary between runs of the same scene.
- Engine memory is what Godot reports for itself. The driver, compiled shaders and system libraries come on top. Memory also rises with screen resolution, and the Mobile and Forward+ renderers use more than Compatibility.
- The Mobile and Forward+ renderers were run through a software Vulkan driver to check their pictures, not their speed.

To repeat on a real device: `godot --path Mac/Project -- --tool=bench --preset=desktop_medium --out=FILE`.

## What each effect costs on High
Measured on the MacBook with Apple M5 at 1920 x 1080 without a window, on version 11070bf, 31 December 2026. Each number is the time per frame saved by the change, in milliseconds.

| Change | Stillwater by day | Switchyard with long shadows | Old Town |
|---|---|---|---|
| Whole frame, for scale | 12.95 | 15.99 | 9.61 |
| No sun shadows | 2.45 | 4.54 | 1.84 |
| Shadow map 2048 instead of 4096 | 1.11 | 2.23 | 0.71 |
| No screen-space reflections | 1.08 | 1.26 | 1.23 |
| Slanted textures at 4x instead of 16x | 0.97 | 0.94 | 0.15 |
| Simplest surfaces | 0.72 | 1.05 | 0.51 |
| No SMAA | 0.79 | 0.78 | 0.32 |
| No bloom | 0.82 | 0.52 | 0.57 |
| No volumetric fog | 0.56 | 0.46 | 0.42 |
| No ambient occlusion | 0.33 | 0.42 | 0.38 |
| No sun shafts on screen | 0.10 | 1.07 | 0 |

Grain, clouds, grass, window shafts, particles and detail distance cost 0.3 ms or less.

High now leaves out what could hardly be seen: screen-space reflections outdoors, slanted textures beyond 4x, and sun shafts too faint to notice. Shadows no longer soften with distance, which also removed speckles from rough ground. The effect, measured the same way (reflections on wet ground were still on in the rain view, and went afterwards):

| View | Before (11070bf) | After (dbc3d8a) |
|---|---|---|
| Old Town | 110.5 fps | 136.2 fps |
| Stillwater by day | 77.2 fps | 95.5 fps |
| Switchyard, long shadows | 61.8 fps | 87.8 fps |
| Stillwater, plants close by | 51.8 fps | 105.4 fps |
| Stillwater in rain | 57.6 fps | 77.4 fps |

A whole 8-minute match on Stillwater with 45e9e08, High, 1080p, 8 fighters, automatic resolution on, without a frame limit: 73.5 frames a second on average, 95% of frames within 16.7 ms. 14 of 480 seconds were under 60, all after the first five and a half minutes, when the computer was warm. The slowest second had 49. Resolution stayed at 1.00 until then, and between 0.84 and 1.00 afterwards.

A whole 8-minute match in Old Town with ad8ff31, High, sized for the MacBook's own screen (2560x1664), held at 60, automatic resolution on, without a window: 60.0 frames a second on average, 17 seconds with 59 frames and none with fewer. The resolution stayed at 0.78 of full throughout. 95% of frames came within 20.5 ms, so they were not perfectly evenly spaced. The frame limit causes that, not the drawing: with 317b387 the same view was even without a limit (11 to 14 ms) and just as uneven with the 3D picture off. Short sleeps end late on this Mac when nothing is on screen. A run in a window with vsync has not been measured.

Smoke costs 0.1 to 0.2 ms seen from 8 metres, about 1 ms from inside one cloud, and 2.5 to 5 ms with three clouds round the camera.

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
