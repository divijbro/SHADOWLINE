# Known issues

## Matches
- **There is no matchmaking server.** People join on the same network, or over the internet if the host opens UDP port 47810. Playing with strangers would need a server, which costs money to run.
- Two and three copies of the game have been connected on one Linux computer. A match also passed through `tools/bad_line.py`, which delays messages by 60 to 90 ms each way and loses 3% of them. No match has been played between two real devices, or over Wi-Fi or the internet.
- iPad joins by typing the host's address. Finding games automatically there needs a permission that Apple grants on request.
- Removing a person works by network address. Somebody who gets a new address can come back. Behind a tunnel everybody shares one address, so removing one person there keeps out all later guests.
- The host's device is the referee. When the host leaves, another player's device takes over after a second or two, but only among people on the same local network. Whoever joined over the internet goes back to the menu.
- When the host's device vanishes without a word, as when it loses power, the others notice only after several seconds. A Windows computer that has never hosted may ask whether the game may accept connections, and nobody can join it until that is allowed. If only one player's own network fails, the game cannot tell, and that player may carry on alone with bots.
- Hits are decided on the shooter's screen. The host checks damage, rate, reach and whether the two could have seen each other in the last second, so shots through walls are refused. It does not check aim, so a modified game could still aim by itself.
- Bots use stairs but not jumps. They go round single enemies and call out enemies to each other, but do not plan an attack together.
- Gun balance comes from arithmetic and automated matches. People have not tuned it.

- Chat has no word filter. `/mute Name`, or People in the pause menu, hides one person's messages until the game closes, and all chat can be turned off in Settings.

## Not tested
- The built Mac app has run automated matches on an Apple M5 without a window, up to 2 minutes long. Whole 8-minute matches there ran from the project, not the app. Nobody has played it there yet. The Windows program has run only on Linux, through Wine, where Wine's own `dinput8` library had to be switched off or the program crashed while starting. Whether real Windows does the same is unknown, but the crash was inside Wine. The Android app has not run at all.
- The High and Ultra profiles have not been seen in pictures on the Forward+ renderer. Low, with water, mist and shadows turned up, was seen there in software.
- Windows, Android, iPad hardware, Intel Macs, 8 GB machines and virtual machines have not run the game.
- **iPad simulator:** not run. Godot 4.7.2 ships its simulator library for Intel only, so an Apple silicon simulator cannot use it. An Intel simulator build compiles, but running it needed a permission click on the Mac that was not given while the owner was away.
- No person has played the whole campaign, so difficulty and length are unproven. The bot's direct route takes about four minutes of play. A careful first run will take longer.

## Current limits
- Contact shadows are not available in Godot. Ambient occlusion covers for them on Medium and up.
- Clouds are drawn on the sky and have no real volume. You cannot see them from the side or fly through them.
- The lake is too shallow to swim in: it is up to 1.3 metres deep inside the map. Crouch to go under.
- There is no heat haze.
- Reflections of moving people appear in the water only on Medium and up, and only while they are on screen.
- Interior bounce light is baked for lamps only. Daylight through windows is lit by small lamps at each window.
- **First launch is slow.** macOS compiles shaders once: about 25 seconds on Desktop Medium and 48 on Desktop Ultra, measured on an M5. A message explains it. Changing preset during play can cause a shorter freeze without a message.
- **Desktop Ultra** drops to about 29 fps in the heaviest view on an Apple M5.
- Very dark rooms can look close to black in the Compatibility renderer. Settings has a brightness control.
- Baked light covers interior levels only. Outdoor scenes use the moon, sky and lamps.
- Small objects such as fences can appear a moment late after a sudden camera move, because occlusion culling lags behind. Hillsides and other large scenery are exempt.
- In the high-resolution set, paint, bare metal and cloth are still enlarged from 1K photographs. Concrete, stone, rock, gravel and snow come from 4K photographs.
- There is no texture streaming and no thermal sensor support, because Godot 4.7 has neither.
- English only. There is no spoken dialogue; radio lines are subtitles.
- Godot prints warnings about leftover objects when the game quits. Nothing visible comes of it.
- The macOS and Windows builds are not signed by a trusted certificate. See [DEPLOYMENT](DEPLOYMENT.md).
