# Platform requirements

Only the Mac listed under [PERFORMANCE_TARGETS](PERFORMANCE_TARGETS.md) has run the game. Every other line is a design target or an engine limit, not a tested result.

| | Minimum (30 fps target) | Recommended (60 fps target) |
|---|---|---|
| **macOS** | macOS 11, any Apple silicon or an Intel Mac with Metal, 8 GB | M1 or newer |
| **Windows** | Windows 10 64-bit, 4 cores, 8 GB, OpenGL 3.3 or Direct3D 11 | 6 cores, 16 GB, a GTX 1060 class GPU with Vulkan or Direct3D 12 |
| **Windows on Arm** | Windows 11, 8 GB | Same |
| **iPad** | iPadOS 15, 4 GB | A14, M1 or newer |
| **Android** | Android 7, 64-bit, 4 GB, OpenGL ES 3.0 | 6 GB or more, Vulkan 1.1 |

Storage: about 700 MB. No internet connection is used, except by matches you choose to host or join.

Day and night, weather, water and all three maps work on every renderer and every profile, including OpenGL ES 3.0. Volumetric fog, ambient occlusion, screen-space reflections and real-time global illumination need Forward+ (Mac and Windows). [GRAPHICS_PROFILES](GRAPHICS_PROFILES.md) has the full table, and each platform's own choices are in its `Configuration/graphics.json`.

## Virtual machines
The game is built to run in virtual machines. **The downloads have not been run inside one**, because this Mac has none installed. What was tested is the same OpenGL path virtual machines use, on real hardware. The project itself also passed its tests with software OpenGL in a Linux container without a GPU; see [TESTING_STRATEGY](TESTING_STRATEGY.md#software-rendering-on-linux).

### What the game does for you
- If Vulkan, Metal or Direct3D 12 is missing, it falls back to OpenGL.
- It recognises virtual and software graphics (VMware, VirtualBox, Parallels, Hyper-V, QEMU virtio and QXL, llvmpipe, SwiftShader, Microsoft Basic Render) and starts with Mobile Low at 40% resolution. Nothing is ever blocked.
- It switches to an absolute mouse mode, because virtual machines often report where the pointer is, not how it moved. Resting the pointer at the edge of the window keeps turning. Settings, Controls can force either mode.
- Arrow keys or a controller can do all the looking.
- It runs without a sound device and at any window size.

### Setting one up
1. Give the machine at least 4 CPU cores and 4 GB of memory, and turn on 3D acceleration.
2. Install the guest tools (VMware Tools, VirtualBox Guest Additions, Parallels Tools, or virtio drivers).
3. On an Apple silicon Mac, use Windows on Arm and the `arm64` zip.
4. If the picture is wrong, start `Safe Mode`. On Windows, if it reports that OpenGL is missing, use `Safe Mode (Direct3D 11)`.

### Limits
- Without 3D acceleration the CPU draws every frame. Expect a very low frame rate. Settings, Graphics goes down to 25% resolution.
- VirtualBox and Hyper-V without a passed-through GPU often offer less than OpenGL 3.3. Use the Direct3D 11 launcher there.
- macOS guests need Apple's paravirtual graphics, which macOS 12 or newer provides.

### Launch options
Engine options go first, then `--`, then game options.

| Option | Effect |
|---|---|
| `--rendering-method gl_compatibility` | Force OpenGL (also `mobile`, `forward_plus`) |
| `--rendering-driver vulkan` | Force an API (`metal`, `vulkan`, `d3d12`, `opengl3`, `opengl3_angle`) |
| `--audio-driver Dummy` | No sound device |
| `-- --safe-mode` | Lightest preset at 40% resolution |
| `-- --preset=mobile_low` | Force a preset for this run |
| `-- --render-scale=0.25` | Force the resolution scale, 0.2 to 1 |
| `-- --mouse=absolute` | Force the mouse mode (`absolute` or `captured`) |
| `-- --windowed` | Do not go full screen |
| `-- --fps=30` | Frame rate limit |

Example: `SHADOWLINE.exe --rendering-method gl_compatibility -- --safe-mode --render-scale=0.25`
