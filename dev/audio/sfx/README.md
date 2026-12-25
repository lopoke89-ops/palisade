# Recorded sound effects (v0.12.6)

38 of the game's sounds are mixed from real recordings: guns, blasts, bullets hitting wood, brick and metal, building,
footsteps, water, rock, electricity. 109 takes in all, so the same sound rarely repeats exactly. They ship as one file in two
formats (`../sfx.m4a`, `../sfx.ogg`, 68 seconds, about 1 MB / 0.8 MB); a player downloads one of them on the first tap and it
is cached for offline play like the music.

Still synthesized, on purpose: warning cues (siren, horn, lock, charge, beep, plant, mark), menu sounds, medic and revive, the
casino, tracers and kill effects. Every recorded sound also keeps its synthesized version in `03-audio.js`, which plays until the
file has loaded or if it can't be.

| File | What it is |
| --- | --- |
| `prepare_sfx.py` | the mixes: which recordings make up each sound, and how they're layered |
| `clips/` | the finished takes, FLAC, 48 kHz mono (mono because the game places them left or right itself) |
| `gains.json` | how loud each take plays, written by `design` |
| `sfx-map.json` | where each take sits in the file, written by `pack`; `dev/build.py` puts it into the page |

## Changing a sound

- **Louder or quieter:** edit its numbers in `gains.json`, then `python dev/audio/sfx/prepare_sfx.py pack` and `python dev/build.py`.
- **Your own recording:** replace `clips/<name>_<n>.flac` (48 kHz mono, starting right on the hit), then the same two commands.
- **The desktop game** has its own copies: `python dev/audio/sfx/prepare_sfx.py desktop` writes them to `godot/sfx`. It only fills names
  the desktop game already has, so run it again when a new one (such as `step`) arrives there.
- **A different mix:** download the packs below, each unpacked into a folder with the name in the first column, edit
  `recipes()`, run `prepare_sfx.py design <that folder>`, then the same two commands. `design` rewrites every clip and `gains.json`.

`prepare_sfx.py` needs Python with numpy and scipy, and ffmpeg. The loudness targets in `recipes()` are dB(A) over the loudest 50 ms,
measured at the game's output. Each starts from the synthesized sound it replaced, measured the same way, so the balance of the game
stays close to what it was; a few that were nearly silent (footsteps in the Understrip, chains, a body dropping) came up. Test:
`dev/test/sfx_recorded.js`.

## Sources

All from OpenGameArt, all marked **CC0 (public domain)** on their pages when downloaded on December 25, 2026. CC0 asks for no
credit; it is given here anyway. Packs under other licences were left out.

| Folder | Pack | By |
| --- | --- | --- |
| `firearms` | [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library) | Ben Jaszczak, Brian Nelson, Kevin Heras, Matthew Nanney |
| `bangs` | [25 CC0 bang / firework SFX](https://opengameart.org/content/25-cc0-bang-firework-sfx) | rubberduck |
| `woodmetal` | [100 CC0 metal and wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx) | rubberduck |
| `breaking` | [75 CC0 breaking / falling / hit SFX](https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx) | rubberduck |
| `misc100` | [100 CC0 SFX](https://opengameart.org/content/100-cc0-sfx) | rubberduck |
| `misc200` | [100 CC0 SFX #2](https://opengameart.org/content/100-cc0-sfx-2) | rubberduck |
| `water` | [40 CC0 water / splash / slime SFX](https://opengameart.org/content/40-cc0-water-splash-slime-sfx) | rubberduck |
| `woodcrack` | [35 wooden cracks / hits / destructions](https://opengameart.org/content/35-wooden-crackshitsdestructions) | qubodup |
| `steps` | [Fantozzi's Footsteps](https://opengameart.org/content/fantozzis-footsteps-grasssand-stone) | Fantozzi, via qubodup |
| `shotgunreload` | [Shotgun Reload Sound effects](https://opengameart.org/content/shotgun-reload-sound-effects) | zer0sol |
| `reload`, `cock` | [Gun reload sounds](https://opengameart.org/content/gun-reload-sounds) | springyspringo |
| `glass` | [Glass Break](https://opengameart.org/content/glass-break) | Till Behrend, via tinyworlds |
| `swish` | [Swishes Sound Pack](https://opengameart.org/content/swishes-sound-pack) | artisticdude |
| `sword` | [20 Sword Sound Effects](https://opengameart.org/content/20-sword-sound-effects-attacks-and-clashes) | StarNinjas |
| `cavein` | [Cave In](https://opengameart.org/content/cave-in) | StarNinjas |
| `elec` | [Electricity Game Sound Pack](https://opengameart.org/content/electricity-game-sound-pack) | faxcorp |

What plays what: SOLDIER an AK-47; QUARTERMASTER a PPSh; SNIPER a Mosin Nagant; GRENADIER a Benelli Nova and a Winchester Model 12;
raiders an SKS; the Understrip's sidearm a 1911 and a Walther PPQ. Blasts are 12-gauge shots slowed right down under real cannon fire and rubble.
