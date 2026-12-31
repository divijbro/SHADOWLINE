# Graphics profiles

Mobile profiles are offered on iPad and Android, and Low to Ultra on Mac and Windows. A computer weak enough to need the lightest profile is offered that too.

| | Mobile Low | Mobile Medium | Mobile High | Low | Medium | High | Ultra |
|---|---|---|---|---|---|---|---|
| Resolution scale | 60% | 70% | 80% | 75% FSR | 77% FSR | 100% | 100% |
| Pixels aimed for (see below) | 0.65 M | 1.1 M | 2.1 M | 1.3 M | 2.3 M | 5 M | 9 M |
| Antialiasing | Off | Off | 2x MSAA | FXAA | 2x MSAA | SMAA | 4x MSAA |
| Edge smoothing after drawing | None | None | None | FXAA (Mac: none) | None | SMAA | SMAA |
| Shadow map | 1024 | 1024 | 2048 | 2048 | 2048 | 4096 | 8192 |
| Sun and moon shadows | No | Yes | Yes | Yes | Yes | Yes | Yes |
| Lamps casting shadows | 1 | 1 | 2 | 2 | 4 | 6 | 10 |
| Clouds | One flat deck | 4 steps | 6 steps | 5 steps | 8 steps | 12 steps | 18 steps |
| Water | Waves, foam, rings, valley reflection | Same | Same | Same | Adds bending and mirrored objects | Same | Same |
| Window shafts | No | Yes | Yes | Yes | Yes | Yes | Yes |
| Sun shafts on screen | No | No | No | No | 8 steps | 14 steps | 22 steps |
| Grass | None | 35% | 60% | 50% | 75% | 100% | 100% |
| Rain, snow and dust | 30% | 45% | 60% | 50% | 100% | 100% | 150% |
| Textures | 1K | 1K | 1K | 1K | 1K | 2K | up to 4K |
| Surface detail | Low | Medium | Medium | Medium | Medium | High | High |
| Room reflections (probes) | No | Yes | Yes | Yes | Yes | Yes | Yes |
| Bloom | No | No | Yes | Yes | Yes | Yes | Yes |
| Ambient occlusion | No | No | No | No | Yes | Yes | Yes |
| Volumetric fog | No | No | No | No | Yes | Yes | Yes |
| Screen-space reflections | No | No | No | No | No | Indoors | Yes |
| Shadows soften with distance | No | No | No | No | No | No | Yes |
| Sharpness of textures seen at a slant | 2x | 4x | 4x | 4x | 4x | 4x | 16x |
| Real-time global illumination | No | No | No | No | No | No | Yes |
| Depth of field (menu and after a takedown) | No | No | No | No | Yes | Yes | Yes |
| Sharpening | None | Light | Light | Light | Light | Light | Light |
| Baked bounce light indoors | Yes | Yes | Yes | Yes | Yes | Yes | Yes |
| Detail distance | 55% | 65% | 80% | 80% | 100% | 125% | 160% |
| Frame rate cap | 30 | 45 | 60 | None | None | None | None |
| Adaptive resolution | On | On | On | On | On | On | Off |

The shared table is in `Mac/Project/core/settings.gd`. Each platform folder has a `Configuration/graphics.json` that lists the profiles offered there and any single value that differs. `tools/platforms.py sync` copies them into the game, and a test fails if the copies are old.

| Platform | What differs | Usual profile |
|---|---|---|
| Mac | Low uses 2x MSAA in place of FXAA, which Apple GPUs do cheaply | Medium on M1 to M4, High on M5 with 12 GB or more and on every Pro, Ultra on Max and Ultra |
| Windows | Nothing | Low with integrated graphics; Medium, High or Ultra with a card |
| iPad | Mobile High: 75% scale, 75% grass | Mobile High, or Mobile Medium and Low on older models |
| Android | Mobile High: 5 cloud steps, 50% grass | By memory and cores |

## Sky, weather and water at each level
Every profile has the whole day, all eight kinds of weather, wet ground, puddles, lightning, waves and foam. What changes is how finely they are drawn.

**What stays the same on purpose, so no device has an advantage:**
- Fog and haze per metre. Where volumetric fog runs, it takes over 60% of the plain fog and adds nothing on top
- How much rain and snow hide. Devices that draw fewer drops draw them stronger
- The clock, the weather, the lightning and the brightness
- Grass is ankle high on every profile and never hides a player. Off is not an advantage worth having

Bots see no further than a person could in the same fog, rain or darkness.

## High-resolution mode
**Settings, Graphics, Textures** has three choices: Standard (1K), Sharp (2K) for the largest surfaces, and High resolution (up to 4K). Each set is stored separately and only the one in use is loaded, so machines with 8 GB never pay for the other. Someone with a stronger laptop, tablet or phone can switch it on by itself, without changing the rest of the preset. The memory each one uses is in [PERFORMANCE_TARGETS](PERFORMANCE_TARGETS.md).

## Effects that can be set one by one
Each of these is "From preset" until the player changes it: textures, surface detail, clouds, water, light shafts, grass, weather particles, shadows, antialiasing (FXAA, MSAA, TAA), reflections, bloom, ambient occlusion, bounced light, volumetric haze, depth of field, motion blur, sharpening and film grain. Upscaling (plain, FSR 1, FSR 2, MetalFX) and the colour look (Natural, Cinematic, Vivid) can be chosen too, and SMAA is one of the antialiasing choices. Only the upscalers the device can really run are listed: FSR 1 needs a modern graphics API, FSR 2 needs Forward+, and MetalFX needs an Apple graphics chip. Resolution scale, frame rate limit, adaptive resolution, field of view and brightness are separate too. Effects the current renderer cannot draw are not listed.

Motion blur is off in every preset, and leaves the middle of the view sharp. Depth of field never runs during play.

## How a preset is recommended
The rules are in `Mac/Project/core/hardware.gd`.

1. A virtual or software GPU always gets Mobile Low at 40% resolution.
2. Phones and tablets with a modern graphics API and six or more cores get Mobile High with about 6 GB of memory and Mobile Medium with 4 GB. Otherwise Mobile Low.
3. Computers are ranked by GPU family first. Then a low core count, little memory or an old graphics API can only lower the result.

4. The number of pixels on the screen lowers the resolution scale: a 4K or 5K screen on a small GPU is drawn at the size that GPU is meant for, and enlarged.
5. During play, adaptive resolution lowers the scale in small steps when frames run late. It goes up again only after a calm spell, and that spell doubles each time it was too soon, so the picture does not see-saw. It aims for the frame rate limit, or 60 without one, and stops at half the preset's scale on phones and tablets and 62% on computers. Choosing a resolution scale turns it off. This also covers heat, because Godot has no thermal sensor access.
6. When iOS or Android warns that memory is short, the game drops to the 1K textures and small shadow maps on the spot.

Memory alone never decides. A strong GPU with 4 GB of memory is held at Low, and 64 GB of memory does not lift an integrated GPU.

| Example | Recommended |
|---|---|
| Apple M1 with 8 GB, Apple M5 | Medium |
| Apple M3 Max, RTX 4090 | Ultra |
| GTX 1650 | Medium |
| Intel UHD 620, Intel Iris Xe | Low |
| Any GPU through OpenGL | Low |
| VMware, VirtualBox, Parallels, llvmpipe | Mobile Low at 40% |

These examples are automated tests of the rules, not runs on that hardware.

## Virtual machines
Safe mode combines the OpenGL renderer, Mobile Low and 40% resolution. Start it from the launcher beside the game or from Settings, Graphics. More help is in [PLATFORM_REQUIREMENTS](PLATFORM_REQUIREMENTS.md#virtual-machines).

## What each renderer can do
| | Forward+ | Mobile | Compatibility |
|---|---|---|---|
| Photographed surfaces, day and night, weather, clouds, wet ground | Yes | Yes | Yes |
| Water with bending and mirrored objects | Yes | Yes | Yes |
| Window shafts, sun shafts on screen | Yes | Yes | Yes |
| Baked light with soft reflections | Yes | Yes | Yes |
| Reflection probes | Yes | Yes | Yes |
| Depth of field, FXAA | Yes | Yes | No |
| Ambient occlusion, screen reflections, volumetric haze, real-time bounce light, TAA | Yes | No | No |

Godot has no contact-shadow setting. Ambient occlusion does that job where it runs, and High and Ultra hold their shadow maps closer to the ground so shadows start where things touch it.

## Techniques in use
- Surfaces are lit physically from albedo, normal, roughness, metal and occlusion maps, built from CC0 photographs ([list](THIRD_PARTY_ASSETS.md))
- Shader levels of detail: Low skips the extra samples, Medium breaks up tiling, High adds close-up grain and one step of parallax
- Walls carry long water stains and lean warm or cold from place to place, on Medium surface detail and up
- Rock has close-up grain, colour that varies across a hillside, and moss where it lies flat in the green valley
- Every tree and fern has its own shade, a darker heart and leaves that let the sun through at the edge
- Cloth on uniforms catches light along its edge
- Clouds have torn edges where they are thin. The flat deck used by Mobile Low does not
- On Ultra, shadow maps of different sharpness blend into each other
- Swaying trees, driven by gusts that cross the valley
- Mesh levels of detail, distance culling and baked occluders
- GPU texture compression with mipmaps: BC on desktop, ETC2 on mobile
- Threaded level loading behind the briefing screen
- Adaptive resolution when frames run late, standing in for the thermal API Godot does not have
- There is no texture streaming in Godot 4.7. Texture memory is held down by size and compression.
